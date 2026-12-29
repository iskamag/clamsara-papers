# Executable contract refinements

The portable implementation uses the serialized reference scheduler. Sharded
detach is an optional refinement and is not enabled by this adapter ABI.

All machine entries are slots of an `adapter` record containing admitted static
functions. They are ordinary `funcall`s, with no generic-function dispatch.
Construction validates every mandatory entry before publishing the scheduler.
Initial stop providers use the same registration body under exclusive
unpublished construction ownership. Final storage admission sees their complete
graph and binds target lock authority once before global scheduler publication.
Public provider registration acquires S only after that binding; construction
must not call the serialized public entry on an unbound client.
Host lock identifiers are zero for S and the immutable waitable ID for W.
Acquisition follows W then S and release follows S then W; a target owns bounded
lock progress and memory ordering. The direct `lock(scheduler,key)` callback
must return `:acquired` to certify its invocation's actual hold. `:rejected`
certifies no added hold/effect; any other result or unknown exit is uncertain.
Only `unlock(scheduler,key) => :released` certifies removal of a proved hold.
Every failed internal acquisition closes the owner, even a declared refusal:
an earlier part of the entry can already own pins/state. Unknown ERROR/THROW
propagates after the terminal `:lock-fault` fence; no release is guessed for an
unproved acquisition. Proved enclosing holds still run their actual release.
All subsequent acquisition attempts return fault without calling the target
lock, including leaked lifecycle/context/service entries. Accepted effects and
borrowed root pins remain retained; closure itself does not prove quiescence.
`complete-context-handoff` is a scheduler-stack entry, called only
after full save and transfer, before park/yield/exit/stop commit.

Wait tokens are immutable fixnums. Their four equal-width fields are entity
incarnation, generation, waitable ID, and node epoch. Field width is one quarter
of the target fixnum payload; capacity construction rejects any bound that does
not fit. `waitable-token-identity` returns all four fields without allocation.
The adapter's construction-only `reserve-incarnation` entry supplies globally
non-reused incarnations, including across schedulers and image restart domains.
Old tokens therefore cannot claim a different scheduler's entity.

Incarnation resolution under S uses a fixed owner-local sorted entity-reference
vector, O(log E) per query. Cold construction accepts arbitrary numerical
authority order and rejects a duplicate before entity/join publication. Actual
activation derives destination ordering in-place O(E log E) before its release
fence; it never reuses a source index. The vector adds E logical cells/one array/
one scheduler field to the total preflight. It does not replace the adapter's
global non-reuse obligation, and full wake/stop work has separate costs.

The paper does not define an executable composition rule for multiple associated
scope policies. The implementation refines its common ranker/urgency order with
an optional admitted `policy-entry-rank(state,entity-id,policy-view)` entry.
It returns a nonnegative fixnum. Maximum of dependency-donated urgency and all
applicable scope ranks determines the bounded eligible order; FIFO breaks ties.
The scheduler's admitted choose entry receives state, carrier ID, the fixed
eligible ID vector, and its valid count. Scopes never expand affinity, service
allowance, stop permissions, or canonical phase.

Every entity has one preallocated policy view; replacement snapshots and each
journal entry have separate fixed views. A policy view cannot be retained after
its callback. Replacement captures sequence and member views under S, admits
outside S while the old association stays effective, replays each later event,
validates composition, and publishes the new association under S.

An overrun always charges actual measured service. A finite remaining budget
saturates at zero. `:throttle` prevents further admission once it is consumed;
`:close` additionally closes the account on overrun. `:extend` tolerates a
handoff overrun only within its configured limit and closes on a larger overrun.
The target must preempt at the quantum/extension boundary; the core cannot undo
service already physically delivered. Clock faults close before any account
changes, and service counter overflow is preflighted across all accounts.

Registered provider capabilities declare the continue set. Their declared
waits must form a fully registered closure before a gate publishes. Excluded
running entities reach complete scheduler-stack handoffs; parked entities keep
their saved roots and wait registration. A winning wait on an excluded parked
entity becomes stopped until release. An undeclared continuing wait closes the
scheduler and retains the failed stop. Failed coverage never resumes mutators.

Stop publication captures its immutable handle and owns one preallocated request
pin through outside-S notifications, exact S cleanup and the publication fence.
Notifications may synchronously poll/save/await/borrow; release/reuse returns
busy until the request owner drops that pin as its last atomic word publication.
Unknown ERROR/THROW and unrecognized notification receipts retain the failed
request/selected contexts and run no guessed cancellation or extra cleanup
callbacks while preserving the original exit. Closed capture cannot certify
complete root coverage. Target atomic word/callback/code/context admission is
separate from the serialized hosted implementation evidence.

