# AMOP Family Declarations & Composable Collector Plans (v21)

## 1. The Rule: Real Composition, Never Hollow Wrappers

In v20, `family-class` was ripped out once because the wrappers were hollow
shells over monolithic 40-slot collectors. In v21, we nuked the monoliths first
(`shadow wizard money gang`) so AMOP composition is the **only** way collectors
are constructed.

- **Authoring & cold admission:** full idiomatic CLOS/MOP (`family-class`, axis mixins, `validate-superclass`, `finalize-inheritance`, generic `family-requirements`, generic `build-collector-plan`).
- **Runtime execution:** small, cohesive component objects (`≤ 16` slots each) lowered by Snowgrave into flat unboxed structs and direct calls — **0 open CLOS, 0 allocation on supervisor/mutator hot paths**.

---

## 2. Axis Mixins & Family Classes

Each orthogonal axis choice is an ordinary CLOS mixin class:

- **Structure:** `axis-structure-contiguous`, `axis-structure-freelist`, `axis-structure-immix`, `axis-structure-regions`, `axis-structure-superblock`
- **Nursery:** `axis-nursery-none`, `axis-nursery-bump-copy`, `axis-nursery-region-young`, `axis-nursery-claimore-ovc-mgc`
- **Reclamation:** `axis-reclaim-trace`, `axis-reclaim-rc-backup-trace`, `axis-reclaim-claimore-worklist`
- **Moving:** `axis-moving-none`, `axis-moving-stw-copy`, `axis-moving-stw-evacuate`, `axis-moving-concurrent-relocate`, `axis-moving-triaged-map-move`
- **Barriers:** `axis-barrier-none`, `axis-barrier-card`, `axis-barrier-satb`, `axis-barrier-claimore-source`, `axis-barrier-lvb`, `axis-barrier-lxr-coalescing`
- **Scope / Isolation:** `axis-scope-global`, `axis-scope-strong-dlg`, `axis-scope-dlg-r`
- **Concurrency:** `axis-concurrency-stw`, `axis-concurrency-concurrent-mark`, `axis-concurrency-concurrent-relocate`

A collector family is simply a CLOS class composing its axis mixins via
`deffamily` with metaclass `family-class`:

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

No global keyword-to-class hash tables, no family registry plists, no giant
`ecase` dispatchers.

---

## 3. Cold Admission at `finalize-inheritance`

`family-class` validates joint invariants at class finalization time (and
`validate-component` validates host capabilities at cold construction time):

- `axis-moving-concurrent-relocate` requires `axis-barrier-lvb` and off-heap `forwarding-storage`.
- `axis-scope-strong-dlg` or `axis-scope-dlg-r` requires a scoped `protection-domain` (and `dlg-r` requires pointer color bits + read barrier).
- `axis-reclaim-claimore-worklist` requires `axis-structure-superblock` and `axis-barrier-claimore-source` (and forbids target-side block/MB RC).
- `axis-reclaim-rc-backup-trace` requires `axis-barrier-lxr-coalescing` and `axis-barrier-satb`.
- `axis-moving-triaged-map-move` degrades gracefully via CLOS strategy dispatch: uses `va-remap-capability` + `tlb-shootdown-capability` when present, or copy-based block compaction otherwise.

Invalid combinations signal `clamsara-admission-error` immediately at class
finalization — never silently constructing a broken collector!

---

## 4. Composable `collector-plan` & Generic Builders

```lisp
(defclass collector-plan ()
  ((family       :initarg :family       :reader plan-family)
   (model        :initarg :model        :reader collector-model)
   (domain       :initarg :domain       :reader collector-domain)
   (nursery      :initarg :nursery      :reader plan-nursery      :initform nil)
   (mature       :initarg :mature       :reader plan-mature)
   (large        :initarg :large        :reader plan-large        :initform nil)
   (barriers     :initarg :barriers     :reader plan-barriers     :initform nil)
   (coordination :initarg :coordination :reader plan-coordination :initform nil)
   (forwarding   :initarg :forwarding   :reader plan-forwarding   :initform nil)
   (conditionals :initarg :conditionals :reader plan-conditionals :initform nil)
   (stats        :initarg :stats        :reader plan-stats)))
```

Notice that `collector-plan` has **11 slots**, and every component it holds
(`bump-space`, `immix-space`, `region-space`, `superblock-space`,
`barrier-pipeline`, `concurrent-mark-coordinator`, `claimore-mature-engine`,
`c4-relocation-engine`, `lxr-rc-engine`, `dlg-r-publication-engine`, etc.) is
itself a small, single-responsibility class (**≤ 16 slots**)!

### Generic Assembly (`build-collector-plan`)
```lisp
(defgeneric build-collector-plan (family-designator model domain &key &allow-other-keys))
```
A builder assembles existing orthogonal spaces, strata, barrier contributions,
and phase policies — it NEVER contains a second standalone collector
implementation! Adding a new hybrid collector (such as `claimore-dlg-r-family`,
or `c4-immix-family`, or `genimmix-satb-family`) is a 10-line `deffamily` +
component wiring declaration.
