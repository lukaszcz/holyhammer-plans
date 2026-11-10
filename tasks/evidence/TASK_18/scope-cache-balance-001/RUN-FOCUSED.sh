#!/bin/sh
set -eu
cd /tmp/hh-delta-codec-test.sP1pqPfJ
/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-lifecycle/bin/Holmake --holdir=/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-lifecycle --holstate=/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-lifecycle/bin/hol.state --no_prereqs selftest.uo
/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-lifecycle/bin/hol --gcthreads=1 --maxheap=4096 run --holstate=/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-lifecycle/bin/hol.state selftest
