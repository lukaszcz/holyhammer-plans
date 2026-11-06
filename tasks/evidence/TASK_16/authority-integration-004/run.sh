#!/bin/sh
set -eu
root=/home/lukasz/work/HOL/worktrees/holyhammer
runtime="$root/.agent-files/task05-integration-002"
source="$root/.agent-files/task16-current"
fixture="$root/.agent-files/tasks/evidence/TASK_16/authority-integration-004"
codec="$root/.agent-files/tasks/evidence/TASK_16/current-prototype-016/stage"
out="$source/.task16-authority-integration-004"
mkdir -p "$out/upper" "$out/work" "$out/merged" "$out/tmp"
low="/tmp/task16-fence-shared:$root/.agent-files/task14-integration-upper-001:$root/.agent-files/task13-integration-upper-001:$root/.agent-files/task12-restore-runtime-upper-001:$root/.agent-files/task12-runtime-upper-001:$root/.agent-files/tasks/evidence/TASK_09/it-cache-integration-001/upper:$root/.agent-files/tasks/evidence/TASK_09/warm-combined-integration-run-002/upper:/tmp/task07-profile-candidate-overlay-003/upper:/tmp/task09-warm-continuation-run-002/upper:/tmp/task09-warm-integration-run-002/upper:$runtime"
mount -t overlay overlay -o "lowerdir=$low,upperdir=$out/upper,workdir=$out/work" "$out/merged"
trap 'umount "$out/merged"' EXIT
SOURCE="$source" FIXTURE="$fixture" CODEC="$codec" HOLDIR="$runtime" \
 HH_AUTH_DAT="$runtime/src/bool/.hol/objs/boolTheory.dat" \
 HH16_PATH=/tmp/authority-fixture.snapshot \
 bwrap --die-with-parent --unshare-pid --ro-bind / / \
 --bind "$out/merged" "$runtime" --bind "$out/tmp" /tmp --proc /proc \
 --dev-bind /dev/null /dev/null --dev-bind /dev/urandom /dev/urandom \
 --chdir "$runtime/src/holyhammer" /bin/sh -c '
set -eu
for src in "$SOURCE"/src/holyhammer/*.sig "$SOURCE"/src/holyhammer/*.sml "$SOURCE"/src/holyhammer/Holmakefile; do
 f=${src##*/}; cmp -s "$src" "$HOLDIR/src/holyhammer/$f" || cp "$src" "$HOLDIR/src/holyhammer/$f"
done
for f in aiLib.sig aiLib.sml machine_learning/mlFeature.sig machine_learning/mlFeature.sml machine_learning/mlNearestNeighbor.sig machine_learning/mlNearestNeighbor.sml machine_learning/mlThmData.sig machine_learning/mlThmData.sml sml_inspection/smlParallel.sig sml_inspection/smlParallel.sml sml_inspection/smlExecute.sig sml_inspection/smlExecute.sml; do
 cmp -s "$SOURCE/src/AI/$f" "$HOLDIR/src/AI/$f" || cp "$SOURCE/src/AI/$f" "$HOLDIR/src/AI/$f"
done
cp "$CODEC/hhLearnDelta.sml" "$CODEC/hhLearnDelta.sig" "$HOLDIR/src/holyhammer/"
mkdir -p "$HOLDIR/src/holyhammer/authority-integration"
cp "$FIXTURE/stage/"* "$HOLDIR/src/holyhammer/authority-integration/"
cd "$HOLDIR/src/holyhammer/authority-integration"
"$HOLDIR/bin/Holmake" --holstate="$HOLDIR/bin/hol.state0" selftest.uo
HH16_MODE=save "$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 run --bare selftest
HH16_MODE=load "$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 run --bare selftest
'
