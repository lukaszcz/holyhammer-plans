#!/bin/sh
set -eu
root=/home/lukasz/work/HOL/worktrees/holyhammer
runtime="$root/.agent-files/task05-integration-002"
evidence="$root/.agent-files/tasks/evidence/TASK_16/max-current-source-004"
qual="$root/.agent-files/tasks/evidence/TASK_07/population-work-current-candidate-001/qualification"
export TASK07_PATHS="$qual/load-paths.txt" TASK07_THEORIES="$qual/theories.txt"
export HH_ALL_IMPORT_ORDER="$evidence/import-order.txt"
export HH_ALL_BOOT_DIGEST=8ab8fa6c9c65a15849d017567ee7dbd87945eff1b288e2c73f59cbacdfa6840b
export HOLDIR="$runtime" LC_ALL=C TZ=UTC
exec bwrap --die-with-parent --unshare-pid --ro-bind / / \
  --bind /tmp/task16-corrected-current "$runtime" \
  --bind /tmp/task16-cold-narrow-tmp /tmp --proc /proc \
  --dev-bind /dev/null /dev/null --dev-bind /dev/urandom /dev/urandom \
  --chdir "$runtime/src/holyhammer/public-consumer-current" /bin/sh -c '
set -eu
"$HOLDIR/bin/Holmake" cold-replay-selftest.uo
"$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 run \
  --holstate="$HOLDIR/bin/hol.state0" cold-replay-selftest
'
