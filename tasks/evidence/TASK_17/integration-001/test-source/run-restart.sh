#!/bin/sh
# Uses the real authority and mlThmData in five fresh HOL processes.
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
: "${HOLDIR:?set HOLDIR to a configured integrated HOL installation}"
: "${HHDELTA_SOURCE:?set HHDELTA_SOURCE to frozen holyhammer sources}"
: "${HHDELTA_AUTHORITY_SOURCE:?set HHDELTA_AUTHORITY_SOURCE}"
stage=$(mktemp -d "${TMPDIR:-/tmp}/hh-delta-restart.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT HUP INT TERM
cp "$HHDELTA_SOURCE"/hhLearnDelta.sig "$HHDELTA_SOURCE"/hhLearnDelta.sml \
   "$HHDELTA_SOURCE"/hhDeltaIO.sig "$HHDELTA_SOURCE"/hhDeltaIO.sml \
   "$HHDELTA_AUTHORITY_SOURCE"/hhAuthority.sig \
   "$HHDELTA_AUTHORITY_SOURCE"/hhAuthority.sml \
   "$HHDELTA_AUTHORITY_SOURCE"/hhLocalWitness.sml \
   "$HHDELTA_AUTHORITY_SOURCE"/hhGlobalObserver.sml \
   "$here"/hhPersistenceTestBridge.sml "$here"/restartSelftest.sml \
   "$here"/failedCommandSelftest.sml "$here"/callbackFailureSelftest.sml \
   "$stage/"
cat > "$stage/Holmakefile" <<MAKE
INCLUDES = $HOLDIR/src/holyhammer $HOLDIR/src/AI/machine_learning/reference
hhLocalWitness.uo: hhGlobalObserver.uo
hhAuthority.uo: hhLocalWitness.uo hhGlobalObserver.uo
hhLearnDelta.uo: hhAuthority.uo
hhPersistenceTestBridge.uo: hhLearnDelta.uo hhAuthority.uo
restartSelftest.uo: hhLearnDelta.uo hhDeltaIO.uo hhAuthority.uo \
  hhPersistenceTestBridge.uo
failedCommandSelftest.uo: hhPersistenceTestBridge.uo hhAuthority.uo
callbackFailureSelftest.uo: hhPersistenceTestBridge.uo hhAuthority.uo
MAKE
cd "$stage"
if [ -n "${HHDELTA_HOLSTATE:-}" ]; then
  "$HOLDIR/bin/Holmake" "--holstate=$HHDELTA_HOLSTATE" \
    restartSelftest.uo failedCommandSelftest.uo callbackFailureSelftest.uo
else
  "$HOLDIR/bin/Holmake" restartSelftest.uo failedCommandSelftest.uo \
    callbackFailureSelftest.uo
fi
for mode in write read changed; do
  if [ -n "${HHDELTA_HOLSTATE:-}" ]; then
    HHDELTA_RESTART_MODE="$mode" HHDELTA_RESTART_FILE="$stage/delta" \
      "$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 run \
        "--holstate=$HHDELTA_HOLSTATE" restartSelftest
  else
    HHDELTA_RESTART_MODE="$mode" HHDELTA_RESTART_FILE="$stage/delta" \
      "$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 run restartSelftest
  fi
done

if [ -n "${HHDELTA_HOLSTATE:-}" ]; then
  "$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 run \
    "--holstate=$HHDELTA_HOLSTATE" failedCommandSelftest
else
  "$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 run failedCommandSelftest
fi

if [ -n "${HHDELTA_HOLSTATE:-}" ]; then
  "$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 run \
    "--holstate=$HHDELTA_HOLSTATE" callbackFailureSelftest
else
  "$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 run callbackFailureSelftest
fi
