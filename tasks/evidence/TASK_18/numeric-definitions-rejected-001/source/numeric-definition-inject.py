"""Private typed-definition parity and positive-path observations."""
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
s = s.replace(a, '  val test_numeric_direct = ref 0\n' +
              '  val test_numeric_fence_probe = ref (fn () => ())\n' + a)
a = '          val recipe = case definition of\n'
assert s.count(a) == 1
s = s.replace(a, '          val _=test_numeric_direct:= !test_numeric_direct+1\n' + a)
a = '(check_current ();ignore (#verified graph definition);'
assert s.count(a) == 1
s = s.replace(a, '(check_current ();(!test_numeric_fence_probe) ();\n'
                 '         ignore (#verified graph definition);')
p.write_text(before_end(s, (here / 'numeric-definition-fixture.sml').read_text()))
p = stage / 'hhLearnDelta.sig'
names = ['semantics', 'malformed', 'hooks', 'limits']
p.write_text(before_end(p.read_text(), ''.join(
    '  val test_numeric_definition_' + n + ' : unit -> bool\n' for n in names) +
    '  val test_numeric_definition_directs : unit -> int\n' +
    '  val test_numeric_definition_flip : (unit -> bool) -> bool\n'))
p = stage / 'selftest.sml'
p.write_text(before_end(p.read_text(), '''
val _=check "numeric definitions: all constructors and synthetic types match"
  (D.test_numeric_definition_semantics())
val _=check "numeric definitions: malformed references, scope and arity match"
  (D.test_numeric_definition_malformed())
val _=check "numeric definitions: custom traces and IRQ retain old path"
  (D.test_numeric_definition_hooks())
val _=check "numeric definitions: exact type-depth boundary is unchanged"
  (D.test_numeric_definition_limits())
val numeric_before=D.test_numeric_definition_directs()
val numeric_restored=PublicD.snapshot_projection(PublicD.decode_snapshot
  {context=cf_ctx,authority=v2c_second}cf_wire)
val _=check "numeric definitions: public decode uses receipts and keeps parity"
  (D.test_numeric_definition_directs()>numeric_before andalso
   v2c_same_state numeric_restored cf_tree andalso
   D.test_numeric_definition_flip(fn()=>v2c_same_state cf_tree
     (PublicD.snapshot_projection(PublicD.decode_snapshot
       {context=cf_ctx,authority=v2c_second}cf_wire))))
'''))
