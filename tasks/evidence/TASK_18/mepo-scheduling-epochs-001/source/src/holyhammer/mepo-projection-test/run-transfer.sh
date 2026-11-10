#!/bin/sh
# One fixed public semantic case; no timed call or image construction.
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
source_dir=$(CDPATH= cd -- "$here/.." && pwd)
: "${HOLDIR:?set HOLDIR to the matching configured installation}"
: "${HH_TRANSFER_HOL:?set the reviewed code-only prefix launcher}"
: "${HH_TRANSFER_STATE:?set the reviewed code-only zero state}"
: "${HH_TRANSFER_ORACLE:?set the frozen candidate-mepo-E oracle}"
stage=$(mktemp -d "${TMPDIR:-/tmp}/hh-mepo-transfer.XXXXXXXX")
cleanup () {
  printf 'Retained transfer stage: %s\n' "$stage"
}
trap cleanup 0
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM
cp "$source_dir/hhMePo.sig" "$source_dir/hhMePo.sml" "$stage/"
cp "$HOLDIR/src/holyhammer/holyHammer.sig" \
  "$HOLDIR/src/holyhammer/holyHammer.sml" "$stage/"
cp "$here/transfer-selftest.sml" "$stage/selftest.sml"
python3 - "$HH_TRANSFER_ORACLE" "$stage/expected.txt" <<'PY'
from pathlib import Path
import json
import sys
names=json.loads(Path(sys.argv[1]).read_text())['rankings'][
    'transfer/right_unique_EQ']
assert len(names)==128 and all('\n' not in name for name in names)
Path(sys.argv[2]).write_text(''.join(name+'\n' for name in names))
PY
cat > "$stage/Holmakefile" <<MAKE
INCLUDES = $HOLDIR/src/holyhammer
holyHammer.uo: hhMePo.uo
selftest.uo: hhMePo.uo holyHammer.uo
MAKE
(cd "$stage" && "$HOLDIR/bin/Holmake" --holdir="$HOLDIR" \
  --holstate="$HOLDIR/bin/hol.state" --no_prereqs selftest.uo &&
  HH_TRANSFER_EXPECTED="$stage/expected.txt" "$HH_TRANSFER_HOL" \
    --gcthreads=1 --maxheap=4096 run \
    "--holstate=$HH_TRANSFER_STATE" hhMePo.uo holyHammer.uo selftest.uo)