Provider removal returns `:busy` while a live wait retains its primary provider,
explicit provider override or auxiliary dependency, or while stop/participant
ownership is active. A winning claim removes its edges before removal can succeed.
Only then can a nil registry slot be reused; the slot is private and does not
replace the supplied provider identity or immutable coverage generation. Cold
declaration-only capabilities do not by themselves pin registration: later stop
requests revalidate their closure before publishing. External code, memory and
callback/effect destruction still require the target owner's separate lifetime
proof; unregister is not a physical destructor.

Checkpoint contribution requires existing valid coverage and no live mounted
entity, including continuing services. It does not request another stop. Opaque
roots, entry code, dynamic context, and saved contexts remain target-owned.
Validation checks them through the adapter before the host activation barrier.
The host owns durable encoding, absolute clock-domain rebinding, native timers,
device handles, and image-wide generation replacement.

The requirement ledger identifies remaining core defects and unproven target
obligations. These refinements are not a claim of completed target conformance.

Stop/coverage, installation, restart-plan and checkpoint-reservation public
identities are generation-stamped immutable fixnums. The internal fixed record
is not returned as a public lifetime token. A host reserves non-reused scheduler
IDs for the fixed global registry; stale operations recheck the generation under
S. Borrowing coverage pins its generation until the callback returns, and release
rejects a borrowed generation. The callback runs outside S and must not retain
that borrowed coverage object.

`stop-root-snapshot-valid-p(handle, coverage)` checks under S that the exact
current handle owns that exact valid, complete, actively borrowed selection.
Stale, foreign, unborrowed or failed selections return NIL; a lock failure also
has a NIL primary result. The query does not acquire or extend a loan. An owned
visitor uses it when a complete effective method can change callback arguments.
The borrowed selection's scheduler, generation, count, root-location vector and
provider selection are immutable metadata. Repairing the values in the selected
mutable root cells is allowed; replacing the selection is not. Validation does
not establish native context, rootmap, storage residency or release admission.

The copied dispatch clause's cleanup exception conflicts with established root
lifetime ownership if cleanup destroys a covered context. This implementation
refines that exception: selected destructive cleanup waits for stop-generation
release; continuing-service destructive cleanup also waits once complete coverage
owns its roots. Noncontributing unselected cleanup remains admitted. An explicit
admitted transition replacing root visibility could relax this, but the current
adapter has no such transition. `discard-context` runs under S, after the lifetime
check, so new coverage cannot establish between destruction and publication.

An explicit root-snapshot callback fault or nonlocal unwind fails the established
generation and closes the scheduler before clearing its borrow pin. Selected
roots/contexts stay owned; `release-stop` cannot reopen a failed generation.
This follows the paper's existing root-capture failure rule. The callback's
ordinary hosted condition/nonlocal exit propagates without generating another
condition in the supervisor cleanup path.

A policy proposal failure uses its declared reject/close/resident action. A
canonical event has already happened and cannot be rejected retroactively. On an
ordinary declared event refusal an admitted resident fallback receives that event once; otherwise
execution is held closed. Scoped fallback replaces the corresponding scoped
association. Final termination is delivered before scope membership retires.
Unknown event ERROR/THROW closes the event owner before propagating the original
exit, retaining canonical publication and partial policy history. It does not
invoke or replay a fallback. Enclosing claim/handoff guards retain this first
specific reason rather than replacing it with a less specific caller fault.
Choosing, validation and scoped ranking use the same unknown-exit fence before
the core admits another operation on the possibly partial policy state. Their
ordinary returns preserve exact multiple values; in particular the choice's
quantum cannot be discarded by a primary-value-only unwind guard.
Replacement checks its captured installation generation after cold admission;
a rejected record reused by another installation cannot accept the old callback.

Entity construction validates its full scope association without filling shared
reserve, then obtains a non-reused identity, and only then prepares the reserved
record. An identity-owner ERROR/THROW can burn its own identity but cannot leave
unrequested scope membership for a later constructor. The core neither guesses
identity rollback nor closes a scheduler whose local preparation never began.

Restart input shape, indices and membership are checked before copying or target
indexing. Validation reserves providers and timers without execution exposure,
checks declared reconnect actions, remaps entity providers/dependency targets,
validates history and policy bounds, and counts detached provider roots. It
rebases captured remaining duration only when the declared clock identity changes.
Rejected validation or explicit discard rolls back prepared reservations once.
Successful activation transfers timer/reconnect ownership at one host execution
gate. The target sequence and admission generation must still match. No native
context is exposed before all image owners finish the global barrier protocol.

