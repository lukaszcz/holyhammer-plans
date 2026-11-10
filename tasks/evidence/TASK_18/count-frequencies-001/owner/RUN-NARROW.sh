#!/bin/sh
set -eu
HOLDIR="/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-lifecycle"
export HOLDIR
cd "/tmp/hh-delta-codec-test.X6nD5yX8"
"$HOLDIR/bin/Holmake" "--holdir=$HOLDIR" "--holstate=$HOLDIR/bin/hol.state" --no_prereqs selftest.uo
"$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 run "--holstate=$HOLDIR/bin/hol.state" selftest
