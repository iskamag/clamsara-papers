# Snowgrave

[PDF](snowgrave.pdf) · [LaTeX source](snowgrave.tex) ·
[Specification review](../design/spec-untangle/README.md)

Snowgrave closes an authored CLOS world into ordinary functions and records.
The first compilation obtains finalized classes and effective methods. The
second recompiles the reachable cohort with static bindings. Start with the
semantic model, source interface, and worked fixture.

The closer preserves observations over the declared domains or rejects the
close. Its host supplies the MOP and compiler boundary. A target separately
admits entry code and storage for its execution context.

## Build and check

From the repository root:

```sh
make -C paper-snowgrave
make -C paper-snowgrave check
```

Requires Python 3, SBCL, `pdflatex`, and `bibtex`. The local checker reads Lisp
listings and checks document references. It does not test runtime conformance.
Generated PDFs and LaTeX output are ignored by Git.

Build and check all four specifications with `make -f Makefile.papers -j4`
and `make -f Makefile.papers check`. Review findings and the scope of the checks
are recorded in the specification review directory linked above.
