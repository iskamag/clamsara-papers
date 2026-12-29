# Hosted address-order relocation replay

Run from the repository root:

```sh
sbcl --no-sysinit --no-userinit --script paper-rewrite/relocation-probe/run.lisp
```

This isolated replay loads the base probe's public client, location and space
operations. It does not alter that probe or load the old collector. It is not
Claimore OVC, a physical-budget result, native execution or specification
conformance.

The CLOS assembly contains independent retention, destination, transport,
reference-repair, root-provider and old-coordinate-view owners. Cold MOP
dependency discovery validates their composition and sharing. The body invokes
their generic operations rather than selecting an algorithm name.

The collection establishes retention, assigns destinations in old address
order, repairs references under an explicit old-coordinate interpretation,
then transports payload and changes current allocation authority. A second
retention component conservatively keeps all allocations through the same
destination/transport operations. Destination planning does not copy an object
or require a future reference to name an already initialized destination.

The central fixture has dead D at 0, live A at 16, live B at 32, root B and
B → A. Its final layout is A at 0 and B at 16. Duplicate root enumeration
must not interpret corrected B16 as old A16 and correct it again to A0.
The root provider supplies bounded stable keys. Client owners also normalize
borrowed locations to a stable storage identity and scalar physical-site key;
distinct owner/views aliasing a cell must agree. The repair owner keeps these
canonical identities for root sites and skips their second appearance during
the object walk. It never retains borrowed location objects. Object scanners
in this family must enumerate each physical field once across the complete
old-live-object traversal. Roots and object fields may overlap.

Both clients also run a cycle where A's B field is itself a root, including
through a distinct alias owner. Without cross-traversal physical identity,
that field's corrected B16 is incorrectly read again as old A16 and becomes
A0. The root and object traversals now correct it once to B16.

Both existing clients run the fixture. Both also run a variable node spanning
16..88 that moves to 0..72, genuinely overlapping its old representation.
The word transport uses the client's leftward-safe copy and does not clear the
old overlapping interval afterward. The record transport removes the old
model-owned record index. These different retirement effects are behind a
public transport operation; the coordinator reads neither client's internals.

Other checks cover old and final reference zero, sharing/cycles, non-address
authority enumeration, empty sources, rejection of pins or missing site
identity, fixed view/work bounds, and unknown exits after root correction or
transport. Old metadata expires on success and stays held with the domain on
failure. There is no automatic recovery or retry from a held state.

The extra protocol seams are declared in `protocol.lisp`. Future-coordinate
references are only valid under this exclusive family's phase rules until
transport completes. During that interval roots cannot be interpreted as
ordinary current references or exposed to mutators. Public `transport-one`
must provide overlap-safe representation transfer and model-specific old
metadata retirement. Current allocation ownership and old relocation keys
remain separate; an old view is never rebuilt from moving current membership.

The replay reserves per-object arrays for its old view, retention work and
destination assignment, plus a per-root-site bit map and two root-bound vectors
for storage identities and scalar keys. Cross-traversal site lookup is linear
in that root bound; object-only sites need no additional processed-site bank.
The replay also uses linear old-object lookup and insertion sorting. This is
deliberate bounded reference storage with real
costs, not a scalable offset representation. The base vector client also
allocates during simulated copying. No memory-budget, allocation-freedom,
Snowgrave, Mezzano, concurrent, weak-reference, pin-support, or general
copy-reformatting claim follows from these tests.
