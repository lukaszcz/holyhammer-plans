"""Literal old allocation choices with unchanged proof/callback operations."""
from pathlib import Path
import sys


def before_end(text, extra):
    assert text.endswith('end\n')
    return text[:-4] + extra + '\nend\n'


stage = Path(sys.argv[1])
here = Path(__file__).resolve().parent
p = stage / 'hhLearnDelta.sml'
s = p.read_text()
anchor = '  fun decode_v2_owner_source certify source prepared = let\n'
assert s.count(anchor) == 1
s = s.replace(anchor, '  val test_compact_observation_old=ref false\n'
              '  val test_compact_observation_reused=ref 0\n'
              '  val test_compact_premises_reused=ref 0\n' + anchor)
anchor = "val ps' = if is_compact then ps else map #1 targets"
assert s.count(anchor) == 1
s = s.replace(anchor, "val ps' = if is_compact andalso\n"
              '                not(!test_compact_observation_old) then ps\n'
              '              else map #1 targets')
anchor = 'if is_compact then original else\n'
assert s.count(anchor) == 1
s = s.replace(anchor, 'if is_compact andalso\n'
              '                not(!test_compact_observation_old) then original'
              ' else\n')
anchor = '        val _ = #current proofs ()\n      in (original,projected) end'
assert s.count(anchor) == 1
s = s.replace(anchor, '''        val _ = (case projected of NONE=>()
          | SOME(os,_,_)=>
            (if PolyML.pointerEq(original,os) then
              test_compact_observation_reused:=
                !test_compact_observation_reused+1 else ();
             case os of Observation{premises,...}::_=>
               if PolyML.pointerEq(ps,premises) then
                 test_compact_premises_reused:=
                   !test_compact_premises_reused+1 else ()
             | []=>()))
''' + anchor)
p.write_text(before_end(s, (here / 'compact-observation-fixture.sml').read_text()))
p = stage / 'hhLearnDelta.sig'
p.write_text(before_end(p.read_text(), ''.join(
    '  val test_compact_observation_' + n + ' : unit -> bool\n' for n in
    ['active', 'aliases', 'fallback', 'interrupts', 'fences'])))
p = stage / 'selftest.sml'
p.write_text(before_end(p.read_text(), '''
val _=check "compact observations: exact old/new state and public bytes"
  (D.test_compact_observation_active())
val _=check "compact observations: aliases, pure targets and origin lists"
  (D.test_compact_observation_aliases())
val _=check "compact observations: inactive and generic paths stay literal"
  (D.test_compact_observation_fallback())
val _=check "compact observations: every selected IRQ retains callback order"
  (D.test_compact_observation_interrupts())
val _=check "compact observations: live namespace fences and retry stay exact"
  (D.test_compact_observation_fences())
'''))
