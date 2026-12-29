# Claimore v21 Specification

This document defines the **real Claimore algorithm** for Clamsara v21. Any
implementation that violates the write-barrier locality law or bolts per-block
/ per-metablock `pointed-by` reference counts onto Claimore is **non-conformant**.

---

## 1. Design Principles

1. **Multi-terabyte, persistent, soft real-time, mostly non-moving heap** for Mezzano.
2. **Thread-local private nurseries** (short pauses, no global STW for nursery GC) + **concurrent shared mature space** (independent of mutator; phases are scheduling choices, not a rigid global pipeline).
3. **Zero target-side cache-line thrashing on mutator writes:** A pointer store ONLY writes **source-local** metadata. It NEVER updates any remote block/MB/SB reference count or target-side `pointed-by` structure.
4. **Tracing bitmatrices is fast:** An 8 KiB 256×256 bitmatrix per 256 MiB superblock is only **2 MiB total for a 64 GiB heap** (fits in L3 cache, traces in < 1 ms) and **32 MiB for a 1 TiB heap** (in DRAM, zero disk I/O). Reading cold 4 KiB payload pages from disk/RAM is what is expensive.
5. **Concurrent mature GC MAY allocate:** Mature concurrent collection is NOT supervisor code (it may activate the pager anyway). It builds a **dynamic worklist of escaping blocks** and a **dynamic learned cross-boundary edge graph** to discover exact ground truth on demand — freeing dead blocks, dead metablocks, and dead cross-superblock cycles **inside live superblocks** without ever relying on whole-superblock `sb-rc == 0` as the primary mechanism.

---

## 2. Three-Level Geometry & Permanent Metadata (All Strata, ~0.79% Overhead)

Geometry is parameterized (default reference geometry: **4 KiB Block**,
**1 MiB Metablock = 256 Blocks**, **256 MiB Superblock = 256 Metablocks**;
smaller test geometries such as 4 KiB / 16 Blocks / 16 MBs use the exact same
code).

Every permanent metadata table is a **Stratum**:

| Level | Owner | Stratum | Reference Size | Semantics |
|---|---|---|---:|---|
| **L1 (Superblock)** | SB | `mb-occupied` | 32 B | Bit per MB: allocated storage |
| | SB | `fine-metablocks` | 32 B | Bit per MB: 1 = Fine (clean/sealed), 0 = Mature (dirty/mutable) |
| | SB | `mb-points-to` | 8,192 B | 256×256 bitmatrix stratum: MB `u` → MB `v` within this SB |
| | SB | `mb-points-to-foreign` | 32 B | Outbound source-local bit: MB `u` has an edge leaving this SB |
| | Global | `sb-rc` *(optional, lazy)* | 8 B / SB | **ONLY** pointed-by count in the hierarchy; **updated ONLY in GC**, never in write barrier; SB 0 (roots) exempt |
| **L2 (Metablock)** | MB | `blk-occupied` | 32 B | Bit per block: allocated storage |
| | MB | `blk-points-to` | 8,192 B | 256×256 bitmatrix stratum: Block `u` → Block `v` within this MB |
| | MB | `blk-points-to-foreign` | 32 B | Outbound source-local bit: Block `u` has an edge leaving this MB (to another MB or SB) |
| | MB | `blk-points-forward` | 32 B | Outbound source-local bit: Block `u` has an edge to a numerically higher region |
| **L3 (Block)** | Block | `starts` / `lines` | Immix strata | Object start bits + line occupancy for non-moving allocation & hole reuse |

### Explicitly FORBIDDEN Metadata (Nuked Forever)
- **NO `block-external-rc`**, **NO `mb-external-sb-rc`**, **NO `from-other-mb` / `from-other-sb` pointed-by bits**.
- **NO `block-cross-mb-out` / `block-cross-sb-out` eager RC counters**.
- **NO SB↔MB RC cascade queues**.
- **NO per-block raw `u16` arrays or `bm4-*` clones outside `strata/`**.

---

## 3. Strictly Source-Local Mutator Write Barrier

On a mature-to-mature pointer store `src -> dst` (at `src = (S, M, B)` and `dst = (dS, dM, dB)`):

