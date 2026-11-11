"""Exact old logical-size oracle and focused control-prefix regressions."""
from pathlib import Path
import sys


def before_end(text, extra):
    assert text.endswith('end\n')
    return text[:-4] + extra + '\nend\n'


stage = Path(sys.argv[1])
here = Path(__file__).resolve().parent
p = stage / 'hhLearnDelta.sml'
s = p.read_text()
old = (here / 'reference/logical-size-fe1.sml').read_text()
assert old.startswith('    fun logical_size_by meter\n')
old = old.replace('fun logical_size_by meter',
                  'fun test_original_logical_size_by meter', 1)
anchor = '    fun logical_size_by_mode compact meter arena\n'
assert s.count(anchor) == 1
s = s.replace(anchor, old +
              '    val test_logical_controls_old=ref false\n' + anchor)
anchor = 'in logical_size_with_control_bound true true meter arena'
assert s.count(anchor) == 1
s = s.replace(anchor, 'in logical_size_with_control_bound true\n'
              '        (not(!test_logical_controls_old)) meter arena')
p.write_text(before_end(s, (here / 'logical-controls-fixture.sml').read_text()))
p = stage / 'hhLearnDelta.sig'
p.write_text(before_end(p.read_text(), ''.join(
    '  val test_logical_controls_' + n + ' : unit -> bool\n'
    for n in ['cases', 'observers', 'limits', 'interrupts']) +
    "  val test_logical_controls_mode : bool -> (unit -> 'a) -> 'a\n"))
p = stage / 'selftest.sml'
p.write_text(before_end(p.read_text(), '''
val _=check "logical controls: empty, zero, duplicates and exact collisions"
  (D.test_logical_controls_cases())
val _=check "logical controls: original custom traces and validation hook flips"
  (D.test_logical_controls_observers())
val _=check "logical controls: scratch, work, wire and validation failure order"
  (D.test_logical_controls_limits())
val _=check "logical controls: exact IRQ cuts preserve retry and old transcript"
  (D.test_logical_controls_interrupts())
fun lc_public()=let
  val theorem=DB.fetch "bool" "TRUTH"
  fun context()=D.context {environment=Context.snapshot(),
    compatibility="logical-controls",schema="logical-controls-features",
    facts=[("p",theorem),("alias",theorem)]}
  val source=context()
  fun observation origin=case D.human source
      {subject=D.Saved "p",theorem=theorem,
       features=["", "document", "saved-premise", "z"],
       dependencies=SOME["p","alias"],original_count=2,
       definition=false,provenance=origin} of D.Verified value=>value
    | _=>raise Fail "logical controls observation"
  fun add(origin,state)= #state(D.add
    {epoch=D.epoch state,observation=observation origin}state)
  val state=foldl add(D.empty source)["a","b"]
  val wire=PublicD.encode_snapshot(SOME(hhAuthority.fixture "first"))state
  val target=context()
  fun load old=D.test_logical_controls_mode old(fn()=>
    #1(D.test_checked_identity_mode true NONE(fn()=>
      PublicD.snapshot_projection(PublicD.decode_snapshot
        {context=target,authority=SOME(hhAuthority.fixture "second")}wire))))
  val old=load true
  val current=load false
in D.usage old=D.usage current andalso
  D.premise_counts old=D.premise_counts current andalso
  D.document_entries old=D.document_entries current andalso
  D.observation_entries old=D.observation_entries current andalso
  D.inactive_reasons old=D.inactive_reasons current end
val _=check "logical controls: public packed restore matches original search"
  (lc_public())
'''))
