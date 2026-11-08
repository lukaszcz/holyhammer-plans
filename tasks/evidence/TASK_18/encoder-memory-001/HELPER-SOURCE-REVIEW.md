# Independent exact-index/meter helper source review

Status: APPROVED helper/meter slice for integration with the unfinished writer
and independent fixture. No blocking findings. Concrete caller ownership,
required storage, layout projections and final execution remain unapproved.

Verified helper-001/SOURCE.json
`f44987db18fbd7b9f478989ff17d31d191a9190c17f6ecb97b182e91e8b75931`,
meter-index.sml `58455dfcbb275f1ea89a73ea535f09bf9223e054f031a98c4abad72c021fcf13`,
full source `b6789dd9c91f50cf26a9c6da11360aadc8398755f3fe11d0784486e55e4802a2`
and BASE diff `eb1138c39704a52f8ecc75912861290f58904a17ec00df4c396700f968e9919c`.

The helper owns optional ID buckets, never copied structural keys. Successful
remember extends exactly the contiguous indexed prefix. A full optional
allocation leaves the prefix unchanged; later higher IDs remain in the
unindexed suffix. A genuine bucket miss scans that complete suffix. With no
buckets, every authoritative entry is scanned. Eviction clears both buckets
and prefix, so subsequent fallback does not assume a missing indexed prefix.
All candidates still require the supplied exact equality; hash collisions
cannot establish identity. Caller length/get must describe the currently
admitted authoritative prefix, not unchecked future layout entries.

Find and remember charge lookup/visit work; supplied hash/equality must meter
their own field/edge inspection. The explicit contract forbids scratch
reservation from hash/equal/get, which prevents reentrant eviction while a
bucket is borrowed. Remember's optional 24-byte room check never evicts; it
borrows the old bucket list only afterward. Mandatory reserve invokes clears
between operations, releases index storage, then retries the unchanged
allocation limit. Owner meters share the same scratch/peak and callback list.

The constructor precharges 2080 bytes for buckets and 96 for retained eviction
registration. Remember charges 24 per list cell. Clear drops bucket ownership
before releasing its accumulated charge and resets charge to zero, making
repeated clears safe. Close clears the buckets and disables its registered
callback; it is idempotent and subsequent find/remember rejects. The 96-byte
registration remains charged because the meter still retains its list/cell,
while the callback closure and bucket arrays are no longer retained there.

Hash/equality/work failures and Interrupt are not swallowed or converted into
successful lookup. Allocation-time Interrupt can abandon the private helper
and shared arena, as required by the decoder's abort/discard contract; this
slice does not promise rollback/reuse of an interrupted arena. No public
state, cache or source identity is mutated by the helper.

The full-source diff only changes V2Syntax's private meter and adds this
helper. Legacy V1 parser, validator, admission, counters and error/debit
ordering are unchanged; the old public V2 routes do not yet call the helper.
No shared authoritative-array candidate is indexed by this frozen slice.

Final writer/layout review must verify the helper contract at each caller:
exact per-table identity projections, precharged candidate/chunk ownership,
processed-prefix length for layout uniqueness, metered scan/hash/equality,
and appropriate close at the end of a temporary layout index. No native run,
checkpoint, build or new qualification was performed during this review.
