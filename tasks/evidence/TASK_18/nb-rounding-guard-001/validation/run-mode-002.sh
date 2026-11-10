#!/bin/sh
set -eu
HOLDIR='/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-lifecycle'
export HOLDIR
cd '/tmp/hh-nb-rounding-witness.h73ad_z7'
"$HOLDIR/bin/Holmake" --holdir="$HOLDIR" \
  --holstate="$HOLDIR/bin/hol.state.min" --no_prereqs selftest.uo
"$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 run \
  --holstate="$HOLDIR/bin/hol.state.min" hhNB hhNBSelftest selftest
