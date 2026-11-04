import ast,hashlib,json,os,sys,tempfile,types,unittest
from pathlib import Path
p=Path(__file__).with_name('run.py');tree=ast.parse(p.read_text());names={'sha','load','load_pinned_driver','save','record_capacity'};body=[x for x in tree.body if isinstance(x,ast.FunctionDef) and x.name in names];ns={'Path':Path,'hashlib':hashlib,'json':json,'types':types,'sys':sys,'os':os};exec(compile(ast.Module(body=body,type_ignores=[]),str(p),'exec'),ns)
class Tests(unittest.TestCase):
 def test_plan_checked_before_driver_execution(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);driver=root/'driver.py';plan=root/'plan.json';marker=root/'executed'
   driver.write_text('VALUE = 7\n');plan.write_text(json.dumps({'files':{str(driver):ns['sha'](driver)}}));expected=ns['sha'](plan)
   self.assertEqual(ns['load_pinned_driver'](plan,expected,driver).VALUE,7)
   driver.write_text('from pathlib import Path\nPath('+repr(str(marker))+').write_text("bad")\n')
   plan.write_text(json.dumps({'files':{str(driver):ns['sha'](driver)}}))
   with self.assertRaises(ValueError):ns['load_pinned_driver'](plan,expected,driver)
   self.assertFalse(marker.exists())
 def test_resource_snapshot_saved_after_check(self):
  class Controller:
   @staticmethod
   def resources(runtime,out):return {'memory_available':123}
  class Supervisor:
   @staticmethod
   def check_capacity(snapshot,start):
    if not start or snapshot['memory_available']!=123:raise ValueError('bad')
  with tempfile.TemporaryDirectory() as d:
   ns['record_capacity'](Supervisor,Controller,'runtime',d,'before',True)
   self.assertEqual(json.loads((Path(d)/'RESOURCES.before.json').read_text()),{'memory_available':123})
   with self.assertRaises(ValueError):ns['record_capacity'](Supervisor,Controller,'runtime',d,'after',False)
   self.assertFalse((Path(d)/'RESOURCES.after.json').exists())
if __name__=='__main__':unittest.main()
