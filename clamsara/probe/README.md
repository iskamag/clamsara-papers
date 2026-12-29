# Hosted precise-family protocol probe

Run from the repository root with SBCL:

```sh
sbcl --no-sysinit --no-userinit --script paper-rewrite/probe/run.lisp
```

This isolated probe implements the exclusive, strong-only tracing family in
`../clamsara-rewrite.tex`. It does not load the old collector or the v17 toy.
It is a hosted protocol experiment, with no native, overhead-budget or full
specification-conformance claim.

`tracing.lisp` contains one `drive-precise` method. The same liveness instance
drives copying and nonmoving choices over both clients:

* Copying owns a fixed admitted forwarding map and a Cheney destination cursor.
  It has no mark owner, survivor bitmap or object work queue. Public allocator
  frontier operations enumerate initialized destinations and skip alignment
  holes. A monotonic allocator and a 64-byte-padded allocator change placement
  without changing roots, scanning or the precise driver.
* Nonmoving tracing owns replaceable bit or byte marks and a fixed object-work
  vector. It has no destination allocator/reserve. It does not rewrite live
  roots or fields; tests grant those reference locations only read rights.
  The [metadata replay](../metadata-probe/README.md) substitutes a client header
  field through the same consumer, and independently replaces forwarding storage.
* The record adapter stores objects in independent vector records, whose host
  allocations and hash growth are simulation costs. The word adapter copies
  a preallocated word arena. Pairs have no header: their two words are fields,
  and their reference tag supplies the kind. Variable-sized nodes use their
  own two-word header. Each adapter alone implements reference decoding,
  layout, field access, initialization, copying and retirement.

The probe tests cycles, sharing, variable sizes, reference zero, immediates,
empty roots, truly empty sources, source-address reuse, swept-hole reuse, removal-safe sweep
iteration, initialization before destination membership/exposure, and refusal
before mutation when rights or storage bounds are insufficient. An injected
exit after a root correction retains both source and destination owners. A
second injected exit after private copy initialization, before publication or
root correction, also retains both owners and forbids destination reuse.

Cold composition uses ordinary CLOS objects and methods. `cold-component-graph`
uses the SBCL MOP to finalize classes, inspect effective slot types, validate
required component dependencies, and discover actual sharing by identity. The
copy and sweep assemblies contain ten and nine distinct components,
respectively, although their shared source and model appear through several
edges. This ownership DAG restriction is local to the probe.

The concrete clients and owners also provide these supporting operations:

* Concrete entry-owner correction rights.
* Reference decoding/reconstruction; object extent/alignment and the client's
  maximum alignment bound; initialize/copy/retire representation operations.
* Authoritative initialize/publication, membership and allocation iteration
  with defined removal behavior, plus protected domain ownership.
* Allocator reservation, a conservative copy-demand bound, remaining backing,
  and initialized-allocation frontier geometry.
* Forwarding lookup/publication/reset, marks and bounded-work operations, and
  action preflight/completion.

The allocation chapter now proposes fuller versions of the seams exposed by
this implementation. The probe implements its restricted subset, and its setup helper
still hardcodes the two clients' shape-to-size rules; a general mutator
allocation protocol needs an explicit object-model allocation-layout query.

The space inventory uses fixed admitted per-object arrays (start, extent and
encoded current reference) and linear lookup;
the forwarding map uses two arrays with linear probing and no resizing. Their
physical costs are real. Marks use address-indexed bit/byte storage. This is
not a scalable collector implementation or a physical footprint measurement.
The padded frontier searches authoritative starts at eight-byte spacing; it
has no hidden queue, but its lookup/scan costs are also real.

The definitions use ordered ordinary Common Lisp forms, which a closer can
receive as source provenance. The [closure diagnostic](../closure-probe/README.md)
attempts the full source with class domains. The
[entry-graph probe](../entry-graph-probe/README.md) closes and runs the original
reader/clear-method slice over the actual configuration, including fresh
source/FASL replay. The full collector driver remains unclosed and no target
audit has run. Hosted MOP checks and generic dispatch do not establish Mezzano
supervisor legality.
Real host stops, concurrent threads, weak/finalizer closure, tagged/interior
reference generality, region proofs, persistence, physical resource inventory
and recovery from held failure remain outside this probe.
