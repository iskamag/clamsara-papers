# Hosted metadata provider probe

Run from the repository root:

```sh
sbcl --script paper-rewrite/metadata-probe/run.lisp
```

The runner first checks the original hosted protocol probe, then checks provider
replacement through its unchanged precise liveness driver and action classes.
The mark providers are bit and byte side planes, and a genuine client header
field. The forwarding providers are an open-addressed table and a dense address
bank. Public generic operations carry queries, first marking, publication,
reset, capacity and bound-domain admission. Forwarding key coverage is admitted
separately from the collection's record-capacity bound.

The header client reserves bit 30 in the existing node payload-count word and
masks it when calculating extent. Its two-word node header still costs 16
representation bytes. Reserving the bit narrows the payload count to 30 bits;
this client rejects headerless pairs. The provider accesses the representation
only through the client's exported header operations. It allocates no side
mark plane or per-object descriptor. It still uses the action's explicit work
queue and the space's existing allocation authority.

Header admission and reset visit the space's bounded allocation table. Mark
access uses a header field directly, with no extra membership lookup; its input
must already be an allocated start in the admitted domain. Header writes require
client write permission. The dense forwarding provider deliberately spends one
general Lisp vector cell per eight source bytes; that cost belongs to this
selected provider.

Checks include sharing and cycles, mark reset across epochs, copied reserved
header bits, preserved counts and extent, destination zero, duplicate forwarding,
wrong space/model binding, unsupported shapes, read-only headers and custody on a
runtime header failure. This is hosted protocol evidence, without native layout,
allocation freedom, Snowgrave closure or full conformance claims.
