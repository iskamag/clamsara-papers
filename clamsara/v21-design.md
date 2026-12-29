# Clamsara v21 Design Specification

## 1. Core Thesis: MMTk × 10 in Idiomatic CLOS/MOP, Lowered by Snowgrave

Clamsara v21 is a **composable garbage collection framework for Common Lisp**
targeting **real-time ring-0 Mezzano** (with first-class portability on SBCL and
CCL 1.13). It is **not** a collection of seven copy-pasted monolithic collectors.

Every collector — **Cheney, MarkSweep, GenImmix, G1, Iso+G1, Iso+DLG-r,
Claimore, Claimore+DLG-r, C4, and LXR** — is assembled from small, orthogonal
CLOS/MOP components:

- **Memory & Capability Protocol** (`memory/`): thin 2-primitive atomic seam + cold-time capability proofs + CLOS strategy dispatch.
- **Spatial Metadata (`strata/`)**: every address-indexed or granule-indexed datum is a `stratum` (Backing × Index × Phase × Charge) — including 256×256 bitmatrices, outbound escape bits, Fine seals, marks, starts, line occupancy, RSets, forwarding, PTE dirty, and inline header bits.
- **Spaces**: small, single-responsibility storage owners (`bump-space`, `immix-space`, `region-space`, `superblock-space`, `large-object-space`).
- **Barriers**: composable `barrier-pipeline` combining orthogonal pre-store, post-store, load, and publication contributions without mutating collector algorithms.
- **Policies & Phases**: reusable collection & reclamation components (nursery evac/OVC/MGC, normal mark-sweep, regional evacuation, concurrent work-packet marking, C4 concurrent relocation, LXR coalescing RC + backup trace, Claimore 3-level bitmatrix+worklist search, Map PTE compaction, Move compaction).
- **Coordination**: stop-the-world, actor-scoped Strong-DLG / DLG-r epochs, and concurrent work-packet termination.

Authors write **clean, idiomatic CLOS/MOP** — downward lexical closures,
generic protocols, mixins, macros, small cohesive classes. Because a runtime's
collector configuration is **statically known at build/close time**, **Snowgrave**
strips CLOS out completely and emits flat, unboxed, zero-allocation supervisor
code.

**Zero backwards-compatibility baggage:** When an old abstraction, wrapper, or
monolith fights clarity or composition, delete it rather than bolting on a
compatibility layer.

---

## 2. The Snowgrave Contract (Stop Fighting the Compiler)

Previous iterations of Clamsara grew ugly workarounds (`20+` preallocated
`*-visitor` singleton classes, `*g1-mark-packet*` / `*c4-worker-pkt*` dynamic
special variables, `%`-shadow wrappers, and 8-word slot-packing hacks to dodge a
62-slot bignum cliff) because authors worked around Snowgrave instead of fixing
Snowgrave.

In v21, Snowgrave MUST satisfy four compiler invariants so Clamsara stays pure
idiomatic Lisp:

1. **No artificial 62-slot `RECORD-BOUND` cliff:**
   - Slots proven always-bound (have an `:initform` and never hit by `slot-makunbound` in the unit) MUST NOT consume bits in `RECORD-BOUND` and MUST NOT emit `(logior bound (ash 1 i))` on `:write`.
   - When every slot of a closed class is always-bound, `emit-record-struct` MUST omit the `RECORD-BOUND` struct field entirely.
   - If a class genuinely has >62 potentially-unbound slots, use multi-word fixnum masks rather than bignum allocation.
2. **Downward (`dynamic-extent`) lexical closure specialization:**
   - Passing a lexical `(lambda (...) ...)` downward into an owned protocol helper (`map-object-references`, `map-root-references`, `stratum-map-set-cells`, `flush-satb-buffer`, `do-regions`, etc.) MUST specialize and inline cleanly with **0 bytes consed** and **0 residual dynamic selectors**.
   - **Consequence:** Heap-preallocated `*-visitor` singleton classes and `*worker-pkt*` dynamic special-variable smuggling are **forbidden** in v21 Clamsara.
3. **Full idiomatic CL & MOP support in closed units:**
   - Unit-local `defmacro` with `progn`/`eval-when` flattening, `with-accessors`/`with-slots`, `&optional`/`&key` on public `:entries`, owned `defstruct` closure, O(1) `case` over `type-of` dispatch, `declaim inline` + constant folding + unboxed `u64` return specialization, and public `snowgrave:call-with-poisoned-selectors`.
