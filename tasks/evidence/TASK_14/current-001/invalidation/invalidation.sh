#!/bin/sh
set -eu
root=/home/lukasz/work/HOL/worktrees/holyhammer
source="$root/.agent-files/task14-current"
runtime="$root/.agent-files/task05-integration-002"
out="$source/.task14-check"
low="$root/.agent-files/task13-integration-upper-001:$root/.agent-files/task12-restore-runtime-upper-001:$root/.agent-files/task12-runtime-upper-001:$root/.agent-files/tasks/evidence/TASK_09/it-cache-integration-001/upper:$root/.agent-files/tasks/evidence/TASK_09/warm-combined-integration-run-002/upper:/tmp/task07-profile-candidate-overlay-003/upper:/tmp/task09-warm-continuation-run-002/upper:/tmp/task09-warm-integration-run-002/upper:$runtime"
mount -t overlay overlay -o "lowerdir=$low,upperdir=$out/upper,workdir=$out/work" "$out/merged"
trap 'umount "$out/merged"' EXIT
SOURCE="$source" HOLDIR="$runtime" bwrap --die-with-parent --unshare-pid --ro-bind / / --bind "$out/merged" "$runtime" --bind "$out/tmp" /tmp --proc /proc --dev-bind /dev/null /dev/null --dev-bind /dev/urandom /dev/urandom --chdir "$runtime" /bin/sh -c '
set -eu
for src in "$SOURCE"/src/holyhammer/*.sig "$SOURCE"/src/holyhammer/*.sml "$SOURCE"/src/holyhammer/Holmakefile; do
  f=${src##*/}; cmp -s "$src" "$HOLDIR/src/holyhammer/$f" || cp "$src" "$HOLDIR/src/holyhammer/$f"
done
for f in aiLib.sig aiLib.sml machine_learning/mlNearestNeighbor.sig machine_learning/mlNearestNeighbor.sml sml_inspection/smlParallel.sig sml_inspection/smlParallel.sml; do
  cmp -s "$SOURCE/src/AI/$f" "$HOLDIR/src/AI/$f" || cp "$SOURCE/src/AI/$f" "$HOLDIR/src/AI/$f"
done
for dir in observation-workflow observation-bench scheduler-test nb-test selection-test; do
  mkdir -p "$HOLDIR/src/holyhammer/$dir"
  for file in "$SOURCE/src/holyhammer/$dir/"*; do
    dest="$HOLDIR/src/holyhammer/$dir/${file##*/}"
    cmp -s "$file" "$dest" || cp "$file" "$dest"
  done
done
cd "$HOLDIR/src/holyhammer"
# Keep passing log bytes and restore mtimes after exercising the build graph.
for log in selftest.log scheduler-selftest.log nb-selftest.log \
  observation-selftest.log; do
  touch -r "$log" "/tmp/$log.time"
  touch "$log"
done
HOLSELFTESTLEVEL=1 "$HOLDIR/bin/Holmake" -n observation-selftest.log > /tmp/baseline.log
for f in hhObservation.sig hhObservation.sml holyHammer.sig holyHammer.sml \
  hhLearnDelta.sig hhLearnDelta.sml hhReconstruct.sig hhReconstruct.sml \
  hhNBData.sig hhNBData.sml; do
  touch -r "$f" /tmp/source-time
  touch "$f"
  HOLSELFTESTLEVEL=1 "$HOLDIR/bin/Holmake" -n observation-selftest.log \
    > "/tmp/check-$f.log"
  touch -r /tmp/source-time "$f"
done
for log in selftest.log scheduler-selftest.log nb-selftest.log \
  observation-selftest.log; do
  touch -r "/tmp/$log.time" "$log"
done
'
