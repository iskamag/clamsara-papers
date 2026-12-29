# Clamsara v14

[PDF](clamsara-v14.pdf) · [LaTeX source](clamsara-v14.tex) ·
[Chapter 9 protocol and design](../design/chapter9-protocol/README.md) ·
[Earlier protocol repair](../design/protocol-repair/README.md)

Clamsara defines collector construction, metadata, object and root access,
allocation, barriers, tracing, weak references, and finalization. Evha adds
selective heap collection. Claimore adds coarse graph reclamation. Start with
Chapter 1 (how to read this specification), then the construction chapter and
the sequential SemiSpace example.

Version 14 adds the reading chapter that defines the binding vocabulary
(`must`, `must not`, `should`, `may`, `rejects`, `signals`, `retains`, `exact`,
`admitted`, `provisioned`, `bounded`, `non-failing`, `quiescent`), marks the
obligations in the text, resolves ten previously ambiguous requirements, narrows
the abstract to the worked execution the chapter actually contains, and keeps
only cited bibliography entries. `paper-v13/` is the previous revision and is
kept for provenance.

The host supplies object representation, protected roots, coordination, atomics,
and storage. Metadata and coordination use the ordinary component lifecycle.
Checkpoint participation is an optional binding; it does not add fields to
the metadata protocol.

## Build and check

From the repository root:

```sh
make -C paper-v14
make -C paper-v14 check
```

Requires Python 3, SBCL, `pdflatex`, and `bibtex`. The paper-local checker reads
the Lisp listings into SBCL and checks document references, labels, citations,
and duplicate labels. What it does **not** check, because it cannot:

- Semantic coherence of the listings. SBCL defers superclass resolution, so a
  `defclass` whose superclass is undefined anywhere still evaluates. Several
  listings name storage classes that a design fixture supplies (see below).
- The usage examples, which are read but not executed.
- Any statement about runtime behavior. Document compilation establishes
  neither collector semantics nor target safety.

The design oracles execute more of this manuscript than the paper-local checker
does: `design/protocol-repair/metadata-example.lisp` reads this directory's
metadata chapter, supplies the storage implementations, and asserts the
Chapter 3 outcomes and rejections;
`design/chapter9-protocol/protocol-example.lisp` does the same for the
checkpoint protocol in Chapter 9. Build and check all the current
specifications and these oracles with `make -f Makefile.papers -j4` and
`make -f Makefile.papers check`.
