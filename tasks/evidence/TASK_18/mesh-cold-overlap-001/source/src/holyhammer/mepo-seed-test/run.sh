#!/bin/sh
# Compare private seeded setup with the original standalone MePo path.
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
source_dir=$(CDPATH= cd -- "$here/.." && pwd)
: "${HOLDIR:?set HOLDIR to a configured HOL installation}"
stage=$(mktemp -d "${TMPDIR:-/tmp}/hh-mepo-seed.XXXXXXXX")
on_signal () {
  trap - 0 HUP INT TERM
  printf 'Interrupted; retained stage: %s\n' "$stage" >&2
  exit "$1"
}
trap 'rm -rf "$stage"' 0
trap 'on_signal 129' HUP
trap 'on_signal 130' INT
trap 'on_signal 143' TERM
for module in holyHammer hhLearnDelta hhNBData hhNB hhMePo \
  hhReadinessMetrics; do
  cp "$source_dir/$module.sig" "$source_dir/$module.sml" "$stage/"
done
cp "$here/selftest.sml" "$stage/"
python3 - "$stage/holyHammer.sml" <<'PYCODE'
from pathlib import Path
import sys
p = Path(sys.argv[1])
s = p.read_text()
anchor = 'structure holyHammer :> holyHammer ='
assert s.count(anchor) == 1
s = s.replace(anchor, 'structure holyHammer =')
anchor = 'hhStature.create_statures_from_inventory snapshot'
assert s.count(anchor) == 2
s = s.replace(anchor, 'test_create_statures snapshot')
anchor = 'hhMePo.make_context'
assert s.count(anchor) == 1
s = s.replace(anchor, 'test_make_mepo')
anchor = 'hhDirectKnn.capture_checked ()'
assert s.count(anchor) == 2
s = s.replace(anchor, 'test_direct_capture ()')
anchor = 'case smlParallel.try_fork_join\n'
assert s.count(anchor) == 1
s = s.replace(anchor, 'case test_mepo_fork\n')
anchor = 'val ERR = mk_HOL_ERR "holyHammer"'
hooks = '''val test_deny_fork = ref false
fun test_mepo_fork worker caller =
  if !test_deny_fork then smlParallel.NotStarted (Fail "fixture fork denied")
  else smlParallel.try_fork_join worker caller
val test_inventories = ref 0
val test_statures = ref 0
val test_typed_builds = ref 0
val test_seed_reuses = ref 0
val test_direct_captures = ref 0
val test_use_seed = ref true
val test_typed_probe = ref (fn () => ())
fun test_reset_seed_counts () =
  (test_inventories := 0; test_statures := 0; test_typed_builds := 0;
   test_seed_reuses := 0; test_direct_captures := 0)
fun test_create_statures snapshot args =
  (test_statures := !test_statures+1;
   hhStature.create_statures_from_inventory snapshot args)
fun test_make_mepo args =
  (test_typed_builds := !test_typed_builds+1; (!test_typed_probe) ();
   hhMePo.make_context args)
fun test_direct_capture () =
  (test_direct_captures := !test_direct_captures+1;
   hhDirectKnn.capture_checked ())
'''
assert s.count(anchor) == 1
s = s.replace(anchor, hooks + anchor)
anchor = 'fun public_inventory snapshot current =\n  let\n'
assert s.count(anchor) == 1
s = s.replace(anchor, anchor +
              '    val _ = test_inventories := !test_inventories+1\n')
anchor = '(#database captured,#statures captured)'
assert s.count(anchor) == 1
s = s.replace(anchor, '(test_seed_reuses := !test_seed_reuses+1;\n'
              '                  ' + anchor + ')')
anchor = 'SOME value => mepo_view_with (SOME (#inventory value))'
assert s.count(anchor) == 1
s = s.replace(anchor, 'SOME value => mepo_view_with\n'
              '          (if !test_use_seed then SOME (#inventory value)\n'
              '           else NONE)')
p.write_text(s)
PYCODE
cat > "$stage/Holmakefile" <<MAKE
INCLUDES = $HOLDIR/src/holyhammer
selftest.uo: hhReadinessMetrics.uo hhMePo.uo holyHammer.uo \
  hhLearnDelta.uo hhNBData.uo hhNB.uo
hhMePo.uo holyHammer.uo: hhReadinessMetrics.uo
MAKE
cd "$stage"
"$HOLDIR/bin/Holmake" --holdir="$HOLDIR" \
  --holstate="$HOLDIR/bin/hol.state" --no_prereqs selftest.uo
"$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 run \
  --holstate="$HOLDIR/bin/hol.state" selftest
