#!/bin/sh
set -eu
root=/home/lukasz/work/HOL/worktrees/holyhammer
runtime="$root/.agent-files/task05-integration-002"
evidence="$root/.agent-files/tasks/evidence/TASK_16/public-consumer-current-008"
if [ -e /tmp/task16-corrected-current ] || [ -e /tmp/task16-corrected-tmp ]; then
  printf '%s\n' 'refusing to overwrite phase runtime' >&2
  exit 1
fi
cp -a --reflink=auto /tmp/task16-max-source2-current /tmp/task16-corrected-current
cp -a --reflink=auto /tmp/task16-max-source2-tmp /tmp/task16-corrected-tmp
cp "$evidence/stage/"*.sml /tmp/task16-corrected-current/src/holyhammer/public-consumer-current/
cp "$evidence/stage/Holmakefile" /tmp/task16-corrected-current/src/holyhammer/public-consumer-current/
exec env -i PATH=/usr/bin:/bin LANG=C LC_ALL=C TZ=UTC HOLDIR="$runtime" \
  bwrap --die-with-parent --unshare-pid --ro-bind / / \
  --bind /tmp/task16-corrected-current "$runtime" --bind /tmp/task16-corrected-tmp /tmp \
  --proc /proc --dev-bind /dev/null /dev/null --dev-bind /dev/urandom /dev/urandom \
  --chdir "$runtime/src/holyhammer/public-consumer-current" /bin/sh -c '
set -eu
"$HOLDIR/bin/Holmake" selftest.uo consumer-main.uo
"$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 run --holstate=/tmp/max-current.state selftest
'
