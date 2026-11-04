import hashlib,json,shutil,tempfile,unittest
from pathlib import Path
from unittest.mock import patch
HERE=Path(__file__).resolve().parent
source=(HERE/'runner.py').read_bytes()
assert hashlib.sha256(source).hexdigest()=='5d2ff56af737c5a2b9330f2ff3e7d3ac3b3f695059bd84e291b7daf32ec2a9cb'
g={'__file__':str(HERE/'runner.py'),'__name__':'holdir_test'}
exec(compile(source,g['__file__'],'exec'),g)
class Continuation(unittest.TestCase):
 def test_input_and_environment_drift(self):
  root=g['ROOT']; relative=Path('.agent-files/tasks/evidence/TASK_05')
  with tempfile.TemporaryDirectory() as td:
   fake=Path(td); dest=fake/relative; dest.mkdir(parents=True)
   for name in ('holdir-input-001','holdir-invalidation-001','zombie-input-001','zombie-invalidation-001','path-input-001','path-invalidation-001','e-input-001','e-invalidation-001','z3-input-001','z3style-finalinput-001','z3-invalidation-001'):
    shutil.copytree(root/relative/name,dest/name)
   snap=json.loads((dest/'z3style-finalinput-001/INPUT.json').read_bytes())
   receipt=dest/'z3-invalidation-001'
   failed=dest/'current-build-run-002/integration'; failed.mkdir(parents=True)
   orig=root/relative/'current-build-run-002/integration'
   cont=dest/'continuation-run-001/integration'; cont.mkdir(parents=True)
   origcont=root/relative/'continuation-run-001/integration'
   zr=dest/'holdir-run-001/integration'; zr.mkdir(parents=True)
   oz=root/relative/'holdir-run-001/integration'
   pr=dest/'zombie-run-001/integration'; pr.mkdir(parents=True)
   op=root/relative/'zombie-run-001/integration'
   er=dest/'path-run-001/integration'; er.mkdir(parents=True)
   oe=root/relative/'path-run-001/integration'
   zf=dest/'e-run-001/integration'; zf.mkdir(parents=True)
   zo=root/relative/'e-run-001/integration'
   sf=dest/'z3-run-001/integration'; sf.mkdir(parents=True)
   so=root/relative/'z3-run-001/integration'
   for name in snap['provenance']:
    if name.startswith('stylefailure_') and name!='stylefailure_authority':
     target=name.removeprefix('stylefailure_'); shutil.copyfile(so/target,sf/target)
    elif name.startswith('zfailure_') and name!='zfailure_authority':
     target=name.removeprefix('zfailure_'); shutil.copyfile(zo/target,zf/target)
    elif name.startswith('efailure_') and name!='efailure_authority':
     target=name.removeprefix('efailure_'); shutil.copyfile(oe/target,er/target)
    elif name.startswith('path_') and name not in ('path_input','path_completed','path_preserved','path_authority','e_input','e_completed','e_preserved','efailure_authority','z3_input','z3_completed','z3_preserved','zfailure_authority','stylefailure_authority'):
     target=name.removeprefix('path_'); shutil.copyfile(op/target,pr/target)
    elif name.startswith('zombie_') and name not in ('zombie_input','zombie_completed','zombie_preserved','zombie_authority','path_input','path_completed','path_preserved','path_authority','e_input','e_completed','e_preserved','efailure_authority','z3_input','z3_completed','z3_preserved','zfailure_authority','stylefailure_authority'):
     target=name.removeprefix('zombie_'); shutil.copyfile(oz/target,zr/target)
    elif name.startswith('continuation_') and name!='continuation_authority':
     target=name.removeprefix('continuation_'); shutil.copyfile(origcont/target,cont/target)
    elif name not in ('freeze_sha256','configure_completed','authority','continuation_authority','holdir_input','holdir_completed','holdir_preserved','zombie_input','zombie_completed','zombie_preserved','zombie_authority','path_input','path_completed','path_preserved','path_authority','e_input','e_completed','e_preserved','efailure_authority','z3_input','z3_completed','z3_preserved','zfailure_authority','stylefailure_authority'):
     shutil.copyfile(orig/name,failed/name)
   (failed.parent/'configure').mkdir()
   shutil.copyfile(orig.parent/'configure/COMPLETED.json',failed.parent/'configure/COMPLETED.json')
   for name in ('current-build-authority-002.json','continuation-authority-001.json','holdir-authority-001.json','zombie-authority-001.json','path-authority-001.json','e-authority-001.json','z3-authority-001.json'):
    shutil.copyfile(root/relative/name,dest/name)
   inventory=dict(snap['generated'])
   with patch.dict(g,ROOT=fake,generated_inventory=lambda:inventory,
                   source_authority=lambda:snap['source'],
                   bootstrap_identities=lambda stage:snap['bootstrap'],
                   tool_identities=lambda:dict(snap['tools'], eprover={k:snap['e_runtime'][k] for k in ('path','resolved','sha256','dynamic')}, z3_tptp={k:snap['z_runtime'][k] for k in ('path','resolved','sha256','dynamic')})):
    self.assertEqual(g['execution_env']()['HOLDIR'],str(g['WORKTREE']))
    g['verify_continuation']()
    with patch.dict(g,execution_env=lambda:dict(snap['next_env'],HOLDIR='/wrong')):
     with self.assertRaisesRegex(ValueError,'frozen inputs'): g['verify_continuation']()
    (receipt/'original-00').write_bytes(b'tampered')
    with self.assertRaisesRegex(ValueError,'preserved descriptor'): g['verify_continuation']()
if __name__=='__main__': unittest.main()
