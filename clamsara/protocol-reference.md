# Clamsara v20 protocol reference

Status: design. This document states the protocol surface, not implemented
conformance.

## 1. Conventions

- A protocol is a set of generic operations and laws. It owns no runtime.
- An implementation is a library that supplies methods for a protocol.
- A declaration is cold data used for admission and construction.
- MUST, MUST NOT, MAY and SHOULD are normative.
- Runtime state belongs to implementations, never to Capabara.

## 2. Capabara vocabulary

Capabara is a SICL-shaped protocol leaf. It is loaded before runtime libraries
and depends on none of them.

Capabara is maintained in its own Git repository at `../Capabara/`.

```lisp
(capability-level object)        ; => capability level or NIL
(owner-of object)                ; => owner or NIL
(coverage-of object)             ; => coverage or NIL
(phase-of object)                ; => phase or NIL
(charge-of object)               ; => nonnegative integer or NIL
(custody-of object)              ; => owner or NIL
(admitted-p object requirement)  ; => boolean
```

These are client protocols. A runtime library supplies client objects and
implements methods on them. Capabara MUST NOT export flags, plists, registries,
or singleton capability objects. `admitted-p` is a generic question asked of a
client; the client decides how the requirement is proved.

### Laws

1. `owner-of` returns the party accountable for state transitions.
2. `custody-of` returns the party holding responsibility after failure.
3. `coverage-of` is bounded; an operation outside its coverage has no
   authority.
4. `phase-of` is monotone for a view until explicit retirement or failure.
5. `charge-of` counts reserved backing, not merely used prefixes.
6. `admitted-p` is deterministic for a fixed object and requirement.
7. No Capabara generic function knows a collector, scheduler, pager, store or
   closing job.

Capabara MAY define constants for capability levels and phases. It MUST NOT
define runtime adapters or default owners for particular systems.

## 3. Domain and root-location protocols

These protocols belong to Clamsara, not Capabara.

```lisp
(acquire-protection domain participant)
(release-protection domain participant)
(abandon-protection domain participant)
(domain-access-permitted-p domain participant)

(load-root-location location)
(store-root-location location value)
(map-root-locations provider visitor)
(root-location-owner location)
```

### Laws

1. A root location is borrowed. It is visited in its owner's callback
   lifetime.
2. A moving collector repairs locations. A copied root snapshot is not
   authority for movement.
3. Protection release MAY be noninterruptible. A failed collection after the
   first irreversible change retains protection and requires
   `abandon-protection`.
4. A domain is not an SMP lock. Native target admission requires its own gate.

## 4. Object-model protocol

The existing engine object-model protocol is the basis. v20 names its roles
explicitly.

```lisp
(reference-address model reference)
(rebuild-reference model reference target)
(reference-location-address model location)
(load-reference model location)
(store-reference model location value)
(map-object-references model object visitor)
(map-root-references provider visitor)
(retire-region model region)
(forwarded-address model reference)
(try-install-forwarding model reference target)
```

### Laws

1. Representation queries do not allocate on a collection fast path.
2. Forwarding publication precedes any reuse of the source storage.
3. Mutation through a read barrier must preserve strong DLG or the declared
   isolation invariant.
4. A family declaration states which object-model roles it requires.

## 5. Stratum protocol

A stratum is an indexed algebra over addresses. It composes backing, index,
phase and charge.

### Constructor vocabulary

```lisp
(make-stratum
  :granularity 1
  :cell-type :bit
  :default 0
  :backing :contiguous        ; :contiguous | :two-level
  :index :dense               ; :dense | :active | :tournament
  :phase :open
  :shared-p nil
  :atomicity :private
  :base 0
  :extent extent)
```

### Consumer operations

```lisp
(stratum-ref stratum cell-index)
(setf stratum-ref)
(stratum-cas stratum cell-index old new)
(stratum-map-set-cells stratum function)
(stratum-clear stratum)
(stratum-charge stratum)
(seal-stratum stratum)
(begin-stratum-use stratum)
(retire-stratum stratum)
(fail-stratum stratum)
```

A consumer uses these operations. A consumer MUST NOT dispatch on backing or
index classes. Dense, active and tournament are implementations private to the
protocol.

### Phase law

