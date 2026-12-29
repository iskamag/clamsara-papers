# Executable profile and explicit repairs

The upstream paper remains unchanged. The copied checkpoint chapter contains the
explicit pre-manifest pending-record repair below; original source checksums remain
in PROVENANCE.md. This file records reduced profiles and exact refinements rather
than silently claiming reference-profile conformance.

The copied specification also makes selected-page-source adoption and callable
bootstrap catalog/domain/recovery behavior explicit. These extend the original
declaration set rather than inventing private bridge aliases. The source chapter
checksums in PROVENANCE.md remain those of the imported authority.

## Explicit-byte checkpoint

The simulator uses explicit accessors and modeled protection, complete byte-array
frames, a fixed fault-request pool, identity-bound request ownership, direct fault
entry, and synchronous service. It has no MMU, CPU shootdown, runtime arbitrary
object ABI, or scheduler stop. Its default consistency provider covers only these
logical bytes. Custom providers bind direct callbacks to the same argument order
and opaque identities as the normative ABI. The storage owner alone interprets
eight-byte allocation references.

Fixed-slot delivery returns `(request status reason identity)`. Async/native
callers retain that identity at delivery and use `service-fault-direct(image
request identity)`, `cancel-fault-direct(image request identity)` and
`release-fault-direct(image request identity)`. The direct service uses the
prepared bounded worker; cancel/release return ready-p/reason without conditions.
The slot's mutable current identity must not be reread by a late callback.
Stale/foreign/released claims reject before any successor mutation; cancellation
does not release a still-shared or unsettled transfer. Identity exhaustion rejects
before claiming a slot. The original convenience wrappers require linear hosted
ownership and no retained reference after release; they cannot admit an async
client. Cross-CPU atomic claim/queue/suspend ownership remains native client work.
The admitted service owner serializes entry. Its servicing hold prevents a
cancelled root from being released inside a direct callback; new faults can still
coalesce onto that transfer. Reentrant service rejects without changing it, and
completed waiters return their own result even after their old root slot is
reused. An unexpected nonlocal callback exit retains the service hold; the host's
predeclared failure closure still owns execution shutdown/administration.

Checkpoint admission reserves the maximum page set, state buffers and manifest
backing before fence. Ordinary provisioning in admitted regions before the cut is
included. Sealing copies the selected bytes into independent preallocated buffers;
mutation after release advances the live generation. Every manifest is a complete
page map, so no incremental parent resolution is needed. Historical parents are
retained conservatively; bootstrap fallback roots are never reclaimed.

Nonresident exact-generation immutable sources are now held without stopped I/O;
drain reads staging after release and reuses already durable sources. The provider's
`consistency-select-page` entry selects covered live bytes or supplies a complete
provisional private snapshot in a reserved sink. Final adoption assigns private
seal/live successor identities; roots/control/messages must describe that same
epoch. The driver cannot prove an owner's causal invariant from token equality.
Private selection with live-view WAL rejects until selected-view redo is admitted.

Supervisor-visible page generations and their unused successor must fit the
target's nonnegative fixnum domain. COW checks one remaining identity before
page-in or write visibility. Cold checkpoint admission assigns two unused
identities per configured slot for possible private Seal and live adoption, then
advances existing pages' unused frontier beyond both. Provisioning before the cut
inherits that frontier. Run-ahead cannot spend the reserved pair; near exhaustion
its COW rejects while the admitted checkpoint can still seal. Unused identities
are burned on rejection/abort. Private adoption checks its admitted pair's
integrity before changing source ownership, rather than making a late capacity
decision. These identities order assignment, not publication or image epochs:
run-ahead can become visible before the earlier reserved pair is adopted.
Durable manifest and redo decoders reject
generations that cannot leave a fixnum successor before owner activation. This
is an explicit bounded target profile, not an arbitrary-precision hot identity
implementation.

The optional observer likewise admits only positive fixnum LSNs with a fixnum
successor. Mutation reservation rejects exhaustion before taking a log slot or
changing home bytes/generation/mapping. Durable log frontiers and manifest
covered-LSNs must be nonnegative fixnums strictly below MOST-POSITIVE-FIXNUM;
recovery rejects impossible frontiers before replay or owner activation. The
wire format remains u64, but this target profile does not admit its full range.
Redo materialization establishes real writable mapping visibility through the
mapping client before owner activation; a failed visibility proof closes recovery.

`step-checkpoint-stop(image) => stage, reason` is the direct admitted fence/Seal/
release entry. Expected rejection returns `:abort-required` and retains stop,
gate, page interests and reservations for the admitted cold administrative
continuation. Repeated entry returns the same result without refencing. Unsafe
source/mapping/receipt or release failure returns `:closed` and retains coverage.
It performs no I/O, condition signaling or generic dispatch. The cold driver
delegates to the same success operations and performs normal allocating abort
cleanup outside the supervisor. Provider/owner release can return `:failed,
reason`; completed owners are marked separately, and failed release never claims
that the remaining owners/global stop were released. Every supplied callback and
emergency close path must satisfy this profile on failures as well as successes.
Actual native administrative continuation, wiring and progress admission remain
required; the direct hosted path alone does not establish those properties.

