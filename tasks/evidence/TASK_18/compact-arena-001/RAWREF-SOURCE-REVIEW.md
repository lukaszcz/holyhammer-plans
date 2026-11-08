# Independent raw-reference view source review

Status: APPROVED rawref-view001 source and three fixture fragments, no
findings. Final compact-core integration and native validation remain pending.

Verified SOURCE.json
`a844b17eee02ece37c706b0bfd3b7d11c1a3600948816f5608336ec75fe9d9db`,
all seven declared pins and regenerated exact two-file production patch
`bb4b01e3cd92674c8589ff1d4dbf87b2c85f4f6dc1927c96d85fc710e4100975`
against A 017d5236. Three-test hook is c58e8ec4; assertions ba50f2a2.

Private OwnedRefs retains writer vectors; private WireRefs retains the exact
immutable owner, absolute checked start and count. Parser checks count against
both feature limit and remaining body, reserves the fixed 64-byte view, and
reads/checks every atom reference before numeric features. The resulting
start+4*count is within the checked owner body. Public input cannot construct
a private unchecked view. Access checks its element index and meters reads;
hash/equality borrow no copied list/vector and reserve no memory.

Strict raw ordering is accumulated as a flag while still reading every ID.
The parser delays order rejection until after numeric features, exactly as
before: bad numeric text wins over duplicate raw order; an invalid raw ID
still wins over bad numeric text. Numeric vectors and their canonical signed
parse are unchanged. Owned and wire iterations preserve reference order;
all materializer/layout/incidence/serializer callers use the view adapters.
Serializer writes the same count and remapped atom IDs. Existing list-based
canonical construction retains its prior behavior rather than copying raw
references inside lookup/hash callbacks.

Fixtures use actual private parser, view, keys, materializer and serializer.
Their independent packed recipe has one document with two raw references
and actual numeric hashes. They require owned/wire list/fold/hash/exact-equal,
canonical text/size and full serialized bytes to agree. A nonzero owner
offset plus pointer identity checks wire retention. Both representation ends
are tested at valid and out-of-range indices. Corruptions reseal CRC and
require precise private parse failures for invalid ID/count, duplicate order,
bad numeric text and both conflicting-error precedence cases; generic outer
rejection cannot satisfy these assertions.

The only old driver changes adapt a private count and an empty OwnedRefs
constructor. The documented new-hook terms=table terms to terms=terms change
is required for the separately reviewed compact term table and must be
checked during final assembly. No old assertion body/public signature/limit
change, native checkpoint, product edit or corpus regeneration was performed
by this review.
