# Clamsara v13

[PDF](clamsara-v13.pdf) · [LaTeX source](clamsara-v13.tex) ·
[Chapter 9 protocol and design](../design/chapter9-protocol/README.md) ·
[Earlier protocol repair](../design/protocol-repair/README.md)

Clamsara defines collector construction, metadata, object and root access,
allocation, barriers, tracing, weak references, and finalization. Evha adds
selective heap collection. Claimore adds coarse graph reclamation. Start with
the construction chapter and the sequential SemiSpace example.

The host supplies object representation, protected roots, coordination, atomics,
and storage. Metadata and coordination use the ordinary component lifecycle.
Checkpoint participation is an optional binding; it does not add fields to
the metadata protocol.

## Build and check

From the repository root:

```sh
make -C paper-v13
make -C paper-v13 check
```

Requires Python 3, SBCL, `pdflatex`, and `bibtex`. The local checker reads Lisp
listings and checks document references. It does not test runtime conformance.
Generated PDFs and LaTeX output are ignored by Git.

Build and check all four specifications with `make -f Makefile.papers -j4`
and `make -f Makefile.papers check`. Review findings and the scope of the checks
are recorded in the specification review directory linked above.