The host checkpoint codec must rebind external owner objects, including future
owners, and encode complete roots, contexts and admitted entry identities. The
logical descriptor is borrowed reusable storage, not an immutable durable byte
artifact. The concrete integration invokes full `validate-restart`, then supplies its
immutable validated plan handle to `participant-validate` on the target
participant. Raw descriptors are not activation evidence. The participant
checks target identity, plan generation, unchanged canonical/admission
generations, closed/mounted state and absence of another cut before the global
barrier. Native encoding remains an explicit host integration obligation.

Restart can select a declared resident fallback after failed code/bounds
admission or history validation, only if that fallback was admitted in the
description and is admitted again for the destination. Its own state/history
validator must accept the inactive canonical plan. Every fallback preserves
the original policy's admitted common order, including a root fallback chosen
after history validation. A closed target cannot validate or activate a plan.

A resource scope's ranker identity must be the scheduler policy's admitted
common order. Unknown scope order identities and updates incompatible with an
installed scoped policy reject before publication. This core order uses bounded
nonnegative integer urgency and FIFO ties; scope ranking callbacks produce
values in that order. Affinity also accepts an admitted cold capability predicate
`(carrier-descriptor) -> generalized-boolean`, lowered over the fixed carrier
table to a mask so the supervisor eligibility path does not invoke it.

An already-created ordinary entity outside a stop's immutable selected mask may
start, dispatch and complete its lifecycle while that stop is held. A selected
new entity remains excluded unless its continuing capability was admitted when
the generation closed. This does not alter fixed membership, selected roots,
provider closure or borrowed coverage. New entity/provider/scope construction
and mutation remain construction transactions; admitting new domain membership
while a stop is active requires a separate explicit coverage-lifetime transition.

Cold construction preflights the complete fixed storage graph before allocating
its backing records/arrays or reserving a scheduler identity. Immutable capacity
records include a simultaneous `storage-cells` bound (default1048576).
`scheduler-storage-requirements(capacities,carrier-count,&key default-policy)`
returns the logical cell bound, record count and array count, including later
bounded live scopes and one future record per possible waitable. Record cell
counts are generated from their own declarations.
A declared logical cell is one record field or array element; it is not a native
byte, header, alignment, code-root or wiring claim. Caller/target-owned entry,
context, policy and provider state and the shared registry have separate admission.

The mandatory cold `admit-storage-plan(capacities,cells,records,arrays,registry)`
entry returns `:admitted/:rejected` before backing construction. It admits the
concrete target layout/physical envelope using those counts and its own owner
facts. It is read-only admission, not an uncancellable allocation/reservation.
`admit-storage(scheduler,registry)` subsequently checks the actual completed graph
and nonmoving wiring before publication. Failure of either cannot publish an
identity in the registry; preflight rejection does not burn a scheduler identity.
This prevents huge numeric capacity products from bypassing reserve admission;
it does not make dense memberships, quadratic core work or native lowering meet
large-system progress requirements.

Urgency donation owns fixed adjacency scratch, an indexed max heap and entity
positions under S. Every recomputation begins from base urgency, builds current
entity dependencies once, and finalizes greatest urgency first. This computes
the maximum reachable donation despite cycles, duplicate/self edges and removal
in O(D+(E+D)log E), where D includes admitted edge capacity. Three E-cell arrays
and the private edge scratch link are included in total storage preflight. No
graph allocation, recursion or SCC construction occurs on this path. This does
not remove dense memberships, repeated whole-cleanup recomputation, other core
sorting costs or the target's native synchronization/progress obligations.

Eligible ordering uses in-place heap sort over the existing E-cell view, after
all eligible scoped rank callbacks finish under S. It preserves descending
urgency and FIFO enqueue order, using ascending entity identity only for equal
restored facts, in O(E log E) ordering work. The complete view is borrowed by
the admitted chooser only after sorting; no callback runs inside the sort and
no extra storage is created. Full eligibility/account refresh remains O(E*S)
with the current dense scope projection, plus admitted callback work.

Owned critical sections use `return-locked-entry` for early entry returns.
WITH-S/W delimit those returns locally, settle all inner cleanup, and only then
establish a normal-exit receipt. Nested extents forward their protected result
through the enclosing delimiter. MULTIPLE-VALUE-PROG1 preserves the exact values
without allocating a result list. A bounded release refusal overrides a settled
normal outcome; it cannot replace a protected-body/value/inner-cleanup ERROR or
THROW. Scheduler status is not evidence that a body exit was normal. Raw
RETURN-FROM across a critical extent does not establish that receipt and is not
an admitted normal-return form in owned code.
