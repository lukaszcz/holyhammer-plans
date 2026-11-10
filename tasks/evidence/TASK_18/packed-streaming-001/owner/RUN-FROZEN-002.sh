#!/bin/sh
set -eu
stage="/tmp/hh-delta-codec-test.6JVeeahM"
HOLDIR="/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-lifecycle"
export HOLDIR
cd "$stage"
"$HOLDIR/bin/Holmake" "--holdir=$HOLDIR" \
  "--holstate=$HOLDIR/bin/hol.state" --no_prereqs \
  selftest.uo crc-save-selftest.uo crc-restart-selftest.uo
# One small provider/compact-owner child, before any large selftest globals.
set +e
HH_CRC_CHILD="$stage/crc-provider.state" "$HOLDIR/bin/hol" \
  --gcthreads=1 --maxheap=1024 run \
  "--holstate=$HOLDIR/bin/hol.state" crc-save-selftest \
  > "$stage/crc-save.log" 2>&1
crc_status=$?
printf '%s\n' "$crc_status" > "$stage/crc-save.exit"
set -e
if [ "$crc_status" -ne 0 ]; then
  cat "$stage/crc-save.log" >&2
  exit "$crc_status"
fi
set +e
HH_CRC_CHILD="$stage/crc-provider.state" "$HOLDIR/bin/hol" \
  --gcthreads=1 --maxheap=1024 run \
  --holstate="$stage/crc-provider.state" crc-restart-selftest \
  > "$stage/crc-restart.log" 2>&1
crc_status=$?
printf '%s\n' "$crc_status" > "$stage/crc-restart.exit"
set -e
if [ "$crc_status" -ne 0 ]; then
  cat "$stage/crc-restart.log" >&2
  exit "$crc_status"
fi
"$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 run \
  "--holstate=$HOLDIR/bin/hol.state" selftest
