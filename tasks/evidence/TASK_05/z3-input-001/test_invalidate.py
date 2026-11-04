import hashlib, json, tempfile, types, unittest
from pathlib import Path
from unittest.mock import patch
HERE=Path(__file__).resolve().parent
p=HERE/'invalidate.py'; b=p.read_bytes()
assert hashlib.sha256(b).hexdigest()=='afa83e77e2866674871353209bb576b6804cab8094717f18cc55122d332433db'
m=types.ModuleType('invalidate'); m.__file__=str(p)
exec(compile(b,str(p),'exec'),m.__dict__)
class Tests(unittest.TestCase):
 def setup_fixture(self, root):
  work=root/'work'; here=root/'input'; here.mkdir(); output=root/'output'
  gen={}
  for name in m.NAMES+m.PRESERVE_ONLY:
   path=work/m.BASE/name; path.parent.mkdir(parents=True,exist_ok=True)
   path.write_bytes(name.encode()); gen[m.BASE+name]={'kind':'file','sha256':m.sha(path.read_bytes()), 'size':path.stat().st_size, 'mode':path.stat().st_mode & 0o7777}
  so=work/m.BASE/'hhMonotonic.so'; so.write_bytes(b'library')
  ep=root/'eprover'; ep.write_bytes(b'prover'); ep.chmod(0o700)
  zp=root/'z3'; zp.write_bytes(b'z3'); zp.chmod(0o700)
  frozen={'z_runtime':{'path':str(zp),'resolved':str(zp.resolve()),'mode':0o700,'sha256':m.sha(b'z3'),'dynamic':{}},'e_runtime':{'path':str(ep),'resolved':str(ep.resolve()),'mode':0o700,'sha256':m.sha(b'prover'),'dynamic':{}},'commit':'commit','tree':'tree','status':'status','source':'source',
          'generated':gen,'untracked':{'sha256':m.sha(b'library'), 'mode':so.stat().st_mode & 0o7777, 'resolved':str(so.resolve())},'provenance':{}}
  data=json.dumps(frozen).encode(); (here/'INPUT.json').write_bytes(data)
  runner=root/'runner.py'; runner.write_text('')
  return work,here,output,runner,frozen,data
 def execute(self, drift=False, library_symlink=False, mode_drift=False):
  with tempfile.TemporaryDirectory() as temp:
   work,here,output,runner,frozen,data=self.setup_fixture(Path(temp))
   if drift: (work/m.BASE/m.NAMES[0]).write_bytes(b'changed')
   if mode_drift: (work/m.BASE/m.NAMES[0]).chmod(0o600)
   if library_symlink:
    so=work/m.BASE/'hhMonotonic.so'; replacement=so.with_name('replacement')
    so.rename(replacement); so.symlink_to(replacement.name)
   fake={'git':lambda *args: ({'rev-parse':lambda: (frozen['tree'] if args[1]=='HEAD^{tree}' else frozen['commit']).encode(), 'status':lambda:b'status'}[args[0]]()),
         'source_authority':lambda:'source','generated_inventory':lambda:frozen['generated'],
         'digest':lambda p:m.sha(p.read_bytes())}
   def fake_exec(code,g): g.update(fake)
   with patch.multiple(m,WORK=work,HERE=here,OUTPUT=output,RUNNER=runner,
       INPUT_SHA=m.sha(data),RUNNER_SHA=m.sha(b'')), patch('builtins.exec',side_effect=fake_exec):
    if drift or library_symlink or mode_drift:
     with self.assertRaises(ValueError): m.main()
     self.assertTrue((output/'FAILED.json').exists())
     self.assertTrue(all((work/m.BASE/n).exists() for n in m.NAMES))
    else:
     m.main(); self.assertTrue((output/'COMPLETED.json').exists())
     self.assertTrue(all(not (work/m.BASE/n).exists() for n in m.NAMES))
     self.assertEqual((output/'original-00').read_bytes(),m.NAMES[0].encode())
     self.assertEqual((output/'original-01').read_bytes(),m.PRESERVE_ONLY[0].encode())
     self.assertTrue((work/m.BASE/m.PRESERVE_ONLY[0]).exists())
 def test_success_preserves_before_removal(self): self.execute()
 def test_drift_stops_before_any_removal(self): self.execute(True)
 def test_library_symlink_stops_before_removal(self): self.execute(library_symlink=True)
 def test_mode_drift_stops_before_removal(self): self.execute(mode_drift=True)
if __name__=='__main__': unittest.main()