| Phase | Allowed operations |
|---|---|
| open | reads, writes, CAS, private iteration |
| sealed | reads, iteration, projection source |
| in-use | reads, iteration |
| retired | clearing, backing reuse |
| failed | retention and explicit reset only |

A shared concurrent view MUST NOT be cleared in place. Publish a new
generation and retire the old view after grace.

### Index law

1. `stratum-map-set-cells` visits logical set cells.
2. It MUST NOT report a cleared cell as set.
3. Active and tournament indexes MUST agree with the backing.
4. A collector MAY build an active or tournament index only from a sealed view.
5. Iteration order is not part of the consumer contract.

### Backing law

1. Contiguous backings reserve a dense range.
2. Two-level backings reserve per-chunk tables and a directory.
3. Cell values are logical; backing layout is private.
4. `stratum-charge` includes backing and index storage.

### Atomicity law

1. Shared side bits use idempotent `0 -> 1` writes or CAS.
2. Multi-bit shared cells require CAS and declared ownership.
3. An append-only active index is collector-private.
4. A failed phase transition leaves the view failed, not partially published.

## 6. Barrier declaration protocol

A barrier is a declared rule, not a method name.

```lisp
(make-barrier-contribution
  :trigger :store               ; :store :load :cas :bulk :publish
  :semantics :satb-pre          ; :card :satb-pre :incremental-update
                                ; :field-log :publication :lvb
  :transfer :log                ; :log :mark :dirty :decrement :heal :seal
  :phase :marking
  :coverage coverage
  :implementation implementation)
```

```lisp
(make-barrier-bundle contributions)
(bind-barrier-bundle model bundle)
(bind-load-barrier model barrier)
```

### Laws

1. A bundle preserves declared order for pre-store, store and post-store.
2. A load barrier heals returned values and writable slots as declared.
3. `barrier-needs-old-value-p` is true iff any contribution needs it.
4. A barrier contribution is cold evidence. Its coverage is admitted before
   mutation starts.
5. G1 SATB and card logging are separate contributions.
6. C4 requires an LVB contribution and incremental-update marking through it.

## 7. Family declaration protocol

```lisp
(deffamily name axes
  :builder builder-name
  :requires capabilities)
```

Axes:

```text
:structure       :contiguous | :free-list | :mark-region | :regions
                 | :sliding | :superblock
:metadata        :side | :in-header | :in-pointer | :off-heap-table
:reclamation     :trace | :rc | :search
:moving          :none | :stw-copy | :stw-evacuate | :sliding
                 | :concurrent-relocate
:barriers        list of barrier semantics
:scope           :global | :private
:concurrency     :stop-the-world | :concurrent-mark | :concurrent-relocate
:metadata-storage :contiguous | :two-level | :active-set
```

### Admission law

A family is admitted only if:

1. every axis choice is in its declared domain;
2. jointly constrained combinations are admitted;
3. all required capabilities exist in the host;
4. a builder exists;
5. resource charges are declared and bounded;
6. the closed unit preserves the declaration.

### Builder law

A builder assembles components. It MUST NOT contain a separate collector
implementation. A collector that needs an undeclared mechanism is a composition
failure.

## 8. Wonderworld cooperation boundary

Wonderworld owns persistence. Clamsara does not implement WAL, manifests or
recovery.

When a cut includes managed-heap state, Clamsara MAY act as a Wonderworld
participant. The participant obligations are Wonderworld's:

```text
checkpoint-reserve
checkpoint-settle
checkpoint-fence
release
restore
validate
activate
```

Clamsara supplies root location coverage, metadata view identity, pin/move
state, forwarding completion, and retirement frontier evidence. Wonderworld
owns the driver, cut, manifest and recovery.

## 9. Snowgrave boundary

Authors write CLOS/MOP. Snowgrave closes selected units into ordinary
functions and records.

A closed unit MUST:

1. preserve the authored protocol calls;
2. reject unresolved open dispatch;
3. allocate zero bytes on the admitted entry path;
4. preserve barrier and phase contributions;
5. be replayed from frozen source after every engine change.

Snowgrave is a build/closing library. It is not a runtime protocol owner.

## 10. Evidence protocol

Every admitted family has three evidence layers:

1. authored declaration and composition admission;
2. closed unit execution and poisoned-selector replay;
3. physical charge census, including reserve and stack scratch.

Hosted semantic tests remain necessary. They do not establish native safepoint,
refill or SMP acceptance.
