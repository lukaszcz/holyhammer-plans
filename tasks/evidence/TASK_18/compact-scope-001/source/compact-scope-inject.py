"""Compact sparse capacity, equivalence and atomicity regressions."""
from pathlib import Path
import sys


def before_end(text, extra):
    assert text.endswith('end\n')
    return text[:-4] + extra + '\nend\n'


stage = Path(sys.argv[1])
here = Path(__file__).resolve().parent
p = stage / 'hhLearnDelta.sml'
p.write_text(before_end(p.read_text(),
    (here / 'compact-scope-fixture.sml').read_text()))
p = stage / 'hhLearnDelta.sig'
names = ['capacity', 'work', 'publication', 'lifecycle']
p.write_text(before_end(p.read_text(), ''.join(
    '  val test_compact_scope_' + n + ' : unit -> bool\n' for n in names)))
p = stage / 'selftest.sml'
p.write_text(before_end(p.read_text(), '''
val _=check "compact scopes: unchanged fee buys native fourfold capacity"
  (D.test_compact_scope_capacity())
val _=check "compact scopes: exact colliding IDs preserve proofs and work"
  (D.test_compact_scope_work())
val _=check "compact scopes: partial and queued commits stay atomic"
  (D.test_compact_scope_publication())
val _=check "compact scopes: detached storage refunds and literal retry"
  (D.test_compact_scope_lifecycle())
'''))
