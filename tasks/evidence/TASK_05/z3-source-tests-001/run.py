import hashlib, pathlib, sys, types, unittest
root=pathlib.Path('.agent-files/tasks/evidence/TASK_05/z3-runner-001')
pins={'test_continuation.py':'32b0989b7cdd88cb4022586245b63d62af6f375d4e9299a20fcf00cfd0494b13',
      'test_provers.py':'fabf5ac287ae306e2bd35651a77835acbbdbece7fac81aa130987d2b9fc613d1'}
suite=unittest.TestSuite()
for name,expected in pins.items():
 p=(root/name).resolve(); data=p.read_bytes()
 if hashlib.sha256(data).hexdigest()!=expected: raise ValueError(name)
 module=types.ModuleType(name[:-3]); module.__file__=str(p)
 sys.modules[module.__name__]=module
 exec(compile(data,str(p),'exec'),module.__dict__)
 suite.addTests(unittest.defaultTestLoader.loadTestsFromModule(module))
result=unittest.TextTestRunner(verbosity=2).run(suite)
for name,expected in pins.items():
 if hashlib.sha256((root/name).read_bytes()).hexdigest()!=expected: raise ValueError(name)
sys.exit(not result.wasSuccessful())
