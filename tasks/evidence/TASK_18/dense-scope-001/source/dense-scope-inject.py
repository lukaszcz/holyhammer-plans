"""Dense proof coverage while retaining original sparse regression groups."""
from pathlib import Path
import sys


def before_end(text, extra):
    assert text.endswith('end\n')
    return text[:-4] + extra + '\nend\n'


stage = Path(sys.argv[1])
here = Path(__file__).resolve().parent
p = stage / 'hhLearnDelta.sml'
p.write_text(before_end(p.read_text(),
    (here / 'dense-scope-fixture.sml').read_text()))
p = stage / 'hhLearnDelta.sig'
names = ['semantics', 'admission', 'guards', 'publication']
p.write_text(before_end(p.read_text(), ''.join(
    '  val test_dense_scope_' + n + ' : unit -> bool\n' for n in names) +
    '  val test_dense_scope_owner : context -> string -> bool\n'))
p = stage / 'selftest.sml'
p.write_text(before_end(p.read_text(), '''
val _=check "dense scopes: exact global IDs, sharing and work match"
  (D.test_dense_scope_semantics())
val _=check "dense scopes: exact fee, denial fallback and allocation unwind"
  (D.test_dense_scope_admission())
val _=check "dense scopes: custom hooks and logical cap frontiers remain"
  (D.test_dense_scope_guards())
val _=check "dense scopes: height/count publication faults and IRQ are atomic"
  (D.test_dense_scope_publication())
val _=check "dense scopes: existing owner evicts and permanently disables"
  (D.test_dense_scope_owner (v2c_context "dense owner") symbol_inner)
'''))
