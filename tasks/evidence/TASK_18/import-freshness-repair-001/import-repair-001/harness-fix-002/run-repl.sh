#!/bin/sh
# Drive the documented learning-heap launcher from a HOL selftest.
set -eu
here="/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-import-freshness/.agent-files/import-repair-001/source/repl"
: "${HOLDIR:?set HOLDIR to the matching configured HOL runtime}"
: "${HH18_REPL_HEAP:?set HH18_REPL_HEAP to the trusted learning heap}"
: "${HH18_REPL_LAUNCHER:?set HH18_REPL_LAUNCHER to learning-heap/repl.sh}"
stage="/tmp/task18-import-repair-001/repl-002"
mkdir "$stage"
retain () {
  trap - 0 HUP INT TERM
  chmod u+rwx "$stage/files" 2>/dev/null || :
  printf 'Retained public REPL test stage: %s\n' "$stage" >&2
}
: # Retain final public workflow stage.
trap 'retain; exit 129' HUP
trap 'retain; exit 130' INT
trap 'retain; exit 143' TERM
mkdir "$stage/files" "$stage/modules" "$stage/hammer" "$stage/scratch"
mkfifo "$stage/files/unread"
cat > "$stage/untrusted-repl.sh" <<'SH'
#!/bin/sh
unset HOL_LEARNING_STARTUP
exec "$HOLDIR/bin/hol" repl --noconfig --holstate="$1"
SH
chmod +x "$stage/untrusted-repl.sh"
cat > "$stage/linger.sh" <<'SH'
#!/bin/sh
exec sleep 30
SH
chmod +x "$stage/linger.sh"
cp "$here/bridge.sml" "$stage/modules/"
cp "$here/selftest.sml" "$here/redirect-test.sml" "$stage/"
cat > "$stage/Holmakefile" <<MAKE
PRE_INCLUDES = /tmp/task18-import-repair-001/modules
INCLUDES = $HOLDIR/src/holyhammer $HOLDIR/src/AI/machine_learning/reference
all: selftest.uo redirect-test.uo
MAKE
cat > "$stage/modules/Holmakefile" <<MAKE
PRE_INCLUDES = /tmp/task18-import-repair-001/modules
INCLUDES = $HOLDIR/src/holyhammer $HOLDIR/src/AI/machine_learning/reference
all: bridge.uo
MAKE
export HOL4_HAMMER_DIR="$stage/hammer"
export HOL4_SCRATCH="$stage/scratch"
(cd "$stage/modules" &&
  "$HOLDIR/bin/Holmake" --nolmbc "--holdir=$HOLDIR" --no_prereqs "--holstate=$HH18_REPL_HEAP" bridge.uo)
(cd "$stage" &&
  "$HOLDIR/bin/Holmake" --nolmbc "--holdir=$HOLDIR" --no_prereqs "--holstate=$HH18_REPL_HEAP" selftest.uo redirect-test.uo)
if [ "${HH18_SKIP_REDIRECT_TEST:-0}" != 1 ] &&
  ! (cd "$stage" && HH18_REPL_TEST_DIR=$stage \
  "$HOLDIR/bin/hol" --gcthreads=1 run "--holstate=$HH18_REPL_HEAP" redirect-test)
then
  retain
  exit 1
fi
if ! (cd "$stage" &&
  HH18_REPL_TEST_DIR=$stage HH18_REPL_MODULES="$stage/modules" \
    "$HOLDIR/bin/hol" --gcthreads=1 run "--holstate=$HH18_REPL_HEAP" selftest)
then
  retain
  exit 1
fi
