#!/bin/sh
set -eu
cd /home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-lifecycle/src/holyhammer
/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-lifecycle/bin/Holmake --holdir=/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-lifecycle --holstate=/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-lifecycle/bin/hol.state --no_prereqs selftest.uo
exec /home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-lifecycle/bin/hol --gcthreads=1 --maxheap=4096 run --holstate=/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-lifecycle/bin/hol.state selftest
