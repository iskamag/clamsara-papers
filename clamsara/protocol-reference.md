# Clamsara v21 Protocol Reference

Status: **normative v21 specification**.

## 1. Conventions

- A protocol is a set of generic functions and invariants; it owns no concrete collector.
- Hot supervisor/mutator protocols MUST lower via Snowgrave to 0-allocation, 0-selector code.
- Downward lexical closures (`(lambda (...) ...)`) are first-class protocol arguments; preallocated `*-visitor` singleton classes are deprecated and forbidden in new v21 components.
- Concurrent background GC phases (not supervisor code) MAY allocate dynamic analysis graphs (e.g. Claimore's `block-worklist` and `learned-cross-edges`).

---

## 2. Memory & Cold-Time Capability Protocol (`clamsara/memory-protocol`)

Raw 64-bit memory + 2-primitive atomic seam (`cas-u64-vector`, `memory-fence-primitive`), plus orthogonal capability protocol mixins:

- `memory-space` (base: `mem-u8/u32/u64`, `(setf mem-u8/u32/u64)`, `mem-move`, `mem-zero`)
- `atomic-memory` (`mem-cas-u64`, `mem-fetch-add-u64`, `mem-atomic-or-u64`, `mem-atomic-and-u64`, `mem-fence`)
- `paged-memory-capability` (`page-size`, `commit-pages`, `decommit-pages`)
- `page-protection-capability` (`protect-pages`)
- `wired-memory-capability` (`wire-pages`, `unwire-pages`)
- `pte-access-bits-capability` (`page-dirty-p`, `clear-page-dirty`, `page-accessed-p`, `clear-page-accessed`)
- `va-remap-capability` (`remap-pages`, `map-alias-pages`, `unmap-alias-pages`)
- `tlb-shootdown-capability` (`shootdown-tlb`, `tlb-epoch`)

### Cold Admission & Strategy Dispatch Laws
```lisp
(defgeneric validate-component (component host)
  (:method-combination progn))
```
1. Cold admission calls `(validate-component component host)` BEFORE mutators start, verifying via `compute-applicable-methods` that **concrete primary methods** exist for every required capability operation (no hollow marker classes!).
2. Capability-dependent behavior (e.g. `compact-sparse-metablock` via PTE `remap-pages` vs copy; `sync-dirty-pages` via PTE dirty bits vs software dirty stratum; `protect-relocation-set` via `protect-pages` vs software LVB) dispatches through **CLOS methods on the space/strategy classes** — folded statically by Snowgrave.
3. Hot paths MUST NOT call `typep`, `has-capability-p`, or read cached boolean capability slots.

---

## 3. Object-Model & Downward-Closure Traversal Protocol

```lisp
(reference-address model reference)              ; => (values address pointer-p)
(reference-at model address)                     ; => reference
(rebuild-reference model reference new-address)  ; => reference
(reference-color model reference)                ; => (unsigned-byte 3)
(with-reference-color model reference color)     ; => reference
(object-span-bytes model reference)              ; => byte-count
(load-reference model location)                  ; => reference
(store-reference model location value)           ; => value
(cas-reference model location expected new)      ; => (values previous won-p)
(load-reference-ordered model location order)    ; => reference
(store-reference-ordered model location value order) ; => value
(copy-object model source destination)           ; => destination
(retire-region model start length)               ; => (values)
```

### Downward-Closure Reference Iteration (Replaces `*-visitor` Singletons!)
```lisp
(map-object-references model object fn)
;; Calls (funcall fn location) for each strong reference slot in OBJECT.
;; FN is dynamic-extent; Snowgrave specializes/inlines FN directly at 0 B!

(map-root-references root-provider fn)
;; Calls (funcall fn location) for each root location.
```
*Rule:* `fn` receives the mutable `location` directly and captures any local state (`collector`, `work-packet`, `epoch-slot`, `nursery`, `space`) lexically — eliminating BOTH `*-visitor` classes AND `*worker-pkt*` special variables!

---

## 4. Stratum Protocol (`clamsara/strata-protocol`)

A `stratum` is an indexed spatial metadata algebra (Backing × Index × Phase × Charge):

```lisp
;; 1D Strata (bit, byte, word, saturating-rc, versioned-seal, pte-dirty, inline-header)
(stratum-ref stratum index)
(setf (stratum-ref stratum index) value)
(stratum-cas stratum index expected new)
(stratum-atomic-or stratum index mask)
(stratum-atomic-add stratum index delta)
(stratum-map-set-cells stratum fn)               ; downward closure FN(index)!
(stratum-next-set stratum start-index)           ; O(1) word-scan protocol op
(stratum-next-clear stratum start-index)         ; O(1) word-scan protocol op (Immix holes!)
(stratum-clear stratum)
(stratum-clear-range stratum start count)
(stratum-charge stratum)                         ; exact bytes (backing + index)

;; Phase Transitions (open -> sealed -> in-use -> retired -> failed)
(stratum-phase stratum)
(seal-stratum stratum)
(begin-stratum-use stratum)
(retire-stratum stratum)
(fail-stratum stratum)

;; 2D Bitmatrix Strata (Claimore mb-points-to, blk-points-to, nursery line matrices)
(bitmatrix-set-edge matrix src dst)
(bitmatrix-edge-p matrix src dst)
(bitmatrix-clear-row matrix row &key preserve-diagonal)
(bitmatrix-row-slice matrix row)
(bitmatrix-map-row matrix row fn)                ; downward closure FN(dst)!
(bitmatrix-map-column matrix col fn)             ; downward closure FN(src) — transpose view!
(bitmatrix-reach-live-set! matrix roots out-mask scratch) ; ascending LFP closure (0 alloc)
(bitmatrix-peel-live-set! matrix init roots out-mask scratch) ; descending GFP peel (0 alloc)
```

### Stratum Laws
1. Consumers MUST NOT dispatch on backing or index classes or call backing-private bit-scan helpers (`host-bit-stratum-next-zero`) directly — use `stratum-next-clear` / `stratum-next-set` / `stratum-map-set-cells`.
2. Shared concurrent strata MUST NOT be cleared in place while mutators can read/write them; use double-buffered strata or retire after epoch grace.
3. Inline header metadata (`inline-header-stratum`) implements the exact same `stratum` protocol when an `object-model` offers header bits.

---

## 5. Composable Barrier Protocol

A barrier is an ordered pipeline of orthogonal **contributions** (`barrier-pipeline`):

```lisp
(defclass barrier-contribution () ...)
(barrier-trigger contribution)           ; :store | :load | :cas | :publish
(barrier-needs-old-value-p contribution) ; boolean (OR across pipeline)
(barrier-pre-store contribution model owner location old-value new-value)
(barrier-post-store contribution model owner location old-value new-value)
(barrier-transform-store-value contribution model owner location value)
(barrier-on-load contribution model owner location raw-value)
(barrier-post-load-validate contribution model location raw-value token)
```

Standard orthogonal contributions (reused across all plans):
- `card-mark-contribution` (GenImmix, G1, Iso)
- `satb-pre-write-contribution` (G1, Iso, LXR backup trace)
- `strong-dlg-publish-contribution` (Iso+G1)
- `dlg-r-guard-contribution` + `dlg-r-read-barrier` (Iso+DLG-r, Claimore+DLG-r)
- `claimore-source-barrier-contribution` (strictly source-local: Fine demotion + outgoing `blk_pt`/`mb_pt` + `blk_foreign`/`blk_forward`/`mb_foreign`; ZERO old-value load, ZERO target writes!)
- `c4-lvb-read-barrier` (1-check bad-color fast path, mark-before-CAS heal, incremental update)
- `lxr-coalescing-contribution` (3-state CAS coalescing RC + SATB)

---

## 6. Space & Collector-Plan Protocol

### Space Protocol (Small Single-Responsibility Storage Owners, ≤ 16 slots each)
```lisp
(space-contains-p space address)
(space-reserve space bytes &optional owner)
(space-mark-live space address)
(space-live-p space address)
(space-sweep space)
(space-evacuate-object space dst-space address)
(space-charge space)
```

Standard spaces: `bump-space`, `immix-space`, `region-space`, `superblock-space` (Claimore 3-level hierarchy), `large-object-space`.

### Unified Collector-Mutator Protocol (All Plans Implement Identically)
```lisp
(collector-admits-size-p plan bytes)
(collector-reserve plan bytes &optional mutator-context)
(collector-reserve-shared plan bytes &optional mutator-context)
(collector-format-reference plan address)
(collector-publish-shared plan value &optional mutator-context)
(collector-refill plan bytes roots &key owner shared context-roots)
(collector-collect-minor plan roots &key owner)
(collector-collect-major plan roots)
(collector-minor-count plan)
(collector-major-count plan)
(collector-make-mutator-context plan id)
(collector-charge plan)
```

---

## 7. Snowgrave, Wonderworld & Threst Boundaries

- **Snowgrave:** Build-time closing tool. Exported `snowgrave:unit-selector-names` & `snowgrave:call-with-poisoned-selectors` verify 0 residual dynamic selectors; `snowgrave/mezzano-access` handles native Mezzano cold lowering.
- **Wonderworld:** Owns persistence, WAL, manifests, async non-blocking CoW checkpoints, and OS Time Machine. Clamsara core has zero Wonderworld dependency; optional checkpoint participant supplies root/view/Fine-seal evidence.
- **Threst:** Owns bounded scheduling & root-safe stops. Clamsara core has zero Threst dependency; optional hosted/Mezzano adapter bridges `protection-domain` to Threst stops.
