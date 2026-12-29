# Asynchronous Non-Blocking Checkpoints and Multi-Generation Time Machine

This specification defines the concrete executable algorithms answering open
obligations 1, 2, 3, and 5 of `model.md` for asynchronous Claimore local-MGC
publication, immediate actor resume, version-qualified logical page views,
retired-consumer lease accounting, delayed-acknowledgement request logs,
owner-controlled atomic activation transactions, and multi-generation
("OS Time Machine") fork and rollback.

It is implemented modularly across:
- `src/records.lisp` (centralized fixed-layout runtime records),
- `src/async-leases.lisp` (resident lookups, zero-consing COW barrier, consumer
  view-lease accounting, delayed-acknowledgement request log),
- `src/async-checkpoint.lisp` (non-blocking request, out-of-order actor
  local-MGC publication, manifest/two-slot codecs, conservative retirement,
  abort, and asynchronous step driver),
- `src/time-machine.lisp` (generation catalog pins, owner-controlled atomic
  activation recovery, and OS Time Machine fork/rollback),

and validated by `tests/async-checkpoint.lisp` plus host/file-client probes.

---

## 1. Logical Marks and Actor Local-MGC Publication

Let `M > 0` be a strictly monotonic logical checkpoint mark.

1. **Non-blocking admission (`request-async-checkpoint`)**:
   - Verifies the image is active, `durability = :power-loss`, no other async
     mark is currently forming (`:idle`), at least one actor is registered, and
     a free slot exists in the fixed-size generation catalog.
   - Advances `forming-mark <- next-mark` (`next-mark <- next-mark + 1`),
     records `forming-parent-mark <- adopted-mark`, clears every active actor's
     `published-for-forming-p`, and sets `forming-stage <- :collecting-actors`.
   - Does **not** impose a global stop-the-world barrier across all actors.

2. **Per-actor local MGC and publication (`publish-actor-local-cut`)**:
   - Each registered Claimore actor independently executes its local nursery
     MGC (peeling/compacting its private nursery and repairing its own context
     and root cells) and publishes:
     `(actor-id, mark M, repaired-roots, nursery-page-slots, mature-edge-summary)`.
   - Actors may publish in **any order** (`out-of-order actor saves`).
   - **Pre-Effect Validation (zero partial mutation on rejection)**:
     - **Predecessor Slot Protection**: Each actor holds two version-qualified
       publication registers (`current-pub`, `previous-pub`). Shifting
       `current-pub -> previous-pub` is permitted **only** if any displaced
       unadopted `previous-pub` has zero active consumer leases
       (`:predecessor-consumer-active`). Adopted predecessors remain protected
       by their `async-generation-record`.
     - **Slot & Generation Capacity Check**: Every slot in `nursery-page-slots`
       and `mature-edge-summary` must be an allocated logical page in range, and
       every nursery page must have remaining generation-identity capacity
       (`page-generation-capacity-p`) before any page generation advances.
     - **Root-Source Eligibility Invariant**: Every root entry
       `(root-id, page-slot, offset, target-generation)` in `repaired-roots`
       MUST name an allocated page with an in-bounds byte offset whose current
       live generation equals `target-generation` OR an already-captured
       immutable `mark-page-view` for `(M, page-slot, target-generation)`.
       Publishing repaired roots without eligible sources is rejected before
       mutating any state (`:ineligible-root-source`).
     - **Fixed-Table Capacity Check**: Sufficient free slots exist in both the
       view table and the lease table for all nursery views and all distinct
       mature/root `(slot, generation)` views before any mutation occurs.
   - **Nursery COW Seal and Mature Conservative Summary Pinning**:
     - For each `slot` in `nursery-page-slots`: capture its immutable bytes at
       current generation `g` into a `mark-page-view` `(M, slot, g, hash)`,
       advance the live page's generation `g -> g + 1` (COW separation so the
       actor may mutate the live page immediately without disturbing view `g`),
       and acquire a `:candidate` view-lease on `(M, slot, g)`.
     - For each mature `(slot, target-gen)` referenced by `repaired-roots` and
       each shared mature `slot` in the conservative `mature-edge-summary`
       (projected from Claimore's 256×256 bitmatrix or card summary — false
       positives add conservative retention, never false negatives): bind to an
       existing immutable `mark-page-view` for `(M, slot, target-gen)` or
       capture `(M, slot, g_current, hash)` and acquire a `:candidate`
       view-lease.
   - **Immediate Actor Resume**:
     - Publication completes in bounded local time and returns `(values pub :resumed nil)`.
     - The actor immediately resumes allocation, mutation, and subsequent local
       MGC cycles while other actors finish publishing and storage managers
       persist views asynchronously.

