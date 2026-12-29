# Clamsara v21 Acceptance Gates

Every gate below is **mandatory** and verified independently by an adversarial
critic on both **SBCL** and **CCL 1.13** (and Snowgrave closed-unit replay).
Passing self-authored unit tests alone is NEVER acceptance.

---

## Gate 1: Snowgrave Zero-Contortion Lowering
1. `emit-record-struct` omits `RECORD-BOUND` entirely when all slots of a closed class are always-bound; `:write` emits zero `(logior bound ...)` for always-bound slots; >62 potentially-unbound slots use multi-word fixnum masks (0 bignums).
2. Downward (`dynamic-extent`) lexical closures passed to owned protocol helpers (`map-object-references`, `map-root-references`, `stratum-map-set-cells`, `flush-satb-buffer`) specialize and inline in `bind-entry` with **0 bytes consed** and **0 dynamic selectors**.
3. Snowgrave test suites pass on both SBCL and CCL 1.13, plus `Threst/test/mezzano-lowering-audit.lisp` passes against `snowgrave/mezzano-access`.
4. **0 `snowgrave::`** and **0 `threst::`** private symbol breaches anywhere in Clamsara.

## Gate 2: Zero God Classes & Zero Visitor Singletons (Craftsmanship Gate)
1. **ZERO preallocated `*-visitor` singleton classes** anywhere in `engine/` and **ZERO `*g1-mark-packet*`/`*c4-worker-pkt*`/`*lxr-worker-pkt*` special-variable smuggling**.
2. **Slot-count ceiling:** Every runtime `defclass`/`defstruct` in `engine/` and `strata/` has **≤ 20 effective slots** (target ≤ 16; > 24 fails unconditionally).
3. **Zero raw `slot-value` clutter** where clean `:reader`/`:accessor` GFs belong; clean idiomatic macros (`with-spin-lock`, `with-protection`, `do-set-bits`, `define-atomic-counters`, etc.) instead of imperative `let`/`when`/`unless`/`dotimes` pyramids.
4. **Zero host `#+`/`#-` conditionals** in `memory/`/`strata/`/`lowering/`/`engine/` outside `memory/host-atomics.lisp` and `memory/simulator.lisp`.

## Gate 3: Cold-Time Capability Protocol (Zero Hot-Path Capability Checks)
1. `validate-component` checks concrete primary method existence for every required capability at cold construction time.
2. Zero runtime `typep`, `has-capability-p`, `case`, or cached boolean capability slots (`%has-tlb-shootdown-p`, etc.) on collector/barrier hot paths — behavior adapts purely via CLOS method dispatch lowered statically by Snowgrave.

## Gate 4: Pure Strata Spatial Metadata
1. All spatial metadata (including Claimore's 256×256 `mb-points-to`/`blk-points-to` matrices, outbound escape bits, Fine seals, Immix starts/lines/line-counts, C4 pinned regions, RSet/marks, and `inline-header-stratum`) implements the `stratum` protocol.
2. Zero raw `u16` side arrays, zero `bm4-*` clones, zero raw `simple-bit-vector` metadata fields, and zero backing-private bit-scan bypasses in collector code.
3. `stratum-map-set-cells`, `bitmatrix-map-row`, and `bitmatrix-map-column` accept downward lexical closures and lower at 0 bytes in Snowgrave.

## Gate 5: True AMOP Family Composition (MMTk × 10)
1. All 10 families (`cheney`, `mark-sweep`, `genimmix`, `g1`, `iso-g1`, `iso-dlg-r`, `claimore`, `claimore-dlg-r`, `c4`, `lxr`) are declared via `deffamily` (`family-class` metaclass) and constructed via `build-collector-plan` from shared orthogonal components.
2. Invalid axis combinations are rejected at `finalize-inheritance`.
3. Adding a hybrid family (`claimore-dlg-r` = Claimore + DLG-r) requires only declarative composition — zero copy-pasted collector code.

## Gate 6: Real Claimore v21 Conformance (Anti-Drift Gate)
1. **Mutator write-barrier locality proof:** Adversarial test verifies that mature-to-mature cross-MB and cross-SB pointer stores write **ZERO** bytes/counters in the target block, target MB, target SB, or `sb-rc`, and do NOT load the old slot value.
2. **Forbidden-metadata check:** Zero `block-rc`, zero `mb-external-sb-rc`, zero `from-other-*` pointed-by tables, zero SB↔MB RC cascade queues.
3. **Cross-SB reclamation inside LIVE superblocks:** Hostile multi-superblock test where ALL superblocks (e.g. `S0..S3`) remain LIVE with cross-SB live chains AND dead cross-SB cycles (`S1.M2 ↔ S2.M2 ↔ S3.M2`) + stale overwritten `blk-points-to-foreign` bits verifies:
   - Fast in-DRAM `mb-points-to` + `blk-points-to` closure reads 0 payload bytes for internal blocks;
   - Dynamic `block-worklist` reads payload ONLY for reachable escaping blocks and self-heals stale foreign bits;
   - Dead cross-SB cycles & dead blocks inside live MBs are reclaimed with 0 payload reads of dead blocks and 0 live objects lost;
   - Optional forward-scoped search (`blk-points-forward`) works soundly.
4. **Map & Move Compaction:**
   - Map remaps sparse live MBs via `remap-pages` + `shootdown-tlb` with **0 object bytes copied**, patching ONLY exact referrers from `learned-cross-edges` + `blk-points-to` columns (verified against whole-heap oracle: 0 missed referrers);
   - Move compacts Swiss-cheese blocks via off-heap forwarding + exact referrer healing + grace retirement;
   - Copy fallback works transparently via CLOS dispatch on `flat-memory-space` (lacking `va-remap-capability`).
5. **Nursery OVC + MGC + Claimore+DLG-r:** Multi-actor lazy guarded publication + local MGC/OVC + concurrent mature collection all pass with zero leaks or corruption.

## Gate 7: Real Common Lisp Workloads & Live OS-Thread Concurrency
1. Maclina runs **all composable v21 collectors** (`:genimmix`, `:g1`, `:iso-g1`, `:iso-dlg-r`, `:claimore`, `:claimore-dlg-r`, `:c4`, `:lxr`) through:
   - **14/14 unmodified Gabriel benchmarks** matching host SBCL;
   - Hostile cyclic-churn probes (closures + `defstruct` + `:test #'equal` hash tables + 30k unreachable cycles + bignums) forcing real collections on every single collector;
   - **0 B host consing** on Maclina guest allocation fast paths.
2. Live SBCL OS-thread `test/mt-stress.lisp` hammers hardware atomics, forwarding, work packets, G1, Iso+G1, Iso+DLG-r, Claimore, Claimore+DLG-r, C4, and LXR concurrently under real OS threads with zero races.
3. All portable suites pass cleanly on **CCL 1.13** with 0 warnings.

## Gate 8: Honest Closed-Unit Snowgrave & Unified Runtime Trinity Proof
1. Every supervisor/mutator hot path and collector pause across all families closes cleanly via Snowgrave `bind-entry` under `snowgrave:call-with-poisoned-selectors`: **0 selectors reached, 0.0 B host bytes consed**, non-degenerate workloads, closed heap verifiers, and fresh bare-image replay.
2. `tools/genimmix-bench.lisp` preserves high throughput (`≤ 0.48 ms/major`, `0 B` host consed, retained-data pass).
3. Unified 3-repo **Runtime Trinity closure** (`Clamsara v21 + Threst + Wonderworld`) closes cleanly into ONE portable Common Lisp unit with 0 dynamic selectors and 0 B host consing on bound supervisor cuts.
