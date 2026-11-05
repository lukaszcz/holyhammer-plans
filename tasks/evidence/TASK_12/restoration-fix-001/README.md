# Context restoration and publication correction

The correction restores exact historical context descriptors using bounded,
weak-keyed snapshot history with exact ordered binding witnesses. It fences
publications of older reset epochs within each live lineage and documents the
caller-serialized branching limit. The scheduler selftest recipe creates and
cleans its own writable state directory, including on failure or interruption.

`sources.sha256` identifies the final source and documentation in the
`task12-restore-fix` worktree. The kernel and product sources and nb fixture
match the identities used for the initial build and focused tests. The final
Holmakefile was tested by the scheduler target; the README identity records the
final documentation.

The initial `bin/build -t --seq=tools/sequences/upto-parallel` rebuilt the kernel
and libraries and passed the root selftest, but stopped at the scheduler test:
its sandbox home was read-only. `build-scheduler-failure.log` and
`scheduler-selftest.log.failed` preserve that failure. After fixing the recipe,
the scheduler and nb targets passed; their raw logs are
`scheduler-selftest.log` and `nb-selftest.log`.

The final incremental run of the same documented build command passed in full
(`incremental.log`). It reused the passing root and scheduler results and
reran the nb selftest because the scheduler prerequisite was newer. The
reusable pre-closure runtime layer is `.agent-files/task12-restore-runtime-upper-001`;
the incremental overlay was discarded after retaining the log. The retained
`build.sh` reproduces the incremental overlay command and its lower layers.
