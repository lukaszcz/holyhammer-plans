"""Exact old layout oracle and private visit/frontier probes."""
from pathlib import Path
import sys
stage = Path(sys.argv[1])
here = Path(__file__).resolve().parent

def append(text, extra):
    assert text.endswith('end\n')
    return text[:-4] + extra + '\nend\n'

p = stage / 'hhLearnDelta.sml'
s = p.read_text()
a = '    fun finish_layout_node seen next i =\n'
assert s.count(a) == 1
old = (here / 'reference/check-layout-529.sml').read_text()
assert old.count('    fun check_layout meter\n') == 1
old = old.replace('    fun check_layout meter\n',
                  '    fun test_old_check_layout meter\n', 1)
aold = '        (step meter (); if Array.sub(seen,i) then () else\n'
assert old.count(aold) == 1
old = old.replace(aold, '        (test_layout_old_calls:=' +
                  ' !test_layout_old_calls+1;\n' + aold[9:])
s = s.replace(a, '    val test_layout_use_old=ref false\n'
              '    val test_layout_old_calls=ref 0\n'
              '    val test_layout_current_calls=ref 0\n' + old + a)
a = '      fun first seen i =\n        (step meter (); not(Array.sub(seen,i)))'
assert s.count(a) == 1
s = s.replace(a, '      fun first seen i =\n'
              '        (test_layout_current_calls:= !test_layout_current_calls+1;\n'
              '         step meter (); not(Array.sub(seen,i)))')
a = '    (* The legacy string table contains controls/origins, saved identities'
assert s.count(a) == 1
s = s.replace(a, '    val test_current_check_layout=check_layout\n'
              '    fun check_layout meter arena=if !test_layout_use_old then\n'
              '      test_old_check_layout meter arena\n'
              '      else test_current_check_layout meter arena\n' + a)
p.write_text(append(s, (here / 'layout-visits-fixture.sml').read_text()))
p = stage / 'hhLearnDelta.sig'
p.write_text(append(p.read_text(), """
  val test_layout_visits_shared : unit -> bool
  val test_layout_visits_malformed : unit -> bool
  val test_layout_visits_bounds : unit -> bool
  val test_layout_visits_interrupts : unit -> bool
  val test_layout_visits_public : context -> Thm.thm -> bool
"""))
p = stage / 'selftest.sml'
p.write_text(append(p.read_text(), (here / 'layout-visits-selftest.sml').read_text()))
