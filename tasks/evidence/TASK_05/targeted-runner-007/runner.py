#!/usr/bin/env python3
"""Source-bound, individually authorized TASK05 targeted fixture phases."""
import argparse, hashlib, json, os, re, stat, sys, types
from pathlib import Path
ROOT=Path('/home/lukasz/work/HOL/worktrees/holyhammer')
WORK=ROOT/'.agent-files/task05-integration-002'
HERE=Path(__file__).resolve().parent
OUT=ROOT/'.agent-files/tasks/evidence/TASK_05/targeted-run-007'
FAULT=WORK/'src/holyhammer/task05_debug_fault_003'
OLD_FAULT=WORK/'src/holyhammer/task05_debug_fault_001'
BASE=ROOT/'.agent-files/tasks/evidence/TASK_05/z3style-runner-001/runner.py'
BASE_SHA='5d2ff56af737c5a2b9330f2ff3e7d3ac3b3f695059bd84e291b7daf32ec2a9cb'
BASE_INPUT=ROOT/'.agent-files/tasks/evidence/TASK_05/z3style-finalinput-001/INPUT.json'
BASE_INPUT_SHA='4165c526ef49cae623ce9aaff5a2eb52fa9aef9fd9b8e854c8274c8afda14f2f'
PHASES=('selftest-build','config-setup','unset','concurrent-build','concurrent-run','fault-prepare',
        'fault-build','fault-run')
def digest(path): return hashlib.sha256(Path(path).read_bytes()).hexdigest()
def load_base():
 raw=BASE.read_bytes()
 if hashlib.sha256(raw).hexdigest()!=BASE_SHA: raise ValueError('base drift')
 m=types.ModuleType('targeted_base');m.__file__=str(BASE)
 exec(compile(raw,str(BASE),'exec'),m.__dict__)
 m.COMMIT='dcd9219fb78fb02882c2d50a537c7e041f7b75e7'
 m.TREE='a381c468c82482ac1f3dbd0eaae1d0325f7fe356'
 return m
def stage_files(stage=None):
 if stage is None: stage=FAULT
 if not stage.exists() and not stage.is_symlink(): return {}
 if stage.is_symlink() or not stage.is_dir(): raise ValueError('invalid stage')
 result={}
 for path in sorted(stage.rglob('*')):
  if path.is_symlink(): raise ValueError('stage symlink')
  if path.is_file(): result[str(path.relative_to(stage))]=digest(path)
  elif not path.is_dir(): raise ValueError('invalid stage member')
 return result
def historical_stages():
 return {n:stage_files(WORK/('src/holyhammer/task05_debug_fault_'+n))
         for n in ('001','002')}
def fixture_files():
 root=OUT/'config-setup/fixture'
 if not root.exists(): return {}
 if root.is_symlink() or not root.is_dir(): raise ValueError('fixture root')
 result={}
 for path in sorted(root.rglob('*')):
  if path.is_symlink(): raise ValueError('fixture symlink')
  if path.is_file(): result[str(path.relative_to(root))]=digest(path)
  elif not path.is_dir(): raise ValueError('fixture member')
 return result