---

## 2. Mutator COW Isolation After Immediate Resume

When a resumed actor or concurrent GC relocator writes to a live logical page
`P` (`async-cow-before-mutation`, zero-consing resident runtime entry):

- If any active `view-lease` or active non-retired `mark-page-view` references
  `(slot(P), gen(P))`, `P`'s live generation advances
  `gen(P) -> page-next-generation(P)` while the older preserved view remains
  intact and immutable in `mark-page-view`.
- Historical reachability is preserved by the retained page generation without
  forcing dead/mutated objects to remain live in the current mutable heap.

---

## 3. Consumer Lease Accounting and Predecessor Retirement Rule

Every consumer of a version-qualified view `(mark, page-slot, generation)` MUST
hold an explicit `view-lease` with a declared `consumer-kind`:

```
:gc-scan | :async-writeout | :fault-read | :candidate |
:fallback-root | :receipt | :external-borrower
```

**Predecessor Retirement Law**:
Advancing `adopted-mark` from `M - 1` to `M` or replacing an actor's
`current-pub` NEVER by itself authorizes retiring `M - 1`'s roots, views, or
backing extents. A generation `G` is retired (`try-retire-predecessors`)
**if and only if ALL FOUR conditions hold**:

1. `adopted-mark > G.mark` (a strictly newer mark is durably adopted),
2. `G` is NOT referenced by either two-slot bootstrap fallback slot
   (`slot-0` or `slot-1`),
3. `G.timeline-refs = 0` (not pinned by any OS Time Machine retention or forked
   timeline), and
4. `active-lease-count(G.mark) = 0` (every `:gc-scan`, `:async-writeout`,
   `:fault-read`, `:candidate`, `:fallback-root`, `:receipt`, and
   `:external-borrower` consumer has explicitly retired).

Even when `G` retires, a backing copy is released **only** if it is not borrowed
from a parent timeline (`borrowed-p = nil`) and is not still referenced by any
other active `mark-page-view` or any live `page-current-copy` /
`page-displaced-copy`.

Double-releasing a lease or releasing a lease with a mismatched owner token is
rejected (`:lease-violation`).

---

## 4. Out-of-Order Asynchronous Writeout and Two-Slot Durable Adoption

`step-async-checkpoint` drives the asynchronous persistence state machine:

1. `:collecting-actors` -> once every active registered actor has published for
   `forming-mark`, transitions to `:preserving-views`.
2. `:preserving-views` -> transfers all un-persisted `mark-page-view` records
   for `forming-mark` to the durable storage route in **any order** (including
   deliberately reversed or permuted order under adversarial testing):
   - Acquires an `:async-writeout` lease before each transfer;
   - Verifies exact transfer verification status before recording the copy;
   - Submits durable `:power-loss` flush and verifies `(:complete :power-loss)`;
   - Marks views `durable-p = t`, releases transfer reservations, and releases
     `:async-writeout` leases only once transfers settle cleanly;
   - On `:indeterminate` transfer (`closed-failure`), retains all
     `:async-writeout` leases, closes the image without publishing partial
     destinations, and transitions to `:closed`;
   - On deterministic rejection (`wonderworld-error`), aborts cleanly back to
     `:idle` without disturbing previously adopted state.
