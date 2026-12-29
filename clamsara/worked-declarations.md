# Clamsara v21 Worked Declarations

Every collector below is a **real executable v21 configuration** assembled from
shared orthogonal components (zero monolithic bespoke collector classes, zero
`*-visitor` singletons, zero target-side block/MB RC).

---

## 1. Cheney (Stop-the-World Semispace Copying)
```lisp
(deffamily cheney-family
  (axis-nursery-none
   axis-structure-contiguous
   axis-reclaim-trace
   axis-moving-stw-copy
   axis-barrier-none
   axis-scope-global
   axis-concurrency-stw))
```
Composes: two `bump-space` semispaces + `forwarding-storage` + STW trace/copy policy.

---

## 2. MarkSweep (Non-Moving)
```lisp
(deffamily mark-sweep-family
  (axis-nursery-none
   axis-structure-freelist
   axis-reclaim-trace
   axis-moving-none
   axis-barrier-none
   axis-scope-global
   axis-concurrency-stw))
```
Composes: `freelist-space` + `host-bit-stratum` (or `radix-summary-stratum` / `inline-header-stratum`) marks + STW mark-sweep policy.

---

## 3. GenImmix (Generational Copying Nursery + Immix Mature)
```lisp
(deffamily genimmix-family
  (axis-nursery-bump-copy
   axis-structure-immix
   axis-reclaim-trace
   axis-moving-stw-evacuate
   axis-barrier-card
   axis-scope-global
   axis-concurrency-stw))
```
Composes: `bump-space` nursery + `immix-space` mature (100% Strata-backed: starts, lines, live-lines, candidates, optional line-counts via `stratum-next-clear`/`stratum-next-set`) + `card-mark-contribution` + STW generational evacuation & opportunistic Immix defrag.

---

## 4. G1 (Region-Based Concurrent SATB Mark + Mixed Evacuation)
```lisp
(deffamily g1-family
  (axis-nursery-region-young
   axis-structure-regions
   axis-reclaim-trace
   axis-moving-stw-evacuate
   axis-barrier-satb
   axis-barrier-card
   axis-scope-global
   axis-concurrency-concurrent-mark))
```
Composes: `region-space` (Strata-backed double-buffered marks, two-tier RSets, starts) + `barrier-pipeline` (`satb-pre-write-contribution` + `card-mark-contribution`) + `concurrent-mark-coordinator` (work-packet pool + termination) + G1 CSet selection / evacuation policy.

---

## 5. Iso+G1 (Actor-Isolated Regions + Strong DLG Eager Publication)
```lisp
(deffamily iso-g1-family
  (axis-nursery-region-young
   axis-structure-regions
   axis-reclaim-trace
   axis-moving-stw-evacuate
   axis-barrier-satb
   axis-barrier-card
   axis-scope-strong-dlg
   axis-concurrency-concurrent-mark))
```
Composes: exact same `region-space` + G1 marking/evacuation policies + `strong-dlg-publish-contribution` + `scoped-protection-domain` actor-local GC policy.

---

## 6. Iso+DLG-r (Actor-Isolated Regions + Lazy Guarded Publication)
```lisp
(deffamily iso-dlg-r-family
  (axis-nursery-region-young
   axis-structure-regions
   axis-reclaim-trace
   axis-moving-stw-evacuate
   axis-barrier-satb
   axis-barrier-card
   axis-scope-dlg-r
   axis-concurrency-concurrent-mark))
```
Composes: exact same Iso+G1 components, swapping ONLY `strong-dlg-publish-contribution` for `dlg-r-guard-contribution` + `dlg-r-read-barrier` (with linearizable `barrier-post-load-validate` and canonical `u64` address tables).

---

## 7. Real Claimore (3-Level Bitmatrix + Dynamic-Worklist Mature + OVC/MGC Nursery)
```lisp
(deffamily claimore-family
  (axis-nursery-claimore-ovc-mgc
   axis-structure-superblock
   axis-reclaim-claimore-worklist
   axis-moving-triaged-map-move
   axis-barrier-claimore-source
   axis-scope-global
   axis-concurrency-concurrent-mark))
```
Composes:
- `claimore-nursery-space` (private sliding OVC + pooled 256×256 line-bitmatrix MGC stratum),
- `superblock-space` (3-level SB/MB/Block hierarchy with ONLY permanent Strata from `claimore-v21.md`: `mb-occupied`, `fine-metablocks`, `mb-points-to`, `mb-points-to-foreign`, `blk-occupied`, `blk-points-to`, `blk-points-to-foreign`, `blk-points-forward`, optional GC-only `sb-rc`),
- `claimore-source-barrier-contribution` (strictly source-local; 0 target writes, 0 old-value reads),
- `claimore-mature-engine` (fast in-DRAM `mb-points-to` + `blk-points-to` closure + dynamic `block-worklist` & `learned-cross-edges` freeing dead blocks/MBs/cross-SB cycles inside LIVE superblocks + normal sweep + triaged Map PTE compaction / rare Move compaction).

---

## 8. Claimore + DLG-r (Primary ELS27 Mezzano Target!)
```lisp
(deffamily claimore-dlg-r-family
  (axis-nursery-claimore-ovc-mgc
   axis-structure-superblock
   axis-reclaim-claimore-worklist
   axis-moving-triaged-map-move
   axis-barrier-claimore-source
   axis-scope-dlg-r
   axis-concurrency-concurrent-mark))
```
Literally **Claimore + `axis-scope-dlg-r`**: adds `dlg-r-guard-contribution` + `dlg-r-read-barrier` to Claimore's barrier pipeline so thread-local nurseries publish lazily without halting unrelated actors!

---

## 9. C4 (Continuously Concurrent Compacting Collector)
```lisp
(deffamily c4-family
  (axis-nursery-none
   axis-structure-regions
   axis-reclaim-trace
   axis-moving-concurrent-relocate
   axis-barrier-lvb
   axis-scope-global
   axis-concurrency-concurrent-relocate))
```
Composes: `region-space` + `forwarding-storage` (off-heap) + `c4-lvb-read-barrier` (3-state color flip, 1-check fast path, mark-before-CAS heal) + `concurrent-mark-coordinator` + `epoch-domain` + CLOS capability strategy (hardware page-protect / VA-alias when available, software LVB fallback otherwise).

---

## 10. LXR (Coalescing Deferred RC + Immix + SATB Backup Trace)
```lisp
(deffamily lxr-family
  (axis-nursery-none
   axis-structure-immix
   axis-reclaim-rc-backup-trace
   axis-moving-stw-evacuate
   axis-barrier-lxr-coalescing
   axis-barrier-satb
   axis-scope-global
   axis-concurrency-concurrent-mark))
```
Composes: `immix-space` + `host-saturating-rc-stratum` (2-bit RC) + `lxr-coalescing-contribution` + `satb-pre-write-contribution` + `concurrent-mark-coordinator` (cycle-reclaiming backup trace).
