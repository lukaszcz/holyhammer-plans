#!/usr/bin/env python3
"""Preserve and invalidate reviewed partial HolyHammer descriptors."""
import hashlib, json, os, stat, traceback
from pathlib import Path
ROOT=Path('/home/lukasz/work/HOL/worktrees/holyhammer')
HERE=Path(__file__).resolve().parent
WORK=ROOT/'.agent-files/task05-integration-002'
INPUT_SHA='aaf93e77de5fd29e32ab041e600d15a3e05e51aacc93ffe0e83bb8c89415abc8'
RUNNER_SHA='80ead27b58eaace02c804ac77d0bdf380b8feca106f1fe8faa9cf4bc313ad1d3'
RUNNER=ROOT/'.agent-files/tasks/evidence/TASK_05/current-build-runner-002/runner.py'
OUTPUT=ROOT/'.agent-files/tasks/evidence/TASK_05/z3-invalidation-001'
BASE='src/holyhammer/'
NAMES=['selftest.log']
PRESERVE_ONLY=['.hol/logs/selftest.log']
def sha(data): return hashlib.sha256(data).hexdigest()
def write(name, obj):
 with (OUTPUT/name).open('x') as f: json.dump(obj,f,sort_keys=True,indent=2); f.write('\n')
def main():
 OUTPUT.mkdir(mode=0o700)
 write('STARTED.json', {'input_sha256':INPUT_SHA,'names':NAMES})
 done=[]
 try:
  raw=(HERE/'INPUT.json').read_bytes()
  if sha(raw)!=INPUT_SHA: raise ValueError('input receipt drift')
  frozen=json.loads(raw); source=RUNNER.read_bytes()
  if sha(source)!=RUNNER_SHA: raise ValueError('runner drift')
  g={'__file__':str(RUNNER),'__name__':'invalidation_runner'}
  exec(compile(source,str(RUNNER),'exec'),g)
  g['COMMIT']=frozen['commit']; g['TREE']=frozen['tree']
  if g['git']('rev-parse','HEAD').decode().strip()!=frozen['commit']:
   raise ValueError('commit drift')
  if g['git']('rev-parse','HEAD^{tree}').decode().strip()!=frozen['tree']:
   raise ValueError('tree drift')
  if g['git']('status','--porcelain=v1','--untracked-files=all').decode()!=frozen['status']:
   raise ValueError('status drift')
  if g['source_authority']()!=frozen['source']:
   raise ValueError('source drift')
  if g['generated_inventory']()!=frozen['generated']:
   raise ValueError('generated input drift')
  library=WORK/BASE/'hhMonotonic.so'; info=library.lstat()
  if (not stat.S_ISREG(info.st_mode) or library.is_symlink() or
      stat.S_IMODE(info.st_mode)!=frozen['untracked']['mode'] or
      str(library.resolve(strict=True))!=frozen['untracked']['resolved'] or
      g['digest'](library)!=frozen['untracked']['sha256']):
   raise ValueError('monotonic library drift')
  failed=ROOT/'.agent-files/tasks/evidence/TASK_05/current-build-run-002/integration'
  e=frozen['e_runtime']; ep=Path(e['path']); ei=ep.lstat()
  if (not stat.S_ISREG(ei.st_mode) or ep.is_symlink() or
      stat.S_IMODE(ei.st_mode)!=e['mode'] or str(ep.resolve(strict=True))!=e['resolved'] or
      g['digest'](ep)!=e['sha256']): raise ValueError('E executable drift')
  for path,expected in e['dynamic'].items():
   if g['digest'](Path(path))!=expected: raise ValueError('E library drift')
  z=frozen['z_runtime']; zp=Path(z['path']); zi=zp.lstat()
  if (not stat.S_ISREG(zi.st_mode) or zp.is_symlink() or
      stat.S_IMODE(zi.st_mode)!=z['mode'] or str(zp.resolve(strict=True))!=z['resolved'] or
      g['digest'](zp)!=z['sha256']): raise ValueError('Z3 executable drift')
  for path,expected in z['dynamic'].items():
   if g['digest'](Path(path))!=expected: raise ValueError('Z3 library drift')
  for name,expected in frozen['provenance'].items():
   path=(ROOT/'.agent-files/tasks/evidence/TASK_05/e-authority-001.json' if name=='zfailure_authority' else
         ROOT/'.agent-files/tasks/evidence/TASK_05/e-run-001/integration'/name.removeprefix('zfailure_') if name.startswith('zfailure_') else
         ROOT/'.agent-files/tasks/evidence/TASK_05/e-input-001/INPUT.json' if name=='e_input' else
         ROOT/'.agent-files/tasks/evidence/TASK_05/e-invalidation-001/COMPLETED.json' if name=='e_completed' else
         ROOT/'.agent-files/tasks/evidence/TASK_05/e-invalidation-001/PRESERVED.json' if name=='e_preserved' else
         ROOT/'.agent-files/tasks/evidence/TASK_05/path-authority-001.json' if name=='efailure_authority' else
         ROOT/'.agent-files/tasks/evidence/TASK_05/path-run-001/integration'/name.removeprefix('efailure_') if name.startswith('efailure_') else
         ROOT/'.agent-files/tasks/evidence/TASK_05/path-input-001/INPUT.json' if name=='path_input' else
         ROOT/'.agent-files/tasks/evidence/TASK_05/path-invalidation-001/COMPLETED.json' if name=='path_completed' else
         ROOT/'.agent-files/tasks/evidence/TASK_05/path-invalidation-001/PRESERVED.json' if name=='path_preserved' else
         ROOT/'.agent-files/tasks/evidence/TASK_05/zombie-authority-001.json' if name=='path_authority' else
         ROOT/'.agent-files/tasks/evidence/TASK_05/zombie-run-001/integration'/name.removeprefix('path_') if name.startswith('path_') else
         ROOT/'.agent-files/tasks/evidence/TASK_05/zombie-input-001/INPUT.json' if name=='zombie_input' else
         ROOT/'.agent-files/tasks/evidence/TASK_05/zombie-invalidation-001/COMPLETED.json' if name=='zombie_completed' else
         ROOT/'.agent-files/tasks/evidence/TASK_05/zombie-invalidation-001/PRESERVED.json' if name=='zombie_preserved' else
         ROOT/'.agent-files/tasks/evidence/TASK_05/holdir-authority-001.json' if name=='zombie_authority' else
         ROOT/'.agent-files/tasks/evidence/TASK_05/holdir-run-001/integration'/name.removeprefix('zombie_') if name.startswith('zombie_') else
         ROOT/'.agent-files/tasks/evidence/TASK_05/holdir-input-001/INPUT.json' if name=='holdir_input' else
         ROOT/'.agent-files/tasks/evidence/TASK_05/holdir-invalidation-001/COMPLETED.json' if name=='holdir_completed' else
         ROOT/'.agent-files/tasks/evidence/TASK_05/holdir-invalidation-001/PRESERVED.json' if name=='holdir_preserved' else
         HERE/'freeze.py' if name=='freeze_sha256' else
         ROOT/'.agent-files/tasks/evidence/TASK_05/continuation-authority-001.json' if name=='continuation_authority' else
         ROOT/'.agent-files/tasks/evidence/TASK_05/continuation-run-001/integration'/name.removeprefix('continuation_') if name.startswith('continuation_') else
         failed.parent/'configure/COMPLETED.json' if name=='configure_completed' else
         ROOT/'.agent-files/tasks/evidence/TASK_05/current-build-authority-002.json' if name=='authority' else failed/name)
   if g['digest'](path)!=expected: raise ValueError('provenance drift: '+name)
  for index,name in enumerate(NAMES+PRESERVE_ONLY):
   p=WORK/BASE/name; expected=frozen['generated'][BASE+name]
   st=p.lstat(); data=p.read_bytes()
   if not stat.S_ISREG(st.st_mode) or expected['kind']!='file' or sha(data)!=expected['sha256'] or st.st_size!=expected['size'] or stat.S_IMODE(st.st_mode)!=expected['mode']:
    raise ValueError('descriptor drift: '+name)
   saved=OUTPUT/('original-%02d'%index)
   with saved.open('xb') as f: f.write(data)
   if sha(saved.read_bytes())!=expected['sha256']: raise ValueError('copy failure')
  write('PRESERVED.json', {'entries':{n:frozen['generated'][BASE+n] for n in NAMES+PRESERVE_ONLY}})
  for name in NAMES:
   p=WORK/BASE/name; expected=frozen['generated'][BASE+name]
   info=p.lstat()
   if (not stat.S_ISREG(info.st_mode) or sha(p.read_bytes())!=expected['sha256'] or
       info.st_size!=expected['size'] or stat.S_IMODE(info.st_mode)!=expected['mode']):
    raise ValueError('descriptor drift before unlink: '+name)
   p.unlink(); done.append(name)
  write('COMPLETED.json', {'removed':done})
 except BaseException as e:
  write('FAILED.json', {'removed':done,'error':repr(e)})
  raise
if __name__=='__main__': main()
