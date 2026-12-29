# Hosted conditional-reference probe

This fixture extends the sibling precise probe's copying action, strong tracer
and held-domain wrapper with weak references, ephemerons and finalizer custody.
The coordinator uses public owner operations; representation and registry
storage remain inside their providers.

From the repository root:

```sh
sbcl --noinform --no-sysinit --no-userinit --disable-debugger \
  --script paper-rewrite/conditional-probe/run.lisp
```

The checks cover ephemeron least fixed points, ordinary reachability versus
callback survival, movement, borrowed locations, eligibility batches,
callback roots, resurrection, cancellation, idempotence and held failures.

This is exclusive hosted disjoint copying. Actions are explicitly one-shot;
subsequent collections cold-construct fresh choices and run identities while
reusing registry backing. Callback code is hosted, with separately modeled
managed closure/support roots. Native execution, physical storage budgets,
partial/concurrent collections and the full allocation chapter are untested.
