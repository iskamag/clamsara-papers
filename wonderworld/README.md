# Wonderworld

[PDF](wonderworld.pdf) · [LaTeX source](wonderworld.tex) ·
[Protocol repair and checks](../design/protocol-repair/README.md)

Wonderworld defines logical pages and generations, residence, storage routes,
checkpoint publication, recovery, and retention. The Percival chapter gives
worked paging, successful checkpoint, abort, and uncertain-publication traces.

The host supplies mappings, storage I/O, execution coverage, roots, and state
participants. Wonderworld defines their general checkpoint contracts. Collector
and scheduler libraries retain ownership of their internal state transitions.

## Build and check

From the repository root:

```sh
make -C paper-wonderworld
make -C paper-wonderworld check
```

Requires Python 3, SBCL, `pdflatex`, and `bibtex`. The local checker reads Lisp
listings and checks document references. It does not test runtime conformance.
Generated PDFs and LaTeX output are ignored by Git.

Build and check all four specifications with `make -f Makefile.papers -j4`
and `make -f Makefile.papers check`. Review findings and the scope of the checks
are recorded in the specification review directory linked above.
