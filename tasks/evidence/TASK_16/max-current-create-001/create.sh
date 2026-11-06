#!/bin/sh
set -eu
root=/home/lukasz/work/HOL/worktrees/holyhammer
runtime="$root/.agent-files/task05-integration-002"
evidence="$root/.agent-files/tasks/evidence/TASK_16/max-current-source-004"
qual="$root/.agent-files/tasks/evidence/TASK_07/population-work-current-candidate-001/qualification"
export TASK07_PATHS="$qual/load-paths.txt"
export TASK07_THEORIES="$qual/theories.txt"
export TASK07_GOALS="$qual/goals.tsv"
export HH_ALL_IMPORT_ORDER="$evidence/import-order.txt"
export HH_ALL_OBSERVATIONS="$root/.agent-files/tasks/evidence/TASK_10/current-delta-001/observations.tsv"
export HH_ALL_BUILD_MODE=create
export HH_ALL_BOOT_DIGEST=8ab8fa6c9c65a15849d017567ee7dbd87945eff1b288e2c73f59cbacdfa6840b
export HH_ALL_SNAPSHOT=/tmp/current-M.snapshot
export HH_ALL_RECEIPT=/tmp/current-M.receipt
export HH_ALL_ORACLE=/tmp/current-M.oracle
export HOLDIR="$runtime"
exec bwrap --die-with-parent --unshare-pid --ro-bind / / \
  --bind /tmp/task16-max-source2-current "$runtime" \
  --bind /tmp/task16-max-source2-tmp /tmp --proc /proc \
  --dev-bind /dev/null /dev/null --dev-bind /dev/urandom /dev/urandom \
  --chdir "$runtime/src/holyhammer/max-current-source" \
  "$runtime/bin/hol" --gcthreads=1 --maxheap=4096 run \
  --holstate=/tmp/max-current.state source-selftest
