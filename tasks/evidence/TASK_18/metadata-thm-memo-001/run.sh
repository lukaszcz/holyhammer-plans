#!/bin/sh
# Compare captured setup with the frozen original preparation.
set -eu
here=/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-metadata-thm-memo/src/holyhammer/captured-setup-test
source_dir=$(CDPATH= cd -- "$here/.." && pwd)
: "${HOLDIR:?set HOLDIR to a configured HOL installation}"
stage=$(mktemp -d "${TMPDIR:-/tmp}/hh-captured-setup.XXXXXXXX")
on_signal () {
  trap - 0 HUP INT TERM
  printf 'Interrupted; retained stage: %s\n' "$stage" >&2
  exit "$1"
}
trap 'printf "Retained stage: %s\n" "$stage"' 0
trap 'on_signal 129' HUP
trap 'on_signal 130' INT
trap 'on_signal 143' TERM
cp "$source_dir/hhLearnDelta.sig" "$source_dir/hhLearnDelta.sml" \
  "$source_dir/hhNBData.sig" "$source_dir/hhNBData.sml" \
  "$source_dir/hhNB.sig" "$source_dir/hhNB.sml" "$stage/"
cp "$source_dir/../AI/machine_learning/mlFeature.sig" \
  "$stage/CapturedSetupFeature.sig"
cp "$source_dir/../AI/machine_learning/mlFeature.sml" \
  "$stage/CapturedSetupFeature.sml"
cp "$source_dir/delta-codec-test/hhAuthority.sig" \
  "$stage/CapturedSetupAuthority.sig"
cp "$source_dir/delta-codec-test/hhAuthority.sml" \
  "$stage/CapturedSetupAuthority.sml"
cp "$here/selftest.sml" "$stage/"
cp "$here/reference/hhNBData.sml" "$stage/hhNBDataReference.sml"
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
# Count actual statement render requests, including the owned matcher path.
start = s.index('        fun emit_statement () = case !memo of')
stop = s.index('        val statement = Susp.delay emit_statement', start)
part = s[start:stop]
for anchor in ['render goal', 'captured_goal_text goal']:
    assert part.count(anchor) == 1
    part = part.replace(anchor, '(test_statement_forces :=\n'
        '                  !test_statement_forces+1; ' + anchor + ')')
s = s[:start] + part + s[stop:]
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
# Observe explicit checked rendering, Text-proof demand and actual owner
# workspace balance without changing product identity/ownership semantics.
anchor = 'fun identity_text (TextIdentity value) = value'
assert s.count(anchor) == 1
s = s.replace(anchor,
    'val test_checked_renders = ref 0\n' +
    'val test_text_view_calls = ref 0\n' +
    'val test_workspace_read = ref (fn () => 0)\n' + anchor)
anchor = ('| identity_text '
          '(CheckedIdentity(IdentityOwner {text,...},i)) = text i')
assert s.count(anchor) == 1
s = s.replace(anchor, '| identity_text '
    '(CheckedIdentity(IdentityOwner {text,...},i)) =\n'
    '      (test_checked_renders := !test_checked_renders+1; text i)')
for function in ['view_binding', 'view_saved_document']:
    start = s.index('fun ' + function + ' ')
    stop = (s.index('\nfun view_saved_document', start)
            if function == 'view_binding'
            else s.index('\nstructure Codec', start))
    part = s[start:stop]
    anchor = 'TextIdentity _=>NONE'
    assert part.count(anchor) == 1
    part = part.replace(anchor, 'TextIdentity _=>\n'
        '      (test_text_view_calls := !test_text_view_calls+1; NONE)')
    s = s[:start] + part + s[stop:]
# The published owner now has an independent sealed scalar quota. Observe
# that exact authority rather than retaining the dead decoder meter.
anchor = '  in {seal=seal,reserve=reserve,release=release} end'
assert s.count(anchor) == 1
s = s.replace(anchor,
    '  in {seal=seal,reserve=reserve,release=release,\n'
    '      test_read=fn()=>Lock.synchronized lock (fn()=>\n'
    '        case !occupancy of SOME(used,_)=>used | NONE=>\n'
    '          raise CodecFailure (Internal \"unsealed checked workspace\"))} end')
