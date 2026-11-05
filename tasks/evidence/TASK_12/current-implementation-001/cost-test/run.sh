#!/bin/sh
set -eu
root=/home/lukasz/work/HOL/worktrees/holyhammer
src="$root/.agent-files/task12-current"
runtime="$root/.agent-files/task05-integration-002"
test_tmp=$(mktemp -d /tmp/task12-cost.XXXXXX)
trap 'rm -rf "$test_tmp"' EXIT
mkdir "$test_tmp/mount" "$test_tmp/tmp"
mount_script="$root/.agent-files/tasks/evidence/TASK_09/warm-timing-first-proposal-001/mount.sh"
profile="$root/.agent-files/task12-runtime-upper-001:$root/.agent-files/tasks/evidence/TASK_09/it-cache-integration-001/upper:$root/.agent-files/tasks/evidence/TASK_09/warm-combined-integration-run-002/upper:/tmp/task07-profile-candidate-overlay-003/upper"
module="$root/.agent-files/tasks/evidence/TASK_09/warm-timing-descriptor-build-001/candidate/module"
export HOLDIR="$runtime" HOME=/tmp TMPDIR=/tmp LC_ALL=C TZ=UTC
export HHNB_MODULE_ROOT="$module"
export TASK07_PATHS="$root/.agent-files/tasks/evidence/TASK_09/warm-timing-slot-preflight-candidate-001/load-paths.txt"
export TASK07_THEORIES="$root/.agent-files/tasks/evidence/TASK_07/population-work-current-candidate-001/qualification/theories.txt"
unshare --user --map-root-user --mount --propagation private /bin/sh "$mount_script" \
 "$runtime" "$profile" /tmp/task09-warm-continuation-run-002/upper \
 /tmp/task09-warm-integration-run-002/upper "$test_tmp/mount" \
 bwrap --die-with-parent --unshare-pid --ro-bind / / \
 --ro-bind "$test_tmp/mount/merged" "$runtime" \
 --bind "$src/src/holyhammer" "$runtime/src/holyhammer" \
 --bind "$test_tmp/tmp" /tmp --proc /proc --dev-bind /dev/null /dev/null \
 --dev-bind /dev/urandom /dev/urandom \
 --ro-bind "$src/src/AI/sml_inspection/smlParallel.sml" "$runtime/src/AI/sml_inspection/smlParallel.sml" \
 --ro-bind "$src/src/AI/sml_inspection/smlParallel.sig" "$runtime/src/AI/sml_inspection/smlParallel.sig" \
 --ro-bind "$src/src/AI/machine_learning/mlThmData.sml" "$module/mlThmData.sml" \
 --chdir "$runtime/src/holyhammer/cost-test" /bin/sh -c \
 'set -eu; "$HOLDIR/bin/Holmake" selftest.uo ../holyHammer.uo; exec "$HOLDIR/bin/hol" --gcthreads=1 --maxheap 4096 run --holstate="$HOLDIR/bin/hol.state.min" selftest'
