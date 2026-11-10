#!/bin/sh
set -eu
stage=$(cat /home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-length-allocation/.agent-files/length-allocation-001/codec.stage)
cd "$stage"
"$HOLDIR/bin/Holmake" --holdir="$HOLDIR" \
  --holstate="$HOLDIR/bin/hol.state" --no_prereqs selftest.uo crc-save-selftest.uo \
  crc-restart-selftest.uo
"$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 run selftest
