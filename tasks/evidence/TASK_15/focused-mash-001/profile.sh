#!/bin/sh
set -eu
phase=$1
state=$2
rotation=$3
root=/home/lukasz/work/HOL/worktrees/holyhammer
runtime="$root/.agent-files/task05-integration-002"
source="$root/.agent-files/task15-current"
out="$root/.agent-files/tasks/evidence/TASK_15/focused-mash-001/runtime"
module="$root/.agent-files/tasks/evidence/TASK_09/warm-timing-descriptor-build-001/candidate/module"
method=candidate
if [ "$phase" = natural ]; then
  module="$root/.agent-files/tasks/evidence/TASK_09/warm-timing-descriptor-build-001/reference/module"
  method=natural
fi
mkdir -p "$out/upper" "$out/work" "$out/merged" "$out/tmp"
low="$root/.agent-files/task14-integration-upper-001:$root/.agent-files/task13-integration-upper-001:$root/.agent-files/task12-restore-runtime-upper-001:$root/.agent-files/task12-runtime-upper-001:$root/.agent-files/tasks/evidence/TASK_09/it-cache-integration-001/upper:$root/.agent-files/tasks/evidence/TASK_09/warm-combined-integration-run-002/upper:/tmp/task07-profile-candidate-overlay-003/upper:/tmp/task09-warm-continuation-run-002/upper:/tmp/task09-warm-integration-run-002/upper:$runtime"
mount -t overlay overlay -o "lowerdir=$low,upperdir=$out/upper,workdir=$out/work" "$out/merged"
cleanup() { status=$?; trap - EXIT; umount "$out/merged" || status=1; exit "$status"; }
trap cleanup EXIT
exec_cmd='set -eu
for file in Holmakefile hhDirectKnn.sig hhDirectKnn.sml hhMash.sig hhMash.sml hhNB.sig hhNB.sml hhMesh.sig hhMesh.sml hhMeshSelftest.sml hhSelection.sig hhSelection.sml holyHammer.sig holyHammer.sml; do
  cp "$SOURCE/src/holyhammer/$file" "$HOLDIR/src/holyhammer/$file"
done
cp "$SOURCE/src/AI/sml_inspection/smlParallel.sig" "$HOLDIR/src/AI/sml_inspection/smlParallel.sig"
cp "$SOURCE/src/AI/sml_inspection/smlParallel.sml" "$HOLDIR/src/AI/sml_inspection/smlParallel.sml"
cp "$SOURCE/src/AI/aiLib.sig" "$HOLDIR/src/AI/aiLib.sig"
cp "$SOURCE/src/AI/aiLib.sml" "$HOLDIR/src/AI/aiLib.sml"
cd "$HOLDIR/src/AI"
"$HOLDIR/bin/Holmake" aiLib.uo
cp "$SOURCE/src/AI/machine_learning/mlNearestNeighbor.sig" "$HOLDIR/src/AI/machine_learning/mlNearestNeighbor.sig"
cp "$SOURCE/src/AI/machine_learning/mlNearestNeighbor.sml" "$HOLDIR/src/AI/machine_learning/mlNearestNeighbor.sml"
cd "$HOLDIR/src/AI/machine_learning"
"$HOLDIR/bin/Holmake" mlNearestNeighbor.uo
cd "$HOLDIR/src/AI/sml_inspection"
"$HOLDIR/bin/Holmake" smlParallel.uo
mkdir -p "$HOLDIR/src/holyhammer/heap-profile/build" "$HOLDIR/src/holyhammer/heap-profile/run" "$HOLDIR/src/holyhammer/nb-profile"
cp "$ROOT/.agent-files/tasks/evidence/TASK_15/focused-mash-001/profile/src/holyhammer/nb-profile/"* "$HOLDIR/src/holyhammer/nb-profile/"
cp "$ROOT/.agent-files/tasks/evidence/TASK_15/focused-mash-001/profile/src/holyhammer/heap-profile/build/"* "$HOLDIR/src/holyhammer/heap-profile/build/"
cp "$ROOT/.agent-files/tasks/evidence/TASK_15/focused-mash-001/profile/src/holyhammer/heap-profile/run/"* "$HOLDIR/src/holyhammer/heap-profile/run/"
if [ "$TASK13_PHASE" = natural ]; then
  cd "$HOLDIR/src/holyhammer/nb-profile"
  "$HOLDIR/bin/Holmake" selftest.uo
else
  cd "$HOLDIR/src/holyhammer/heap-profile/$TASK13_PHASE"
  if [ "$TASK13_PHASE" = build ]; then
    "$HOLDIR/bin/Holmake" selftest.uo
  else
    "$HOLDIR/bin/Holmake" selftest.uo ../../holyHammer.uo
  fi
fi
if [ "$TASK13_PHASE" != build ]; then printf "TASK12_START\n"; fi
exec "$HOLDIR/bin/hol" --gcthreads=1 --maxheap 4096 run --holstate="$HOLDIR/bin/hol.state.min" selftest
'
set -- --die-with-parent --unshare-pid --ro-bind / / \
 --bind "$out/merged" "$runtime" --bind "$out/tmp" /tmp \
 --proc /proc --dev-bind /dev/null /dev/null \
 --dev-bind /dev/urandom /dev/urandom
if [ "$method" = candidate ]; then
  set -- "$@" --ro-bind "$source/src/AI/machine_learning/mlThmData.sml" "$module/mlThmData.sml" \
    --ro-bind "$source/src/AI/machine_learning/mlNearestNeighbor.sig" "$module/mlNearestNeighbor.sig" \
    --ro-bind "$source/src/AI/machine_learning/mlNearestNeighbor.sml" "$module/mlNearestNeighbor.sml"
fi
ROOT="$root" SOURCE="$source" HOLDIR="$runtime" TMPDIR=/tmp HOL4_HAMMER_DIR=/tmp/hammer \
 TASK13_PHASE="$phase" HHNB_METHOD="$method" HHNB_STATE="$state" HHNB_ROTATION="$rotation" \
 HHHEAP_OUT="/tmp/task13-state-$state" \
 HHNB_INPUT="$root/.agent-files/tasks/evidence/TASK_10/current-delta-001/observations.tsv" \
 HHNB_MODULE_ROOT="$module" \
 TASK07_PATHS="$root/.agent-files/tasks/evidence/TASK_09/warm-timing-slot-preflight-candidate-001/load-paths.txt" \
 TASK07_THEORIES="$root/.agent-files/tasks/evidence/TASK_07/population-work-current-candidate-001/qualification/theories.txt" \
 TASK07_GOALS="$root/.agent-files/tasks/evidence/TASK_07/population-work-current-candidate-001/qualification/goals.tsv" \
 LC_ALL=C TZ=UTC bwrap "$@" --chdir "$runtime" /bin/sh -c "$exec_cmd"
