#!/bin/sh
set -eu
root=/home/lukasz/work/HOL/worktrees/holyhammer
runtime="$root/.agent-files/task05-integration-002"
source="$root/.agent-files/task12-current"
out="$source/.task12-check/context-build"
low="$root/.agent-files/tasks/evidence/TASK_09/it-cache-integration-001/upper:$root/.agent-files/tasks/evidence/TASK_09/warm-combined-integration-run-002/upper:/tmp/task07-profile-candidate-overlay-003/upper:/tmp/task09-warm-continuation-run-002/upper:/tmp/task09-warm-integration-run-002/upper:$runtime"
mount -t overlay overlay -o "lowerdir=$low,upperdir=$out/upper,workdir=$out/work" "$out/merged"
trap 'umount "$out/merged"' EXIT
exec_cmd='set -eu
cp "$SOURCE"/src/holyhammer/*.sml "$SOURCE"/src/holyhammer/*.sig "$SOURCE/src/holyhammer/Holmakefile" "$HOLDIR/src/holyhammer/"
for dir in nb-test scheduler-test; do
  rm -rf "$HOLDIR/src/holyhammer/$dir"
  mkdir -p "$HOLDIR/src/holyhammer/$dir"
  cp "$SOURCE/src/holyhammer/$dir/Holmakefile" "$SOURCE/src/holyhammer/$dir/selftest.sml" "$HOLDIR/src/holyhammer/$dir/"
done
for dir in heap-breakdown heap-gc heap-phase heap-probe heap-profile heap-transfer nb-profile; do rm -rf "$HOLDIR/src/holyhammer/$dir"; done
cd "$HOLDIR"
cd "$HOLDIR/src/holyhammer/nb-test"
"$HOLDIR/bin/Holmake" selftest.uo ../holyHammer.uo
"$HOLDIR/bin/hol" --gcthreads=1 --maxheap 4096 run --holstate="$HOLDIR/bin/hol.state.min" selftest
rm -rf .hol
cd "$HOLDIR/src/holyhammer/scheduler-test"
"$HOLDIR/bin/Holmake" selftest.uo ../holyHammer.uo
"$HOLDIR/bin/hol" --gcthreads=1 --maxheap 4096 run --holstate="$HOLDIR/bin/hol.state.min" selftest
rm -rf .hol
'
SOURCE="$source" HOLDIR="$runtime" HOME=/tmp TMPDIR=/tmp LC_ALL=C TZ=UTC \
 bwrap --die-with-parent --unshare-pid --ro-bind / / --bind "$out/merged" "$runtime" \
 --bind "$out/tmp" /tmp --proc /proc --dev-bind /dev/null /dev/null \
 --dev-bind /dev/urandom /dev/urandom --chdir "$runtime" /bin/sh -c "$exec_cmd"
