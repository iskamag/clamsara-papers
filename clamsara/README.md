# Clamsara v16

[LaTeX source](clamsara-v16.tex) · [Generated PDF](clamsara-v16.pdf)

This specification defines collector construction, metadata, object and root
access, allocation, barriers, tracing, weak references and finalization.
Start with the reading and construction chapters, then the SemiSpace example.
Evha, Claimore, concurrency and checkpoint participation have separate
admission requirements; their declarations do not establish implementation.

Changes from v15:

- `retire-object-representation` makes representation retirement part of the
  object-model protocol. Allocation cleanup and copying, MarkSweep and Immix
  reclamation use it after authoritative start clearing; callers retain the
  encoding instead of normalizing a retired source.
- Every runtime start reconstruction uses `reference-from-start`. Regression
  collections return fresh reference objects and poison the hosted compatibility
  entries through movement, reclamation and configuration cleanup.
- Metadata traversal guards use fixed arguments and retirement reuses a
  construction-owned full range. A warmed hosted probe covers fold,
  map-present, projection and mark retirement without allocation.
- Projection checks both traversal guards before changing either one. Invalid
  callback values preserve earlier scalar updates and release both guards,
  following the bulk partial-failure contract.
- Participant and optional workload exports are declared in the package itself,
  so loading those implementations does not break a later package compilation.
- Mature providers own promotion reservation and reclamation geometry. MarkSweep
  and Immix implement those operations using distinct construction-owned
  reservation allocators; the plan does not read their free lists or line maps.
- Ordinary copying-space nursery roles select their destination through the
  plan. The same graph, remembered-card, conditional and 288-cycle histories
  execute with both mature providers; copy fault checks cover both as well.
- Copying mature storage uses a second equal pair supplied as `mature-reserve`.
  Minors reserve through its private bump view without moving mature objects;
  majors collect both pairs and swap the active mature identity/card range.
  Per-source retirement spans and pair-specific allocation routing prevent
  one pair from consuming another's encodings or allocations. Moving conditional,
  finalizer, allocation-route and 288-cycle oracle histories execute; failure
  checks include mature copies and promotion.
- Model-owned `object-allocation-rejection` checks representation rules before
  reservation. Provider-owned raw root operations support ordinary barrier
  exposure and stopped correction, including finalizer roots. Construction
  registers model backing through its explicit owner inventory. Layout lookup
  receives the bound model and decodes references through its public address
  operation; binding enumerates opaque installed range descriptions.
- The separate `clamsara/word-model` client uses integer encodings, fixed layouts,
  its own reference/payload planes, borrowed locations and generation/staging
  pools. Hosted bridges are poisoned during real SemiSpace/MarkSweep graphs,
  weak/ephemeron/finalizer/staging checks and generational compositions with all
  three mature providers. Both collector paths measure zero instrumented bytes
  in 256 warmed allocation/collection/reclamation rounds.
- `ordinal-side-marks` supplies finite packed ordinal keys with traversal,
  projection and explicit-key transfer. It rejects address-bound queries and
  implicit mixed-domain projection. Ordinary construction charges its backing;
  metadata alias checks use the bound handle, and deactivation invalidates access.

The implementation supports the sequential hosted profile with NoGC,
SemiSpace, MarkSweep, Immix and generational compositions with MarkSweep, Immix or
copying mature storage. Optional profiles and
Mezzano target admission remain separate implementation obligations.

Build and check from the repository root:

```sh
make -C paper-v16 check
make -C paper-v16
```

The checker requires Python 3 and SBCL; PDF generation also requires
`pdflatex` and `bibtex`. The checker reads listings and checks declarations,
references, labels and citations. It does not execute examples or prove
collector semantics, class coverage, allocation freedom or target safety.

Executable implementation checks use `asdf:test-system :clamsara`. They include
the v15 hosted physical-field collection and copy checks, non-interning model
collection and retirement, traversal guard/partial-failure regressions, and
warmed allocation probes and the independent fixed-word client. These cover the
named sequential representations and paths; complete collector failure closure,
optional profiles and Mezzano supervisor admission remain separate gates.
