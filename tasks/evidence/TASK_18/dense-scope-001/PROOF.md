# Dense closed-scope memo

Only the existing private ScopedPrecheckedLayout owner can use scope proofs.
Its issuer and symbol-owner namespace/current guards remain unchanged. A dense
cache is considered only with exact known standard comparison hooks (or their
known no-ops). Custom-hook allocation keeps sparse behavior, and custom scope,
wire and RetainCanonical walks retain the literal original scope recursion.
There is no new API, serialized data, cache history or kernel work.

Dense storage has two int arrays indexed by the exact global graph node ID.
Positive counts mean a completed closed, nonleaf subtree; zero means unset.
Height is written first and positive count last under the interrupt mask. No
callback or allocation occurs between writes. A synchronous fault before the
marker leaves an unset entry; a queued interrupt observes the complete pair.
Published summaries are deterministic for the same immutable node. Lookup
copies n/h into the existing prepaid scalar refs and returns only an integer
status. Its callee has unwound before recursion or literal cap-failure work.
Publication reacquires the current holder after children; no borrowed array is
retained across a reserve, callback, child recursion or owner eviction.

scope_results returns only the thin holder and scalar result refs, never the
storage record/arrays. The known-standard scope call performs no reserve or
arbitrary callback: source nodes/arities have completed before it begins, and
required row work follows after it returns. Thus owner eviction/refund cannot
occur during a production borrow of those result refs. Failure unwinds the
scope callee before existing proof-owner cleanup. The symbol owner's existing
clear/close detaches the complete storage before returning its exact charge;
no independent eviction registration or permanently retained metadata is added.

## Admission and bound

For N graph nodes, dense prepay is2080+16*N: exactly two8-byte scalar payloads
per node. Check N>0, N<Array.maxLen and N<=(33554432-2080)div16 BEFORE computing
that amount. No large/negative multiplication occurs. optional_cells neither
evicts nor denies required work. On denial or ineligibility, the original
sparse capacity min(N,8192) and fee2080+96*capacity are tried. Dense's scalar
false result returns after its allocation callee unwinds; no dense arrays have
been allocated on that branch. Never retain both representations. A fault or
interrupt after prepay refunds after the complete allocation/attribute callee
unwinds and reraises the original error, as before; it is not converted to a
successful sparse fallback. Existing required reserve pressure clears all
optional scope storage before retrying its original required decision.

Fixed2080 covers both array headers and all new fixed metadata/frontiers. Using
8-byte words,24-byte closure headers plus8 per lexical capture, and16-byte refs
without assuming environment sharing, a conservative budget is:

| Component/frontier | Bytes |
| --- | ---: |
| dense array headers (2x32), sum wrapper24, owner48, SOME16 |152|
| three result refs48, root work ref16, extracted tuple/SOME56 |120|
| node_id/add/above, leaf/frontier helpers |160|
| lookup, storage-kind, dense/sparse/publish helpers |272|
| walk/miss/body and outer root/scope helper closures |440|
| allocation factory, paid ref, close/capture/mask callbacks |320|
| active publication-mask callback, scalar/argument frontiers |128|
| **Subtotal** |**1592**|
| spare bounded call/frame metadata |**488**|
| **Fixed prepay** |**2080**|

The sparse variant's wrapper/header and one48-byte pending replacement are
smaller than this fixed frontier; its steady96-byte slot allowance is unchanged.
Per-depth native scalar frames, binder environments and typed semantic graph
nodes have their original bounds and representation. Dense creates no
per-lookup/hit object and no retained per-entry object; its ephemeral masked
publication callback is bounded by
the fixed reused frontier. The thin allocation paid flag/owner holder remain
within the same preexisting graph-controller contract; denial leaves no helper.

The independent logical expanded-node4194304 and depth4096 checks remain at
exact old sites. A hit must fit both; otherwise execute the old literal failure
frontier. Actual work still charges the original entry/lookup unit and depth;
additional successful proof reuse reduces actual comparison/expansion work,
not logical scope limits. Standard comparison-cache/scan traces are not claimed
to equal sparse misses. Custom observers retain literal behavior.

Tests retain all old sparse assertions and force sparse only in their private
factory. New cases cover distinct global IDs which collide in one sparse slot,
closed/open/mistyped Bound and outer environments, exact actual-work outcomes,
logical cap frontiers, custom-hook trace/IRQ equality, exact dense fee, overflow,
Dense-denied/Sparse-admitted and both-denied states, partial allocation cleanup,
height-before-count Fault/synchronous/queued IRQ and retry, and actual shared
symbol-owner eviction/permanent disable. No performance/admission forecast is
made; a later measured M run must establish actual dense use and outcome.