1. **Fine demotion (source-local):** Clear `fine-metablocks[S][M]` (or bump `dirty-gen` on `M`'s versioned seal stratum) and mark `src` dirty (or rely on hardware `pte-access-bits-capability` via CLOS dispatch).
2. **Outgoing points-to & escape bits (source-local ONLY):**
   - If `ord(dS, dM, dB) > ord(S, M, B)`: set `blk-points-forward[S.M][B] = 1`.
   - If `S == dS` and `M == dM`:
     - If `B != dB`: set `blk-points-to[S.M][B, dB] = 1`.
   - Else if `S == dS` (different MB, same SB):
     - Set `blk-points-to-foreign[S.M][B] = 1`.
     - Set `mb-points-to[S][M, dM] = 1`.
   - Else (`S != dS`, cross-Superblock):
     - Set `blk-points-to-foreign[S.M][B] = 1`.
     - Set `mb-points-to-foreign[S][M] = 1`.
3. **NEVER** load the old slot value for RC (`barrier-needs-old-value-p` is `NIL` for Claimore's mature metadata barrier unless composed with SATB!).
4. **NEVER** write to `dS`, `dM`, `dB`, or `sb-rc[dS]`.

A bitmatrix cell is **existential** (OR-only on mutator writes). Overwriting a
pointer leaves a conservative `1` bit until GC pops or sweeps that source block
and refreshes its outgoing row from ground truth. A stale `1` bit NEVER causes a
soundness bug; it only triggers at most one extra worklist read and self-heals.

---

## 4. Thread-Local Nursery (MGC + OVC + DLG-r Publication)

Each mutator owns a private nursery (e.g. 2 contiguous 1 MiB metablocks + optional scrap):

1. **Publication (DLG-r or Strong DLG):** Composed via the shared `publication` barrier contribution — matrices do NOT implement publication. Anything published into mature/shared storage is promoted or guarded cleanly via the protocol.
2. **Nursery Edge Stratum (Swappable Component):**
   - Default: pooled 256×256 line-relation `bitmatrix-stratum` (leased on nursery acquisition, returned on promotion so mature blocks pay 0 B nursery-matrix overhead).
   - Swappable with a compact 16 KiB collision-tolerant relation table stratum if configured.
3. **MGC (Coarse Matrix Peeling — Fast Path):**
   - Queries the nursery bitmatrix stratum (supporting both ascending rooted closure and descending GFP peeling, or dual-rail $(\mu, \nu)$ to distinguish acyclic garbage from local cycles) from thread roots + exact incoming mature-to-nursery set.
   - Reclaims dead nursery lines/blocks in O(dead units) without scanning live objects, resetting Immix line-hole cursors immediately.
4. **OVC (Offset-Vector Sliding Compaction — Precise Path):**
   - Triggered when MGC yields below threshold, nursery fills, or conditionals (weak/ephemeron/finalizer) need precise resolution.
   - Precisely traces nursery objects, slides survivors compactly, rewrites roots/slots, and rebuilds exact outgoing `blk-points-to` / `mb-points-to` / escape bits for promoted blocks.

---

## 5. Real Concurrent Mature GC: Fast Bitmatrix Trace + Dynamic Worklist "Learn the Truth"

Mature GC runs asynchronously from mutators (and MAY allocate dynamic worklists
and learned-edge tables). It reclaims dead blocks, dead metablocks, and **dead
cross-superblock cycles inside LIVE superblocks** — without needing `sb-rc == 0`.

### Step 1: Fast In-DRAM Bitmatrix Closure + Dynamic Payload Worklist

Maintain dynamic GC-owned state:
- `live-mbs`: set of reached `(S, M)`.
- `live-blks`: set of reached `(S, M, B)`.
- `block-worklist`: dynamic queue of reached escaping blocks `(S, M, B)` whose payload must be read to learn exact cross-boundary targets.
- `learned-cross-edges`: dynamic map `(S, M, B) -> list/set of exact (dS, dM, dB)` targets crossing MB or SB boundaries.

**Execution:**

1. **Seed from Roots:** For every root targeting `(S, M, B)`, mark `(S, M, B)` live and enter `close-mb-in-dram(S, M, B)`.
2. **`close-mb-in-dram(S, M, start-B)` (0 payload reads!):**
   - Run bitmatrix closure purely in DRAM over `blk-points-to[S.M]` starting from `start-B`.
   - Every newly reached block `B` is added to `live-blks`.
   - Intersect newly reached blocks with `blk-points-to-foreign[S.M]`:
     - If `blk-points-to-foreign[S.M][B] == 0`: **DONE!** `B`'s 4 KiB payload is **NEVER read**!
     - If `blk-points-to-foreign[S.M][B] == 1`: push `(S, M, B)` onto `block-worklist` (if not already scanned/queued).
   - *(Fast MB-level pre-filter: `mb-points-to[S]` closure runs in cache in microseconds across the whole heap — any MB unreachable even at the coarse `mb-points-to` + `mb-points-to-foreign` level is dead immediately with 0 block matrix scans and 0 payload reads!)*
3. **Pop `(S, M, B)` from `block-worklist` — Read ONLY That 4 KiB Block to Learn the Truth:**
   - Scan the actual object reference slots in `(S, M, B)` using a downward lexical closure (`map-object-references`).
   - Record every exact outgoing cross-MB and **cross-Superblock** edge `(S, M, B) -> (dS, dM, dB)` in `learned-cross-edges`.
   - **Self-heal stale bits for free:** refresh `blk-points-to[S.M][B, *]`, `blk-points-to-foreign[S.M][B]`, and `blk-points-forward[S.M][B]` from the exact objects just scanned! If `(S, M, B)` no longer has any cross-boundary pointers (mutator overwrote it to `NIL`), clear `blk-points-to-foreign` immediately — dead downstream cross-SB graphs are never seeded!
   - For each learned cross-boundary target `(dS, dM, dB)`: call `close-mb-in-dram(dS, dM, dB)`.
4. **Repeat Steps 2–3 until `block-worklist` is empty.**

### Optional Forward-Scoped Collection (`points-forward`)
When collecting a newer suffix `[cutoff .. end]` without tracing older objects:
- Either run the ultra-fast in-DRAM `mb-points-to` + `blk-points-to` trace first (to eliminate dead older MBs in microseconds with 0 payload I/O), OR directly filter older regions via the **3-level outbound escape filter** (`mb-points-to-foreign` at L1 ∧ `blk-points-to-foreign` at L2 ∧ `blk-points-forward` at L3) to seed `block-worklist` with ONLY the rare older blocks that point forward across boundaries!

### Step 2: Cross-Superblock Reclamation & Normal Non-Moving Sweep
Once `block-worklist` drains:
- **Whole unreached Metablocks** across ALL live superblocks (including dead multi-SB cycles!) are **100% provably dead** and returned to the free pool with **0 payload reads** of those dead MBs.
- **Unreached Blocks** inside live Metablocks are **100% provably dead** and returned immediately with **0 payload reads**.
- **Reached dirty blocks** (inside `fine-metablocks[S][M] == 0` MBs) undergo normal non-moving object-level mark-sweep (reclaiming dead intra-block objects/lines in place, refreshing outgoing MB/block rows, and updating optional `sb-rc` in batch).
- Clean surviving MBs are sealed back to **Fine** (`fine-metablocks[S][M] = 1`).
- Optional end-of-cycle whole-SB release (`sb-rc == 0` and unrooted) or final clean MB-matrix peel runs only here at the end.

---

## 6. Triaged Compaction: Map (Common) → Move (Rare Hard Tail)

Normal mature GC does **not** move objects. Compaction is selected by triage
using `blk-occupied` sparsity and the **exact `learned-cross-edges`** already
computed in Step 1:

1. **Map Compaction (Common Case — 0 Bytes Copied):**
   - Trigger: live MBs with sparse `blk-occupied` (e.g. ≤ 25–50% occupied blocks) fragmenting contiguous 1 MiB metablocks needed by nurseries.
   - Mechanism (via CLOS dispatch when `va-remap-capability` + `tlb-shootdown-capability` are present):
     1. Remap the live 4 KiB physical frames into contiguous virtual block slots in a destination MB by rewriting PTEs (`remap-pages` + `shootdown-tlb`) — **0 object bytes copied**.
     2. Patch pointers ONLY inside the **exact referrer blocks** already known from:
        - External (cross-MB & cross-SB): `learned-cross-edges` targeting any remapped block!
        - Internal (same MB): transpose column of `blk-points-to[S.M]`!
     3. Refresh affected rows and free the entire source 1 MiB metablock!
   - Fallback (when host lacks `va-remap-capability`): CLOS dispatch transparently selects copy-based block packing without any `if (has-capability-p ...)` in collector logic.
2. **Move Compaction (Rare Hard Tail — Sub-Block Swiss Cheese):**
   - Trigger: only when a single 4 KiB block is still occupied (`blk-occupied = 1`) due to a few scattered tiny survivors (internal holes), so whole-page Map cannot free it.
   - Mechanism: copy survivors into a fresh packed block, publish entries in an **off-heap victim forwarding table** (works identically on headerless cons cells!), heal pointers in exact referrers (`learned-cross-edges` + `blk-points-to` column + root repair / fault backstop), wait for epoch grace, and retire the victim block.

---

## 7. Claimore + DLG-r (Primary ELS27 Mezzano Configuration)

Claimore composes orthogonally with the **DLG-r** lazy guarded publication
barrier (`deffamily claimore-dlg-r`):
- Private nurseries run local MGC/OVC with bounded actor-local stops (no global STW).
- Cross-actor stores guard private pointers via DLG-r read barrier; foreign readers lazily promote only what they actually dereference.
- Mature space runs the concurrent 3-level bitmatrix + dynamic-worklist collector asynchronously in the background.
