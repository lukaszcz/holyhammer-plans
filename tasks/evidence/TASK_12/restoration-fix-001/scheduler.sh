#!/bin/sh
set -eu
root=/home/lukasz/work/HOL/worktrees/holyhammer
runtime="$root/.agent-files/task05-integration-002"
source="$root/.agent-files/task12-restore-fix"
out="$source/.restore-check/runtime"
mkdir -p "$out/upper" "$out/work" "$out/merged" "$out/tmp"
low="$root/.agent-files/task12-runtime-upper-001:$root/.agent-files/tasks/evidence/TASK_09/it-cache-integration-001/upper:$root/.agent-files/tasks/evidence/TASK_09/warm-combined-integration-run-002/upper:/tmp/task07-profile-candidate-overlay-003/upper:/tmp/task09-warm-continuation-run-002/upper:/tmp/task09-warm-integration-run-002/upper:$runtime"
mount -t overlay overlay -o "lowerdir=$low,upperdir=$out/upper,workdir=$out/work" "$out/merged"
trap 'umount "$out/merged"' EXIT
exec_cmd='set -eu
copy_changed () {
  if ! cmp -s "$1" "$2"; then cp "$1" "$2"; fi
}
for file in Context.sig Context.sml FinalContext-sig.sml; do
  copy_changed "$SOURCE/src/prekernel/$file" "$HOLDIR/src/prekernel/$file"
done
for file in Holmakefile README-delta.md hhLearnDelta.sig hhLearnDelta.sml hhNBData.sig hhNBData.sml holyHammer.sig holyHammer.sml; do
  copy_changed "$SOURCE/src/holyhammer/$file" "$HOLDIR/src/holyhammer/$file"
done
mkdir -p "$HOLDIR/src/holyhammer/nb-test"
copy_changed "$SOURCE/src/holyhammer/nb-test/Holmakefile" "$HOLDIR/src/holyhammer/nb-test/Holmakefile"
copy_changed "$SOURCE/src/holyhammer/nb-test/selftest.sml" "$HOLDIR/src/holyhammer/nb-test/selftest.sml"
cd "$HOLDIR/src/holyhammer"
rm -f scheduler-selftest.log
"$HOLDIR/bin/Holmake" HOLSELFTESTLEVEL=1 scheduler-selftest.log

'
SOURCE="$source" HOLDIR="$runtime" TMPDIR=/tmp LC_ALL=C TZ=UTC \
 bwrap --die-with-parent --unshare-pid --ro-bind / / --bind "$out/merged" "$runtime" \
 --bind "$out/tmp" /tmp --proc /proc --dev-bind /dev/null /dev/null \
 --dev-bind /dev/urandom /dev/urandom --chdir "$runtime" /bin/sh -c "$exec_cmd"
