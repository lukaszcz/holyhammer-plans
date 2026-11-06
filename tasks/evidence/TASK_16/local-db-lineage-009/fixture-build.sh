#!/bin/sh
set -eu
root=/home/lukasz/work/HOL/worktrees/holyhammer
runtime="$root/.agent-files/task05-integration-002"
export HOLDIR="$runtime"
exec bwrap --die-with-parent --unshare-pid --ro-bind / / \
 --bind /tmp/task16-local-weak-current "$runtime" \
 --bind /tmp/task16-local-weak-tmp /tmp --proc /proc \
 --dev-bind /dev/null /dev/null --dev-bind /dev/urandom /dev/urandom \
 --chdir "$runtime/src/holyhammer/local-db-lineage" /bin/sh -c '
set -eu
"$HOLDIR/bin/Holmake" LocalWitness.uo LocalReplBridge.uo LocalEvidence.uo ExpectedImports.uo selftest.uo
"$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 buildheap \
  --holstate="$HOLDIR/bin/hol.state" --defaultout=/tmp/local-db.state \
  LocalWitness.uo LocalReplBridge.uo LocalEvidence.uo ExpectedImports.uo
'
