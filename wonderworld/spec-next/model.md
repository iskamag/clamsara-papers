# Contract iteration

## Objects, logical pages and physical byte authority

Wonderworld preserves versioned logical page views and manages their residency
and backing. A logical page identity is not an object identity or a promise
that a collector never moves an object. The collector/runtime owns object
layout, relocation, reference repair, roots, allocator/control metadata and
visibility barriers. Moving references must be repaired for the selected view;
preserving a page at its logical address does not supply that algorithm.

A resident physical frame has one byte authority, owned by the target client.
Portable scratch is staging, not a second copy of live native memory. A completed
read/write/fill/copy reports completion before its result can be exposed or
used as backing. Failed copies may leave a prefix. The partial destination is
never a preserved page or recoverable authority. A live partial mutation may
have happened; retain the actual frame and recorded intent, close the affected
owner and withhold success. Do not invent rollback or log cancellation.

Page/view identity, immutable source interest, physical mapping visibility and
fault/service ownership are distinct facts. The source must remain owned until
every permitted consumer has finished. A completed transfer, visible MMU update
or adopted durable manifest alone does not retire unrelated consumers.

## Resident operations and composition

A supervisor operation consumes a resident service capsule containing only the
records, code, constants, callbacks, parameters and resources it can actually
reach. Cold construction/catalog/policy work is outside that capsule. An ordinary
Lisp backlink does not become an opaque admitted handle just because one path
does not follow it. Any cold identity reference needs a real target representation,
root/lifetime contract and an independent service path for resolving it.

Admission covers the operation after binding actual page/request/client state,
not only an empty factory. It proves exact layouts and value/call domains,
residency/lifetime and before-effect resource bounds. Unsupported shapes and
capacity exhaustion return a bounded action before effects. Failure after an
effect retains or releases the actual owner through a specified continuation.
Supervisor code cannot allocate, use CLOS, fault through pageable repair code
or borrow a progress resource owned by the stopped domain.

Target entry/record/array/arithmetic/CAS lowering is a shared mechanism layer.
Pager, collector and scheduler algorithms are not copied into that layer.
Kernel synchronization profiles consume one native algorithm source and retain
global VM ownership; an uncontested zero-allocation execution does not admit its
contested wait/wake/interrupt/shootdown graph. Internal compiler calling
conventions may remove impossible ordinary repair edges only with a real
caller/entry proof. A name exclusion in the admission walker is not such proof.

Domain-scoped stops are the intended integration endpoint. A whole-VM hold is
an oracle/fallback. An unrelated fault/completion domain must keep enough
independent anchors, service stacks/code, I/O resources and continuation capacity
to make progress while the selected domain is stopped.

## Checkpoint publication and immediate actor resume

On a checkpoint request, each Claimore actor runs the requested local MGC and
publishes its repaired context/roots together with the matching nursery view.
The local publication establishes which references and source versions those
roots name. It must not publish repaired roots without their eligible sources,
or replace a saved nursery while a consumer still interprets those roots.
The nursery may be saved immediately; the actor may then resume. Global GC and
storage managers proceed asynchronously and actors may save out of order.

Current and previous root sets protect version-qualified views. Managers may
consume stale metadata conservatively, provided it cannot lose a reachable
object or source. An incomplete/lossy reference summary may add retention/work
or request a stronger scan; it cannot authorize reclamation on a false negative.
The algorithm must state which root/nursery/shared-page views are interpreted
at each logical mark and how newer publications replace them. These are logical
obligations, not a demand for multiple public frontier registers or a physically
simultaneous snapshot.

Preserving historical reachability does not require making every old object live
in the current mutable heap. A retained old page generation can supply a saved
view while the live successor changes or reclaims objects, provided selected
references remain interpretable and storage/object identity is not reused unsafely.
Shared metadata and relocation updates must obey the same logical publication
and interpretation rule as nursery roots. Byte COW supplies preserved storage;
it does not prove the root/mark update rule.

Advancing a checkpoint mark or replacing roots does not by itself authorize
retiring a predecessor. Retain the predecessor roots/views/backing until the
successor is adopted AND all outstanding consumers of the predecessor retire.
This includes GC scans, asynchronous writeout, fault/service reads, candidates,
fallback roots, receipts and any admitted external borrower. A source interest
or lease tracks this obligation; its mere presence does not prove the consumer
was associated with the right view in the first place.

The adoption algorithm must also relate saved continuations to shared effects,
delivery and in-flight requests. Conservative reachability alone cannot prevent
repeating a selected non-idempotent effect. The original request log and delayed
acknowledgement are intended mechanisms: continue internal work, preserve pending
requests/results, and make externally acknowledged outcomes durable. Define
the acknowledgement boundary and receipt survival before admitting that profile.
Do not impose a globally frozen instant as a substitute for this logical rule.

## Ordinary image and restart

Ordinary heap, allocator, collector metadata and scheduler contexts are image
state. They require interpretable selected page/object/root views and fresh
non-image resource rebinding. Fixed component byte codecs can implement bounded
profiles, but are not the general image architecture and cannot replace causal
publication proof. Component predicates validate carried invariants; they do not
serialize a parallel heap or establish the cut.

Restore reconstructs selected ownership while execution/admission is closed,
validates fresh roots/coverage and non-image capabilities, then publishes the
image/fault/heap gates in one owner-controlled host activation transaction.
Runnable dispatch is released last. Partial, failed or nonlocal publication
keeps admission closed and retains uncertainty/rollback ownership. No provider
may release executable scheduler state before image/fault publication completes.
The current hosted activation callback and subsequent image-active store do not
yet implement this general transaction.

## Bounds and unresolved algorithms

A finite reference implementation declares its capacity and rejects before
effects. That does not justify dense full-heap arrays/buffers or full-manifest
scans as a large-heap/real-time endpoint. Sparse directory lookup, resident
metadata/progress bounds, streamed/chunked manifests, dirty-set admission and
consumer/receipt/log retirement need explicit algorithms and measurements.
Compression/tiering changes backing representation, not reference liveness or
source ownership. The inverse route needs independently admitted scratch and
progress; size/latency/space claims need actual workload measurement.

Required unresolved work, rather than new mandatory APIs:

1. A concrete Claimore root/mark replacement and conservative summary algorithm
   over actual private nurseries, shared mature pages and relocation/metadata.
2. Asynchronous page-source adoption/update and retired-consumer accounting,
   matching that algorithm while actors resume immediately.
3. Actual ordinary heap/context/allocator/metadata preservation, fresh resource
   rebinding and an owned atomic activation transaction.
4. Complete native operational capsule/service admission with contested locking,
   faults, I/O, interrupts and unrelated-domain progress.
5. Sparse/streamed scaling, full optional runtime WAL observer/reclamation,
   completion/receipt retirement and performance evidence.

The existing parked and guarded-private selected-map profiles remain useful
bounded implementations. Their final fence is not the general requirement and
their successful tests do not discharge this list.
