import hashlib, pathlib, sys, types, unittest
root=pathlib.Path('.agent-files/tasks/evidence/TASK_05/e-runner-001')
pins={'test_continuation.py':'26e902e1b28cb166acf78872f66f65008fba816266abe2f83ab0e3339518a5a2',
      'test_e.py':'846983dc423fb4a3fc3415d7f790b015e15c002696dfc94e1a4a954285d27253'}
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
