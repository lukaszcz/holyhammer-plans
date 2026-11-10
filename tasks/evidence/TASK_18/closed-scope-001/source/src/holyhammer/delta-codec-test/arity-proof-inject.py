"""Stage-only tests of the exact private arity registration body."""
from pathlib import Path
import sys


def before_end(text, extra):
    assert text.endswith('end\n')
    return text[:-4] + extra + '\nend\n'


stage = Path(sys.argv[1])
here = Path(__file__).resolve().parent
p = stage / 'hhLearnDelta.sml'
s = p.read_text()
start = s.index('      fun register_arities descriptor ids = let')
stop = s.index('      datatype symbol_certificate', start)
body = s[start:stop]
anchor = '              val _ = V2Syntax.reserve meter 224'
assert body.count(anchor) == 1
body = body.replace(anchor, '              val _=misses:= !misses+1\n' + anchor)
fixture = (here / 'arity-proof-fixture.sml').read_text()
assert fixture.count('(* REGISTER_ARITIES *)') == 1
fixture = fixture.replace('(* REGISTER_ARITIES *)', body)
s = before_end(s, fixture)
p.write_text(s)
p = stage / 'hhLearnDelta.sig'
names = ['reuse', 'foreign', 'lifecycle', 'hooks']
p.write_text(before_end(p.read_text(), ''.join(
    '  val test_arity_proof_' + n + ' : unit -> bool\n' for n in names)))
p = stage / 'selftest.sml'
p.write_text(before_end(p.read_text(), '''
val _=check "arity proofs: exact descriptor/type reuse charges lookup"
  (D.test_arity_proof_reuse())
val _=check "arity proofs: foreign same-name arity mismatches stay rejected"
  (D.test_arity_proof_foreign())
val _=check "arity proofs: denial, eviction, close and retry own exact refunds"
  (D.test_arity_proof_lifecycle())
val _=check "arity proofs: custom hooks keep old misses and IRQ retry"
  (D.test_arity_proof_hooks())
'''))
