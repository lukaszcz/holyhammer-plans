import hashlib, tempfile, types, unittest
from pathlib import Path
from unittest.mock import patch
HERE=Path(__file__).resolve().parent
raw=(HERE/'runner.py').read_bytes()
assert hashlib.sha256(raw).hexdigest()=='f3a2a22c0f9cec69a6dec0e2097e7a19deed8da7e7cfc2427a945a4de169080e'
g={'__name__':'etest','__file__':str(HERE/'runner.py')}
exec(compile(raw,g['__file__'],'exec'),g)
class EIdentity(unittest.TestCase):
 def test_config_precedence_and_executable_drift(self):
  with tempfile.TemporaryDirectory() as tmp:
   root=Path(tmp); home=root/'home'; home.mkdir(); work=root/'work'; work.mkdir()
   e=root/'eprover'; e.write_bytes(b'executable'); e.chmod(0o755)
   digest=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
   lib=root/'lib.so'; lib.write_bytes(b'library')
   info={'path':str(e),'resolved':str(e.resolve()),'mode':0o755,
         'sha256':digest(e),'dynamic':{str(lib):digest(lib)}}
   def tools(): return {'eprover':{'path':str(e),'resolved':str(e.resolve()),
                           'sha256':digest(e),'dynamic':{str(lib):digest(lib)}}}
   with patch.dict(g,E_PROVER=e,WORKTREE=work,tool_identities=tools,
                   execution_env=lambda:{'HOME':str(home)}):
    g['verify_e']({'e_runtime':info})
    config=home/'.hol4/hammer/config'; config.parent.mkdir(parents=True)
    config.write_text('prover.e.executable = /wrong\n')
    with self.assertRaisesRegex(ValueError,'override selected E'):
     g['verify_e']({'e_runtime':info})
    config.unlink(); system=work/'etc/hammer-config'
    system.parent.mkdir(); system.write_text('prover.e.executable = /wrong\n')
    with self.assertRaisesRegex(ValueError,'override selected E'):
     g['verify_e']({'e_runtime':info})
    system.unlink(); lib.write_bytes(b'changed library')
    with self.assertRaisesRegex(ValueError,'dependencies drift'):
     g['verify_e']({'e_runtime':info})
    lib.write_bytes(b'library'); e.write_bytes(b'changed')
    with self.assertRaisesRegex(ValueError,'dependencies drift'):
     g['verify_e']({'e_runtime':info})
if __name__=='__main__': unittest.main()
