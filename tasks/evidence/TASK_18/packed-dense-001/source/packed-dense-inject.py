"""Run identical dense proof regressions in the packed representation."""
from pathlib import Path
import sys


def before_end(text, extra):
    assert text.endswith('end\n')
    return text[:-4] + extra + '\nend\n'


stage = Path(sys.argv[1])
here = Path(__file__).resolve().parent
p = stage / 'hhLearnDelta.sml'
p.write_text(before_end(p.read_text(),
    (here / 'packed-dense-fixture.sml').read_text()))
p = stage / 'hhLearnDelta.sig'
names = ['semantics', 'admission', 'guards', 'publication', 'lifecycle']
p.write_text(before_end(p.read_text(), ''.join(
    '  val test_packed_dense_' + n + ' : unit -> bool\n' for n in names)))
p = stage / 'selftest.sml'
p.write_text(before_end(p.read_text(), '''
val _=check "packed dense: exact old Dense and Sparse scope results"
  (D.test_packed_dense_semantics())
val _=check "packed dense: native-width fees denial and allocation cleanup"
  (D.test_packed_dense_admission())
val _=check "packed dense: custom hooks logical node and depth frontiers"
  (D.test_packed_dense_guards())
val _=check "packed dense: single-cell faults queued IRQ and exact retry"
  (D.test_packed_dense_publication())
val _=check "packed dense: maximal proof radix and eviction refund once"
  (D.test_packed_dense_lifecycle())
'''))
