# Hosted Snowgrave source-closure diagnostic

Requires SBCL and the adjacent `../Snowgrave` checkout.

```sh
sbcl --no-sysinit --no-userinit --script paper-rewrite/closure-probe/run.lisp
```

The runner reads original ordered definitions and calls Snowgrave's source-unit
interface. `.artifacts/receipt.sexp` records source hashes, neighbor revision and
status, and each accepted or rejected attempt. Generated artifacts and caches
stay local.

At Snowgrave `e1c6b55`, the standard around-method control returns 14 and the
complete authored custom method combination returns 4. Both execute in fresh
runtime-only processes without original fixture classes. Omitting combination
source refuses as `:method-combination-provenance`.

This diagnostic deliberately supplies class domains. The full 177-definition
collector cohort refuses dynamic construction in cold `make-marks`; excluding
seven cold constructors reaches `clear-forwarding`, whose `FILL` call lacks a
sequence-domain proof for its backing slot. Neither attempt rewrites collector bodies.
An expected refusal is a diagnostic outcome, so the runner can exit successfully
while those collector cohorts remain unclosed.

The separate [entry-graph probe](../entry-graph-probe/README.md) supplies the actual
preflighted configuration. It verifies the original reader and clear-method
chain with joint graph identity and native aliases, and reports the unchanged
full driver's next initialization input/helper proof gaps. Class membership
and captured state remain different proof inputs.

Snowgrave's current specification is its standalone
[paper](../../../Snowgrave/paper/README.md). The complete hosted library suite
passes 5,359 checks. These diagnostics establish neither Mezzano supervisor
admission nor full Clamsara conformance.
