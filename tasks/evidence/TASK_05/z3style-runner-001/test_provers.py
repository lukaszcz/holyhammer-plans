import hashlib,tempfile,unittest
from pathlib import Path
from unittest.mock import patch
HERE=Path(__file__).resolve().parent
raw=(HERE/'runner.py').read_bytes()
assert hashlib.sha256(raw).hexdigest()=='5d2ff56af737c5a2b9330f2ff3e7d3ac3b3f695059bd84e291b7daf32ec2a9cb'
g={'__name__':'ptest','__file__':str(HERE/'runner.py')}
exec(compile(raw,g['__file__'],'exec'),g)
class ProverIdentity(unittest.TestCase):
 def test_config_and_each_runtime_drift(self):
  with tempfile.TemporaryDirectory() as tmp:
   root=Path(tmp); home=root/'home'; home.mkdir(); work=root/'work'; work.mkdir()
   e=root/'eprover'; z=root/'z3_tptp'; lib=root/'lib.so'
   for p in (e,z,lib): p.write_bytes(p.name.encode()); p.chmod(0o755)
   def digest(p): return hashlib.sha256(p.read_bytes()).hexdigest()
   def info(p): return {'path':str(p),'resolved':str(p.resolve()),'mode':0o755,
                        'sha256':digest(p),'dynamic':{str(lib):digest(lib)}}
   snap={'e_runtime':info(e),'z_runtime':info(z)}
   def tools():
    return {key:{k:v for k,v in info(p).items() if k!='mode'}
            for key,p in (('eprover',e),('z3_tptp',z))}
   with patch.dict(g,E_PROVER=e,Z_PROVER=z,WORKTREE=work,tool_identities=tools,
                   execution_env=lambda:{'HOME':str(home)}):
    g['verify_e'](snap)
    for config in (home/'.hol4/hammer/config',work/'etc/hammer-config'):
     config.parent.mkdir(parents=True,exist_ok=True); config.write_text('override')
     with self.assertRaisesRegex(ValueError,'override selected E'): g['verify_e'](snap)
     config.unlink()
    for p in (e,z,lib):
     old=p.read_bytes(); p.write_bytes(b'mutated')
     with self.assertRaisesRegex(ValueError,'dependencies drift'): g['verify_e'](snap)
     p.write_bytes(old)
if __name__=='__main__': unittest.main()
