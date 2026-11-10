#!/bin/sh
set -eu
cd /tmp/hh-count-batch-uniform.2ot9pkzp
HOLDIR=/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-lifecycle
"$HOLDIR/bin/Holmake" --holdir="$HOLDIR" --holstate="$HOLDIR/bin/hol.state" --no_prereqs selftest.uo
"$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 run --holstate="$HOLDIR/bin/hol.state" selftest
