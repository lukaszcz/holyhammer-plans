import ctypes,os,signal,subprocess,time
from pathlib import Path
assert ctypes.CDLL(None,use_errno=True).prctl(36,1,0,0,0)==0
fixture=Path('.agent-files/task05-integration-002/src/holyhammer/test-data/runner-forking-sleeper.sh').resolve()
script=Path('.agent-files/tasks/evidence/TASK_05/grandchild-fix-test-003/fixture.sml').resolve()
p=subprocess.Popen([str(fixture)],stdout=subprocess.PIPE,start_new_session=True,text=True)
try:
 child=int(p.stdout.readline()); os.killpg(p.pid,signal.SIGKILL); p.wait(timeout=5)
 end=time.monotonic()+3
 while Path('/proc/%d/stat'%child).read_text().split()[2]!='Z':
  if time.monotonic()>end: raise TimeoutError('no zombie')
  time.sleep(.01)
 subprocess.run(['/usr/local/bin/poly','--script',str(script),str(child),str(os.getpid())],check=True,timeout=10)
 os.waitpid(child,0)
finally:
 try: os.killpg(p.pid,signal.SIGKILL)
 except ProcessLookupError: pass
 p.wait()
 while True:
  try:
   pid,_=os.waitpid(-1,os.WNOHANG)
   if not pid: break
  except ChildProcessError: break
