# Clamsara v20 design notes

## Composition as grammar

Clamsara v20 is not a bigger collector framework. It is a smaller grammar for
runtime facts.

The old question was: can this collector be built? The v20 question is: can the
collector be declared, admitted, lowered and charged without any private escape
hatch?

A collector is an arrangement of facts:

- where objects live;
- where references are held;
- how metadata is indexed;
- how mutation and loading are observed;
- what may move;
- what may be reused;
- who owns each phase;
- what storage is charged;
- what evidence admits the arrangement.

If G1, Iso, Claimore and C4 cannot all be written in that grammar, the grammar
is wrong. That is the point of keeping C4 as the stress case.

## Library shape

No system is glued to another system by inheritance or convenience.

```text
             Capabara
         shared vocabulary only
              ^    ^    ^
              |    |    |
          Clamsara Threst Wonderworld
```

Snowgrave is off to the side:

```text
authored CLOS unit  --Snowgrave-->  closed ordinary code
```

Capabara is small. It is a dependency leaf. It does not own a runtime.
It is maintained in its own Git repository at `../Capabara/`.

Clamsara remains the garbage collection library. It owns:

- collector protocols;
- object and root-location protocols;
- barrier, metadata and phase rules;
- collector family declarations;
- liveness and reclamation decisions;
- storage charges for collection.

Wonderworld owns persistence. Threst owns scheduling. Snowgrave closes CLOS
worlds. Capabara supplies shared words so that none of these libraries copies
the same capability vocabulary.

The dependency arrow points upward toward shared protocol, never sideways into
another runtime.

## SICL-shaped protocol systems

SICL shape is a discipline, not a compiler dependency.

A protocol system is separately reusable. It has explicit packages and acyclic
dependencies. It does not depend on concrete collectors, schedulers, pagers or
closing tools. Production definitions are reused during bootstrap; a hosted
model and a target realization implement the same protocols.

The test for a protocol system:

1. Can it be loaded without any runtime implementation?
2. Can two unrelated runtimes implement it without modifying it?
3. Does it avoid becoming a god object that knows every system?
4. Is its vocabulary small enough to survive closing?

If any answer is no, the protocol system is too large.

## Capabara

Capabara reduces duplication. Its clearest example is capability levels.

Capability levels answer: what may this component do at this tier? Examples
are private access, idempotent side metadata, CAS metadata, VM remap, and
cross-core shootdown. Different runtimes need the same names. They do not need
one another's implementations.

Capabara may define:

- capability levels;
- owner and custody vocabulary;
- coverage;
- phase;
- generation or version;
- root location;
- charge;
- publication and retirement;
- generic protocols and small records for those words.

Capabara must not define:

- stops;
- checkpoints;
- collectors;
- close jobs;
- schedulers;
- pagers;
- manifests;
- WAL;
- adapters between systems.

Capabara is a dictionary of protocol, not a government of runtimes.

## Strata: four different ideas

A stratum is not a storage class. It is four decisions that must stay separate.

### Backing

The backing stores cells.

- contiguous backing: a dense array over an address range;
- two-level backing: a shallow table of chunks;
- deeper backings: radix trees over words or chunks.

A flat array is a degenerate tree. A two-level table is a shallow radix tree.
The interesting question is what a node summarizes.

### Index

The index finds set cells.

- dense index: scan backing words and extract set bits;
- active index: private list or vector of set indices;
- tournament index: internal nodes carry occupancy or count summaries.

Active index is an implementation of `stratum-map-set-cells`, not a peer of
backing. Tournament index is the same. Consumers never dispatch on them.

The protocol is:

```text
stratum-ref
(setf stratum-ref)
stratum-cas
stratum-map-set-cells
stratum-clear
stratum-charge
stratum phase transitions
```

Dense, active and tournament supply methods for those operations. A collector
that etypecases the index has broken the abstraction.

### Phase

A metadata view has an ownership interval:

```text
open -> sealed -> in-use -> retired -> failed
```

Writes belong to open views. Iteration belongs to sealed or in-use views.
In-place clearing belongs to private or stopped views. Shared concurrent views
are replaced by a new generation and retired after grace.

Claimore Fine seals are a special case. A block is Fine when its seal
generation equals its dirty generation. A write increments dirty. Rebuild and
seal reconcile them. This is a per-block metadata phase, not a global pause.

### Charge

The representation is part of the budget. Backing arrays, index vectors or
trees, buffers and reserve must all be charged. A 2% claim without a
representation census is not acceptance.

## Concurrency rules

Mutator-shared metadata must use idempotent dense writes or bounded per-mutator
logs. A shared append-only active index is unsound: appends race and duplicate,
and a lost append is a missed cell.

Allowed patterns:

1. **Dense shared plane.** Mutators set idempotent bits. Collector scans at a
   sealed boundary.
2. **Double-buffered planes.** Mutators write next; collector scans current;
   old plane retires after grace.
3. **Per-mutator logs.** Each mutator owns a buffer; collector drains and
   refines; termination waits for all registered buffers.
4. **Tournament private view.** Collector builds a summary tree after seal.
5. **Hardware dirty bits.** Claimore's PTE path observes and then clears dirty
   bits after all overlapping blocks have been inspected.

