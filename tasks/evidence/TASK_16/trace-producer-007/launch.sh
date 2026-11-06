#!/bin/sh
set -eu
root=/home/lukasz/work/HOL/worktrees/holyhammer
runtime="$root/.agent-files/task05-integration-002"
evidence="$root/.agent-files/tasks/evidence/TASK_16/max-current-source-004"
fixture="$root/.agent-files/tasks/evidence/TASK_16/max-current-create-001"
qual="$root/.agent-files/tasks/evidence/TASK_07/population-work-current-candidate-001/qualification"
export TASK07_PATHS="$qual/load-paths.txt"
export TASK07_THEORIES="$qual/theories.txt"
export TASK07_GOALS="$qual/goals.tsv"
export HH_ALL_IMPORT_ORDER="$evidence/import-order.txt"
export HH_ALL_BOOT_DIGEST=8ab8fa6c9c65a15849d017567ee7dbd87945eff1b288e2c73f59cbacdfa6840b
export HH_ALL_SNAPSHOT="$fixture/current-M.snapshot"
export HH_ALL_RECEIPT="$fixture/current-M.receipt"
export HH_ALL_ORACLE="$fixture/current-M.oracle"
export HH_EXPECTED_FIRST="$evidence/expected-first.tsv"
export TASK16_TRACE_CLOCK="$root/.agent-files/tasks/evidence/TASK_16/trace-producer-007/clock.so"
export HOLDIR="$runtime"
export LC_ALL=C TZ=UTC
exec bwrap --die-with-parent --unshare-pid --ro-bind / / \
  --bind /tmp/task16-trace-runtime-007 "$runtime" \
  --bind /tmp/task16-trace-tmp /tmp --proc /proc \
  --dev-bind /dev/null /dev/null --dev-bind /dev/urandom /dev/urandom \
  --chdir "$runtime/src/holyhammer/public-consumer-current" \
  /usr/bin/python3 -B "$root/.agent-files/tasks/evidence/TASK_16/trace-producer-007/pre-exec.py" \
  "$runtime/bin/hol" --gcthreads=1 --maxheap=4096 run \
  --holstate="$runtime/bin/hol.state0" cold-main
