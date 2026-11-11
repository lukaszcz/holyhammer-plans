#!/bin/sh
set -eu
export HOLDIR="/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-lifecycle"
cd "/tmp/hh-delta-codec-test.ITlptrVo"
"$HOLDIR/bin/Holmake" "--holdir=$HOLDIR" \
  "--holstate=$HOLDIR/bin/hol.state" --no_prereqs selftest.uo
exec "$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 run \
  "--holstate=$HOLDIR/bin/hol.state" selftest
