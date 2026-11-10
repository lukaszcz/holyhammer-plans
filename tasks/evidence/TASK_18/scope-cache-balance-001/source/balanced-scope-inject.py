"""Fixed-envelope and packed Sparse coverage using the existing scope oracle."""
from pathlib import Path
import sys


def before_end(text, extra):
    assert text.endswith('end\n')
    return text[:-4] + extra + '\nend\n'


stage = Path(sys.argv[1])
here = Path(__file__).resolve().parent
p = stage / 'hhLearnDelta.sml'
p.write_text(before_end(p.read_text(),
    (here / 'balanced-scope-fixture.sml').read_text()))
p = stage / 'hhLearnDelta.sig'
names = ['capacity', 'semantics', 'guards', 'publication', 'lifecycle']
p.write_text(before_end(p.read_text(), ''.join(
    '  val test_balanced_scope_' + n + ' : unit -> bool\n' for n in names)))
p = stage / 'selftest.sml'
p.write_text(before_end(p.read_text(), '''
val _=check "balanced scopes: structural envelope boundary and exact fees"
  (D.test_balanced_scope_capacity())
val _=check "balanced scopes: packed Sparse exact old results and replacement"
  (D.test_balanced_scope_semantics())
val _=check "balanced scopes: literal hooks caps denial and allocation IRQ"
  (D.test_balanced_scope_guards())
val _=check "balanced scopes: packed Sparse atomic faults IRQ and retry"
  (D.test_balanced_scope_publication())
val _=check "balanced scopes: packed Sparse eviction and one exact refund"
  (D.test_balanced_scope_lifecycle())
'''))
