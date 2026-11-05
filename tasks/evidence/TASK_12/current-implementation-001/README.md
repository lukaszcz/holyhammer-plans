# TASK12 implementation evidence

`output-006.log` records the successful `bin/build -t
--seq=tools/sequences/upto-parallel` integration, including the 949-second root
selftest and both separate selector fixtures. `harness.log` records the two
fixture targets passing again after their prerequisite and failure-log fixes.
`focused.log` includes typed-slot, foreign witness, unrelated-slot, actual mixed
public selector, 32 active learned observations and repeated-rescan checks.
Earlier build/test failures are retained in the numbered logs.

`screen-report.json` records 80/80 passing comparisons from screen-008: three
fresh natural processes interleaved with three fresh candidates for each of E,
R, G and M, 20 warm rounds per process, and new same-runtime state checkpoints.
The fixed schedule, input hashes, exact commands, raw output and resource
snapshots are in `screens-and-fixtures.tar.gz`. Previous failed or interrupted
screens and diagnostic logs are preserved in the two compressed archives; state
heap binaries were removed after recording their hashes. The restored state
children are in-memory engineering fixtures, not a persistence interface.

The reusable rebuilt runtime upper layer was moved after the completed run from
`.agent-files/task12-current/.task12-check/context-build/upper` to
`.agent-files/task12-runtime-upper-001` (the files were not changed). Use it as
the first lower layer above the retained TASK09 layers, TASK07 layer and
`.agent-files/task05-integration-002`, as shown by the archived scripts. Heap
hashes are in `runtime-heaps.sha256`; screen-008's inputs record the original
pre-move path. Parent integration owns this shared runtime and should remove it
only after TASK13 and all later dependants no longer need it. The `/tmp` TASK07
and TASK09 upper layers remain required and were not modified.

The final source includes immutable Context slot-wrapper comparison with a
trusted typed-slot witness. As documented in the signatures, callers must
serialize context access and avoid mutating data within shared slot wrappers;
the witness does not detect in-place payload mutation.

The current-source isolated cost fixture, scope and exact observations are
recorded in `cost-test/` and in the current TASK12 handoff. They are single-run
component measurements, separate from the screen-008 timing gates.

The reviewed source landed in main commit `bd689b7d0f`. After the recorded
checks, one extra trailing blank line was removed from the scheduler selftest;
no executable behavior changed.
