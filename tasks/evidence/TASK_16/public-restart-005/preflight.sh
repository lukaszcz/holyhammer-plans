#!/bin/sh
set -eu
root=/home/lukasz/work/HOL/worktrees/holyhammer
runtime="$root/.agent-files/task05-integration-002"
exec bwrap --die-with-parent --unshare-pid --ro-bind / / \
  --bind /tmp/task16-public-current "$runtime" \
  --bind /tmp/task16-public-current-tmp /tmp --proc /proc \
  --dev-bind /dev/null /dev/null --dev-bind /dev/urandom /dev/urandom \
  --chdir "$runtime/src/holyhammer/public-restart-prototype" /bin/sh -c '
set -eu
"$HOLDIR/bin/Holmake" PublicPreflight.uo
"$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 buildheap \
  --holstate="$HOLDIR/bin/hol.state" --defaultout=/tmp/public-preflight.state \
  PublicPreflight.uo
'
