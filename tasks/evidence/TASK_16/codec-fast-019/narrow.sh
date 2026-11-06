#!/bin/sh
set -eu
root=/home/lukasz/work/HOL/worktrees/holyhammer
runtime="$root/.agent-files/task05-integration-002"
export HOLDIR="$runtime" HH16_PATH=/tmp/learned.snapshot LC_ALL=C TZ=UTC
exec bwrap --die-with-parent --unshare-pid --ro-bind / / \
  --bind /tmp/task16-fast-current "$runtime" --bind /tmp/task16-fast-tmp /tmp \
  --proc /proc --dev-bind /dev/null /dev/null --dev-bind /dev/urandom /dev/urandom \
  --chdir "$runtime/src/holyhammer/codec-fast-test" /bin/sh -c '
set -eu
"$HOLDIR/bin/Holmake" selftest.uo
"$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 run --holstate="$HOLDIR/bin/hol.state" selftest
'
