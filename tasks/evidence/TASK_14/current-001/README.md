# TASK14 current-source evidence

The source is `.agent-files/task14-current`, based on 5057a051b5 plus the
pre-existing staged main diff. `source.sha256` records product and test bytes
before integration, with the check in `source-pre-integration.log`. Commands
are in `run.sh`, `bench.sh` and `integration.sh`; each uses one private
user-namespace overlay over `task13-integration-upper-001` and the TASK12,
TASK09, TASK07 and TASK05 layers listed in the script. No retained lower layer
was modified. The source files and fixture consumed by each process are copied
into the overlay before its run.

`focused-final.log` passed the full observation suite on the pre-saved-entry
version; `saved-focused.log` passed it after saved identities were added.
`final.log` passed the expanded suite but the appended initial baseline-union
check failed because a theorem-valued top-level variable changed the namespace
between capture and delivery. The diagnostic attempts and `union-final.log`
are retained: the latter qualifies and accepts arithmeticTheory.ABS_DIFF_EQ_0
and checks all baseline premise counts stay equal. The final full regression
and integration result are recorded separately when complete. The tests use
actual human and checked/minimized proof entry points, not fabricated count
records. Atomic masking of state publication and reset epoch marks was reviewed
in source; no interrupt was injected between its assignments.

`benchmark.log` is the first attempt, which stopped before any observations
because the old fixture requested unsupported `nb` as a selection filter.
`benchmark-002.log` is the corrected actual-public-entry run. It loads the
retained 279-theory TASK07 profile and the fixed 8192-row TASK10 fixture, builds
kernel conjunctions, verifies and publishes each observation, and measures
update and following ranking. One process, one GC thread, 4096 MiB max heap;
OS cache and interference are unknown. At 1024/4096/8192 observations the next
NB ranking took 0.120492/0.149400/0.393109 seconds. At 8192, cumulative update
median/p95/max were 7.947/10.931/105.141 ms; proof construction is measured
separately in the raw log. NB and MeSh rankings changed, kNN results did not,
M+1 was rejected, and reset/stale delivery passed. Peak process VmHWM was
3,435,900 KiB; no component RSS or I/O attribution is claimed. These are
engineering observations, not final certification or population p95 claims.

Input hashes include TASK10 observations SHA-256 `7c9a1facc33a145b5c072bb0f1089be994bf166039ea54dbacc292295b30da6b`,
qualified theories `bc5b5ff4408d60e51295f07102e0f11dda9114d059bc57544caf30818272354c`,
and natural goals `c50180dd6b54efc52aa343a137ae945db0e68344551c84227dde6feb254fe4ec`.
`benchmark-live.sha256` hashes the consumed source and input files while the
run was active, after its first checkpoint, not before process start. The
benchmark fixture and observation source subsequently received formatting-only
edits; the root selftest gained the required public-signature update. The
benchmark predates those changes and its source hash is not the final hash.
`benchmark-source/` contains retained copies matching all seven live source
hashes. The two later formatted files were reconstructed and hash-verified;
this does not change the after-start timing of the live hash receipt.

At measurement time `/sys/fs/cgroup/memory.max` and `memory.current` were not
available in this sandbox; `/proc/meminfo` reported 129,534,636 KiB total and
69,876,880 KiB available. The max heap is a bound, not an RSS cap.

The inherited TASK07/TASK09 layers named under `/tmp` remain external runtime
dependencies of the recorded overlay command. They were present for this run,
but the command is not a self-contained retained runtime; no recovery or
copying of those predecessor layers is claimed here. The retained TASK13
integration and its source receipt cover the predecessor runtime separately.

The first `bin/build -t --seq=tools/sequences/upto-parallel` attempt failed
because the task's previous fixture run left a generated ObservationDemo
`.hol` directory in the private upper. `integration-001.log` and
`root-selftest-001.log` retain that result. The next attempt removed only the
observation-workflow and observation-bench generated `.hol` directories and
the failed root target before retrying. Its root selftest passed in 961 seconds
(`root-selftest-002.log`), but its scheduler fixture was inadvertently the old
TASK12 lower-layer copy and failed (`scheduler-selftest-002.log`). The third
attempt staged the current TASK13 scheduler, NB and selection fixture files,
removed the failed scheduler target and reused the passing root and unaffected
dependency results. `integration-003.log` exited 0: scheduler 21 seconds, NB
40 seconds and observation selftest 29 seconds all passed, followed by the
rest of the upto-parallel sequence. `integration-003.sh` records the exact
private overlay and cleanup. Source hash checks before and after these builds
are retained; they bind the source used for this integration. Subsequent
additional assertions in the observation test are validated separately, and
do not alter compiled product sources.

`final-resolver.log` passed the full focused workflow again after adding an
assertion that reads `mlThmData.validdep_of_thmid`, the ordinary kNN dependency
resolver, before and after learning. `final-resolver-source.sha256` and its
post-run check identify the added test and the unchanged workflow fixture.
This is a test-only change after the passing integration; compiled product
sources are unchanged. The private test temporary directory, generated fixture
`.hol` directories and standalone workflow executable were removed after all
launched processes exited. The 808 MiB integration upper remains in the task
worktree for reuse/review, layered over the explicitly listed predecessors.

A subsequent harness-only correction adds explicit observation, public API,
delta, reconstruction and NB-data source/signature prerequisites to the
observation log target. In `invalidation/`, the actual Holmake no-action graph
shows no work at baseline and schedules `observation-selftest.log` after each
of ten separate source/signature timestamp changes. The probes used the private
overlay and restored timestamps; no test execution or product source change is
claimed for these dry runs. Earlier focused and integration passes are retained.
The first driver attempt completed the probes but failed to copy logs out of a
read-only sandbox path; the corrected driver and raw outputs are retained.
