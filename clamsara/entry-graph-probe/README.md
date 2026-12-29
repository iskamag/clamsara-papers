# Existing configuration graph replay

This hosted SBCL probe closes the original forwarding reader and
`CLEAR-FORWARDING` method over a preflighted word-client configuration. It checks
joint root identity, a held-owner cycle, imported array aliases, repeated clear,
and explicit fixed-root entry resolution. Refused admission or a failed positive
assertion exits unsuccessfully.

From the Clamsara root, with the supporting Snowgrave checkout beside Clamsara:

```sh
sbcl --no-sysinit --no-userinit --script paper-rewrite/entry-graph-probe/run.lisp
sbcl --no-sysinit --no-userinit --script paper-rewrite/entry-graph-probe/next-driver.lisp
```

`run.lisp` also emits an ordinary artifact and metadata, then checks source and
FASL loading in separate fresh processes. Those processes load Snowgrave's
runtime system without the closer or original CLOS definitions. They reconstruct
exactly ten native bindings from the emitted manifest's geometry and alias data,
seed the forwarding arrays, and verify the same reader chain, cycle, aliases
and repeated clear. Native scalar contents remain installation inputs.

`next-driver.lisp` first runs all positive checks, then attempts the unchanged
170-definition runtime cohort and the 177-definition cohort including cold
constructors. It reports the next admission gate or checks successful execution;
it does not require today's refusals to remain permanent. It uses the original
closure probe's source exclusions and does not rewrite collector bodies.

Successful closing adopts the configuration. The probe keeps the installation
and native resources alive and stops the original mutation and release routes.
Failed closing releases the still-owned original domain. Fresh-process lifetime
ends with that process. These checks establish hosted materialization of this
slice; they do not establish full collector closure or Mezzano/native admission.

Generated source, FASL, metadata, fresh-process logs and revision/status/SHA-256
receipts are in ignored `.artifacts/`; ASDF outputs are in ignored `.cache/`.

At Snowgrave `8d1f8b4`, source construction passes the original visitor
initializer. Receiver-scoped initialization proof gets the runtime cohort past
the allocator's slot-boundness and alignment checks. It next refuses
`:external-result-state` at source37, `MONOTONIC-ALLOCATOR`'s
`INITIALIZE-INSTANCE :AFTER`. The cursor value comes from
`(space-base (allocator-space a))`; the incoming `SPACE` slot has no initform.
One constructor's supplied arguments cannot establish an arbitrary selected
initializer's incoming state. The cold cohort still refuses dynamic
construction in `MAKE-MARKS`.

Snowgrave now transports slot facts, argument aliases and return/effect facts
through named ordinary helpers and selected generic methods, with one emitted
ordinary helper body. Its complete hosted suite passes 5,673 checks. These
checks and this reader/CLEAR replay do not establish a complete producer and
transition invariant for stronger retained-root facts. That proof remains
unimplemented, and the existing arbitrary-state fallback stays conservative.

Snowgrave's adjacent checkout also provides reproducible hosted cold-cost
benchmarks in `scripts/bench-configuration-imports.lisp` and
`scripts/bench-native-resources.lisp`. Imported arena metadata retains composite
edges rather than one list cell per scalar element. General storage still
receives complete admission scans; this makes no hot collector or native target
performance claim.