anchor = '    val owner=IdentityOwner {context=ctx,token=scope,'
assert s.count(anchor) == 1
s = s.replace(anchor,
    '    val _ = test_workspace_read := #test_read workspace\n' + anchor)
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
    if name == 'hhNBData':
        anchor = 'fun metadata_fetch thy name = total (DB.fetch thy) name'
        assert s.count(anchor) == 1
        s = s.replace(anchor,
            'val test_metadata_fetch_probe = ref '
            '(fn (_ : string * string) => ())\n' +
            'val test_metadata_fresh_probe = ref (fn (_ : thm) => ())\n' +
            'fun metadata_fetch thy name =\n'
            '  ((!test_metadata_fetch_probe) (thy,name);\n'
            '   total (DB.fetch thy) name)')
        anchor = '| SOME theorem => if uptodate_thm theorem'
        assert s.count(anchor) == 1
        s = s.replace(anchor,
            '| SOME theorem => if '
            '((!test_metadata_fresh_probe) theorem;uptodate_thm theorem)')
        anchor = 'val ERR = mk_HOL_ERR "hhNBData"'
        assert s.count(anchor) == 1
        s = s.replace(anchor, anchor +
            '\nval test_probe = ref (fn (_ : string) => ())' +
            '\nval test_attachment_probe = ref '
            '(fn (_ : string * bool) => ())' +
            '\nval test_attachment_extra = ref 0')
        anchor = 'val bytes=131072+320*d+192*o1+384*p+2048*heights'
        assert s.count(anchor) == 1
        s = s.replace(anchor, anchor +
            '+IntInf.fromInt (!test_attachment_extra)')
        start = s.index('  fun current (AttachmentReceipt')
        stop = s.index('  val _ = current receipt', start)
        part = s[start:stop]
        anchor = '    if PolyML.pointerEq(library,owner)'
        assert part.count(anchor) == 1
        part = part.replace(anchor,
            '    ((!test_attachment_probe) ("current",false);\n' + anchor)
        part = part.rstrip() + ')\n'
        s = s[:start] + part + s[stop:]
        for function, following in [('fact', '  fun document key ='),
                                    ('document', '  val ids=')]:
            start = s.index('  fun ' + function + ' key =')
            stop = s.index(following, start+4)
            part = s[start:stop]
            anchor = 'key = case'
            assert part.count(anchor) == 1
            part = part.replace(anchor, 'key = let\n'
                '    val _ = (!test_attachment_probe) ("' + function + '",\n'
                '      Option.isSome (hhLearnDelta.identity_literal key))\n'
                '  in case')
            part = part.rstrip() + ' end\n'
            s = s[:start] + part + s[stop:]
        anchor = 'fun candidates sources = map'
        assert s.count(anchor) == 1
        s = s.replace(anchor,
            'fun candidates sources = ((!test_probe) "purity"; map')
        anchor = ': hhNB.indexed_candidate) sources'
        assert s.count(anchor) == 1
        s = s.replace(anchor, anchor + ')')
        anchor = 'fun metadata sources candidates = let'
        assert s.count(anchor) == 1
        s = s.replace(anchor, anchor +
            '\n      val _ = (!test_probe) "metadata"')
        anchor = 'val emit_document = #document binding fs'
        assert s.count(anchor) == 1
        s = s.replace(anchor, 'val emit_document =\n'
            '        ((!test_probe) "document"; #document binding fs)')
        anchor = 'val fs = mlFeature.sfea_of_goal true (dest_thm th)'
        assert s.count(anchor) == 1
        s = s.replace(anchor, 'val fs = ((!test_probe) "feature";\n'
            '        mlFeature.sfea_of_goal true (dest_thm th))')
        anchor = '(mlFeature.sfea_strings_of_goal_in environment true) goal'
        assert s.count(anchor) == 1
        s = s.replace(anchor, '(fn goal => ((!test_probe) "feature";\n'
            '              mlFeature.sfea_strings_of_goal_in\n'
            '                environment true goal)) goal')
        anchor = 'in FeatureResult {prefix=prefix,failure=failure,'
        assert s.count(anchor) == 1
        s = s.replace(anchor,
            'in (!test_probe) "worker-finish"; FeatureResult\n'
            '    {prefix=prefix,failure=failure,')
        anchor = 'fun decode () = hhLearnDelta.decode_snapshot\n'
        assert s.count(anchor) == 1
        s = s.replace(anchor, 'fun decode () =\n'
            '      ((!test_probe) "decode"; hhLearnDelta.decode_snapshot\n')
        anchor = '{context=context,authority=Exn.release authority} bytes'
        assert s.count(anchor) == 1
        s = s.replace(anchor, anchor + ')')
        anchor = ('      val _ = check ()\n'
                  '      val (FeatureResult '
                  '{prefix,failure,numeric},decoded) =')
        assert s.count(anchor) == 1
        s = s.replace(anchor,
            '      val _ = (!test_probe) "fork"\n' + anchor)
        anchor = '      val remaining = ref prefix'
        assert s.count(anchor) == 1
        s = s.replace(anchor,
            '      val _ = (!test_probe) "joined"\n' + anchor)
    p.write_text(s)