State callbacks are dependency-ordered and receive supplied token identities.
This implementation admits block/none locations; location-in-page declarations
still need the runtime adapter. The coordinator provides declared owner inventory,
distinct registry/transition/restart ordering, reverse acquisition cancellation,
shared established coverage, bounded contributions and one activation barrier.
Clamsara/Threst runtime state and actual coverage still require their owner adapters.

The pending directory is a bounded checksummed catalog, limited by
`maximum-candidates` (default 4096). Each cataloged receipt requires its pending
record at recovery. An ID consumed before catalog publication has no public token
and may remain an orphan; it is never reused. Terminal catalog entries are retained
conservatively, so capacity exhaustion rejects admission. Efficient retirement of
externally cached receipt interests remains an extension.

## Pending record before a manifest exists

The paper returns a receipt before fence, then writes a complete manifest later.
It requires both that pre-slot crashes resolve against the old root and that a
missing candidate manifest always makes a receipt unresolved. These cannot both
hold for an issued candidate that crashes before its manifest exists.

The implemented repair distinguishes a checksummed durable initial pending record
with an empty candidate locator from a malformed/missing record. The initial record
is proof that slot submission did not begin: the complete locator update must be
durable before submission. Recovery can therefore abort this exact receipt when
its valid parent is selected. A nonempty locator with missing or invalid bytes
remains closed failure. Missing records remain `:unresolved-candidate`.

## Explicit-byte redo

This reduced profile observes byte and contiguous/whole-page stores to pages already in the base
checkpoint, reserves fixed record capacity before mutation, durably frames and
chains records in LSN order, and acknowledges only an explicitly flushed frontier.
Replay validates identity/bounds/integrity and runs before activation with `:wal t`.
Replay is idempotent. It does not claim the paper's full `percival-wal` observer:
provisioning, reference publication, roots, relocation, retirement and runtime bulk
operations still require owner/compiler adapters. Contiguous stores reserve one
bounded record and copy its complete payload before exposing the home bytes;
`write-page` uses that observer. Cancelling an unperformed reservation seals an
ordered zero-payload no-op, so a failed store cannot leave an unflushable LSN hole.
No-op replay changes neither bytes nor generation/protection state.

Checkpoint rollover records the fixed LSN prefix covered by its page cut and
retains the durable chain for later suffix replay. Recovery automatically honors
the persisted redo profile, verifies/replays before activation, and reinstalls its
observer with persisted record capacity. Omitting `:wal` cannot discard acknowledged
redo or select an older world. Log reclamation remains conservative.

## Policy admission and facts

The explicit image now opens only after policy finalization checks its range,
mapping, fault and storage admission entries; route durability purpose; critical
anchor dependency closure; concrete supplied progress resources; and every required
completion producer and acyclic dependency graph. Admission rejects before the
fabric freezes, and the explicit client rejects the stronger `percival-checkpoint`
profile. Capability entries are behavior, not a duplicated machine field inventory.

Faults bind preallocated slots to monotonically unique fixnum identities. Their
verified/resident facts complete only after complete verified installation.
Preservation and durable publication also bind their own slots; publication stays
pending through slot submission and completes only after flush acknowledgement.
Pending slots cannot be rebound, stale producers cannot satisfy another identity,
and duplicate terminal completion cannot overwrite the first result. Real async
blocking/wakeup and exhaustive event scheduling remain a client integration gate.

## Storage and transforms

Memory storage models volatile/durable separation, short I/O, torn slots and ambiguous
completion. File storage uses portable byte I/O and an adapter-supplied file and
directory flush operation; the SBCL adapter binds POSIX fsync. Fresh-process tests
show actual file reopen, not simulated power-loss hardware testing. Allocation IDs
and tombstones are durable and never reused. Ownership recovery rejects any false
or partial enumeration and conservatively retains orphans.

The supplied RLE route reserves its worst case, writes its version, original length
and checksum in encoded bytes, verifies and inverts at page-in/recovery, and keeps
the storage client's opaque reference unchanged. Only transform-then-storage is
currently admitted; nested transforms and arbitrary authenticated routes remain.

`make-protocol-client` binds direct native storage entries; requests are opaque.
The checkpoint/WAL driver uses `read/write-bootstrap-record` and
`begin-storage-recovery`, without accessing the deterministic client's allocator
slots. `admit-storage-purpose` leaves native domain semantics with the client.
The hosted foreign-request test exercises a different request representation;
native preallocation and asynchronous hardware progress remain target gates.

Each frame now reserves worst-case admitted route inverse scratch before paging.
With a bound fixed native read request, warmed compressed page-in service is
measured nonallocating on SBCL. The default simulated request allocator, dirty
victim admission and failure conditions remain cold/allocating; this is not an
installed Mezzano worker or a proof of asynchronous hardware progress.