4. **Strict supervisor vs concurrent-GC separation:**
   - **Supervisor / mutator hot paths** (barriers, TLAB bump, safepoint/fault handlers, STW nursery pauses, Wonderworld fault paths): **0 bytes allocated**, **0 open CLOS**, 100% Snowgrave-closable.
   - **Concurrent background GC phases** (e.g. Claimore's concurrent mature dynamic-worklist search, which may page in cold blocks anyway): **MAY allocate dynamic GC-owned worklists and learned-edge graphs** in GC/host memory — do not distort concurrent background graph algorithms with fake fixed-size supervisor hacks!

---

## 3. Hard Anti-God-Class Rule

God classes (30–50 slot collector/space mega-records) destroy composability and
readability. In v21:

- Every runtime class/struct SHOULD have **≤ 16 slots** (hard ceiling **≤ 20 slots** without explicit written justification; **> 24 slots fails Gate 4**).
- A **Collector Plan** is a small coordinator holding references to its composed orthogonal components (`spaces`, `metadata`, `barriers`, `policy`, `coordination`, `stats`), NOT a flat dump of every array, knob, counter, and scratch buffer in one class.
- Do NOT split a god class by dumping random fields into a meaningless `*-state` or `*-scratch` grab-bag; decompose along real architectural seams (Space vs Stratum vs Barrier vs Policy vs Coordination).

---

## 4. Cold-Time Capability Protocol & CLOS Strategy Dispatch

Capabilities (`atomic-memory`, `paged-memory-capability`,
`page-protection-capability`, `wired-memory-capability`,
`pte-access-bits-capability`, `va-remap-capability`,
`tlb-shootdown-capability`) are a **protocol**, not runtime flags:

- **Cold admission (`validate-component`):** Proves at configuration time that concrete primary methods exist for every capability required by the declared collector plan (no hollow marker classes!).
- **Static strategy selection via CLOS dispatch:** Differences in host capability (e.g. `va-remap-capability` Map vs copy compaction, `pte-access-bits-capability` hardware dirty vs software write-barrier dirty, `page-protection-capability` hardware C4 trap vs software LVB) are expressed as ordinary CLOS methods specialized on the space/strategy classes. Snowgrave folds the static configuration away.
- **Forbidden on hot paths:** Runtime `(typep space '...)`, `(case capability ...)`, `(has-capability-p space ...)`, or cached boolean capability slots (`%has-tlb-shootdown-p`).

---

## 5. Pure Strata vs Work Buffers (Metadata Boundary)

Every piece of **spatial, address-indexed or granule-indexed metadata** MUST be
modeled as a `stratum` (Backing × Index × Phase × Charge):

- 1D bit/byte/word/saturating-RC strata (host arrays, VA-backed planes, PTE dirty bits, or inline object-header bits when offered by the `object-model`).
- 2D **bitmatrix strata** (e.g. Claimore's 256×256 `mb-points-to` and `blk-points-to` matrices, nursery line-relation matrices).
- **Outbound summary strata** (`points-to-foreign`, `points-forward`, `occupied`, `fine-metablocks`).
- **Versioned seal strata** (`seal-gen` / `dirty-gen` Fine certificates), **double-buffered strata** (concurrent mark/next planes), **two-tier RSet strata**, **radix/tournament/active summary strata**.
- **No bypasses:** Collectors MUST NOT hold raw `(simple-array (unsigned-byte 16) (*))`, hand-rolled `bm4-*` arrays, raw `simple-bit-vector` side flags, or call backing-private helpers (`host-bit-stratum-next-zero`) directly. Extend the `stratum` protocol cleanly instead.

**Crisp boundary:**
- **Spatial metadata** → `stratum`.
- **Bounded supervisor/pause queues & pools** (work packets, SATB logs, LXR coalescing buffers, TLABs, epoch slots) → `work-buffer` / `work-packet-pool`.
- **Concurrent background GC analysis graphs** (Claimore dynamic worklist & learned cross-boundary edge graph) → GC-owned dynamic structures.

---

## 6. Library Boundaries (Mezzano Runtime Trinity)

- **Clamsara**: garbage collection protocols, strata, spaces, barriers, policies, lowering IR, and collector plans. Zero dependency on Wonderworld or Threst in core.
- **Snowgrave**: CLOS/MOP static closure compiler (build-time tool; not a runtime dependency).
- **Threst**: bounded real-time scheduler & safe-stop protocol (optional adapter).
- **Wonderworld**: transparent persistence, async non-blocking CoW checkpoints, and OS Time Machine (optional participant adapter).
- **Mezzano**: primary real-time ring-0 target; SBCL and CCL 1.13 are first-class portable verification hosts.