p = stage / 'hhNB.sml'
s = p.read_text()
anchor = 'val ERR = mk_HOL_ERR "hhNB"'
assert s.count(anchor) == 1
s = s.replace(anchor, anchor +
    '\nval test_compile_probe = ref (fn () => ())')
anchor = 'fun compile_indexed_core_bounded limit'
start = s.index(anchor)
point = s.index('  let\n', start) + len('  let\n')
s = s[:point] + '    val _ = (!test_compile_probe) ()\n' + s[point:]
# Expose only this fixture's existing/private numeric diagnostics.
s = s.replace('structure hhNB :> hhNB =', 'structure hhNB =')
p.write_text(s)
# The test process selected an old mlFeature binding. Use a distinct name
# to exercise this exact implementation without changing loader/cache state.
for suffix in ['sig', 'sml']:
    p = stage / ('CapturedSetupFeature.' + suffix)
    original = p.read_text()
    if suffix == 'sig':
        before = 'signature mlFeature ='
        after = 'signature CapturedSetupFeature ='
    else:
        before = 'structure mlFeature :> mlFeature ='
        after = ('structure CapturedSetupFeature :> '
                 'CapturedSetupFeature =')
    assert original.count(before) == 1
    renamed = original.replace(before, after)
    assert renamed.replace(after, before) == original
    p.write_text(renamed)
import re
for name in ['hhNBData', 'hhNBDataReference', 'selftest']:
    p = stage / (name + '.sml')
    original = p.read_text()
    # Calls/values have trailing whitespace; quoted schema descriptors have
    # '/' and remain byte-exact. This is solely a lexical module qualifier.
    renamed = re.sub(r'\bmlFeature\.(\w+)(?=\s)',
                     r'CapturedSetupFeature.\1', original)
    assert renamed != original
    assert renamed.replace('CapturedSetupFeature.', 'mlFeature.') == original
    p.write_text(renamed)
# Portable authority is the byte-exact existing sibling codec fixture,
# privately named so an earlier production binding cannot select it away.
for suffix in ['sig', 'sml']:
    p = stage / ('CapturedSetupAuthority.' + suffix)
    original = p.read_text()
    if suffix == 'sig':
        before = 'signature hhAuthority ='
        after = 'signature CapturedSetupAuthority ='
    else:
        before = 'structure hhAuthority :> hhAuthority ='
        after = ('structure CapturedSetupAuthority :> '
                 'CapturedSetupAuthority =')
    assert original.count(before) == 1
    changed = original.replace(before, after)
    assert changed.replace(after, before) == original
    p.write_text(changed)
for name in ['hhLearnDelta.sig', 'hhLearnDelta.sml', 'hhNBData.sig',
             'hhNBData.sml', 'hhNBDataReference.sml', 'selftest.sml']:
    p = stage / name
    original = p.read_text()
    assert not re.search(r'"[^"\n]*hhAuthority\.[^"\n]*"', original)
    changed = original.replace('hhAuthority.', 'CapturedSetupAuthority.')
    assert (changed.replace('CapturedSetupAuthority.', 'hhAuthority.')
            == original)
    p.write_text(changed)
PYCODE
cat > "$stage/Holmakefile" <<MAKE
INCLUDES = $HOLDIR/src/holyhammer $HOLDIR/src/AI/machine_learning
selftest.uo: CapturedSetupFeature.uo CapturedSetupAuthority.uo \
             hhLearnDelta.uo hhNB.uo hhNBData.uo hhNBDataReference.uo
MAKE
cd "$stage"
"$HOLDIR/bin/Holmake" --holdir="$HOLDIR" \
  --holstate="$HOLDIR/bin/hol.state" --no_prereqs selftest.uo
"$HOLDIR/bin/hol" --gcthreads=1 --maxheap=4096 run --holstate="$HOLDIR/bin/hol.state" selftest