3. `:adopting-manifest` -> computes the covered `ack-frontier` (maximum of the
   current `ack-frontier` and the IDs of active delayed-ack requests with
   `mark <= forming-mark`) and encodes a checksummed async manifest
   (`+async-manifest-magic+`) containing:
   - Image metadata (`image-id`, `abi`, `page-size`, `mark`, `parent-mark`,
     covered `ack-frontier`),
   - Regions and all version-qualified page-view backing locators
     `(slot, region, index, address, generation, ref, len, logical-len, hash)`,
   - All per-actor publications `(actor-id, mark, repaired-roots, nursery-slots,
     mature-summary)`,
   - All active `delayed-ack-request` entries with `mark <= forming-mark`.
   - Transfers the manifest extent, flushes durable storage (closing on
     indeterminate/ambiguous flush), persists the Time Machine generation
     directory entry, writes the alternate two-slot bootstrap record (`slot-0`
     / `slot-1`), and calls `flush-bootstrap`.
   - Generation-catalog slot availability and actor publication snapshots are
     preflighted BEFORE any manifest/bootstrap I/O so no failure can split
     brain after `flush-bootstrap`.
   - **Commit Point**: ONLY after `flush-bootstrap` returns normally (pure
     in-memory commit with zero fallible I/O remaining):
     - Updates `slot-index`, `slot0-mark`/`slot1-mark`, and `adopted-mark <- forming-mark`,
     - Records the new `async-generation-record` with the covered `ack-frontier`,
     - Advances the in-memory delayed-acknowledgement boundary
       (`acknowledge-durable-requests`), releasing external acknowledgements
       only for requests covered by `adopted-mark`,
     - Releases `:candidate` leases for `forming-mark`.
4. `:retiring-predecessors` -> runs `try-retire-predecessors` (retiring only
   generations satisfying all four retirement conditions above) and returns
   `forming-stage` to `:idle`.

---

## 5. Delayed-Acknowledgement Request Log

To prevent repeating or losing non-idempotent external effects across crashes
without imposing a globally frozen instant (`model.md`):

- `record-in-flight-request (coord actor-id dedup-key payload)` records a
  pending request tagged with `(id, actor-id, mark, dedup-key, payload, hash)`
  and status `:pending` while internal actor computation continues.
- Duplicate `dedup-key` submissions are detected and rejected (`:duplicate-request`).
- External acknowledgement is withheld until `adopted-mark >= request.mark`
  after durable two-slot adoption (`request-status = :durable-acknowledged`).
- On crash recovery, every request recorded in the recovered durable manifest
  is restored with its dedup key, checksum, `:durable-acknowledged` status, and
  durable `ack-frontier` so non-idempotent effects are neither silently lost nor
  duplicated.

---

## 6. Owner-Controlled Atomic Activation Transaction (`recover-async-image`)

Recovery runs strictly with execution and admission **closed** (`image-active =
nil`, `dispatch-released = nil`) using fixed-capacity runtime arrays (zero
`make-hash-table`):

1. `begin-storage-recovery` freezes backing allocation.
2. Reads both two-slot bootstrap records (`slot-0`, `slot-1`) and the durable
   generation directory, validating `image-id`, envelopes, bounded field counts,
   checksums, manifest decode, and every referenced page-view extent.
3. Runs `recover-storage-ownership` protecting all valid bootstrap roots AND
   all retained Time Machine generations (conservative orphan retention).
4. Materializes the selected generation's page views into frames/pages and
   validates that every restored actor's `repaired-roots` resolves to an exact
   materialized `(page-slot, generation)` in the manifest.
5. Restores coordinator tables (actors, views, requests, `ack-frontier`, and the
   recovered `async-generation-record`) after validating fixed-table capacities.
6. Rebinds fresh non-image resources (`:rebind-resources` callback) while
   admission remains closed.
7. **Atomic Activation Gate**:
   - Inside `unwind-protect`: runs `:install-gates`, sets `image-active = t`,
     and calls `:release-dispatch` **strictly last**.
   - Any error or nonlocal exit (`throw`) before completion leaves
     `image-active = nil`, `dispatch-released = nil`, records failure, and
     never releases runnable scheduler dispatch.

---

## 7. Multi-Generation ("OS Time Machine") Fork and Rollback

- `retain-async-generation (coord mark)` pins generation `mark` in the durable
  generation catalog (`timeline-refs > 0`), preventing predecessor retirement
  from reclaiming its backing extents even after both bootstrap slots advance.
- `fork-async-image (client source-coord target-mark &key new-id ...)`
  pins `target-mark` on `source-coord` and materializes a brand-new, isolated
  timeline image and async coordinator from immutable durable generation
  `target-mark`. Recovered views and the initial generation record on the fork
  are marked `borrowed-p = t` so retiring them never releases shared parent
  extents; subsequent mutations and checkpoints on the fork allocate fresh
  extents and bootstrap records under `new-id`.
- `rollback-async-image (client source-coord target-mark &key ...)` closes the
  current image, recovers generation `target-mark` via the atomic activation
  transaction, and restores exact historical page bytes, actor roots, and
  delayed-ack frontier as of `target-mark`.
