# Incidence-limit comparison budget

The original fixture failed readback at the 2,147,483,647-byte scan floor.
`diagnostic.log` records 430M scanned bytes during proof parsing and about
1.16B during retained-index construction; active-index construction exceeded
the floor. Documents share long feature prefixes, so exact map comparisons
revisit many bytes.

After each owner's records validate, decoding grants up to 256 scan bytes
per validated incidence, with a single aggregate cap of 16,777,216 incidences
and a further cap of 256 times the actual outer-wire length. This adds at most
4,294,967,296 comparison bytes; it does not remove the other work limits.
Validation rejects forged incidence values before credit. The staged fixture
checks aggregate and wire caps, exceptions and a malformed count with valid
CRCs. `fixture.log` records success.

The independent exact-incidence fixture passes durable save/readback, exact
active counts and reset (`incidence.log`): 16,777,216 incidences, 33,723,331
wire bytes, save 12.714s, load 12.137s. The staging directory used the matching
integrated runtime and the source hashes in `identities.sha256`.

This is evidence for that maximum-incidence construction, not a proof that all
states accepted by in-memory semantic limits can round-trip. Arbitrary long
shared keys or combinations of limits may still exhaust operational budgets;
encoding and decoding can fail with `CodecFailure (Resource ...)`. The design
document explicitly allows such pathological states to be rejected, and the
signature exposes resource failures without promising universal round-trip.
If TASK17 requires every accepted in-memory state to round-trip, that stronger
requirement remains unproved and this credit alone does not establish it.
