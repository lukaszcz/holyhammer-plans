"""Private old/new collector and exact-frontier regressions."""
from pathlib import Path
import sys
stage = Path(sys.argv[1])
here = Path(__file__).resolve().parent

def append(text, extra):
    assert text.endswith('end\n')
    return text[:-4] + extra + '\nend\n'

p = stage / 'hhLearnDelta.sml'
s = p.read_text()
a = 'val test_symbol_no_fill = ref false\n'
assert s.count(a) == 1
s = s.replace(a, a + 'val test_live_symbol_old=ref false\n'
              'val test_live_symbol_calls=ref 0\n')
a = 'if byte_symbols andalso standard_arity_hooks() then'
assert s.count(a) == 1
s = s.replace(a, 'if not(!test_live_symbol_old) andalso ' + a[3:])
a = '          val (ids,paid)= V2Syntax.materialized_symbols view goal'
assert s.count(a) == 1
s = s.replace(a, '          val _=test_live_symbol_calls:=' +
              ' !test_live_symbol_calls+1\n' + a)
# This pre-existing fixture compares Byte marks against certificate storage;
# retain its literal collector in both arms, preserving every assertion.
a = 'fun parity ctx wire=let\n'
assert s.count(a) == 1
s = s.replace(a, a + '  val prior_collector= !test_live_symbol_old\n'
              '  val _=test_live_symbol_old:=true\n')
a = '  val(x,y,z,old_warm,old_shared,old_work,old_bytes,_)=one false\n'
assert s.count(a) == 1
s = s.replace(a, a + '  val _=test_live_symbol_old:=prior_collector\n')
# Existing private fixture callers use static adapters with explicit meters.
# This runs after all original injectors; frozen reference files stay literal.
import re
s = re.sub(r'#nodes (view|old)',
           lambda m: 'Codec.V2Syntax.materialized_nodes ' + m[1], s)
s = re.sub(r'#release_nodes (view|old)',
           lambda m: 'Codec.V2Syntax.release_nodes ' +
           ('old_meter' if m[1] == 'old' else 'meter'), s)
s = s.replace('val old=V.test_original_materializer (V.new_meter ()) arena',
              'val old_meter=V.new_meter ()\n'
              '  val old=V.test_original_materializer old_meter arena')
p.write_text(append(s, (here / 'live-symbol-fixture.sml').read_text()))
p = stage / 'hhLearnDelta.sig'
p.write_text(append(p.read_text(), """
  val test_live_symbol_selection : unit -> bool
  val test_live_symbol_frontiers : unit -> bool
  val test_live_symbol_interrupts : unit -> bool
  val test_live_symbol_world : context -> Thm.thm -> bool
"""))
p = stage / 'selftest.sml'
p.write_text(append(p.read_text(), (here / 'live-symbol-selftest.sml').read_text()))
