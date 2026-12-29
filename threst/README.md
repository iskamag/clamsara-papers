# Threst

[PDF](threst.pdf) · [LaTeX source](threst.tex)

Threst defines execution entities and carriers, bounded park/wake operations,
scopes, service accounting, policy replacement, stops, and restart. The worked
future adapter shows the public operations in use.

The host supplies context transfer, atomics, timers, root decoding, storage,
and admitted policy entries. Snowgrave can produce those entries. An optional
Wonderworld binding captures scheduler state through the host coordinator.

## Build and check

From the repository root:

```sh
make -C paper-threst
make -C paper-threst check
```

Requires Python 3, SBCL, `pdflatex`, and `bibtex`. The local checker reads Lisp
listings and checks document references. It does not test runtime conformance.
Generated PDFs and LaTeX output are ignored by Git.

The current contract requires borrowed stop roots to remain valid through
release, complete inactive restart validation, admitted resident fallbacks,
and one activation barrier for the carried image and execution state.
The checker does not establish these runtime properties or native target
admission; executable implementations must supply separate evidence.
