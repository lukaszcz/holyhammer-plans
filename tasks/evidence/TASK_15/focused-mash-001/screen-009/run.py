from pathlib import Path
import importlib.util, json, os, signal, statistics, subprocess, sys
from decimal import Decimal
root=Path('.agent-files/tasks/evidence/TASK_15/focused-mash-001')
screen=root/'screen-009'
spec=importlib.util.spec_from_file_location('report',screen/'report.py')
report=importlib.util.module_from_spec(spec)
spec.loader.exec_module(report)
def check_inputs(label):
    with (screen/f'input-check-{label}.log').open('w') as log:
        subprocess.run(['sha256sum','-c',str(screen/'inputs.sha256')],
                       stdout=log,stderr=subprocess.STDOUT,check=True)

def run():
    natural=[report.read('natural',0,i) for i in range(3)]
    if any(x['rankings'] != natural[0]['rankings'] for x in natural[1:]):
        raise ValueError('reused reference rankings differ')
    for state in (0,1024,4096,8192):
        heap=root/'runtime'/'tmp'/f'task13-state-{state}'
        sha=screen/f'heap-{state}.sha256'
        with (screen/f'build-{state}.log').open('w') as log:
            proc=subprocess.Popen(['unshare','--user','--map-root-user','--mount','--propagation','private',str(root/'profile.sh'),'build',str(state),'0'],stdout=log,stderr=subprocess.STDOUT,start_new_session=True)
            try:
                code=proc.wait(timeout=600)
            except BaseException:
                try: os.killpg(proc.pid,signal.SIGKILL)
                except ProcessLookupError: pass
                proc.wait()
                raise
            if code: raise subprocess.CalledProcessError(code,proc.args)
        with sha.open('w') as log:
            subprocess.run(['sha256sum',str(heap)],stdout=log,check=True)
        print('built state',state,flush=True)
        for rotation in range(3):
            subprocess.run(['sha256sum','-c',str(sha)],check=True)
            subprocess.run(['python3','-B',str(screen/'trial.py'),'run',str(state),str(rotation),f'candidate-{state}-{rotation}'],check=True)
        heap.unlink()
        candidate=[report.read('candidate',state,i) for i in range(3)]
        if any(x['rankings'] != candidate[0]['rankings'] for x in candidate[1:]):
            raise ValueError('candidate rankings differ')
        values={key: ([x[key] for x in natural],[x[key] for x in candidate])
                for key in ('process','postload')}
        for goal in report.goals:
            values['warm:'+goal]=([t for x in natural for g,t in x['warm'] if g==goal],
                                 [t for x in candidate for g,t in x['warm'] if g==goal])
        results={}
        for key,(ref,cur) in values.items():
            for label,fn in [('median',statistics.median),('p95',report.percentile)]:
                baseline,measured=fn(ref),fn(cur)
                results[key+':'+label]={'reference':str(baseline),'candidate':str(measured),
                  'ratio':str(measured/baseline),'pass':measured <= Decimal('1.10')*baseline}
        (screen/f'state-{state}-report.json').write_text(json.dumps(results,indent=2,sort_keys=True)+'\n')
        failed=[k for k,v in results.items() if not v['pass']]
        print('state',state,'passed',len(results)-len(failed),'/',len(results),'failed',failed,flush=True)
        if failed: sys.exit(2)
    subprocess.run(['python3','-B',str(screen/'report.py')],check=True)

run()
