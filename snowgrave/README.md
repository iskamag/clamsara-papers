# Snowgrave specification

[LaTeX source](snowgrave.tex). Build the PDF from the repository root:

```sh
make -C paper check all
```

Requires Python 3, SBCL, pdfLaTeX, and BibTeX. The generated `snowgrave.pdf` is
ignored. The checker validates listing syntax and declaration shape,
references, and citations; it does not execute listing behavior.

The [algorithm](chapters/algorithm.tex) describes MOP materialization, class
lowering, and source recompilation. The
[implementation chapter](chapters/hosted.tex) describes the current supported
fragment. The [validation chapter](chapters/validation.tex) distinguishes
required semantics, optional configuration/state proofs, repository evidence,
and target acceptance. The broader specification is not a claim of full
implementation conformance. Run the library suite separately with `make check`.
