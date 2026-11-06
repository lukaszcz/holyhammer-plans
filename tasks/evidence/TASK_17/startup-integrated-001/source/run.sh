#!/bin/sh
# Frozen inputs, separate plan/producer/consumer processes, one consumer sample.
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
: "${HOLDIR:?set HOLDIR}"
: "${HH17_SOURCE:?set HH17_SOURCE to reviewed holyhammer sources}"
: "${HH17_STAGE:?set HH17_STAGE to an empty task-owned directory}"
: "${HHDELTA_INPUT:?set HHDELTA_INPUT}"
: "${HHDELTA_THEORIES:?set HHDELTA_THEORIES}"
: "${HHDELTA_PATHS:?set HHDELTA_PATHS}"
: "${HH17_EXPECTED_FIRST:?set HH17_EXPECTED_FIRST}"
if [ "${HH17_PHASE:-}" = build ]; then
cp "$HH17_SOURCE"/hhLearnDelta.sig "$HH17_SOURCE"/hhLearnDelta.sml \
   "$HH17_SOURCE"/hhDeltaIO.sig "$HH17_SOURCE"/hhDeltaIO.sml \
   "$HH17_SOURCE"/hhAuthority.sig "$HH17_SOURCE"/hhAuthority.sml \
   "$HH17_SOURCE"/hhGlobalObserver.sml "$HH17_SOURCE"/hhLocalWitness.sml \
   "$here"/hhStartupBenchBridge.sml "$here"/startupSelftest.sml \
   "$here"/planSelftest.sml "$here"/base-imports.txt "$HH17_STAGE/"
cat > "$HH17_STAGE/Holmakefile" <<MAKE
INCLUDES = $HOLDIR/src/holyhammer $HOLDIR/src/AI/machine_learning/reference
hhLocalWitness.uo: hhGlobalObserver.uo
hhAuthority.uo: hhLocalWitness.uo hhGlobalObserver.uo
hhLearnDelta.uo: hhAuthority.uo
hhStartupBenchBridge.uo: hhLearnDelta.uo hhAuthority.uo
startupSelftest.uo: hhStartupBenchBridge.uo hhDeltaIO.uo hhLearnDelta.uo
MAKE
cd "$HH17_STAGE"
"$HOLDIR/bin/Holmake" startupSelftest.uo planSelftest.uo > build.log 2>&1
exit 0
fi
if [ "${HH17_PHASE:-}" != run ]; then
  echo "HH17_PHASE must be build or run" >&2
  exit 1
fi
cd "$HH17_STAGE"
export HH17_SNAPSHOT="$HH17_STAGE/snapshot"
export HH17_IMPORT_PLAN="$HH17_STAGE/import-plan.txt"
"$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 run planSelftest \
  > plan.log 2>&1
cat base-imports.txt > "$HH17_IMPORT_PLAN"
sed -n 's/^PLAN[[:space:]]//p' plan.log >> "$HH17_IMPORT_PLAN"
HH17_STARTUP_MODE=write /usr/bin/time -f 'PROCESS_WALL=%e RSS_KIB=%M' \
  "$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 run startupSelftest \
  > producer.log 2>&1
HH17_STARTUP_MODE=read /usr/bin/time -f 'PROCESS_WALL=%e RSS_KIB=%M' \
  "$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 run startupSelftest \
  > consumer.log 2>&1
