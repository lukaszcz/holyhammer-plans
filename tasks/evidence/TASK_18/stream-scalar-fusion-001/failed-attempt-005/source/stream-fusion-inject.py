"""Owned scalar fusion controls through the existing codec fixture only."""
from pathlib import Path
import sys
stage = Path(sys.argv[1])
here = Path(__file__).resolve().parent

def append(text, extra):
    assert text.endswith('end\n')
    return text[:-4] + extra + '\nend\n'

p = stage / 'hhLearnDelta.sml'
s = p.read_text()
a = '    fun materializer_with_stream (capture:program_capture)'
assert s.count(a) == 1
s = s.replace(a, '''    val test_fusion_old=ref false
    val test_fusion_hits=ref 0
    val test_fusion_literal=ref 0
    val test_fusion_fault=ref 0
    val test_fusion_length_noop= !test_length_event
    val test_fusion_identity_noop= !test_identity_probe
    val test_fusion_decimal_noop= !test_decimal_probe
'''+a)
a = 'val fused=standard_hooks andalso owned_stream writer i actual'
assert s.count(a) == 1
s = s.replace(a, '''val fused=not(!test_fusion_old) andalso
          PolyML.pointerEq(!test_length_event,test_fusion_length_noop) andalso
          PolyML.pointerEq(!test_identity_probe,test_fusion_identity_noop)
          andalso PolyML.pointerEq
            (!test_decimal_probe,test_fusion_decimal_noop) andalso
          standard_hooks andalso owned_stream writer i actual''')
a = 'val _=if fused then output meter scalar_bytes else nodes node_count'
assert s.count(a) == 1
s = s.replace(a, '''val _=if fused then
          (test_fusion_hits:= !test_fusion_hits+1;
           if !test_fusion_fault=1 then raise Interrupt
           else if !test_fusion_fault=2 then
             Thread.interrupt(Thread.self()) else ();
           output meter scalar_bytes)
          else (test_fusion_literal:= !test_fusion_literal+1;
                if !test_fusion_fault=1 then raise Interrupt
                else if !test_fusion_fault=2 then
                  Thread.interrupt(Thread.self()) else ();
                nodes node_count)''')
p.write_text(append(s, (here/'stream-fusion-fixture.sml').read_text()))
p = stage/'hhLearnDelta.sig'
p.write_text(append(p.read_text(), ''.join(
    '  val test_stream_fusion_'+name+' : unit -> bool\n'
    for name in ['pure','foreign','probed','limits','interrupts','public'])))
p = stage/'selftest.sml'
p.write_text(append(p.read_text(), (here/'stream-fusion-selftest.sml').read_text()))
