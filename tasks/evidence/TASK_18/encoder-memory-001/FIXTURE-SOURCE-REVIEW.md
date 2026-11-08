# Independent exact-index fixture source review

Status: APPROVED frozen fragments for owner integration and final source
review. No findings. Compilation and actual execution remain pending.

Verified SOURCE.json
`458c4296ded2d3e79ddacff1031ea431c39ccb60d485452e39f9436a9a64670b`,
hook `1d40cf5a381289a336d72c63e0920fbf3934e5bdf78796b7684c563e1f52a7ab`,
append `f0908828925e330d8cf5e7b0fe5eb0440ea46e5b4742d6180aa6249b0a94212c`,
injection `c18ea2ea3ebc6fa317c48f85f1e937a43f7e76a10b85ff548978817168545c21`
and exact approved helper/contract pins. The hooks call the real
Codec.V2Syntax.new_exact_index/meter. Hash/get/equality callbacks only inspect
immutable vectors and debit actual shared work; they never reserve scratch.
No interner implementation or product flag is substituted.

The five cases genuinely exercise their declared seams:

- Constant hash collisions require exact int equality and positive work.
  Close releases bucket/ID charges, leaves 96-byte registration ownership,
  resets prefix and is idempotent.
- Zero room disables buckets and scans all IDs. Exactly 2080 available bytes
  lets bucket reservation succeed but fails the 96-byte registration; cleanup
  returns the meter to its original reservation and still permits exact scan.
- Exactly 2200 bytes fit 2080 buckets+96 registration+24 one ID. Later remembers
  leave prefix 1. Distinct-but-equal vector lookup finds the first unindexed
  duplicate at ID 1, another suffix value at ID 3, and rejects an exact miss.
- A mandatory reservation after four remembered IDs forces eviction,
  prefix 0 and all-ID fallback. One more mandatory byte then fails with the
  exact scratch resource reason; an empty optional index cannot create space.
- Equality's second-call Interrupt lands in an indexed collision search in
  the full case and in the unindexed suffix after cap 1. Both require the
  exception, unchanged prefix/scratch, positive consumed work and subsequent
  exact successful/missing lookups. This is read-only find interruption,
  not a claim that allocation-interrupted arenas may be reused.

The cap tests use the actual scratch meter and preserve its real limit.
Expected scope is the unchanged 298 body plus these five appended assertions.
Hook exports belong only to the existing staged fixture signature/source;
production signatures and public APIs stay unchanged. Integration must follow
the declared final-end insertion anchors and preserve the original body.

No native run, compilation, new driver/framework, corpus qualification or
checkpoint rerun was performed by this review. The fixtures verify helper
semantics; final writer/layout caller ownership and public codec behavior
still require their separate source and execution reviews.
