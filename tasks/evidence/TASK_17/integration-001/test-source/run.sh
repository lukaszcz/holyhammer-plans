#!/bin/sh
# The fixture authority is test-only; the filesystem, codec and NB are real.
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
: "${HOLDIR:?set HOLDIR to a configured HOL installation}"
: "${HHDELTA_SOURCE:?set HHDELTA_SOURCE to frozen holyhammer sources}"
stage=$(mktemp -d "${TMPDIR:-/tmp}/hh-delta-integration.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT HUP INT TERM
cp "$HHDELTA_SOURCE"/hhLearnDelta.sig "$HHDELTA_SOURCE"/hhLearnDelta.sml \
   "$HHDELTA_SOURCE"/hhDeltaIO.sig "$HHDELTA_SOURCE"/hhDeltaIO.sml \
   "$HHDELTA_SOURCE"/hhNBData.sig "$HHDELTA_SOURCE"/hhNBData.sml \
   "$HHDELTA_SOURCE"/hhNB.sig "$HHDELTA_SOURCE"/hhNB.sml "$stage/"
cp "$here"/hhAuthority.sig "$here"/hhAuthority.sml "$here"/selftest.sml \
   "$stage/"
cat > "$stage/Holmakefile" <<MAKE
INCLUDES = $HOLDIR/src/holyhammer $HOLDIR/src/AI/machine_learning/reference
hhLearnDelta.uo: hhAuthority.uo
hhNBData.uo: hhLearnDelta.uo hhNB.uo
selftest.uo: hhLearnDelta.uo hhDeltaIO.uo hhNB.uo hhNBData.uo hhAuthority.uo
MAKE
mkdir "$stage/files"
cd "$stage"
if [ -n "${HHDELTA_HOLSTATE:-}" ]; then
  "$HOLDIR/bin/Holmake" "--holstate=$HHDELTA_HOLSTATE" selftest.uo
else
  "$HOLDIR/bin/Holmake" selftest.uo
fi
if [ -n "${HHDELTA_HOLSTATE:-}" ]; then
  HHDELTA_INTEGRATION_TMP="$stage/files" "$HOLDIR/bin/hol" \
    --gcthreads=1 --maxheap=4096 run "--holstate=$HHDELTA_HOLSTATE" selftest
else
  HHDELTA_INTEGRATION_TMP="$stage/files" "$HOLDIR/bin/hol" \
    --gcthreads=1 --maxheap=4096 run selftest
fi
