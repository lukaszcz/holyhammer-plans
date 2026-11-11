"""Literal compact search oracle and private pure-length regression adapter."""
from pathlib import Path
import sys
stage = Path(sys.argv[1])
here = Path(__file__).resolve().parent

def append(text, extra):
    assert text.endswith('end\n')
    return text[:-4] + extra + '\nend\n'

p = stage / 'hhLearnDelta.sml'
s = p.read_text()
a = '    fun logical_size_by_mode compact meter arena\n'
assert s.count(a) == 1
s = s.replace(a, (here / 'reference/logical-size-717.sml').read_text() +
    '    val test_control_bound_old=ref false\n'
    '    val test_control_bound_new=logical_size_with_control_bound\n'
    '    fun logical_size_with_control_bound pure compact meter arena\n'
    '        key_length compare_key validate_key =\n'
    '      if !test_control_bound_old then\n'
    '        test_original_compact_logical_size compact meter arena\n'
    '          key_length compare_key validate_key\n'
    '      else test_control_bound_new pure compact meter arena\n'
    '        key_length compare_key validate_key\n' + a)
p.write_text(append(s, (here / 'control-length-fixture.sml').read_text()))
p = stage / 'hhLearnDelta.sig'
p.write_text(append(p.read_text(), '''
  val test_control_length_values : unit -> bool
  val test_control_length_observers : unit -> bool
  val test_control_length_limits : unit -> bool
  val test_control_length_interrupts : unit -> bool
  val test_control_length_public : unit -> bool
'''))
p = stage / 'selftest.sml'
p.write_text(append(p.read_text(),
    (here / 'control-length-selftest.sml').read_text()))
