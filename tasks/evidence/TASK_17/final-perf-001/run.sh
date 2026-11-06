#!/bin/sh
set -eu
runtime=/tmp/task17-authority-fix-kernel
stage=/tmp/task17-final-issuer-001
export HOLDIR="$runtime" TMPDIR="$stage"
export HHDELTA_RESTART_MODE=write HHDELTA_RESTART_FILE="$stage/snapshot"
cd "$stage"
"$runtime/bin/Holmake" --holstate="$runtime/bin/hol.state" restartSelftest.uo
/usr/bin/time -f 'TASK17_ISSUER_PROCESS_MAX_RSS_KB=%M' \
  "$runtime/bin/hol" --gcthreads=1 --maxheap=4096 run \
  --holstate="$runtime/bin/hol.state" restartSelftest
sha256sum -c "$stage/inputs.before"
