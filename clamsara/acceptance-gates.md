# Clamsara v20 acceptance gates

Status: design. A gate is a testable claim. A claim without a gate is not
acceptance.

## Gate 1: Capabara is a leaf

Pass conditions:

1. `CAPABARA` loads with no Clamsara, Threst, Wonderworld or Snowgrave
   dependency.
2. Its exports are generic vocabulary only: capability level, owner, coverage,
   phase, charge, custody, admission.
3. No Capabara method contains a scheduler, collector, pager, WAL, manifest or
   close job.
4. Two unrelated protocol implementations can extend it without changing it.

Failure condition: Capabara becomes a god binding or an adapter layer.

## Gate 2: Stratum protocol

Pass conditions:

1. `stratum-map-set-cells` is a protocol operation.
2. Dense, active and tournament implementations are hidden behind it.
3. A consumer test passing through all three implementations uses the same
   source text.
4. No consumer `etypecase`s an index or backing.
5. A cleared cell is never reported set.
6. Shared active indexes are rejected.
7. Writes are rejected outside open phase.
8. Iteration of a shared view is rejected before seal.
9. `stratum-charge` includes backing and index storage.
10. Clear on a shared view is rejected outside sealed or retired phase.

Failure condition: storage implementation leaks into collector code.

## Gate 3: Barrier declaration

Pass conditions:

1. A contribution declares trigger, semantics, transfer, phase and coverage.
2. A bundle composes contributions without changing collector algorithms.
3. Pre-store contributions run before commit.
4. Post-store contributions run after commit.
5. A load barrier heals both returned value and writable slot.
6. Old-value load occurs only when declared.
7. G1 SATB and card logging are separate contributions.
8. C4 LVB and incremental update are declared together.

Failure condition: a barrier is only an opaque callback with no law.

## Gate 4: Family declaration

Pass conditions:

1. Every collector family is a declaration with axis choices.
2. Illegal axis combinations are rejected before construction.
3. Builders assemble existing components; no builder embeds a second collector.
4. C4 is valid as a declaration and reports missing builder.
5. G1, Iso, Claimore and GenImmix construct from declarations.
6. Required capabilities are derived from declarations.
7. A missing capability rejects cold admission.

Failure condition: family declarations are labels attached to bespoke classes.

## Gate 5: G1 fidelity

Pass conditions:

1. SATB pre-write evidence is separated from post-write card evidence.
2. Dirty cards feed concurrent refinement.
3. RSets are built from refined evidence.
4. CSet selection uses reclaimable-byte and effort information.
5. Mixed pauses evacuate old regions under declared evidence.
6. Evacuation failure pins and rebuilds state.
7. Real concurrent marker threads use the work-packet termination protocol.

Failure condition: a region collector with a fixed live-byte CSet threshold is
called canonical G1.

## Gate 6: C4 stress

Pass conditions:

1. C4 declare row admitted.
2. Load barrier is on every admitted reference load site.
3. Incremental update occurs through the LVB.
4. Off-heap forwarding table exists.
5. Concurrent relocation installs forwarding before source reuse.
6. Stale loads return corrected references.
7. Writable slots heal.
8. CAS heals.
9. Epoch grace retires forwarding storage.
10. No collection or barrier path allocates unexpectedly in closed entry.

Failure condition: C4 needs a special case outside the family protocol.

## Gate 7: Liveness

Pass conditions:

1. Weak reads do not create strong liveness.
2. Ephemeron values become live only after key liveness.
3. Finalizer decisions use an explicit L or S ordering.
4. Finalizer callbacks own support roots.
5. Resurrection publishes a new ordinary root and leaves cleared weak fields
   cleared.
6. Registry capacity is preadmitted.
7. Termination waits for workers, packets, registered mutators and unflushed
   buffers.
8. A stopped entity is not confused with a quiescent producer.

Failure condition: an empty queue terminates a concurrent collection while a
mutator may still publish work.

## Gate 8: Safepoint, refill and SMP

Pass conditions:

1. Native safepoint publishes complete root locations.
2. Root locations include target register, stack and language roots.
3. Refill keeps reference arguments rooted and reloaded.
4. Half-formatted references do not cross safepoints.
5. Target atomics are used for shared side metadata.
6. Cross-core TLB shootdown completes before mapping reuse.
7. Termination coordinates all active workers and mutators.
8. World-stop handoff follows target scheduler law.

Failure condition: hosted Threst or SBCL thread evidence is presented as target
admission.

## Gate 9: Wonderworld boundary

Pass conditions:

1. Clamsara core has no Wonderworld dependency.
2. Wonderworld owns checkpoint driver, manifest and WAL.
3. A Clamsara participant is assembled only for a cut that includes managed
   state.
4. Collector metadata views have identity, phase and disposition.
5. Moving state is settled before cut fence.
6. Restored state validates roots, forwarding and retirable sources.

Failure condition: Clamsara absorbs persistence protocols or Wonderworld
absorbs collector internals.

## Gate 10: Closed replay and charge

Pass conditions:

1. Authored CLOS is reasonably written.
2. Snowgrave closes the selected unit.
3. Poisoned selectors reject fallback.
4. Frozen source and FASL replay from fresh processes.
5. Physical charge counts backing, index, work, reserve and stack scratch.
6. Every admitted family reports its charge against active heap.
7. No claim is made from a header comment alone.

Failure condition: hosted tests or source comments substitute for closed replay
and physical accounting.
