#!/bin/sh
# Independent maximum legal states, each in a separate process.
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
: "${HOLDIR:?set HOLDIR}"
: "${HH17_SOURCE:?set HH17_SOURCE to reviewed holyhammer sources}"
: "${HH17_STAGE:?set HH17_STAGE to an empty task-owned directory}"
cp "$HH17_SOURCE"/hhLearnDelta.sig "$HH17_SOURCE"/hhLearnDelta.sml \
   "$HH17_SOURCE"/hhDeltaIO.sig "$HH17_SOURCE"/hhDeltaIO.sml \
   "$HH17_SOURCE"/delta-integration-test/hhAuthority.sig \
   "$HH17_SOURCE"/delta-integration-test/hhAuthority.sml \
   "$here"/boundarySelftest.sml "$HH17_STAGE/"
cat > "$HH17_STAGE/Holmakefile" <<MAKE
INCLUDES = $HOLDIR/src/holyhammer $HOLDIR/src/AI/machine_learning/reference
hhLearnDelta.uo: hhAuthority.uo
boundarySelftest.uo: hhLearnDelta.uo hhDeltaIO.uo hhAuthority.uo
MAKE
cd "$HH17_STAGE"
"$HOLDIR/bin/Holmake" boundarySelftest.uo > build.log 2>&1
for boundary in ${HH17_BOUNDARIES:-incidence payload}; do
  HH17_BOUNDARY="$boundary" \
    HH17_BOUNDARY_FILE="$HH17_STAGE/$boundary.snapshot" \
    /usr/bin/time -f 'PROCESS_WALL=%e RSS_KIB=%M' \
      "$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 run boundarySelftest \
      > "$boundary.log" 2>&1
done
