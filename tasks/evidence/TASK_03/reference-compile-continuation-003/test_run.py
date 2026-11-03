import tempfile,types,unittest
from pathlib import Path
p=Path(__file__).with_name('run.py');m=types.ModuleType('runner');m.__file__=str(p);exec(compile(p.read_bytes(),str(p),'exec'),m.__dict__)

class Tests(unittest.TestCase):
 def test_cache_inventory_rejects_symlink_and_preserves_mode(self):
  with tempfile.TemporaryDirectory() as tmp:
   d=Path(tmp);p=d/'a';p.write_text('data');p.chmod(0o640)
   self.assertEqual(m.cache_inventory(d)['a']['mode'],0o640)
   p.unlink();p.symlink_to('/etc/passwd')
   with self.assertRaises(ValueError):m.cache_inventory(d)
 def test_narrow_overlay_command(self):
  fake=types.SimpleNamespace(H=Path('/r/ref'),R=Path('/r'))
  cmd=m.build_command(fake,Path('/tmp/ref'),Path('/tmp/cache'),Path('/r/parent/cache'))
  self.assertEqual(cmd.count('--bind'),3)
  self.assertIn('--no_prereqs',cmd);self.assertEqual(cmd[-1],'selftest.exe')
  self.assertIn('/dev/urandom',cmd);self.assertNotIn('/r/parent',cmd)

if __name__=='__main__':unittest.main()
