from pathlib import Path
import subprocess,json,datetime,sys
c=Path(__file__).resolve().parent
command=json.loads((c/'COMMAND.json').read_text())
with (c/'native.log').open('wb') as output:
    process=subprocess.Popen(command['argv'],cwd=command['cwd'],stdout=output,stderr=subprocess.STDOUT)
    (c/'STARTED.json').write_text(json.dumps({'actual_pid':process.pid,'time':datetime.datetime.now(datetime.timezone.utc).isoformat(),'command':command},indent=2)+'\n')
    print('ACTUAL_NATIVE_PID',process.pid,flush=True)
    code=process.wait()
(c/'EXIT.json').write_text(json.dumps({'actual_pid':process.pid,'exit_code':code,'time':datetime.datetime.now(datetime.timezone.utc).isoformat()},indent=2)+'\n')
print('ACTUAL_NATIVE_EXIT',code,flush=True)
sys.exit(code)
