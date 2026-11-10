#!/bin/sh
set -eu
export HOLDIR=/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-lifecycle
cd /tmp/hh-delta-codec-test.Ft65cJ5t
printf '%s\n' "$$" > /home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-count-cell-hints/.agent-files/count-cell-hints-002/STARTED
set +e
timeout 300 sh -c '
"$HOLDIR/bin/Holmake" --holdir="$HOLDIR" --holstate="$HOLDIR/bin/hol.state" --no_prereqs selftest.uo crc-save-selftest.uo crc-restart-selftest.uo || exit $?
set +e
HH_CRC_CHILD="$PWD/crc-provider.state" "$HOLDIR/bin/hol" --gcthreads=1 --maxheap=1024 run crc-save-selftest > crc-save.log 2>&1
s=$?; printf "%s\n" "$s" > crc-save.exit; [ "$s" -eq 0 ] || exit "$s"
HH_CRC_CHILD="$PWD/crc-provider.state" "$HOLDIR/bin/hol" --gcthreads=1 --maxheap=1024 run --holstate="$PWD/crc-provider.state" crc-restart-selftest > crc-restart.log 2>&1
s=$?; printf "%s\n" "$s" > crc-restart.exit; [ "$s" -eq 0 ] || exit "$s"
"$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 run selftest
' > /home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-count-cell-hints/.agent-files/count-cell-hints-002/raw.log 2>&1
s=$?
printf '%s\n' "$s" > /home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-count-cell-hints/.agent-files/count-cell-hints-002/primitive.exit
exit "$s"
