# Independent direct goal-writer source review

Status: APPROVED full source325 and fixtures, no findings. Actual execution
and final combined/M performance evidence remain separate requirements.

Verified SOURCE04b90b962fb59c104ca2eb34dfd8da86c086ccd95c3de72bff71b6c411d96ba9,
all ten pins, helper SOURCE92ecf7b8 and original/direct output pins. Replacing
the exact new output block with the retained original restores committed
A f5ab5374's complete product byte for byte. Product519439c4 changes only true
goal output construction; planner, false length walk, numbering, field maps,
virtual scratch, all other decode/admission paths and public signature remain
unchanged.

The new buffer uses the complete previously checked goal length. It writes
exact canonical goal-dag/nodes/node/hyp/conclusion framing, with decimal byte
prefixes and bulk CharArray.copyVec for arbitrary atom bytes. Private bounds,
per-region endpoints, planned-versus-actual node sizes and final length checks
guard every copy. All arithmetic uses nonnegative checked lengths within the
existing output bound; the cursor cannot overflow the configured integer range.
The final immutable string is produced only after every check. A partial
buffer never enters memo_text or a public state.

Each node still maps field strings/decimal calls first, performs sequence_size
then the original output debit, in original node order. Nodes aggregate,
hyp aggregate and goal aggregate size/output calls follow in their old order.
The old unmetered frame/sequence concatenations become unmetered prefix/copy
work; no logical debit is lost. Existing source/payload/per-goal bounds cover
required canonical output and the original planning/metadata reservations
remain intact. New Internal checks are consistency guards on derived immutable
data, not substitutes for resource checks. No cap is raised.

The entire original322 selftest body is unchanged; three assertions append.
Both finite staged transformations succeed with the exact packaged old oracle.
Existing length tests continue to compare old true bytes, complete event/
scratch/work/output ledgers, competing quotas and every-event Interrupt/retry
behavior against the retained original materializer.

New tests meaningfully exercise empty/binary atoms and an8193-byte atom as
one actual bulk copy, all constructors and decimal boundaries through Int.maxInt,
with both goal texts/sizes equal old output. Deliberately undersized capacity
must fail bounds and oversized capacity must fail final consistency; both
retry on the same view and produce the old expected bytes. A real after-copy
Interrupt requires the long atom already copied, then verifies successful
retry and that a cached result invokes no further copy. Prior test-only hooks
are restored after captured failures. No public fault flag is introduced.

This review made no product edit, native run, build, inventory or new
qualification. Passing focused325 evidence must not be treated as an actual
M speedup or TASK_18 acceptance.
