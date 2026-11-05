#!/usr/bin/env python3
"""Six-process M2 arithmetic using the established extractor and contract."""
import hashlib,json,types
from pathlib import Path
R=Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_09');out=R/'m2-it-six-process-002';sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
def module(path,expected,name):
 raw=path.read_bytes()
 if hashlib.sha256(raw).hexdigest()!=expected:raise ValueError('source differs '+str(path))
 m=types.ModuleType(name);exec(compile(raw,str(path),'exec'),m.__dict__);return m
report=module(R/'warm-timing-report-proposal-001/report.py','c61d7606f43d7f35c6bae4d1fab499361b8180d5d0bdd640b13f363370fda68d','extractor');math=module(R.parent/'TASK_04/contract_math.py','6693c422747c005eede8eb9cf1a9aae3df55df8462908f5ffd07371a2201f10c','contract')
inputs=json.loads((out/'INPUTS.json').read_bytes());done=json.loads((out/'COMPLETED.json').read_bytes());pins=json.loads((out/'PINS.json').read_bytes())
if done['order']!=inputs['order'] or done['pins_sha256']!=sha(out/'PINS.json'):raise ValueError('screen completion differs')
for p,h in pins.items():
 if sha(Path(p))!=h:raise ValueError('pinned input changed: '+p)
rows=[]
for slot in inputs['order']:
 d=out/slot;receipt_path=d/'SLOT.json'
 if sha(receipt_path)!=done['slot_sha256'][slot]:raise ValueError('slot receipt differs')
 receipt=json.loads(receipt_path.read_bytes());planpath=out/(slot+'.json')
 if sha(planpath)!=inputs['plans'][slot] or receipt['plan_sha256']!=inputs['plans'][slot] or receipt['exit_sha256']!=sha(d/'EXIT.json') or receipt['command_sha256']!=sha(d/'COMMAND.json'):raise ValueError('slot binding differs')
 owner=json.loads((d/'EXIT.json').read_bytes());samples=json.loads((d/'SAMPLES.json').read_bytes())
 if owner['returncode']!=0 or owner['timeout'] is not False or owner['group_clean'] is not True or owner['error'] is not None or owner['interrupted_signal'] is not None or owner['surviving_group_after_leader'] is not False or owner['observed_live_or_unknown_descendants']!=[] or owner['clock_monitor']['stable'] is not True or samples['failures'] or samples['late_signals']:raise ValueError('unclean owner')
 plan=report.parse(planpath.read_bytes())
 for role,path in plan['outputs'].items():
  if sha(Path(path))!=receipt['output_hashes'][role]:raise ValueError('output changed '+role)
 result=report.parse(Path(plan['outputs']['result']).read_bytes());phase=report.parse(report.pinned(plan['phase']['path'],plan['phase']['sha256']))
 if result['slot']!=slot or result['arm']!=plan['arm'] or result['audit_relation']['actual_sha256']!=receipt['output_hashes']['audit'] or result['audit_relation']['reference_sha256']!=plan['qualified_audit']['sha256']:raise ValueError('semantic result differs')
 rows.append(report.extract(Path(plan['outputs']['log']).read_bytes(),plan,result,phase))
goals=rows[0]['goals']
if any(row['goals']!=goals for row in rows):raise ValueError('goal order differs')
reference=[x for x in rows if x['arm']=='natural'];candidate=[x for x in rows if x['arm']=='candidate']
if len(reference)!=3 or len(candidate)!=3:raise ValueError('arm counts differ')
def values(group,metric):
 return [v for row in group for v in row['warm'][metric[5:]]] if metric.startswith('warm:') else [row[metric] for row in group]
metrics=['process_first','charged_first']+['warm:'+g for g in goals];comparisons={m:math.compare(values(reference,m),values(candidate,m)) for m in metrics}
passed=all(item['pass'] for comparison in comparisons.values() for item in comparison.values())
result={'goals':goals,'rows':rows,'comparison':comparisons,'ratio_pass':passed,'order':inputs['order'],'scope':'M2 three fresh processes per arm; interleaved natural reference; noise assessment separate; matched data from earlier runtime diagnostic only'}
path=out/'REPORT.json'
with path.open('x') as stream:json.dump(result,stream,indent=2,sort_keys=True,default=str);stream.write('\n')
print('report',sha(path),'ratio_pass',passed)