def source_and_runtime(base,phase,check_phase=True,ignore_fixture=False):
 if digest(BASE_INPUT)!=BASE_INPUT_SHA: raise ValueError('prior input drift')
 base.verify_e(json.loads(BASE_INPUT.read_bytes()))
 status=base.git('status','--porcelain=v1','--untracked-files=all').decode().splitlines()
 allowed={'?? src/holyhammer/hhMonotonic.so',
  '?? src/holyhammer/test-data/__pycache__/readiness_fixture_owner.cpython-312.pyc',
  '?? tools/__pycache__/hammer-phase4cpython-312.pyc',
  '?? tools/__pycache__/hammer-readinesscpython-312.pyc'}
 untracked={}
 for item in status:
  if item in allowed:
   path=WORK/item[3:]
   if path.is_symlink() or not stat.S_ISREG(path.lstat().st_mode):
    raise ValueError('invalid untracked file: '+item)
   untracked[item[3:]]=digest(path)
 for item in status:
  if item in allowed: continue
  if not any(item.startswith('?? src/holyhammer/task05_debug_fault_'+n+'/') for n in ('001','002','003')):
   raise ValueError('unexpected source status: '+item)
 if base.git('rev-parse','HEAD').decode().strip()!=base.COMMIT: raise ValueError('commit')
 if base.git('rev-parse','HEAD^{tree}').decode().strip()!=base.TREE: raise ValueError('tree')
 stage=stage_files()
 if check_phase and phase in ('fault-build','fault-run') and not stage: raise ValueError('stage absent')
 if check_phase and phase=='fault-prepare' and stage: raise ValueError('stage already present')
 library=WORK/'src/holyhammer/hhMonotonic.so'
 if library.is_symlink() or not stat.S_ISREG(library.lstat().st_mode): raise ValueError('library')
 config=[Path(base.execution_env()['HOME'])/'.hol4/hammer/config',WORK/'etc/hammer-config']
 if any(p.exists() or p.is_symlink() for p in config): raise ValueError('config override')
 descriptor=WORK/'src/holyhammer/.hol/objs/hhProver.uo'
 test_descriptor=WORK/'src/holyhammer/debug-output-test/.hol/objs/selftest.uo'
 if ('$(HOLDIR)/src/holyhammer/hhProver.sml' not in descriptor.read_text() or
     '$(HOLDIR)/src/holyhammer/hhProver' not in test_descriptor.read_text()):
  raise ValueError('debug fixture source binding')
 names=['src/holyhammer/.hol/objs/hhProver.uo',
        'src/holyhammer/debug-output-test/.hol/objs/selftest.uo',
        'src/holyhammer/selftest.exe','src/holyhammer/debug-output-test/concurrent.py',
        'src/holyhammer/debug-output-test/Holmakefile',
        'src/holyhammer/debug-output-test/selftest.sml',
        'tools/task05-debug-fault/prepare.py','tools/task05-debug-fault/run.py',
        'tools/task05-debug-fault/hhDebugFault.sml',
        'tools/task05-debug-fault/selftest.sml','tools/task05-debug-fault/Holmakefile']
 predecessor=(verify_setup(base) if phase=='unset' else verify_predecessor(base,phase,ignore_fixture)) if check_phase else None
 return {'predecessor':predecessor,'source':base.source_authority(),'generated':base.generated_inventory(),
         'stage':stage,'historical_stage':historical_stages(),
         'status':status,'untracked':untracked,'library':digest(library),
         'fixture':fixture_files(),'bootstrap':base.bootstrap_identities('integration'),
         'tools':base.tool_identities(),'env':base.execution_env(),
         'inputs':{n:digest(WORK/n) for n in names}}
def write(path,value):
 with path.open('x') as f: json.dump(value,f,sort_keys=True,indent=2);f.write('\n')
def fixture(root):
 root.mkdir(mode=0o700)
 (root/'home/.hol4/hammer').mkdir(parents=True)
 (root/'holdir/etc').mkdir(parents=True)
 (root/'holdir/etc/hammer-config').write_text(
  'priority = system\nplain = system value\nsystem.only = system only\n')
 entries=[]
 for name,sub in [('list','one'),('arithmetic','two'),('missing','two')]:
  stem=str(root/'holdir/src'/sub/(name+'Theory'))
  entries.append({'name':name,'source':stem,'object_stem':stem,'data':stem+'.dat',
   'hash':'fixture','parents':[],'parent_closure':[],
   'loadability':{'kind':'unverified'}})
 manifest={'schema':'hh-theory-inventory-v1','entries':entries,
  'coverage':{'srcfiles':['arithmetic','list'],
   'dat_theories':['arithmetic','list','missing'],'certified':[],
   'excluded':[],'partial':True}}
 (root/'inventory.json').write_text(json.dumps(manifest,separators=(',',':')))
 return {'manifest':digest(root/'inventory.json'),
         'config':digest(root/'holdir/etc/hammer-config')}
