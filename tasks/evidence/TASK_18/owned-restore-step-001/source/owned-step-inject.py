"""Observe actual two Batch debit paths; preserve arbitrary probe fallback."""
from pathlib import Path
import sys
stage=Path(sys.argv[1])
here=Path(__file__).resolve().parent

def append(text, extra):
    assert text.endswith('end\n')
    return text[:-4]+extra+'\nend\n'

p=stage/'hhLearnDelta.sml'
s=p.read_text()
a='  val test_batch_step_probe=ref(fn()=>())'
assert s.count(a)==1
s=s.replace(a, '  val test_batch_step_noop=fn()=>()\n'
              '  val test_batch_step_probe=ref test_batch_step_noop\n'
              '  val test_owned_step_old=ref false\n'
              '  val test_owned_step_df=ref 0\n'
              '  val test_owned_step_counts=ref 0')
# Only instrumentation adds an arbitrary callback to pure restore_charge.
# Keep that complete original dynamic contract whenever it is configured.
for old in ['if PolyML.pointerEq(!codec_restore_step,restore_charge) then',
            'if PolyML.pointerEq\n                        '
            '(!codec_restore_step,restore_charge) then']:
    assert s.count(old)==1
    s=s.replace(old, 'if not(!test_owned_step_old) andalso\n'
        '                     PolyML.pointerEq(!test_batch_step_probe,\n'
        '                       test_batch_step_noop) andalso\n'
        '                     PolyML.pointerEq(!codec_restore_step,\n'
        '                       restore_charge) then')
a='List.app (fn _=>restore_charge 50) fs'
assert s.count(a)==2
s=s.replace(a, 'List.app (fn _=>(test_owned_step_df:= !test_owned_step_df+1;'
            'restore_charge 50)) fs', 1)
s=s.replace(a, 'List.app (fn _=>(test_owned_step_counts:='
            ' !test_owned_step_counts+1;restore_charge 50)) fs', 1)
p.write_text(append(s,(here/'owned-step-fixture.sml').read_text()))
p=stage/'hhLearnDelta.sig'
p.write_text(append(p.read_text(), """
  val test_owned_step_default : context -> Thm.thm -> bool
  val test_owned_step_custom : context -> Thm.thm -> bool
  val test_owned_step_limits : context -> Thm.thm -> bool
  val test_owned_step_interrupts : context -> Thm.thm -> bool
  val test_owned_step_probe : context -> Thm.thm -> bool
"""))
p=stage/'selftest.sml'
p.write_text(append(p.read_text(),(here/'owned-step-selftest.sml').read_text()))
