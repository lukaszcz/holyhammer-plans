# Independent full-hash/adaptive index source review

Status: APPROVED focused frozen helper for combined 306 validation. No
remaining findings. Concrete combined composition/execution remain pending.

Verified helper001 SOURCE.json
`9b5e5af25ca651732bb767d022bb8c68fb57b7b1ca2153a6f198d66aaecb01b5`,
helper `c465cd1c3d5647bd60ef1457e793df9246fe54b4bc4b27ebc91134ef44410124`,
full source `b1462b0777541b3736466722a66f2a34507f1123fbdd24299e7c7e73a0d97ef0`
and patch `d446d586daf1200dbe308a462d488312e6ef1a8cdc23067140287686938dc3ca`.
The actual patch changes only the private exact-index helper/API capacity
accessor; writer, parser, quotas and public signatures remain unchanged.

Full stored hash mismatch skips exact equality; matching hints still require
the authoritative typed comparison. Prefix coverage and exact suffix/all
fallback remain intact. Masks use checked positive power-of-two capacities.
Optional 48-byte entries retain one 24-byte hash/ID pair and one 24-byte cons.

Growth at prefix>=2*capacity first checks optional work and memory room.
Its temporary charge is newarray `32+8*next` plus 24 bytes per copied cons.
Existing immutable pairs are shared, not allocated again. Old arrays/cons
remain charged throughout build. Array initialization, bucket visits and
migration all debit work; the precomputed `next+width+prefix` count matches
those calls. Failure to obtain optional room/work preserves the old index.
Captured allocation/work/Interrupt failure releases new scratch and retains
the old array/prefix, while spent work and highwater remain charged.

The migration pattern is correctly grouped as
`((entry as (h,_))::rest)`, preserving the pair pointer. replacement returns
only the completed new array and accounting scalars; its old-array/list
references do not escape. Grow swaps only after that helper returns, then
releases oldarray plus oldcons, leaving pairs charged once. Remember borrows
the current array only afterward and uses a non-evicting optional room check.
No evicting reserve can run while resize/lookup callbacks borrow buckets.
Close/eviction retain the earlier reviewed ownership and prefix guarantees.

History clarification: an earlier live draft's ungrouped migration pattern
was reported, but the author corrected it BEFORE helper001 froze. The pinned
9b5e5af/c465cd source already contains the correct pattern; it is not a broken
frozen epoch and no post-freeze product correction is claimed here.

Scratch, comparison/work and corpus bounds are unchanged. Fixed bucket fanout
is reduced by full hints and growth, without making hashes an identity rule.
No native process, build, profiler, qualification or framework was started.
Focused 306 and full producer003/M still need their actual execution evidence.