def command(phase,env,directory):
 holmake=str(WORK/'bin/Holmake'); hh=WORK/'src/holyhammer'
 if phase=='selftest-build':
  return hh,[holmake,'selftest.exe'],600,{}
 if phase=='config-setup':
  root=directory/'fixture'; prepared=fixture(root)
  env.update({'HOL4_HAMMER_PRIORITY':'environment',
   'HOL4_HAMMER_MANGLED_KEY':'environment','HOL4_HAMMER_TIMEOUT':'22',
   'HOL4_HAMMER_FILTER':'none','HOL4_HAMMER_LEARNING_AUTOMATIC':'true',
   'HOL4_HAMMER_LEARNING_BASE_DIR':str(root/'environment-base'),
   'HOL4_HAMMER_LEARNING_COMMIT_INTERVAL':'13',
   'HOL4_HAMMER_LEARNING_COMPACTION_JOURNAL_BYTES':'76543210',
   'HOL4_HAMMER_LEARNING_COMPACTION_SNAPSHOT_FACTOR':'5',
   'HOL4_HAMMER_LEARNING_DERIVED_CACHE':'true',
   'HOL4_EPROVER_EXECUTABLE':str(root/'env-exec'),
   'HOL4_HAMMER_DIR':str(root/'state'),'HHCONFIG_TEST_ROOT':str(root),
   'HOL4_THEORY_INVENTORY':str(root/'inventory.json'),
   'HOLDIR':str(root/'holdir'),'PATH':str(root/'path')})
  return hh,[str(hh/'selftest.exe')],180,prepared
 if phase=='unset':
  root=OUT/'config-setup/fixture'
  verify_setup(load_base())
  if not root.is_dir() or root.is_symlink(): raise ValueError('fixture missing')
  env.pop('HOLDIR',None)
  for key in list(env):
   if key.startswith('HOL4_HAMMER_'): env.pop(key)
  env.update({'HHCONFIG_TEST_ROOT':str(root),
   'HHCONFIG_ENV_DEFAULT_TEST':'environment-eval',
   'HHCONFIG_TEST_UNSET_OS_HOLDIR':'1',
   'HOL4_HAMMER_EVAL_DIR':'environment-eval',
   'HOL4_THEORY_INVENTORY':str(root/'inventory.json'),
   'HOL4_SCRATCH':str(root/'unset-holdir-scratch'),
   'PATH':str(root/'path')})
  return hh,[str(hh/'selftest.exe')],180,{}
 if phase=='concurrent-build':
  return hh/'debug-output-test',[holmake],600,{}
 if phase=='concurrent-run':
  return hh/'debug-output-test',['/usr/bin/python3','-B','concurrent.py'],600,{}
 if phase=='fault-prepare':
  return WORK,['/usr/bin/python3','-B',str(WORK/'tools/task05-debug-fault/prepare.py'),
   '--source',str(hh/'hhProver.sml'),'--runtime',str(WORK),
   '--stage',str(FAULT)],180,{}
 if phase=='fault-build':
  return FAULT,[holmake,'--holstate='+str(WORK/'bin/hol.state0'),'selftest.exe'],600,{}
 if phase=='fault-run':
  manifest=FAULT/'MANIFEST.json'
  return FAULT,['/usr/bin/python3','-B',str(WORK/'tools/task05-debug-fault/run.py'),
   '--stage',str(FAULT),'--manifest-sha256',digest(manifest),
   '--output',str(directory/'modes')],900,{}
 raise ValueError('phase')
SELFTEST_ARTIFACTS=('src/holyhammer/selftest.exe',
                    'src/holyhammer/.hol/objs/selftest.uo')
SELFTEST_GENERATED=set(SELFTEST_ARTIFACTS)|{
 'src/holyhammer/.hol/make-deps/selftest.sml.d',
 'src/holyhammer/.hol/logs/selftest.exe',
 'src/holyhammer/.hol/locks/selftest.exe.lock',
 'src/holyhammer/.hol/locks/selftest.uo.lock'}
