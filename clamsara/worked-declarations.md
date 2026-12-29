# Clamsara v20 worked declarations

Status: design examples. They show the intended composition language, not
implemented conformance.

## 1. GenImmix

```lisp
(deffamily genimmix
    (:structure :mark-region
     :metadata :side
     :reclamation :trace
     :moving :stw-evacuate
     :barriers (:card)
     :scope :global
     :concurrency :stop-the-world
     :metadata-storage :contiguous)
  :builder build-genimmix
  :requires (:write-barrier))
```

Composition reads cleanly: copying nursery, Immix mature, dirty-object or card
evidence, stop-the-world promotion and opportunistic evacuation.

Strata:

- nursery mark bits: contiguous backing, dense index, private, STW;
- mature line/start bits: contiguous backing, dense index;
- dirty mature sources: contiguous backing, active index built after seal;
- promotion candidates: collector-private active index.

No family-specific metadata class is required. The family selects protocols.

## 2. G1

```lisp
(deffamily g1
    (:structure :regions
     :metadata :side
     :reclamation :trace
     :moving :stw-evacuate
     :barriers (:satb-pre :card)
     :scope :global
     :concurrency :concurrent-mark
     :metadata-storage :contiguous)
  :builder build-g1
  :requires (:write-barrier :atomic-side-metadata))
```

Composition reads: region heap, SATB snapshot, concurrent mark, post-write
card evidence, remembered sets, mixed pauses and evacuation failure.

Barriers MUST be two contributions:

- pre-store SATB: log overwritten old value while marking;
- post-store card: record destination card for refinement.

Current code logs both in one post-store path. Closing the declaration gap
requires splitting the contributions and wiring concurrent refinement.

Strata:

- mark bitmaps: contiguous backings, sealed at remark;
- card plane: shared idempotent dense plane;
- refinement buffers: per-mutator logs;
- incoming RSet: collector-owned relation view built from refined cards;
- collection set: private active index after seal.

## 3. Iso

```lisp
(deffamily iso-g1
    (:structure :regions
     :metadata :side
     :reclamation :trace
     :moving :stw-evacuate
     :barriers (:satb-pre :card :publication)
     :scope :private
     :concurrency :concurrent-mark
     :metadata-storage :contiguous)
  :builder build-iso-g1
  :requires (:write-barrier :atomic-side-metadata :scoped-stop))
```

Iso is G1 plus a scope rule:

- private regions collect locally;
- publication happens before exposure;
- Strong DLG forbids unguarded public-to-private inbound edges;
- continuing services need declared capabilities.

The barrier bundle is the stress point. Publication must precede store
visibility. SATB and card evidence still belong to the G1 part.

## 4. Claimore

```lisp
(deffamily claimore
    (:structure (:sliding :superblock)
     :metadata (:side :off-heap-table)
     :reclamation (:rc :trace)
     :moving :sliding
     :barriers (:publication :field-log)
     :scope (:private :global)
     :concurrency :concurrent-mark
     :metadata-storage :contiguous)
  :builder build-claimore
  :requires (:write-barrier :atomic-side-metadata :scoped-stop))
```

Claimore uses several metadata algebras:

- 256x256 points-to matrices: matrix strata built on bit backings;
- external RC: off-heap table keyed by block or superblock identity;
- Fine seal: per-block version, valid when seal equals dirty;
- dirty/deletion bits: shared idempotent planes;
- nursery owner: private scope;
- mature space: global scope.

The Fine rule is a phase, not a special collector state machine. A write
increments dirtiness. A rebuild seals. OVC may skip a Fine block until another
write demotes it.

## 5. C4

```lisp
(deffamily c4
    (:structure :mark-region
     :metadata (:side :off-heap-table)
     :reclamation :trace
     :moving :concurrent-relocate
     :barriers (:lvb :incremental-update)
     :scope :global
     :concurrency :concurrent-relocate
     :metadata-storage :contiguous))
```

C4 has no builder. The declaration is valid. The implementation is owed.

Required contributions:

1. LVB on mutator loads:
   - read the word;
   - detect stale reference;
   - consult forwarding table;
   - heal the writable slot;
   - return the good reference.
2. Incremental update through the LVB, not SATB.
3. Concurrent relocation:
   - choose relocation set;
   - install off-heap forwarding;
   - repair roots and slots;
   - wait for epoch grace;
   - reuse source only after retirement.
4. Color planes:
   - side strata in the software profile;
   - aliased views in the VM profile.
5. Acceptance:
   - stale-load returned value correct;
   - slot healed;
   - CAS healed;
   - no missed mark;
   - no reuse before grace.

This declaration is the frontier test. If adding C4 requires a special global
object or a hidden write barrier hack, the family protocol is not general.

## 6. Wonderworld participant, when needed

Clamsara does not contain a Wonderworld adapter by default. When a cut includes
managed state, a participant is assembled for that operation:

```text
reserve    : preallocate contribution record
settle     : freeze collector metadata views under borrowed coverage
fence      : publish identity, dispositions, versions and integrity
release    : end borrowed coverage
restore    : accept restored views
validate   : check roots, forwarding and retirable sources
activate   : publish restored collector state
```

Clamsara contributes state. Wonderworld drives the cut and owns the manifest
and WAL.

## 7. Threst, when needed

Clamsara does not require Threst. When a client actually uses Threst for
stopping, the bridge uses Threst's real operation names:

```text
request-stop
await-stop
with-root-snapshot
release-stop
register-stop-provider
make-scheduler-participant
```

A native safepoint and root-map binding is separate from the hosted model. A
hosted stop is not target admission.
