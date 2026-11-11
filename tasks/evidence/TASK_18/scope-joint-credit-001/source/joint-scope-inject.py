"""Readonly same-owner credit and existing scope allocator regressions."""
from pathlib import Path
import sys


def append(text, extra):
    assert text.endswith('end\n')
    return text[:-4] + extra + '\nend\n'


stage = Path(sys.argv[1])
here = Path(__file__).resolve().parent
p = stage / 'hhLearnDelta.sml'
s = p.read_text()
a = '  fun new_v2_certificates_source source prepared = let'
assert s.count(a) == 1
s = s.replace(a, '  val test_joint_pressure=ref false\n'
              '  val test_joint_reserved=ref 0\n' + a)
a = '      val symbol_base = if proposed=0 orelse'
assert s.count(a) == 1
s = s.replace(a, '''      val _=if not(!test_joint_pressure) then () else let
        val V2Syntax.Meter{scratch,...}=meter
        val amount=V2Syntax.scratch_limit- !scratch
        val _=V2Syntax.reserve meter amount
      in test_joint_reserved:=amount end
''' + a)
a = 'test_charge=fn () => !symbol_charge,'
assert s.count(a) == 1
s = s.replace(a, 'test_scope_credit=scope_credit,\n        ' + a)
p.write_text(append(s, (here / 'joint-scope-fixture.sml').read_text()))
p = stage / 'hhLearnDelta.sig'
p.write_text(append(p.read_text(), '''
  val test_joint_scope_owner : context -> string -> bool
  val test_joint_scope_capacity : unit -> bool
  val test_joint_scope_failures : unit -> bool
'''))
p = stage / 'selftest.sml'
p.write_text(append(p.read_text(), '''
val joint_theorem=arithmeticTheory.ADD1
val joint_context=D.context{environment=Context.snapshot(),
  compatibility="joint envelope",schema="joint features",
  facts=[("p",joint_theorem)]}
val joint_observation=case D.human joint_context
  {subject=D.Saved "p",theorem=joint_theorem,features=[],
   dependencies=SOME["p"],original_count=1,definition=false,
   provenance="joint envelope"}of D.Verified obs=>obs
  | _=>raise Fail "joint fixture observation"
val joint_state= #state(D.add{epoch=0,observation=joint_observation}
  (D.empty joint_context))
val joint_wire=hd(#1(v2c_unpack(PublicD.encode_snapshot
  (SOME(hhAuthority.fixture "first"))joint_state)))
val _=check "joint scopes: only paid live Byte owner supplies scalar saving"
  (D.test_joint_scope_owner joint_context joint_wire)
val _=check "joint scopes: zero wrapper exact envelope and scratch denial"
  (D.test_joint_scope_capacity())
val _=check "joint scopes: paid failure queued IRQ eviction and retry refund"
  (D.test_joint_scope_failures())
'''))
