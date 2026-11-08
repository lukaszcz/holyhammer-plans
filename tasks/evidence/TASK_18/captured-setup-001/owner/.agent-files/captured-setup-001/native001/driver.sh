#!/bin/sh
# Source-only fixture preparation; native execution requires a root grant.
set -eu
here='/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/'\
'task18-captured-setup/.agent-files/captured-setup-001/native001/'\
'source/captured-setup-test'
native_evidence=$(CDPATH= cd -- "$here/../.." && pwd)
source_dir=$(CDPATH= cd -- "$here/.." && pwd)
: "${HOLDIR:?set HOLDIR to the approved normal005 installation}"
: "${HH_CAPTURE_BASE:?set HH_CAPTURE_BASE to retained A92 source}"
stage=$(mktemp -d "${TMPDIR:-/tmp}/hh-captured-setup.XXXXXXXX")
on_signal () {
  trap - 0 HUP INT TERM
  printf 'Interrupted; retained stage: %s\n' "$stage" >&2
  exit "$1"
}
trap 'python3 "$native_evidence/retain-stage.py" "$stage" \
  "$native_evidence/stage" && rm -rf "$stage"' 0
trap 'on_signal 129' HUP
trap 'on_signal 130' INT
trap 'on_signal 143' TERM
cp "$source_dir/hhLearnDelta.sig" "$source_dir/hhLearnDelta.sml" \
  "$source_dir/hhNBData.sig" "$source_dir/hhNBData.sml" \
  "$source_dir/hhNB.sig" "$source_dir/hhNB.sml" "$stage/"
cp "$here/selftest.sml" "$stage/"
cp "$HH_CAPTURE_BASE/hhNBData.sml" "$stage/hhNBDataReference.sml"
python3 - "$stage" <<'PYCODE'
from pathlib import Path
import sys
stage = Path(sys.argv[1])
p = stage / 'hhLearnDelta.sml'
s = p.read_text()
old = 'structure hhLearnDelta :> hhLearnDelta ='
assert s.count(old) == 1
s = s.replace(old, 'structure hhLearnDelta =')
hooks = ('val test_binding_lookups = ref 0\n'
         'val test_context_purity = ref 0\n'
         'val test_statement_forces = ref 0\n'
         'val test_feature_sorts = ref 0\n'
         'val test_sort_probe = ref (fn () => ())\n'
         'val test_capture_probe = ref (fn () => ())\n'
         'val test_output_limit = ref 134217728\n')
# Counters must precede context construction as well as the binding seam.
anchor = 'fun captured_theorem (Context {names, ...}) name ='
assert s.count(anchor) == 1
s = s.replace(anchor, hooks + anchor)
start = s.index('fun captured_theorem (Context {names, ...}) name =')
stop = s.index('fun context {environment, compatibility, schema, facts} =')
part = s[start:stop]
anchor = 'Redblackmap.peek (names, name)'
assert part.count(anchor) == 1
part = part.replace(anchor, '(test_binding_lookups := '
                    '!test_binding_lookups+1; ' + anchor + ')')
s = s[:start] + part + s[stop:]
start = s.index('fun captured_binding (ctx as Context {names,...})')
stop = s.index('fun captured_saved_document', start)
part = s[start:stop]
anchor = 'Redblackmap.peek (names,name)'
assert part.count(anchor) == 2
part = part.replace(anchor, '(test_binding_lookups := '
                    '!test_binding_lookups+1; ' + anchor + ')')
s = s[:start] + part + s[stop:]
anchor = 'val is_pure = pure (concl theorem)'
assert s.count(anchor) == 1
s = s.replace(anchor, 'val is_pure = (test_context_purity :=\n'
              '          !test_context_purity+1; pure (concl theorem))')
anchor = 'fun emit_statement () = captured_goal_text goal'
assert s.count(anchor) == 1
s = s.replace(anchor, 'fun emit_statement () = (test_statement_forces :=\n'
              '          !test_statement_forces+1; captured_goal_text goal)')
anchor = 'unique String.compare features'
assert s.count(anchor) == 2
# Only the two new seam branches are instrumented, not saved-document API.
start = s.index('fun captured_binding_info deferred')
stop = s.index('fun captured_saved_document', start)
part = s[start:stop]
fence = '  val _ = if current_context ctx andalso'
assert part.count(fence) == 1
part = part.replace(fence,
                    '  val _ = (!test_capture_probe) ()\n' + fence)
assert part.count(anchor) == 2
part = part.replace(anchor, '(test_feature_sorts := !test_feature_sorts+1; '
                    '(!test_sort_probe) (); unique String.compare features)')
anchor = 'val limit = #output captured_identity_limits'
assert part.count(anchor) == 1
part = part.replace(anchor, 'val limit = !test_output_limit')
s = s[:start] + part + s[stop:]
p.write_text(s)
for name in ['hhNBData', 'hhNBDataReference']:
    p = stage / (name + '.sml')
    s = p.read_text()
    anchor = 'structure hhNBData :> hhNBData ='
    assert s.count(anchor) == 1
    s = s.replace(anchor, 'structure ' + name + ' =')
    anchor = 'fun pure tm ='
    assert s.count(anchor) == 1
    s = s.replace(anchor, 'val test_purity_calls = ref 0\n' + anchor)
    anchor = 'fun pure tm =\n'
    s = s.replace(anchor, anchor +
                  '  (test_purity_calls := !test_purity_calls+1;\n')
    anchor = '  else true\n'
    assert s.count(anchor) == 1
    s = s.replace(anchor, '  else true)\n')
    p.write_text(s)
PYCODE
cat > "$stage/Holmakefile" <<MAKE
INCLUDES = $HOLDIR/src/holyhammer
selftest.uo: hhLearnDelta.uo hhNB.uo hhNBData.uo hhNBDataReference.uo
MAKE
cd "$stage"
"$HOLDIR/bin/Holmake" selftest.uo
"$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 run selftest
