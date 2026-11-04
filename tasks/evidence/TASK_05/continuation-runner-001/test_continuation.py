import hashlib,json,shutil,tempfile,unittest
from pathlib import Path
from unittest.mock import patch
HERE=Path(__file__).resolve().parent
source=(HERE/'runner.py').read_bytes()
assert hashlib.sha256(source).hexdigest()=='522141295354cdefe3cbcb894113aaa7300a0fb64013312eb72a705bcfdd077d'
g={'__file__':str(HERE/'runner.py'),'__name__':'continuation_test'}
exec(compile(source,g['__file__'],'exec'),g)
class Continuation(unittest.TestCase):
 def test_preserved_descriptor_tamper_is_rejected(self):
  root=g['ROOT']; relative=Path('.agent-files/tasks/evidence/TASK_05')
  with tempfile.TemporaryDirectory() as td:
   fake=Path(td); dest=fake/relative; dest.mkdir(parents=True)
   for name in ('continuation-input-003','continuation-invalidation-001'):
    shutil.copytree(root/relative/name,dest/name)
   failed=dest/'current-build-run-002/integration'; failed.mkdir(parents=True)
   original=root/relative/'current-build-run-002/integration'
   frozen=json.loads((dest/'continuation-input-003/INPUT.json').read_bytes())
   for name in frozen['provenance']:
    if name not in ('freeze_sha256','configure_completed','authority'):
     shutil.copyfile(original/name,failed/name)
   (failed.parent/'configure').mkdir()
   shutil.copyfile(original.parent/'configure/COMPLETED.json',
                   failed.parent/'configure/COMPLETED.json')
   shutil.copyfile(root/relative/'current-build-authority-002.json',
                   dest/'current-build-authority-002.json')
   inventory=dict(frozen['generated'])
   for name in ('.hol/objs/hhSchedule.uo','.hol/objs/eval-restart-process.uo',
                '.hol/objs/phase4-process.uo',
                '.hol/objs/readiness-lifecycle-selftest.uo'):
    del inventory['src/holyhammer/'+name]
   with patch.dict(g,ROOT=fake,generated_inventory=lambda:inventory,
                   source_authority=lambda:frozen['source'],
                   bootstrap_identities=lambda stage:frozen['bootstrap'],
                   tool_identities=lambda:frozen['tools'],
                   execution_env=lambda:frozen['env']):
    g['verify_continuation']()
    (dest/'continuation-invalidation-001/original-00').write_bytes(b'tampered')
    with self.assertRaisesRegex(ValueError,'preserved descriptor'):
     g['verify_continuation']()
if __name__=='__main__': unittest.main()