def invalidate_selftest(directory,before):
 saved={}
 for index,name in enumerate(SELFTEST_ARTIFACTS):
  path=WORK/name;st=path.lstat();expected=before['generated'][name]
  if (path.is_symlink() or not stat.S_ISREG(st.st_mode) or
      expected.get('kind')!='file' or st.st_size!=expected['size'] or
      stat.S_IMODE(st.st_mode)!=expected['mode'] or digest(path)!=expected['sha256']):
   raise ValueError('selftest artifact drift: '+name)
  data=path.read_bytes();copy=directory/('selftest-original-%d'%index)
  with copy.open('xb') as out: out.write(data)
  if digest(copy)!=expected['sha256']: raise ValueError('selftest copy failed')
  saved[name]=expected
 write(directory/'INVALIDATED.json',{'artifacts':saved})
 for name in SELFTEST_ARTIFACTS:
  path=WORK/name;st=path.lstat();expected=saved[name]
  if (path.is_symlink() or not stat.S_ISREG(st.st_mode) or
      st.st_size!=expected['size'] or stat.S_IMODE(st.st_mode)!=expected['mode'] or
      digest(path)!=expected['sha256']): raise ValueError('selftest changed before unlink')
  path.unlink()
 if any(os.path.lexists(WORK/name) for name in SELFTEST_ARTIFACTS):
  raise ValueError('selftest invalidation incomplete')
 write(directory/'INVALIDATION_COMPLETE.json',{'absent':list(SELFTEST_ARTIFACTS)})

def validate_rebuilt_selftest(directory):
 invalidated=json.loads((directory/'INVALIDATION_COMPLETE.json').read_bytes())
 if invalidated!={'absent':list(SELFTEST_ARTIFACTS)}:
  raise ValueError('selftest invalidation proof missing')
 result=json.loads((directory/'EXIT.json').read_bytes())
 if result.get('returncode')!=0 or not (directory/'PID.json').is_file():
  raise ValueError('selftest build process incomplete')
 exe=WORK/SELFTEST_ARTIFACTS[0]; descriptor=WORK/SELFTEST_ARTIFACTS[1]
 if exe.is_symlink() or not exe.is_file() or descriptor.is_symlink() or not descriptor.is_file():
  raise ValueError('selftest artifacts not regenerated')
 wrapper=exe.read_text(); source='$(HOLDIR)/src/holyhammer/selftest.sml'
 if (str(WORK/'bin/hol') not in wrapper or ' run ' not in wrapper or
     not re.search(r'\bselftest\s*$',wrapper,re.MULTILINE)):
  raise ValueError('selftest wrapper does not load target')
 if source not in descriptor.read_text():
  raise ValueError('selftest descriptor not bound to source')


def validate_output(phase,directory):
 text=(directory/'output.log').read_text(errors='replace')
 markers={'config-setup':['dump reports provenance'],
          'unset':['child has no HOLDIR environment variable',
                   'evaluation coverage uses the compiled HOL root'],
          'concurrent-run':['concurrent debug output allocation passed',
                            'failed debug output write cleanup passed']}
 for marker in markers.get(phase,[]):
  lines=[line for line in text.splitlines() if marker in line]
  if len(lines)!=1: raise ValueError('missing or duplicate marker: '+marker)
  if phase in ('config-setup','unset') and 'OK' not in lines[0]:
   raise ValueError('assertion marker lacks OK: '+marker)
 if phase=='fault-run':
  modes=directory/'modes'
  completed=json.loads((modes/'COMPLETED.json').read_bytes())
  if completed['before']!=completed['after']: raise ValueError('fault input drift')
  for mode in ('before','reserved','writing','written','writefail','closefail'):
   receipt=json.loads((modes/(mode+'.json')).read_bytes())
   log=modes/(mode+'.log'); content=log.read_text(errors='replace')
   lines=[line for line in content.splitlines() if 'instrumented debug fault '+mode in line]
   if (receipt['exit']!=0 or receipt['log_sha256']!=digest(log) or
       len(lines)!=1 or 'OK' not in lines[0] or 'FAILED' in lines[0]):
    raise ValueError('fault mode incomplete: '+mode)

def verify_setup(base):
 directory=OUT/'config-setup'
 if not (directory/'COMPLETED.json').is_file(): raise ValueError('config setup not complete')
 completed=json.loads((directory/'COMPLETED.json').read_bytes())
 names=('STARTED.json','PREFLIGHT.json','PID.json','output.log',
        'SAMPLES.json','EXIT.json','AFTER.json')
 if completed.get('phase')!='config-setup' or set(completed.get('receipts',{}))!=set(names):
  raise ValueError('invalid setup receipt')
 for name in names:
  if digest(directory/name)!=completed['receipts'][name]:
   raise ValueError('setup receipt drift: '+name)
 if not base.clean(json.loads((directory/'EXIT.json').read_bytes())):
  raise ValueError('unclean setup owner')
 after=json.loads((directory/'AFTER.json').read_bytes())
 if fixture_files()!=after['fixture']: raise ValueError('setup fixture drift')
 validate_output('config-setup',directory)
 return {'completed_sha256':digest(directory/'COMPLETED.json'),
         'after_sha256':digest(directory/'AFTER.json')}

