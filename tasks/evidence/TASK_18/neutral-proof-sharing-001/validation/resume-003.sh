#!/bin/sh
set -eu
HOLDIR='/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-lifecycle'
export HOLDIR
stage='/tmp/hh-delta-codec-test.i4dqgMz6'
cd "$stage"
set +e
HH_CRC_CHILD="$stage/crc-provider.state" "$HOLDIR/bin/hol" \
  --gcthreads=1 --maxheap=1024 run \
  --holstate="$stage/crc-provider.state" crc-restart-selftest \
  > "$stage/crc-restart-003.log" 2>&1
run_code=$?
printf '%s\n' "$run_code" > "$stage/crc-restart-003.exit"
set -e
cat "$stage/crc-restart-003.log"
if [ "$run_code" -ne 0 ]; then exit "$run_code"; fi
"$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 run \
  --holstate="$HOLDIR/bin/hol.state" selftest
