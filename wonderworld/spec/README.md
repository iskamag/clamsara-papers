# Wonderworld Specification

[LaTeX source](wonderworld.tex) · [Implementation profile](IMPLEMENTATION-PROFILE.md) ·
[Provenance](PROVENANCE.md)

Wonderworld defines logical pages and generations, residence, storage routes,
checkpoint publication, recovery, and retention. The Percival chapter gives
worked paging, successful checkpoint, abort, and uncertain-publication traces.

The host supplies mappings, storage I/O, execution coverage, roots, and state
participants. Wonderworld defines their general checkpoint contracts. Collector
and scheduler libraries retain ownership of their internal state transitions.

## Check

From this directory:

```sh
python3 check-paper.py
```

Requires Python 3 and SBCL. The local checker reads Lisp listings and checks
document references; it does not test runtime conformance. For the next design
iteration superseding the compulsory global stop, see `../spec-next/`.