def verify_predecessor(base,phase,ignore_fixture=False):
 if ignore_fixture and phase!='config-setup': raise ValueError('fixture exception scope')
 previous={'config-setup':'selftest-build','fault-build':'fault-prepare','fault-run':'fault-build',
           'concurrent-run':'concurrent-build'}.get(phase)
 if previous is None: return None
 directory=(ROOT/'.agent-files/tasks/evidence/TASK_05/targeted-run-003/selftest-build'
            if previous=='selftest-build' else OUT/previous)
 if not (directory/'COMPLETED.json').is_file(): raise ValueError('predecessor not complete')
 completed=json.loads((directory/'COMPLETED.json').read_bytes())
 names=('STARTED.json','PREFLIGHT.json','PID.json','output.log',
        'SAMPLES.json','EXIT.json','AFTER.json')
 if previous=='selftest-build': names=names+('INVALIDATED.json','INVALIDATION_COMPLETE.json')
 if completed.get('phase')!=previous or set(completed.get('receipts',{}))!=set(names):
  raise ValueError('invalid predecessor receipt')
 for name in names:
  if digest(directory/name)!=completed['receipts'][name]:
   raise ValueError('predecessor receipt drift: '+name)
 if not base.clean(json.loads((directory/'EXIT.json').read_bytes())):
  raise ValueError('unclean predecessor owner')
 after=json.loads((directory/'AFTER.json').read_bytes())
 if (base.generated_inventory()!=after['generated'] or
     stage_files()!=after['stage'] or historical_stages()!=after['historical_stage'] or
     (not ignore_fixture and fixture_files()!=after['fixture']) or
     base.bootstrap_identities('integration')!=after['bootstrap'] or
     base.source_authority()!=after['source'] or
     base.tool_identities()!=after['tools']):
  raise ValueError('predecessor inputs drift')
 if previous=='selftest-build':
  invalidated=json.loads((directory/'INVALIDATED.json').read_bytes())['artifacts']
  if set(invalidated)!=set(SELFTEST_ARTIFACTS): raise ValueError('invalidated artifacts')
  for index,name in enumerate(SELFTEST_ARTIFACTS):
   if digest(directory/('selftest-original-%d'%index))!=invalidated[name]['sha256']:
    raise ValueError('preserved selftest artifact drift')
 if phase in ('config-setup','concurrent-run'):
  target=(WORK/'src/holyhammer/selftest.exe' if phase=='config-setup' else
          WORK/'src/holyhammer/debug-output-test/selftest.exe')
  if target.is_symlink() or not target.is_file(): raise ValueError('concurrent executable')
  rel=str(target.relative_to(WORK)); recorded=after['generated'].get(rel)
  if not recorded or recorded.get('sha256')!=digest(target):
   raise ValueError('predecessor executable drift')
 return {'phase':previous,'completed_sha256':digest(directory/'COMPLETED.json'),
         'after_sha256':digest(directory/'AFTER.json')}

def verify_after(before,after,phase):
 for key in ('source','untracked','library','bootstrap','tools','env','historical_stage'):
  if before[key]!=after[key]: raise ValueError('immutable input drift: '+key)
 old_inputs=dict(before['inputs']);new_inputs=dict(after['inputs'])
 if phase=='selftest-build':
  old_inputs.pop('src/holyhammer/selftest.exe');new_inputs.pop('src/holyhammer/selftest.exe')
 if old_inputs!=new_inputs: raise ValueError('immutable input drift: inputs')
 if phase=='selftest-build':
  old={k:v for k,v in before['generated'].items() if k not in SELFTEST_GENERATED}
  new={k:v for k,v in after['generated'].items() if k not in SELFTEST_GENERATED}
  if old!=new: raise ValueError('undeclared generated drift')
 elif phase not in ('concurrent-build','fault-build','fault-prepare'):
  if before['generated']!=after['generated']: raise ValueError('generated drift')
 if phase not in ('fault-build','fault-prepare') and before['stage']!=after['stage']:
  raise ValueError('stage drift')
 if phase not in ('config-setup','unset') and before['fixture']!=after['fixture']:
  raise ValueError('fixture drift')
 if phase not in ('fault-build','fault-prepare') and before['status']!=after['status']:
  raise ValueError('source status drift')

