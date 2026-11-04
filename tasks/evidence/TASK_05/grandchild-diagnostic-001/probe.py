import ctypes, json, os, signal, subprocess, time
from pathlib import Path
libc=ctypes.CDLL(None,use_errno=True)
assert libc.prctl(36,1,0,0,0)==0
script=Path('.agent-files/task05-integration-002/src/holyhammer/test-data/runner-forking-sleeper.sh').resolve()
p=subprocess.Popen([str(script)],stdout=subprocess.PIPE,start_new_session=True,text=True)
try:
 child=int(p.stdout.readline().strip())
 os.killpg(p.pid,signal.SIGKILL); status=p.wait(timeout=5)
 deadline=time.monotonic()+3
 while True:
  try:
   fields=Path('/proc/%d/stat'%child).read_text().split(); state=fields[2]; parent=int(fields[3])
  except FileNotFoundError:
   state=None; parent=None
  if state=='Z' or state is None or time.monotonic()>deadline: break
  time.sleep(0.01)
 try: os.kill(child,0); signal_zero=True
 except ProcessLookupError: signal_zero=False
 reaped,status_child=os.waitpid(child,0)
 print(json.dumps({'leader_exit':status,'child_pid':child,'state':state,
  'parent':parent,'owner_pid':os.getpid(),'signal_zero':signal_zero,
  'reaped_pid':reaped,'child_wait_status':status_child},sort_keys=True))
finally:
 try: os.killpg(p.pid,signal.SIGKILL)
 except ProcessLookupError: pass
 p.wait()
 while True:
  try:
   pid,_=os.waitpid(-1,os.WNOHANG)
   if not pid: break
  except ChildProcessError: break
