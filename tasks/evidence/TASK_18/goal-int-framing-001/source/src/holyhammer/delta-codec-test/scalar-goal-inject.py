"""Add scalar-goal assertions to the existing isolated codec harness stage."""
from pathlib import Path
import sys


def before_end(text, extra):
    assert text.endswith('end\n'), 'expected final structure/local end'
    return text[:-4] + extra + '\nend\n'


def inject(stage, here):
    source = stage / 'hhLearnDelta.sml'
    text = source.read_text()
    anchor = '    fun materializer_with_capture (capture:program_capture) meter'
    assert text.count(anchor) == 1
    text = text.replace(anchor,
        '    val test_scalar_text_calls = ref 0\n'
        '    val test_scalar_width_calls = ref 0\n' + anchor)
    start = text.index(anchor)
    stop = text.index('    datatype field = Atom of int | Number of int', start)
    body = text[start:stop]
    old = '''      fun decimal n =
        ((!test_length_event) ("decimal",IntInf.fromInt n);
         step meter (); decimal_text n)'''
    new = old.replace('         step meter ();',
        '         test_scalar_text_calls := !test_scalar_text_calls+1;\n'
        '         step meter ();')
    assert body.count(old) == 1, 'instrumented decimal formatter seam'
    body = body.replace(old, new)
    old = '        fun scalar_decimal n = (step meter (); decimal_width n)'
    new = '''        fun scalar_decimal n =
          ((!test_length_event) ("decimal",IntInf.fromInt n);
           test_scalar_width_calls := !test_scalar_width_calls+1;
           step meter (); decimal_width n)'''
    assert body.count(old) == 1, 'scalar virtual decimal seam'
    body = body.replace(old, new)
    text = text[:start] + body + text[stop:]
    source.write_text(before_end(text,
        (here / 'scalar-goal-fixture.sml').read_text()))
    signature = stage / 'hhLearnDelta.sig'
    exports = ''.join('  val test_scalar_goal_' + name +
                      ' : unit -> bool\n' for name in
                      ['traces', 'fields', 'programs', 'limits', 'interrupts',
                       'saturation', 'later_error'])
    signature.write_text(before_end(signature.read_text(), exports))
    selftest = stage / 'selftest.sml'
    selftest.write_text(before_end(selftest.read_text(),
        (here / 'scalar-goal-selftest.sml').read_text()))


if __name__ == '__main__':
    inject(Path(sys.argv[1]), Path(__file__).resolve().parent)
