"""Literal old debit plus identical existing post-debit fixture observers."""
from pathlib import Path
import sys


def before_end(text, extra):
    assert text.endswith('end\n')
    return text[:-4] + extra + '\nend\n'


stage = Path(sys.argv[1])
here = Path(__file__).resolve().parent
p = stage / 'hhLearnDelta.sml'
s = p.read_text()
a = s.index('    fun step (Meter {work,aggregate,...}) () = let\n')
b = s.index('    fun reconcile_work\n', a)
actual = s[a:b]
tail = actual[actual.index('      val _ = (!test_length_event)'):]
old = (here / 'reference/unit-index-step-200fa.sml').read_text()
assert old.startswith('    fun step (Meter {work,aggregate,...}) () = let\n')
old = old.replace('fun step (Meter', 'fun test_original_unit_step (Meter', 1)
old = old.replace('    in if PolyML.pointerEq(index,total) then ()',
                  '      val _ = if PolyML.pointerEq(index,total) then ()', 1)
assert old.endswith(' end\n')
old = old[:-5] + '\n' + tail
s = s[:b] + old + s[b:]
p.write_text(before_end(s, (here / 'unit-index-step-fixture.sml').read_text()))
p = stage / 'hhLearnDelta.sig'
p.write_text(before_end(p.read_text(), ''.join(
    '  val test_unit_index_' + n + ' : unit -> bool\n' for n in
    ['aliases', 'boundaries', 'partial', 'replacements', 'interrupts'])))
p = stage / 'selftest.sml'
p.write_text(before_end(p.read_text(), '''
val _=check "unit index: alias and distinct owners match literal debit"
  (D.test_unit_index_aliases())
val _=check "unit index: exact and large integer boundaries retain failures"
  (D.test_unit_index_boundaries())
val _=check "unit index: aggregate denial retains the old partial owner write"
  (D.test_unit_index_partial())
val _=check "unit index: changed Work and alias state are read afresh each call"
  (D.test_unit_index_replacements())
val _=check "unit index: existing post-debit IRQ observers retain retry state"
  (D.test_unit_index_interrupts())
val _=check "unit index: existing scalar bytes, traces and quotas remain equal"
  (D.test_scalar_goal_traces() andalso D.test_scalar_goal_limits())
'''))
