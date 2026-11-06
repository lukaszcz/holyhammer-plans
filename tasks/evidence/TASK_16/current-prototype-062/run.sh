#!/bin/sh
set -eu
root=/home/lukasz/work/HOL/worktrees/holyhammer
source="$root/.agent-files/task16-current"
fixture="$root/.agent-files/tasks/evidence/TASK_16/current-prototype-062"
runtime="$root/.agent-files/task05-integration-002"
out="$source/.task16-prototype-062"
low="$root/.agent-files/task14-integration-upper-001:$root/.agent-files/task13-integration-upper-001:$root/.agent-files/task12-restore-runtime-upper-001:$root/.agent-files/task12-runtime-upper-001:$root/.agent-files/tasks/evidence/TASK_09/it-cache-integration-001/upper:$root/.agent-files/tasks/evidence/TASK_09/warm-combined-integration-run-002/upper:/tmp/task07-profile-candidate-overlay-003/upper:/tmp/task09-warm-continuation-run-002/upper:/tmp/task09-warm-integration-run-002/upper:$runtime"
mkdir -p "$out/upper" "$out/work" "$out/merged" "$out/tmp"
mount -t overlay overlay -o "lowerdir=$low,upperdir=$out/upper,workdir=$out/work" "$out/merged"
trap 'umount "$out/merged"' EXIT
SOURCE="$source" FIXTURE="$fixture" HOLDIR="$runtime" \
 HHDELTA_MODE=representative HHDELTA_INPUT="$root/.agent-files/tasks/evidence/TASK_10/current-delta-001" \
 HHDELTA_PATHS="$root/.agent-files/tasks/evidence/TASK_07/population-work-current-candidate-001/qualification/load-paths.txt" \
 HHDELTA_THEORIES="$root/.agent-files/tasks/evidence/TASK_07/population-work-current-candidate-001/qualification/theories.txt" \
 HH16_PATH=/tmp/learned.snapshot HH16_REFERENCE=/tmp/reference-m.snapshot \
 bwrap --die-with-parent --unshare-pid --ro-bind / / --bind "$out/merged" "$runtime" --bind "$out/tmp" /tmp --ro-bind "$source/.task16-prototype-029/tmp/learned.snapshot" /tmp/reference-m.snapshot --proc /proc --dev-bind /dev/null /dev/null --dev-bind /dev/urandom /dev/urandom --chdir "$runtime/src/holyhammer" /bin/sh -c '
set -eu
for src in "$SOURCE"/src/holyhammer/*.sig "$SOURCE"/src/holyhammer/*.sml "$SOURCE"/src/holyhammer/Holmakefile; do
 f=${src##*/}; cmp -s "$src" "$HOLDIR/src/holyhammer/$f" || cp "$src" "$HOLDIR/src/holyhammer/$f"
done
cp "$FIXTURE/stage/hhLearnDelta.sml" "$FIXTURE/stage/hhLearnDelta.sig" "$HOLDIR/src/holyhammer/"
mkdir -p "$HOLDIR/src/holyhammer/delta-bench"
cp "$SOURCE/src/holyhammer/delta-bench/Holmakefile" "$FIXTURE/stage/selftest.sml" "$HOLDIR/src/holyhammer/delta-bench/"
cd "$HOLDIR/src/holyhammer/delta-bench"
"$HOLDIR/bin/Holmake" selftest.uo
if [ "${1:-}" = run ]; then
 "$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 run selftest
fi
' sh "${1:-build}"
