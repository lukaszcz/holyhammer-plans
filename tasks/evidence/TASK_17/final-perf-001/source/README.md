# TASK17 grouped persistence measurement fixture

This is a fixed, outcome-independent measurement fixture. It reconstructs
TASK10's frozen 1024-observation R prefix and 8192-observation M prefix in
separate HOL processes, then uses the current grouped `hhLearnDelta` codec and
`hhDeltaIO` filesystem helper. M reaches the declared observation count limit;
it does not simultaneously reach the semantic-byte or incidence limits.
Those independent maxima need separate experiments before claiming a bound
for every permitted state.

The fixture uses the test-only `hhAuthority` from `delta-codec-test`. It
certifies a fixed fixture descriptor so that restore exercises active rebind;
it is not the real reader, namespace observer, issuer, startup path or an
authority performance measurement. Context construction times here use
ordinary contexts and exclude `persistence_context` namespace capture. Do not
use the results to claim portable restart or integrated startup acceptance.

Each process measures wall time for encoding, durable publication, bounded
read, decode/rebind and reset. Publication includes file fsync, structural
read-back validation by the codec, atomic rename and directory fsync. The
reported save time is encode plus publication; load time is read plus decode.
It verifies exact rebound premise rows, document frequencies, observation
counts and inactive count, then compares the complete re-encoded retained wire
to the saved bytes, including origins and representatives. That extra checking
and fixture construction are not included in save/load/reset timing.
`VmRSS`/`VmHWM` are reported at save, load and reset; `/usr/bin/time` reports
process peak RSS including setup and verification. The fixture retains prior
values for validation, so reset RSS does not measure reclamation.

Run only after the integrated runtime has completed building and the serial
measurement lane is available. `HOLDIR` must be a fully configured runtime
containing the matching built TASK07/TASK10 theory artifacts, HOL libraries,
and the final Context/authority interfaces. The runtime and all referenced
load-path directories must remain unchanged for the run. Holmake runs directly
and may update missing or stale dependency outputs, so use a completed private
runtime when the existing runtime must remain untouched. The runner checks
hashes of the copied codec/filesystem sources, fake authority, fixture, input
list and TSV, HOL tools and selected heap before and after. That seal does not
cover every loaded theory artifact, runtime dependency, OS cache state or
outside load.
Freeze and identify those separately in the calling measurement harness.

Example, after setting `HOLDIR` to the completed matching runtime:

```sh
ROOT=/home/lukasz/work/HOL/worktrees/holyhammer
WORK="$ROOT/.agent-files/task17-current"
OLD="$ROOT/.agent-files/task05-integration-002"
EVID="$ROOT/.agent-files/tasks/evidence"
QUAL="$EVID/TASK_07/population-work-current-candidate-001/qualification"
INPUT="$EVID/TASK_10/current-delta-001"
BENCH="$WORK/src/holyhammer/delta-persistence-bench"
export HOLDIR=/absolute/path/to/completed/configured/runtime
python3 "$BENCH/rebase-paths.py" "$OLD" "$HOLDIR" \
  "$QUAL/load-paths.txt" /tmp/task17-load-paths.txt
HHDELTA_INPUT="$INPUT" HHDELTA_PATHS=/tmp/task17-load-paths.txt \
HHDELTA_THEORIES="$QUAL/theories.txt" HH17_N=both \
  "$BENCH/run.sh" > /tmp/task17-persistence-bench.log 2>&1
```

Set `HH17_N=1024` or `8192` to run one fixed case; `both` runs each once,
in a fresh process. `HH17_HOLSTATE` defaults to `$HOLDIR/bin/hol.state` and
can be overridden with the matching completed heap; the same heap is passed
to Holmake and to each HOL process. A failure must be kept in the log; do not
silently retry or adjust the fixture.

Each invocation that creates a run directory prints its unique
`TASK17_RUN_DIR` and retains that directory. Once setup and the initial input
seal complete, the runner also attempts to write post-run hashes and status on
exit. A setup failure before that point can leave only partial copied inputs or
an incomplete initial receipt, with no post-run receipt or status. A failed
or interrupted run is left in place; start a new invocation for a fresh
directory.
Ordinary foreground process and signal handling applies. This measurement
runner does not supervise or clean up interrupted process trees; the separate
filesystem selftests cover `hhDeltaIO` interruption behavior. The runner
requires `sha256sum`, `cmp` and `/usr/bin/time`.

No benchmark or integrated runtime build was run while preparing this fixture.
