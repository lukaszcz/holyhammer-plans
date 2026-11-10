"""Stage-only observers for private canonical-type proof lookups."""
from pathlib import Path
import sys


def before_end(text, extra):
    assert text.endswith('end\n')
    return text[:-4] + extra + '\nend\n'


stage = Path(sys.argv[1])
here = Path(__file__).resolve().parent
p = stage / 'hhLearnDelta.sml'
s = p.read_text()
a = '  fun new_recipe_graph live arities fuel descriptors'
assert s.count(a) == 1
s = s.replace(a, '  val test_type_ids_disabled = ref false\n' + a)
a = 'if canonical_types andalso standard_type_hooks () andalso'
assert s.count(a) == 1
s = s.replace(a, 'if canonical_types andalso not(!test_type_ids_disabled)\n'
                 '          andalso standard_type_hooks () andalso')
p.write_text(before_end(s, (here / 'type-id-fixture.sml').read_text()))
p = stage / 'hhLearnDelta.sig'
names = ['semantics', 'work', 'hooks', 'limits']
p.write_text(before_end(p.read_text(), ''.join(
    '  val test_type_ids_' + n + ' : unit -> bool\n' for n in names)))
p = stage / 'selftest.sml'
p.write_text(before_end(p.read_text(), '''
val _=check "type IDs: canonical, synthetic and invalid outcomes match"
  (D.test_type_ids_semantics())
val _=check "type IDs: proof lookup charges actual work with strict limits"
  (D.test_type_ids_work())
val _=check "type IDs: custom hooks retain exact trace, IRQ and retry"
  (D.test_type_ids_hooks())
val _=check "type IDs: unfolded scope node/depth limits remain strict"
  (D.test_type_ids_limits())
'''))