`stratum-clear` is a phase transition. It resets backing and index only when
no writer owns the view and no reader still holds it.

## Barriers

Write barriers already exist. The problem is that they are under-declared.

A barrier is not a method name. It is a rule:

| Part | Question |
|---|---|
| trigger | store, load, CAS, bulk copy or publish? |
| semantics | card, SATB, incremental update, RC, publication or LVB? |
| transfer | log, mark, dirty, decrement, heal or seal? |
| phase | in which view phase is this rule valid? |
| coverage | which sites are admitted by the rule? |

G1 needs SATB pre-write plus post-write card logging and concurrent refinement.
Iso needs publication before store exposure. Claimore needs publication, field
log, RC and Fine demotion. C4 needs load-value healing and incremental update
through the load barrier.

A barrier bundle composes declared contributions into one store or load path.
No collector algorithm changes when a contribution is added or removed.

## Families

A collector family is a declaration, not a class that hides a whole collector.

The axes are:

1. heap structure;
2. metadata location;
3. reclamation policy;
4. moving model;
5. barrier set;
6. ownership scope;
7. concurrency and pause model.

The axes are not orthogonal. They are independently named and jointly
admitted. A moving model selects forwarding location and barrier requirements.
Concurrency constrains both. Ownership scope constrains publication.

Axes are registered CLOS objects with generic `axis-admits-p` and
`axis-requirements` methods. Validity and requirements are protocol points,
not monolithic global predicates. Component environments are role-indexed;
there is no fixed mega-record of every possible collector component.

A builder assembles existing components. A builder never contains a second
collector implementation.

Rows:

- Cheney: contiguous / in-header / trace / STW copy / none / global / STW.
- Mark sweep: free-list / side / trace / none / none / global / STW.
- GenImmix: mark-region / side / trace / STW evacuation / card / global / STW.
- G1: regions / side / trace / STW evacuation / SATB + card / global /
  concurrent mark.
- Iso: regions / side / trace / STW evacuation / SATB + card + publication /
  private / concurrent mark.
- Claimore: sliding + superblock / side + off-heap / RC + trace / sliding /
  publication + field log / private nursery + shared mature / concurrent mark.
- C4: mark-region / side + off-heap / trace / concurrent relocate / LVB +
  incremental update / global / concurrent relocate.

C4 is declared before it is built. An absent builder is an implementation gap,
not a defect in the axis vocabulary.

## Liveness

Liveness means two different things.

### Conditional liveness

Weak references, ephemerons and finalizers decide whether an object remains
logically live. The least fixed point is roots plus strong edges plus enabled
ephemeron values.

A finalizer can resurrect an object. Therefore the order matters:

- weak-before-finalizer: freeze the weak judgment `L`; resurrection enlarges
  physical survivors `S`;
- weak-after-finalizer: use the evolved `S`.

The registry needs owners, frozen batches, callback custody and capacity
preadmission. A fixed array with integer slots is a raw-word profile of this
contract, not the contract itself.

### Collector progress

A concurrent collector may declare completion only when:

- no worker holds a claim;
- no packet remains queued;
- every registered mutator buffer is drained;
- no mutator can still publish into the sealed view;
- continuing services are accounted.

An empty queue is not termination. A stopped thread is not a quiescent
producer.

## Native must-haves

Safepoints, refill and SMP acceptance are target obligations.

A safepoint publishes complete root locations. Root values copied into a
snapshot do not authorize movement. The native host must supply register,
stack and language root maps.

Refill is a phase transition. A TLAB miss leaves the mutator in a tracked
root state, runs the finite escalation ladder, repairs roots, and publishes
new values into their real locations. Half-formatted references must never
cross a safepoint.

SMP acceptance requires target atomics, cross-core TLB shootdown, epoch
quiescence, terminating collectors, and scheduler-safe world-stop handoff.
Real SBCL thread stress tests are useful evidence but not target
admission.

Threst provides scheduling protocols when a system actually uses it. Clamsara
does not require a Threst adapter. Wonderworld provides persistence protocols
when a cut includes managed-heap state. Clamsara does not absorb them.
Capabara only supplies the shared words.

## Evidence

Acceptance has three layers.

1. Authored composition: the declaration is admitted.
2. Closed execution: the closed target unit preserves the declared
   contributions and rejects open dispatch.
3. Physical charge: complete representation, work storage, reserve and stack
   scratch are measured against the admitted heap.

Hosted semantic tests remain useful. They do not replace closed replay or
target admission.

## Work order

1. Define Capabara as protocol vocabulary only.
2. Rewrite strata as protocol operations over backing, index, phase and charge.
3. Declare barriers by trigger, semantics, transfer, phase and coverage.
4. Add family declarations with admitted axis combinations.
5. Add the C4 declaration before the C4 implementation.
6. Bind conditional liveness and collector progress to explicit owners.
7. Build native safepoint, refill and SMP acceptance gates.
8. Re-run closed replay and physical charge for every admitted family.

The order matters. Mechanism first without declaration gives another collection
of families that merely look composable. Declaration first makes every missing
mechanism visible.
