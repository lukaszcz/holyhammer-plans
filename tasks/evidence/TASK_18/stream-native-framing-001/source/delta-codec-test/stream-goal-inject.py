"""Private stream oracles through the existing codec selftest harness."""
from pathlib import Path
import sys


def before_end(text, extra):
    assert text.endswith('end\n')
    return text[:-4] + extra + '\nend\n'


def inject(stage, here):
    path = stage / 'hhLearnDelta.sml'
    text = path.read_text()

    def replace(old, new):
        nonlocal text
        assert text.count(old) == 1, (old, text.count(old))
        text = text.replace(old, new)

    replace('    fun allocate_stream_headers meter count drop = let',
            '    val test_stream_enabled = ref true\n'
            '    val test_stream_calls = ref 0\n'
            '    fun allocate_stream_headers meter count drop = let')
    replace('if not fits orelse not(optional_cells meter (amount-32) 1)',
            'if not(!test_stream_enabled) orelse not fits orelse\n'
            '             not(optional_cells meter (amount-32) 1)')
    replace('val _=action(header,value)',
            'val _=test_stream_calls:= !test_stream_calls+1\n'
            '                   val _=(!test_identity_probe) "stream-before"\n'
            '                   val _=action(header,value)')
    replace('val payload = payload_preflight meter arena view',
            'val payload = payload_preflight meter arena view\n'
            '        val _=(!test_identity_probe) "stream-preflight"')
    replace('      fun with_program_controller meter action = let',
            '      val test_stream_packed_room = packed_room\n'
            '      fun with_program_controller meter action = let')
    replace('val read= #filled writer actual',
            'val read= #filled writer actual\n'
            '        val _=(!test_identity_probe) "stream-filled"')
    replace('val _= #complete writer ()\n        val _=finish_goal',
            'val _=(!test_identity_probe) "stream-validated"\n'
            '        val _= #complete writer ()\n        val _=finish_goal')
    # This virtual decimal is the same step as the old scalar validator.
    replace('fun decimal_width_step n=(step meter();decimal_width n)',
            'fun decimal_width_step n=\n'
            '          ((!test_length_event) ("decimal",IntInf.fromInt n);\n'
            '           step meter();decimal_width n)')
    path.write_text(before_end(text,
        (here / 'stream-goal-fixture.sml').read_text()))
    signature = stage / 'hhLearnDelta.sig'
    signature.write_text(before_end(signature.read_text(),
        ''.join('  val test_stream_goal_' + name + ' : unit -> bool\n'
                for name in ['parity', 'fallback', 'limits', 'room', 'fixed', 'registry'])))
    signature.write_text(before_end(signature.read_text(),
        '  val test_stream_goal_early : string -> bool\n'))
    selftest = stage / 'selftest.sml'
    selftest.write_text(before_end(selftest.read_text(), '''
val _=check "stream goal: exact old packed bytes and semantic debit trace"
  (D.test_stream_goal_parity())
val _=check "stream goal: real pressure evicts headers and keeps old planner"
  (D.test_stream_goal_fallback())
val _=check "stream goal: work/IRQ cuts keep old exception and debit order"
  (D.test_stream_goal_limits())
val _=check "stream goal: exact retired header fee preserves tight row admission"
  (D.test_stream_goal_room())
val _=check "stream goal: optional fixed controller denial preserves old planner"
  (D.test_stream_goal_fixed())
val _=check "stream goal: registry retirement is O(1), checked and retryable"
  (D.test_stream_goal_registry())
val _=check "stream goal: early preflight faults and IRQs release optional fees"
  (D.test_stream_goal_early (#wire v2_constructor_result))
val _=check "stream goal: filled/validated faults and IRQs refund then retry"
  (List.all(fn event=>List.all(pi_fault event) [0,1,2])
    ["stream-before","stream-filled","stream-validated"])
'''))


if __name__ == '__main__':
    inject(Path(sys.argv[1]), Path(__file__).resolve().parent)
