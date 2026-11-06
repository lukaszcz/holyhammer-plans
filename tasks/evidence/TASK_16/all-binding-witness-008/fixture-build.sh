#!/bin/sh
set -eu
root=/home/lukasz/work/HOL/worktrees/holyhammer
runtime="$root/.agent-files/task05-integration-002"
exec bwrap --die-with-parent --unshare-pid --ro-bind / / \
  --bind /tmp/task16-interrupt-current "$runtime" \
  --bind /tmp/task16-interrupt-tmp /tmp --proc /proc \
  --dev-bind /dev/null /dev/null --dev-bind /dev/urandom /dev/urandom \
  --chdir "$runtime/src/holyhammer/all-binding-witness" /bin/sh -c '
set -eu
"$HOLDIR/bin/Holmake" AllBindingAuthority.uo selftest.uo ExpectedImports.uo
"$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 buildheap \
  --holstate="$HOLDIR/bin/hol.state" --defaultout=/tmp/all-binding.state \
  ExpectedImports.uo AllBindingAuthority.uo
'
