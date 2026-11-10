#!/bin/sh
# Private projection/counter seam; the production signature stays unchanged.
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
source_dir=$(CDPATH= cd -- "$here/.." && pwd)
: "${HOLDIR:?set HOLDIR to an existing configured HOL installation}"
stage=$(mktemp -d "${TMPDIR:-/tmp}/hh-mepo-projection.XXXXXXXX")
cleanup () {
  if [ "${HH_MEPO_KEEP:-0}" = 1 ]; then
    printf 'Retained MePo stage: %s\n' "$stage"
  else
    rm -rf "$stage"
  fi
}
trap cleanup 0
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM
cp "$source_dir/hhMePo.sig" "$source_dir/hhMePo.sml" "$stage/"
cp "$here/selftest.sml" "$stage/ProjectionChecks.sml"
python3 - "$stage" "$source_dir/selftest.sml" <<'PY'
from pathlib import Path
import sys
stage = Path(sys.argv[1])
p = stage / 'hhMePo.sml'
s = p.read_text()
anchor = 'structure hhMePo :> hhMePo ='
assert s.count(anchor) == 1
s = s.replace(anchor, 'structure hhMePo =')
anchor = '    fun eligible_score (fact : cached_fact) =\n'
assert s.count(anchor) == 1
s = s.replace(anchor, '    fun eligible_score (fact : cached_fact) =\n'
    '      (test_score_misses := !test_score_misses + 1;\n')
anchor = '      then score fact else 0.0\n'
assert s.count(anchor) == 1
s = s.replace(anchor, '      then score fact else 0.0)\n')
anchor = 'fun mepo_rank\n'
assert s.count(anchor) == 1
s = s.replace(anchor, 'val test_score_misses = ref 0\n'
    'val test_unchanged_scheduled = ref 0\n\n' + anchor)
anchor = 'fun advance_generation (generation : Word8.word ref) stamps =\n'
assert s.count(anchor) == 1
s = s.replace(anchor, 'val test_generation_steps = ref 0\n\n' + anchor)
anchor = '                  val current = advance_generation generation\n'
assert s.count(anchor) == 1
s = s.replace(anchor,
    '                  val _ = test_generation_steps :=\n'
    '                    !test_generation_steps + 1\n' + anchor)
anchor = 'fun mepo_rank\n'
assert s.count(anchor) == 1
s = s.replace(anchor,
    'val test_dirty_updates = ref ([] : (int * bool) list)\n\n' + anchor)
anchor = '        val stamp = ref NONE\n'
assert s.count(anchor) == 1
s = s.replace(anchor, anchor + '        val test_changes = ref 0\n')
anchor = '           if update_status new i then let\n'
assert s.count(anchor) == 1
s = s.replace(anchor, anchor +
    '            val _ = test_changes := !test_changes + 1\n')
anchor = '           in () end else ())\n'
assert s.count(anchor) == 1
s = s.replace(anchor, '           in () end else\n'
    '             test_unchanged_scheduled := !test_unchanged_scheduled+1)\n')
anchor = '      in fn (fact : cached_fact) => List.exists\n'
assert s.count(anchor) == 1
s = s.replace(anchor,
    '        val _ = test_dirty_updates :=\n'
    '          (!test_changes, Option.isSome (!stamp)) :: !test_dirty_updates\n'
    + anchor)
p.write_text(s)
source = Path(sys.argv[2]).read_text()
start = source.index('fun mepo_has_pconst')
end = source.index('fun test_hhMePo_live_context_constructor')
entry = '''structure selftest = struct
open HolKernel boolLib aiLib testutils
fun expect label truth = (tprint label;
  if truth then OK () else die ("FAILED: " ^ label))
fun run_primary f = f ()
''' + source[start:end] + '\nend\n'
(stage / 'selftest.sml').write_text(entry)
PY
cat > "$stage/Holmakefile" <<MAKE
INCLUDES = $HOLDIR/src/holyhammer
ProjectionChecks.uo: hhMePo.uo
selftest.uo: hhMePo.uo
MAKE
(cd "$stage" && "$HOLDIR/bin/Holmake" --holdir="$HOLDIR" \
  --holstate="$HOLDIR/bin/hol.state" --no_prereqs \
  hhMePo.uo ProjectionChecks.uo selftest.uo &&
  "$HOLDIR/bin/hol" --gcthreads=1 --maxheap=2048 run \
    "--holstate=$HOLDIR/bin/hol.state" hhMePo.uo ProjectionChecks.uo &&
  "$HOLDIR/bin/hol" --gcthreads=1 --maxheap=2048 run \
    "--holstate=$HOLDIR/bin/hol.state" hhMePo.uo selftest.uo)
