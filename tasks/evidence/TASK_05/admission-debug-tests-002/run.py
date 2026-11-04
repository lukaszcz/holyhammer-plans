import hashlib, sys, types, unittest, shutil
from pathlib import Path
root = Path('.agent-files/task05-admission-fix/tools/task05-debug-fault')
pins = {'prepare.py': 'd4e1f297b6ea2ad2dc6bea8c8dc7f249960a4aa1f4d50a3ac4a256d57947b464',
        'run.py': 'dde7f27d2bcfc54c4489b4ac28e0c3094f4eaae1a6e299bcc5f77f15859f88d4',
        'test_prepare.py': '768921086ed33d18cfe7e209c8a3454b6a8e18666ec692493465747ce513cf2e',
        'test_runner.py': '30aab31cbad39296d133144eacaafa65b0057f7f8ce9b1d42bce7e37256c9c79'}
extra = {root / 'test_writer_owner.sml':
         'c1f921978a310c06180d6d7ed0e0de2b980f298e7d6be1a93c179544bb46282d',
         root / 'hhDebugFault.sml':
         '88728b5664f807254a8cef7fb3d58f26ddd993e905f24ff514808adffdebae43',
         Path('/usr/local/bin/poly'):
         '1d7600bacb16cad6a5b6b6356b6972e6abb78f6a24c5c2c35f4b3f3d93ec2311'}
def check_extra():
 if Path(shutil.which('poly')).resolve() != Path('/usr/local/bin/poly'):
  raise ValueError('unexpected Poly executable')
 for path, expected in extra.items():
  if hashlib.sha256(path.read_bytes()).hexdigest() != expected:
   raise ValueError(str(path))
check_extra()
def read(name):
 p=(root/name).resolve(); b=p.read_bytes()
 if hashlib.sha256(b).hexdigest()!=pins[name]: raise ValueError(name)
 return p,b
def load(name, module):
 p,b=read(name); m=types.ModuleType(module); m.__file__=str(p)
 sys.modules[module]=m; exec(compile(b,str(p),'exec'),m.__dict__); return m
load('prepare.py','prepare')
suite=unittest.TestSuite()
for name in ('test_prepare.py','test_runner.py'):
 m=load(name,name[:-3]); suite.addTests(unittest.defaultTestLoader.loadTestsFromModule(m))
result=unittest.TextTestRunner(verbosity=2).run(suite)
for name in pins: read(name)
check_extra()
sys.exit(not result.wasSuccessful())
