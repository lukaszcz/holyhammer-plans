import hashlib,json,sys,tempfile,types,unittest
from pathlib import Path
from unittest.mock import patch
HERE=Path(__file__).resolve().parent
p=HERE/'runner.py';data=p.read_bytes()
assert hashlib.sha256(data).hexdigest()=='57061cf2042bea00f82535450e71fdce1ec876c4ad86f756f9809eac8ff3b5c9'
m=types.ModuleType('targeted_test');m.__file__=str(p);exec(compile(data,str(p),'exec'),m.__dict__)
class Targeted(unittest.TestCase):
 def test_config_setup_then_unset_environment_and_manifest(self):
  with tempfile.TemporaryDirectory() as temp:
   root=Path(temp); work=root/'work'; out=root/'out'; work.mkdir();out.mkdir()
   setup=out/'config-setup';setup.mkdir()
   with patch.multiple(m,WORK=work,OUT=out):
    env={'HOLDIR':'/wrong','PATH':'/usr/bin','HOL4_HAMMER_DIR':'/old'}
    cwd,argv,_,info=m.command('config-setup',env,setup)
    fixture=setup/'fixture'; manifest=json.loads((fixture/'inventory.json').read_text())
    self.assertEqual([x['name'] for x in manifest['entries']],['list','arithmetic','missing'])
    self.assertEqual(manifest['entries'][0]['loadability'],{'kind':'unverified'})
    self.assertEqual(manifest['coverage']['srcfiles'],['arithmetic','list'])
    self.assertEqual(env['HOLDIR'],str(fixture/'holdir'))
    self.assertEqual(info['manifest'],m.digest(fixture/'inventory.json'))
    with self.assertRaisesRegex(ValueError,'not complete'):
     m.command('unset',env,root)
    (setup/'COMPLETED.json').write_text('{}')
    env={'HOLDIR':'/wrong','HOL4_HAMMER_DIR':'/old'}
    with patch.object(m,'verify_setup',return_value={}):
     cwd,argv,_,_=m.command('unset',env,root)
    self.assertNotIn('HOLDIR',env);self.assertNotIn('HOL4_HAMMER_DIR',env)
    self.assertEqual(env['HHCONFIG_TEST_UNSET_OS_HOLDIR'],'1')
    self.assertEqual(env['PATH'],str(fixture/'path'))
 def test_exclusive_preflight_failure_has_no_child(self):
  with tempfile.TemporaryDirectory() as temp:
   out=Path(temp)/'out';argv=['runner.py','--phase','unset','--runner-sha256','0'*64,
    '--authority',str(Path(temp)/'missing'),'--authority-sha256','0'*64]
   with patch.multiple(m,OUT=out,VERIFIED_RUNNER_SHA256='0'*64,create=True),patch.object(sys,'argv',argv):
    with self.assertRaises(ValueError):m.main()
    d=out/'unset';self.assertTrue((d/'STARTED.json').is_file())
    self.assertTrue((d/'FAILED.json').is_file());self.assertFalse((d/'PID.json').exists())
    with self.assertRaises(FileExistsError):m.main()
 def test_stage_rejects_symlink(self):
  with tempfile.TemporaryDirectory() as temp:
   root=Path(temp);stage=root/'stage';stage.mkdir();(stage/'link').symlink_to(root)
   with patch.object(m,'FAULT',stage):
    with self.assertRaisesRegex(ValueError,'symlink'):m.stage_files()
 def test_missing_markers_and_runtime_drift_rejected(self):
  with tempfile.TemporaryDirectory() as temp:
   d=Path(temp); log=d/'output.log'
   log.write_text('child has no HOLDIR environment variable ... OK\n')
   with self.assertRaisesRegex(ValueError,'marker'):m.validate_output('unset',d)
   log.write_text('child has no HOLDIR environment variable ... OK\n'
                  'evaluation coverage uses the compiled HOL root ... OK\n')
   m.validate_output('unset',d)
   before={k:{} for k in ('source','untracked','library','bootstrap','tools',
                          'env','inputs','generated','stage','historical_stage','fixture','status')}
   after=dict(before);after['bootstrap']={'changed':True}
   with self.assertRaisesRegex(ValueError,'bootstrap'):
    m.verify_after(before,after,'unset')
 def test_fault_requires_all_modes_and_matching_hashes(self):
  with tempfile.TemporaryDirectory() as temp:
   d=Path(temp);(d/'output.log').write_text('controller completed\n')
   modes=d/'modes';modes.mkdir()
   (modes/'COMPLETED.json').write_text(json.dumps({'before':{},'after':{}}))
   for mode in ('before','reserved','writing','written','writefail','closefail'):
    log=modes/(mode+'.log');log.write_text('instrumented debug fault '+mode+' OK\n')
    (modes/(mode+'.json')).write_text(json.dumps({'exit':0,'log_sha256':m.digest(log)}))
   m.validate_output('fault-run',d)
   log=modes/'closefail.log'; receipt=modes/'closefail.json'
   for value in ('instrumented debug fault closefail FAILED\nunrelated OK\n',
                 'instrumented debug fault closefail\nunrelated OK\n',
                 'instrumented debug fault closefail OK\n'*2):
    log.write_text(value);receipt.write_text(json.dumps({'exit':0,'log_sha256':m.digest(log)}))
    with self.assertRaisesRegex(ValueError,'fault mode incomplete'):
     m.validate_output('fault-run',d)
 def test_marker_cannot_be_duplicated(self):
  with tempfile.TemporaryDirectory() as temp:
   d=Path(temp);(d/'output.log').write_text(
    'concurrent debug output allocation passed\n'*2+
    'failed debug output write cleanup passed\n')
   with self.assertRaisesRegex(ValueError,'duplicate marker'):
    m.validate_output('concurrent-run',d)
 def test_setup_receipts_bind_fixture_and_output(self):
  with tempfile.TemporaryDirectory() as temp:
   out=Path(temp);d=out/'config-setup';d.mkdir();root=d/'fixture';m.fixture(root)
   (d/'output.log').write_text('dump reports provenance ... OK\n')
   names=('STARTED.json','PREFLIGHT.json','PID.json','output.log',
          'SAMPLES.json','EXIT.json','AFTER.json')
   for name in names:
    if name!='output.log': (d/name).write_text('{}')
   fake=types.SimpleNamespace(clean=lambda x:True)
   with patch.object(m,'OUT',out):
    (d/'AFTER.json').write_text(json.dumps({'fixture':m.fixture_files()}))
    (d/'COMPLETED.json').write_text(json.dumps({'phase':'config-setup',
      'receipts':{n:m.digest(d/n) for n in names}}))
    m.verify_setup(fake)
    (root/'inventory.json').write_text('tampered')
    with self.assertRaisesRegex(ValueError,'fixture drift'):m.verify_setup(fake)
    (d/'PID.json').unlink()
    with self.assertRaises(FileNotFoundError):m.verify_setup(fake)
 def test_missing_predecessor_fails_closed(self):
  with tempfile.TemporaryDirectory() as temp, patch.object(m,'OUT',Path(temp)):
   with self.assertRaisesRegex(ValueError,'predecessor not complete'):
    m.verify_predecessor(None,'fault-run')
 def test_concurrent_predecessor_rejects_substituted_executable(self):
  with tempfile.TemporaryDirectory() as temp:
   root=Path(temp);out=root/'out';d=out/'concurrent-build';d.mkdir(parents=True)
   work=root/'work'; target=work/'src/holyhammer/debug-output-test/selftest.exe'
   target.parent.mkdir(parents=True);target.write_bytes(b'original')
   rel=str(target.relative_to(work));generated={rel:{'sha256':m.digest(target)}}
   after={'generated':generated,'stage':{},'historical_stage':{},'fixture':{},'bootstrap':{},'source':{},'tools':{}}
   names=('STARTED.json','PREFLIGHT.json','PID.json','output.log',
          'SAMPLES.json','EXIT.json','AFTER.json')
   for n in names:(d/n).write_text(json.dumps(after) if n=='AFTER.json' else '{}')
   (d/'COMPLETED.json').write_text(json.dumps({'phase':'concurrent-build',
    'receipts':{n:m.digest(d/n) for n in names}}))
   base=types.SimpleNamespace(clean=lambda _:True,generated_inventory=lambda:generated,
    bootstrap_identities=lambda _:{},source_authority=lambda:{},tool_identities=lambda:{})
   with patch.multiple(m,OUT=out,WORK=work,stage_files=lambda *args:{},historical_stages=lambda:{},fixture_files=lambda:{}):
    m.verify_predecessor(base,'concurrent-run')
    target.write_bytes(b'substituted')
    with self.assertRaisesRegex(ValueError,'predecessor executable drift'):
     m.verify_predecessor(base,'concurrent-run')
 def test_predecessor_rejects_either_historical_stage_mutation(self):
  with tempfile.TemporaryDirectory() as temp:
   root=Path(temp);out=root/'out';d=out/'fault-prepare';d.mkdir(parents=True)
   work=root/'work';work.mkdir()
   for n in ('001','002'):
    stage=work/('src/holyhammer/task05_debug_fault_'+n)
    stage.mkdir(parents=True);(stage/'source').write_text('original '+n)
   base=types.SimpleNamespace(clean=lambda _:True,generated_inventory=lambda:{},
    bootstrap_identities=lambda _:{},source_authority=lambda:{},tool_identities=lambda:{})
   with patch.multiple(m,OUT=out,WORK=work,FAULT=work/'new-stage',fixture_files=lambda:{}):
    after={'generated':{},'stage':{},'historical_stage':m.historical_stages(),
           'fixture':{},'bootstrap':{},'source':{},'tools':{}}
    names=('STARTED.json','PREFLIGHT.json','PID.json','output.log',
           'SAMPLES.json','EXIT.json','AFTER.json')
    for name in names:
     (d/name).write_text(json.dumps(after) if name=='AFTER.json' else '{}')
    (d/'COMPLETED.json').write_text(json.dumps({'phase':'fault-prepare',
     'receipts':{name:m.digest(d/name) for name in names}}))
    m.verify_predecessor(base,'fault-build')
    for n in ('001','002'):
     path=work/('src/holyhammer/task05_debug_fault_'+n)/'source'
     previous=path.read_text();path.write_text('tampered')
     with self.assertRaisesRegex(ValueError,'predecessor inputs drift'):
      m.verify_predecessor(base,'fault-build')
     path.write_text(previous)
 def test_selftest_build_allows_only_expected_input_change(self):
  keys=('source','untracked','library','bootstrap','tools','env','inputs',
        'generated','stage','historical_stage','fixture','status')
  before={k:{} for k in keys};after={k:{} for k in keys}
  before['inputs']={'src/holyhammer/selftest.exe':'old','other':'same'}
  after['inputs']={'src/holyhammer/selftest.exe':'new','other':'same'}
  after['generated']={'src/holyhammer/selftest.exe':'value'}
  m.verify_after(before,after,'selftest-build')
  after['inputs']['other']='tampered'
  with self.assertRaisesRegex(ValueError,'immutable input drift'):
   m.verify_after(before,after,'selftest-build')
 def test_selftest_build_noop_rejected_and_backup_verified(self):
  with tempfile.TemporaryDirectory() as temp:
   root=Path(temp);work=root/'work';work.mkdir();out=root/'out';out.mkdir();gen={}
   for name in m.SELFTEST_ARTIFACTS:
    path=work/name;path.parent.mkdir(parents=True,exist_ok=True);path.write_text('old')
    st=path.stat();gen[name]={'kind':'file','size':st.st_size,
     'mode':st.st_mode & 0o7777,'sha256':m.digest(path)}
   with patch.object(m,'WORK',work):
    m.invalidate_selftest(out,{'generated':gen})
    self.assertTrue(all(not (work/n).exists() for n in m.SELFTEST_ARTIFACTS))
    self.assertEqual((out/'selftest-original-0').read_text(),'old')
    (out/'PID.json').write_text('{}')
    (out/'EXIT.json').write_text(json.dumps({'returncode':0}))
    with self.assertRaisesRegex(ValueError,'not regenerated'):
     m.validate_rebuilt_selftest(out)
    exe=work/m.SELFTEST_ARTIFACTS[0];desc=work/m.SELFTEST_ARTIFACTS[1]
    exe.write_text('wrong wrapper');desc.write_text('$(HOLDIR)/src/holyhammer/selftest.sml')
    with self.assertRaisesRegex(ValueError,'wrapper does not load target'):
     m.validate_rebuilt_selftest(out)
    exe.write_text(str(work/'bin/hol')+' run selftest\n')
    m.validate_rebuilt_selftest(out)
 def test_selftest_build_rejects_undeclared_generated_changes(self):
  keys=('source','untracked','library','bootstrap','tools','env','inputs',
        'generated','stage','historical_stage','fixture','status')
  before={k:{} for k in keys};after={k:{} for k in keys}
  before['inputs']={'src/holyhammer/selftest.exe':'old'}
  after['inputs']={'src/holyhammer/selftest.exe':'new'}
  after['generated']={'unexpected':'changed'}
  with self.assertRaisesRegex(ValueError,'undeclared generated drift'):
   m.verify_after(before,after,'selftest-build')
 def test_setup_predecessor_allows_only_new_prepared_fixture(self):
  with tempfile.TemporaryDirectory() as temp:
   root=Path(temp);out=root/'out';out.mkdir();d=root/'.agent-files/tasks/evidence/TASK_05/targeted-run-003/selftest-build';d.mkdir(parents=True)
   work=root/'work';exe=work/'src/holyhammer/selftest.exe';exe.parent.mkdir(parents=True);exe.write_bytes(b'new')
   gen={str(exe.relative_to(work)):{'sha256':m.digest(exe)}}
   after={'generated':gen,'stage':{},'historical_stage':{},'fixture':{},'bootstrap':{},'source':{},'tools':{}}
   invalid={}
   for i,n in enumerate(m.SELFTEST_ARTIFACTS):
    copy=d/('selftest-original-%d'%i);copy.write_bytes(b'old');invalid[n]={'sha256':m.digest(copy)}
   names=('STARTED.json','PREFLIGHT.json','PID.json','output.log',
          'SAMPLES.json','EXIT.json','AFTER.json','INVALIDATED.json','INVALIDATION_COMPLETE.json')
   for n in names:
    data=after if n=='AFTER.json' else {'artifacts':invalid} if n=='INVALIDATED.json' else {}
    (d/n).write_text(json.dumps(data))
   (d/'COMPLETED.json').write_text(json.dumps({'phase':'selftest-build',
    'receipts':{n:m.digest(d/n) for n in names}}))
   base=types.SimpleNamespace(clean=lambda _:True,generated_inventory=lambda:gen,
    bootstrap_identities=lambda _:{},source_authority=lambda:{},tool_identities=lambda:{})
   with patch.multiple(m,ROOT=root,OUT=out,WORK=work,stage_files=lambda *args:{},historical_stages=lambda:{},fixture_files=lambda:{'new':'fixture'}):
    with self.assertRaisesRegex(ValueError,'predecessor inputs drift'):
     m.verify_predecessor(base,'config-setup')
    m.verify_predecessor(base,'config-setup',True)
    with self.assertRaisesRegex(ValueError,'fixture exception scope'):
     m.verify_predecessor(base,'concurrent-run',True)
 def test_prepared_fixture_must_match_generated_hashes(self):
  expected={'config':'c','manifest':'m'}
  m.validate_prepared_fixture({'holdir/etc/hammer-config':'c','inventory.json':'m'},expected)
  with self.assertRaisesRegex(ValueError,'unexpected prepared fixture'):
   m.validate_prepared_fixture({'holdir/etc/hammer-config':'c','inventory.json':'tampered'},expected)
if __name__=='__main__':unittest.main()
