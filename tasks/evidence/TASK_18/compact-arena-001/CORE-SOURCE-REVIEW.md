# Independent compact core source review

Status: APPROVED core001 source scope, no remaining findings. DOC.raw views,
combined fixture adapters, actual M forecast and native validation remain
separate obligations; this is not final assembled-source acceptance.

Verified SOURCE.json
`209b956874cb7c00801175d83e304d73ae6b653e1bcb796f68c05037f32e08e1`,
product `9924343fb837dbceda5e8f8bd3f0773ec568b97df6b53f565db98bac0248de36`
and exact patch
`8bb02c32d5f5e7c1d998e68de0330e26b763f2a9f1fdcc87db3fb8c5a573e6fa`.
Independently regenerated the finite diff against committed A 017d5236.
The pre-V2 source, complete V1 decode/public suffix, and writer/serializer
region are byte unchanged. No public signature or resource limit changes.

Term parsing directly precharges/allocates its offset vector. Every original
tag, atom/type reference, backward term reference and count check remains
eager; no typed term record is retained. The view closes over the immutable
owner wire and immutable offsets. Access checks its index and meters each
checked u32 read without reservation, so exact-index bucket borrows cannot
be invalidated by a getter-triggered eviction. Fixed-shape reconstruction
does not defer structural validation or bypass canonical layout checks.

The lifetime reservation is 64*(min(termcount,4096)+2). Current recursive
consumers retain at most min(termcount,4097) term values: depth is inclusive
from root0, and backward references prevent cycles. This covers the 4097-frame
case with 4098 reserved slots. Two-operand hash/equality access occurs in the
separate nonrecursive uniqueness pass, including the current table value;
it is not nested through a recursive goal traversal. The allowance therefore
covers the actual caller seams. Table iteration does not build a second
typed vector; existing first-use, height, graph and certificate consumers
use checked access. Getter work is charged and the old depth checks remain.

Scalar marks/local IDs share combined type/term arrays with disjoint checked
offsets. Every root still increments the shared epoch. Local ID publication
precedes the fresh epoch mark, including graph_nodes' zero local IDs; stale
marks cannot authorize an interrupted write. Text and length caches use
disjoint goal/binding/document ranges in two precharged arrays. Whole
canonical frames are nonempty and lengths nonnegative, so empty text/~1 are
sound uncomputed sentinels. Size-versus-materialized checks and wide-parent
reservations are unchanged. All four combined array headers are charged.
For actual M counts, this fixed metadata saves 4,457,168 bytes versus the old
formula, including the changed header total; this alone is not a peak proof.

An explicit current-context guard precedes the known mandatory owner arrays;
the proof issuer and optional symbol memo follow them. The optional array
has an existing-meter eviction registration with its separate 96-byte
resident registration charge. clear_symbols drops the array reference before
releasing its exact 32+32*N storage charge and is idempotent. Cache lookup
returns only a proof, never a borrowed array across activation/reservation.
A miss checks context, activates, rechecks context, then rereads the current
array before updating. Hits retain the exact scope/context/namespace fence.
Eviction therefore falls back to exact activation without stale cache writes.

The frontend captures both successful and exceptional owner execution, then
closes the proof memo before releasing the result. Close clears array storage
and disables the registration callback; prior-owner arrays cannot remain
pinned by the meter registry. Exceptions during issuer construction abort the
whole local codec/meter before a proof scope is returned. No globally stored
proof/cache hook is added. Existing replay/current fences remain unchanged.

No product edit, native checkpoint, build or corpus regeneration was performed
by this review. Final combined validation must cover view fixture adapters,
cache eviction/fallback and the exact retained005 M wire under unchanged
scratch/work/output limits.
