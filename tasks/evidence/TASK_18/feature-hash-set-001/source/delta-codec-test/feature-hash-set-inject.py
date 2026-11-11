"""Literal fixed-Int oracle; private switches are confined to this stage."""
from pathlib import Path
import sys

stage = Path(sys.argv[1])
here = Path(__file__).resolve().parent


def append(text, extra):
    assert text.endswith('end\n')
    return text[:-4] + extra + '\nend\n'


p = stage / 'hhLearnDelta.sml'
s = p.read_text()
a = '\nfun pure tm =\n'
assert s.count(a) == 1
s = s.replace(a, '''
val test_hash_set_old = ref false
val test_hash_set_calls = Array.array(3,0)
fun test_hash_set_at site values =
  (Array.update(test_hash_set_calls,site,
     Array.sub(test_hash_set_calls,site)+1);
   if !test_hash_set_old then unique Int.compare values
   else unique_feature_hashes values)
''' + a)
for old, new in [
    ('unique_feature_hashes (map hash_string fs)',
     'test_hash_set_at 0 (map hash_string fs)'),
    ('unique_feature_hashes (map feature_hash fs)',
     'test_hash_set_at 1 (map feature_hash fs)'),
    ('unique_feature_hashes\n          (map (#hash feature_hash)',
     'test_hash_set_at 2\n          (map (#hash feature_hash)'),
]:
    assert s.count(old) == 1
    s = s.replace(old, new)
p.write_text(append(s, (here / 'feature-hash-set-fixture.sml').read_text()))
p = stage / 'hhLearnDelta.sig'
p.write_text(append(p.read_text(), '''
  val test_feature_hash_set_values : unit -> bool
  val test_feature_hash_set_callbacks : unit -> bool
  val test_feature_hash_set_public : unit -> bool
  val test_feature_hash_set_malformed : unit -> bool
'''))
p = stage / 'selftest.sml'
p.write_text(append(p.read_text(),
                    (here / 'feature-hash-set-selftest.sml').read_text()))
