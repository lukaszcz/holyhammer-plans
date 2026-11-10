#!/bin/sh
# Existing NB oracles plus a private old-vector/new-array representation seam.
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
source_dir=$(CDPATH= cd -- "$here/.." && pwd)
: "${HOLDIR:?set HOLDIR to an existing configured HOL installation}"
stage=$(mktemp -d "${TMPDIR:-/tmp}/hh-rank-allocation.XXXXXXXX")
cleanup () {
  if [ "${HH_ALLOCATION_KEEP:-0}" = 1 ]; then
    printf 'Retained NB allocation stage: %s\n' "$stage"
  else
    rm -rf "$stage"
  fi
}
trap cleanup 0
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM
cp "$source_dir/hhNB.sig" "$source_dir/hhNB.sml" "$stage/"
cp "$source_dir/hhNBSelftest.sml" "$stage/"
cp "$here/selftest.sml" "$stage/selftest.sml"
python3 - "$stage/hhNB.sml" <<'PY'
from pathlib import Path
import sys
p = Path(sys.argv[1])
s = p.read_text()
anchor = 'structure hhNB :> hhNB ='
assert s.count(anchor) == 1
p.write_text(s.replace(anchor, 'structure hhNB ='))
PY
cat > "$stage/Holmakefile" <<MAKE
INCLUDES = $HOLDIR/src/holyhammer
selftest.uo: hhNB.uo hhNBSelftest.uo
MAKE
(cd "$stage" && "$HOLDIR/bin/Holmake" --holdir="$HOLDIR" \
  --holstate="$HOLDIR/bin/hol.state" --no_prereqs hhNB.uo selftest.uo &&
  "$HOLDIR/bin/hol" --gcthreads=1 --maxheap=2048 run \
    "--holstate=$HOLDIR/bin/hol.state" hhNB.uo selftest.uo)

# The NB-only repair reuses unchanged MePo evidence explicitly.
if [ "${HH_NB_ONLY:-0}" != 1 ]; then
  HH_MEPO_KEEP=${HH_ALLOCATION_KEEP:-0} \
    sh "$source_dir/mepo-projection-test/run.sh"
fi
