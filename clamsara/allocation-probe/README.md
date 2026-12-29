This hosted replay implements the proposed allocation, copy, enumeration, and
release boundary with the existing record and word representation clients.
It uses separate public role generics and reusable bounded claim states.
Effect calls use the replay's `invoke-owned` host helper around the complete
generic invocation, including outer method qualifiers. The ordinary peer
generic signatures remain unchanged.

Run from the repository root:

```sh
sbcl --no-sysinit --no-userinit --script paper-rewrite/allocation-probe/run.lisp
```

The admitted profile has explicitly protected domains and uninterrupted
initialization. It covers offset alignment, capacity reservation, physical
copy expansion without logical payload changes, private cleanup, publication
custody, and mutation-safe current-entry release. The adapters use hosted CLOS,
vectors, and hash tables; this is not native or allocation-free execution.

The replay passes 766 checks. Cold admission uses client-reported canonical
backing identities and normalized byte intervals to reject overlapping
aliases, including displaced arena views. Its shared registry retains one
entry per backing and one link per domain for the backing lifetime. Word
roots are fixed arrays; view displacement stays fixed while an owner holds it.

Storage costs remain visible: the base allocation authority has three bounded
vectors, pending claims use a bounded vector, and each precreated state holds
its claim and failure custody. Placement uses a slow first-fit scan. The
collector driver still uses its original restricted allocation helper;
integrating this boundary and verifying a native budget remain separate work.