Dirty-victim admission now has an explicit cold operation:
`prepare-fault-service(image) => image, :admitted, nil` or a rejected reason.
It retains successful reservations on partial admission; replenishment fills
only missing resources. `service-fault(image request :bounded t)` consumes the
root request's admitted transfer only when a dirty victim needs preservation.
The transferred copy owns that backing; replenishment is cold. It rejects missing
preservation or no legal victim before changing mappings. Native fixed read/write
requests with compressed dirty preservation and page-in measure zero allocation;
capacity rejection does too. Bounded service now also propagates integrity,
device, visibility and unknown-settlement failures through stable return values;
twelve adversarial failure cases pass deterministic allocation instrumentation.
It refuses storage I/O without direct prebound entries before mapping changes.
Unknown read or preservation holds native request, fixed buffers and backing
interests; its root cannot be released. Native close/diagnostics, callback lowering
and asynchronous target execution remain admission gates.

## Physical frames and mapping visibility

`make-image` and `recover-image` accept `:frame-client` and `:mapping-client`.
The frame client returns an opaque native handle; admitted read/write/fill/copy
functions act on that same handle. A portable frame's octet `data` is staging,
and its separate inverse scratch is bounded cold. Only the hosted default uses
the staging array itself as its authoritative handle. Native mapped bytes need
neither a mirror array nor a manufactured Lisp array header.

Real mapping entries install that opaque handle, revoke writes, and remove
mappings. Completed visibility is required before page copy or modeled publication;
uncertain/failed mapping transitions close the image. Partial frame admission
releases previously allocated unmapped handles. Distinct-handle tests demonstrate
direct owner writes, COW sealed/live generations, restart, staging and bounded
dirty-victim service. Their stopped Seal and preserve/fetch paths pass deterministic
allocation instrumentation. This is portable executable evidence; the separate
private native module gate below executes physical allocation/page tables/TLB.
General ownership cutover, raw DMA and stopped-service progress remain gates.

Checkpoint drain also admits inverse scratch per candidate entry. An uncertain
staged-source read retains the candidate/request/scratch/source and closes instead
of aborting and freeing I/O interests. This is in addition to the stopped no-I/O
Seal; it does not introduce I/O beneath a stopped collector.

The optional source `adapters/mezzano-x86-64-leaf.lisp` implements native physical
page-number frame handles and source-grounded PTE visibility primitives. It is
not loaded by the portable system and installs no pager/snapshot hooks. Its
caller must supply actual managed-range ownership, page-table reservation and
short VM write-locked, IRQ-progressing service sections. A hosted primitive probe
executes its actual code through physical stores/COW/restart and adversarial
visibility/context/capacity checks, with zero instrumented allocation. The actual
native x86-64 cross compiler emits validated leaf and ten portable core LLFs.
Cold resource constructors now use genuine native wired/sealed layouts for all
48 core records and native wired array allocation; both are checked in actual
target compiler metadata/macros. Standard Common Lisp uses standard records and
arrays through the same internal seam. Hot image/policy operations use frozen
route/template pointers instead of pageable configuration hash tables. Direct
loops avoid captured hot predicate closures that native lowering could allocate.
Core-owned hot metadata list cells and recovered octet/string buffers also use
native wired construction. The actual native lower-environment output confirms
the library coordinator/policy factories select wired closures and environments
(ten/two allocations). Caller-owned opaque handles and callbacks are not copied
or relocated by these helpers. The private native module gate now instantiates
these records, loads all ten core LLFs wired and boots the exact kernel. The
complete loaded code/constant/external-callback/owner closure, ownership cutover,
anchors, DMA/catalog and general target admission remain.

The separate native cold admission module loads explicit ordered LLFs through
the actual wired loader and inspects an explicit frozen resident-anchor graph.
Its code/reference residency check uses real wired-function bounds; data uses
native allocation areas. Captured descendants, cycles, budgets and unsupported
layouts/shapes are checked. Identity symbols/class registries are not implicit
roots, and no graph result issues an ownership/lifetime lease. Concrete dynamic
dependencies, complete operation roots and raw DMA/range/IRQ admission remain
required. The module may allocate cold and cannot run from supervisor or native
collector execution. Actual target auditing passes the initial fixed fault-pool
graph and deliberately rejects a full image's cold dependencies.

The private QEMU/KVM module probe executes actual native physical/virtual stores,
read-only PTE Seal, writable generation COW, complete two-CPU shootdown and unmap
at one source-checked unused address. Thirteen immediate/service/stopped/mapping
success/failure paths allocate zero by the native current-thread counter, whose
48-byte positive control executes. Immediate delivery uses the real native wired
stack with IRQs disabled; service/MMU work uses IRQ-enabled VM-locked sections.
This is a byte-owner image with a memory backend inside native cold initialization,
which holds the world. It claims no hardware-fault dispatch/continuation,
concurrent range admission, raw DMA, general actor/root/collector coverage or
arbitrary object/scheduler restart. `tests/mezzano-runtime-probe.sh` reproduces the
compiled-only load, runtime marker, subsequent native GC/snapshot and warm startup.
The same producer also checkpoints/logs bytes, resets the memory storage owner,
and recovers onto a newly allocated physical frame. Its activation callback
checks the real writable PTE and replayed hardware byte while execution remains
inactive; an immediate hardware successor store then succeeds. This cold observer
test is neither a hot WAL allocation proof nor disk/power-loss evidence.
