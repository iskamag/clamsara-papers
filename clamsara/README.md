# Clamsara v15

[LaTeX source](clamsara-v15.tex) · [Generated PDF](clamsara-v15.pdf)

This specification defines collector construction, metadata, object and root
access, allocation, barriers, tracing, weak references and finalization.
Start with the reading and construction chapters, then the SemiSpace example.
Evha, Claimore, concurrency and checkpoint participation have separate
admission requirements; their declarations do not establish implementation.

Changes from v14:

- `barrier-bulk-store` gives bulk contributions an aggregate driver. Admission
  rejects an event without an execution entry.
- Bulk contribution arguments are equal-length location, old-value and
  candidate-value sequences.
- Copying and marking space roles expose behavior independently of concrete
  allocation/reclamation subclasses.
- `reference-from-start` reconstructs work references through the bound model
  and the authoritative start map.
- A declared binding dependency places physical metadata initialization after
  model binding and before its consumers.
- The hosted representation supplies independent header bits and a bounded
  inline mark provider. This hosted choice does not prescribe a machine header.

The implementation supports the sequential hosted profile with NoGC,
SemiSpace, MarkSweep, Immix and a generational composition with MarkSweep
mature storage. The broader mature-provider contract, optional profiles and
Mezzano target admission remain separate implementation obligations.

Build and check from the repository root:

```sh
make -C paper-v15 check
make -C paper-v15
```

The checker requires Python 3 and SBCL; PDF generation also requires
`pdflatex` and `bibtex`. The checker reads listings and checks declarations,
references, labels and citations. It does not execute examples or prove
collector semantics, class coverage, allocation freedom or target safety.

Executable implementation checks use `asdf:test-system :clamsara`; the hosted
field suite includes a real collection with inline marks, neighboring-bit
preservation, copy behavior, dense defaults and a warmed allocation probe.
