"""Literal pre-pack parser and private controls; stage only."""
from pathlib import Path
import sys
stage = Path(sys.argv[1])
here = Path(__file__).resolve().parent

def append(text, extra):
    assert text.endswith('end\n')
    return text[:-4] + extra + '\nend\n'

p = stage / 'hhLearnDelta.sml'
s = p.read_text()
a = '    fun parse meter {owner,start,len} : arena = let'
assert s.count(a) == 1
old = (here / 'reference/parsed-terms-c424.sml').read_text()
s = s.replace(a, '    val test_pack_old = ref false\n'
    '    val test_pack_bits = ref Word.wordSize\n'
    '    val test_pack_adopted = ref false\n'
    '    val test_pack_tick = ref (fn () => ())\n' + old + a)
a = 'Int.max(3+2*aw+tw,Int.max(3+2*mw,3+tw+mw))))<=Word.wordSize'
assert s.count(a) == 1
s = s.replace(a, a.replace('Word.wordSize',
    'Int.min(Word.wordSize,!test_pack_bits)') +
    '\n      val _ = test_pack_adopted := packed')
a = '        val _ = step meter ()\n        val i = !position'
assert s.count(a) == 2
s = s.replace(a, '        val _ = (!test_pack_tick) ()\n' + a)
a = '    (* Output strings use the existing cumulative expanded-byte/output limits.'
assert s.count(a) == 1
s = s.replace(a, '    val test_packed_parse = parse\n'
    '    fun parse meter owner = if !test_pack_old then\n'
    '      test_original_parse meter owner else test_packed_parse meter owner\n' + a)
p.write_text(append(s, (here / 'parsed-term-pack-fixture.sml').read_text()))
p = stage / 'hhLearnDelta.sig'
p.write_text(append(p.read_text(), '''
  val test_parsed_term_values : unit -> bool
  val test_parsed_term_hooks : unit -> bool
  val test_parsed_term_work : unit -> bool
  val test_parsed_term_errors : unit -> bool
  val test_parsed_term_public : unit -> bool
'''))
p = stage / 'selftest.sml'
p.write_text(append(p.read_text(),
    (here / 'parsed-term-pack-selftest.sml').read_text()))
