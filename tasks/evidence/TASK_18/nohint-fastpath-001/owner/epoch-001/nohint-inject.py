"""Literal pre-fastpath oracle and current-owner callback regressions."""
from pathlib import Path
import sys

stage = Path(sys.argv[1])
here = Path(__file__).resolve().parent


def append(path, extra):
    text = path.read_text()
    assert text.endswith('end\n')
    path.write_text(text[:-4] + extra + '\nend\n')


p = stage / 'hhLearnDelta.sml'
s = p.read_text()
anchor = '  fun remember_hint counter i f cell =\n'
assert s.count(anchor) == 1
s = s.replace(anchor, '  val test_nohint_remembers=ref 0\n' + anchor)
anchor = '      (fn _=>case !counter of\n        NumericCellHints'
assert s.count(anchor) == 1
s = s.replace(anchor,
    '      (fn _=>(test_nohint_remembers:= !test_nohint_remembers+1;\n'
    '        case !counter of\n        NumericCellHints')
anchor = '      | _ => ())\n  fun increment_cached_features '
assert s.count(anchor) == 1
s = s.replace(anchor, '      | _ => ()))\n  fun increment_cached_features ')
p.write_text(s)
fixture = (here / 'nohint-fixture.sml').read_text()
fixture = fixture.replace('open Codec\n', 'open Codec\n' +
    (here / 'nohint-original.sml').read_text(), 1)
append(p, fixture)
names = ['ordinary', 'callbacks', 'faults', 'queued']
append(stage / 'hhLearnDelta.sig', ''.join(
    '  val test_nohint_' + name + ' : unit -> bool\n' for name in names))
append(stage / 'selftest.sml', '''
val _=check "no-hint: ordinary values/refunds and no empty publication"
  (D.test_nohint_ordinary())
val _=check "no-hint: callback current ownership and growth reclamation"
  (D.test_nohint_callbacks())
val _=check "no-hint: every work/IRQ cut matches literal old loop and retries"
  (D.test_nohint_faults())
val _=check "no-hint: queued IRQ completes masked updates and refunds"
  (D.test_nohint_queued())
''')
