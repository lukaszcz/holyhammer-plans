"""Reuse the established independent M checks and shared clock receiver."""
from pathlib import Path
from decimal import Decimal
import json
import sys

HERE=Path(__file__).resolve().parent
IMAGE=Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-coarse-de95/.agent-files/coarse-de95-001')
SHARED=Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-lifecycle/.agent-files/task18-coalesced-reader-runtime-001')
sys.path.insert(0,str(SHARED/'boundary'))
import controller
import validator

def read(path): return json.loads(Path(path).read_text())
def need(condition,message): controller.require(condition,message)

def check_final_import_count(complete,first):
    actual=complete.get('final_import_calls')
    initial=first.get('import_calls')
    need(type(actual) is int and type(initial) is int and actual==initial,
         'late theory import drift')

def main():
    state=sys.argv[1]
    need(state in ("E","M"),"declared state")
    phase=state+"-diagnostic"
    fixed=read(HERE/'semantic-inputs.json')
    commands=read(HERE/'commands.json')
    launch=commands[phase]
    need(read(HERE/('rows/'+phase+'.started'))['command']==launch,'command drift')
    need(controller.sha(Path(fixed['checkpoints'][state]['path']))==fixed['checkpoints'][state]['sha256'],'M input drift')
    for name in ['oracles/candidate-mesh-'+state+'.json','qualification/states/'+state+'.txt']:
        item=fixed['assets'][name]
        need(controller.sha(Path(item['source']))==item['sha256'],'oracle drift')
    receipt=read(HERE/('rows/'+phase+'.json'))
    need(receipt['returncode']==0 and not any(receipt[k] for k in
         ['timed_out','interrupted','oom']) and receipt['max_rss_kib']<=8388608,
         'failed process/resource receipt')
    import run_phase
    run_phase.verify_inputs()
    run_phase.verify_completed(commands,list(commands).index(state+'-verification'),in_flight=state+'-verification')
    log=HERE/('rows/'+phase+'.log')
    events=controller.parse_events(log.read_bytes(),receipt,'candidate')
    need(len(events)==165,'exact candidate event count')
    need(events[0][0]=={'event':'candidate-entered'},'entry event')
    oracle=read(fixed['assets']['oracles/candidate-mesh-'+state+'.json']['source'])
    controls=dict(epoch='coarse-de95-'+state,row='candidate',method='mesh',state=state,rotation=0,n=128)
    for event,_ in events[1:]:
        need(all(type(event.get(k)) is type(v) and event[k]==v
                 for k,v in controls.items()),'fixed controls drift')
    first=events[1][0]
    need(first['event']=='public-first' and first['goal']==fixed['goals'][0] and
         first['ranking']==oracle['rankings'][fixed['goals'][0]],'first ranking drift')
    need(first['load_result']=='loaded' and type(first['active_expected']) is int and
         first['active_expected']==(8192 if state=='M' else 0) and first['preimport_captures']==0,'public M outcome')
    preload=[line.split() for line in (IMAGE/'rows/build-state.log').read_text().splitlines()
             if line.startswith('HH18_SCREEN_PRELOAD ')]
    need(len(preload)==1 and len(preload[0])==3,'actual image preload receipt')
    calls,ns=map(int,preload[0][1:])
    need(type(first['preloaded_calls']) is int and first['preloaded_calls']==calls==14,
         'frozen preloaded scope drift')
    controller.close(controller.dec(first['preloaded_seconds']),Decimal(ns)/Decimal(10**9))
    warm={goal:[] for goal in fixed['goals']}
    for i,(event,_) in enumerate(events[3:163]):
        goal=fixed['goals'][i%8]
        need(event['event']=='warm' and type(event['round']) is int and
             event['round']==i//8 and event['goal']==goal and
             event['ranking']==oracle['rankings'][goal],'individual warm ranking/order drift')
        warm[goal].append(str(controller.dec(event['seconds'],positive=True)))
    # The separate protocol parser and full text oracle are retained unchanged.
    independent=validator.protocol(log,'candidate')
    expected=Path(fixed['assets']['qualification/states/'+state+'.txt']['source'])
    need(independent[163]['event']=='learned-state' and
         independent[163]['snapshot']==expected.read_text(),'complete M projection drift')
    complete=events[-1][0]
    need(complete['event']=='complete' and all(type(complete[k]) is int and complete[k]==v
         for k,v in dict(cold_calls=1,warm_calls=160,nb_captures=1).items()),'completion counts')
    check_final_import_count(complete,first)
    clocks=controller.validate_row_clocks('candidate',receipt,events,warm)
    run_phase.verify_inputs()
    import analyze_coarse
    profile=analyze_coarse.analyze(log,state)
    print(json.dumps(dict(profile=profile,valid=True,diagnostic_only=True,complete_M_projection=True,
        log_sha256=controller.sha(log),parent_seconds=clocks['parent_seconds'],
        post_seconds=clocks['postload_seconds'],
        actual_preload_calls=calls,actual_preload_ns=ns)))

if __name__=='__main__': main()
