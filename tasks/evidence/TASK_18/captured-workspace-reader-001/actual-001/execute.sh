#!/bin/sh
set -eu
export HOLDIR=/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-lifecycle
cd /tmp/hh-captured-setup.zeEk2Kso
printf '%s\n' "$$" > /home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-captured-workspace-reader/.agent-files/captured-workspace-reader-001/STARTED
set +e
timeout 180 sh -c '
"$HOLDIR/bin/Holmake" --holdir="$HOLDIR" --holstate="$HOLDIR/bin/hol.state" --no_prereqs selftest.uo || exit $?
"$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 run selftest
' > /home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-captured-workspace-reader/.agent-files/captured-workspace-reader-001/raw.log 2>&1
s=$?
printf '%s\n' "$s" > /home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-captured-workspace-reader/.agent-files/captured-workspace-reader-001/primitive.exit
exit "$s"