def validate_prepared_fixture(snapshot,info):
 if snapshot!={'holdir/etc/hammer-config':info['config'],
               'inventory.json':info['manifest']}:
  raise ValueError('unexpected prepared fixture')

def main():
 ap=argparse.ArgumentParser();ap.add_argument('--phase',choices=PHASES,required=True)
 ap.add_argument('--runner-sha256',required=True);ap.add_argument('--authority',type=Path,required=True)
 ap.add_argument('--authority-sha256',required=True);args=ap.parse_args()
 if OUT.is_symlink(): raise ValueError('unsafe output')
 OUT.mkdir(mode=0o700,exist_ok=True); directory=OUT/args.phase;directory.mkdir(mode=0o700)
 write(directory/'STARTED.json',{'phase':args.phase,'argv':sys.argv,'no_child':True})
 try:
  if globals().get('VERIFIED_RUNNER_SHA256')!=args.runner_sha256 or digest(__file__)!=args.runner_sha256:
   raise ValueError('runner pin')
  raw=args.authority.read_bytes()
  if hashlib.sha256(raw).hexdigest()!=args.authority_sha256: raise ValueError('authority pin')
  authority=json.loads(raw); base=load_base()
  if (authority['phase']!=args.phase or authority['runner_sha256']!=args.runner_sha256 or
      authority['launcher_sha256']!=digest(HERE/'launch.py')):
   raise ValueError('authority mismatch')
  if source_and_runtime(base,args.phase)!=authority['runtime']: raise ValueError('runtime drift')
  base.capacity('targeted',True);owner=base.owner_module(base.OWNER_SHA)
  env=base.execution_env();cwd,argv,timeout,fixture_info=command(args.phase,env,directory)
  prepared_fixture=fixture_files() if args.phase=='config-setup' else None
  if prepared_fixture is not None: validate_prepared_fixture(prepared_fixture,fixture_info)
  write(directory/'PREFLIGHT.json',{'cwd':str(cwd),'command':argv,'env':env,
   'timeout':timeout,'fixture':fixture_info,'authority_sha256':args.authority_sha256})
  current=source_and_runtime(base,args.phase,ignore_fixture=args.phase=='config-setup')
  if args.phase=='config-setup':
   if fixture_files()!=prepared_fixture: raise ValueError('prepared fixture drift')
   current['fixture']={}
  if current!=authority['runtime']: raise ValueError('prelaunch drift')
  base.capacity('targeted',True)
  if args.phase=='selftest-build': invalidate_selftest(directory,authority['runtime'])
  os.chdir(cwd);base.WORKTREE=cwd
  base.run_owned(owner,args.phase,argv,env,directory,timeout)
  base.WORKTREE=WORK
  validate_output(args.phase,directory)
  if args.phase=='selftest-build': validate_rebuilt_selftest(directory)
  if args.phase=='config-setup':
   config=directory/'fixture/home/.hol4/hammer/config'
   config.write_text('# no eval.dir here\n')
  after=source_and_runtime(base,args.phase,check_phase=False)
  verify_after(authority['runtime'],after,args.phase)
  write(directory/'AFTER.json',after)
  names=('STARTED.json','PREFLIGHT.json','PID.json','output.log',
         'SAMPLES.json','EXIT.json','AFTER.json')
  if args.phase=='selftest-build': names=names+('INVALIDATED.json','INVALIDATION_COMPLETE.json')
  write(directory/'COMPLETED.json',{'phase':args.phase,
   'receipts':{name:digest(directory/name) for name in names}})
 except BaseException as e:
  write(directory/'FAILED.json',{'error':repr(e),'no_retry':True});raise
if __name__=='__main__':main()
