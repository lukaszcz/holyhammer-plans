import json,pathlib,hashlib,collections
from decimal import Decimal as D
OLD='/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-coarse-de95/.agent-files/coarse-de95-001'
E=pathlib.Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_18/coarse-de95-001')
def read(p):return json.loads(pathlib.Path(p).read_text(),parse_float=D)
def sha(p):return hashlib.sha256(pathlib.Path(str(p).replace(OLD,str(E))).read_bytes()).hexdigest()
def seconds(n):return D(n)/10**9
src=read(E/'SOURCE.json'); result=read(E/'RESULT.json');cmd=read(E/'commands.json');fixed=read(E/'semantic-inputs.json')
assert sha(E/'SOURCE.json')==result['SOURCE_sha256']
pre=read(pathlib.Path(src['prior_current_candidate_source']).parent/'module-preimages.json')['files']
assert len(pre)==40 and all(src['files'][x['actual']]==x['sha256'] for x in pre)
last=0
for phase in src['phase_order']:
 print('phase',phase,flush=True)
 r=read(E/f'rows/{phase}.json');done=read(E/f'rows/{phase}.done')
 assert r['returncode']==0 and not any(r[k] for k in ('timed_out','oom','interrupted'))
 assert last<r['started_ns']<r['finished_ns'];last=r['finished_ns']
 assert r['finished_ns']-r['started_ns']<600*10**9 and r['max_rss_kib']<=8388608
 assert read(E/f'rows/{phase}.started')['command']==cmd[phase]
 assert all(sha(p)==h for p,h in done.items())
 assert sha(E/f'rows/{phase}.json')==result['phases'][phase]['sha256']
out={}
print('receipts checked',flush=True)
for state in 'EM':
 print('state',state,flush=True)
 summ=read(E/f'SUMMARY-{state}.json'); log=E/f'rows/{state}-diagnostic.log';lines=log.read_text().splitlines()
 assert sha(log)==summ['raw_log_sha256']
 samples=[json.loads(x[len('COARSE_RESTORE '):]) for x in lines if x.startswith('COARSE_RESTORE ')]
 by=collections.defaultdict(list)
 for r in samples:
  assert r['finish_ns']-r['start_ns']==r['wall_ns'] and all(r[k]>=0 for k in r if k!='phase')
  by[r['phase']].append(r)
 def one(k):assert len(by[k])==1;return by[k][0]
 def dur(k):return sum(x['wall_ns'] for x in by[k])
 def inside(a,b):return b['start_ns']<=a['start_ns']<=a['finish_ns']<=b['finish_ns']
 public=one('public-restore-total');decode=one('v2-total')
 assert inside(public,one('observed-restore-total'))
 for k in summ['public_child_union_scope']:assert inside(one(k),public)
 intervals=sorted((one(k)['start_ns'],one(k)['finish_ns']) for k in summ['public_child_union_scope']);union=0;end=-1
 for a,b in intervals:union+=max(0,b-max(a,end));end=max(end,b)
 assert seconds(public['wall_ns']-union)==summ['public_unattributed_outside_inclusive_child_union_seconds']
 assert seconds(public['wall_ns'])==summ['public_restore_seconds']
 assert seconds(dur('observed-restore-total')-public['wall_ns'])==summ['outside_public_seconds']
 b={'outer-io/crc':dur('outer-io')+dur('crc'),'syntax-layout-lengths':0,'canonical-keys':dur('canonical-keys'),'certification-row-assembly':dur('certificates-init')+dur('rows-validate/rebind'),'checked-state-publication':dur('checked-restore-total'),'outer-owner-projection':dur('outer-projection'),'public-owner/model-residual':public['wall_ns']-dur('outer-io')-decode['wall_ns']}
 if state=='M':
  inner=[x for x in by['crc'] if inside(x,one('v2-parse'))];assert len(inner)==1
  b['syntax-layout-lengths']=dur('v2-parse')-inner[0]['wall_ns']+dur('v2-layout')+dur('v2-length-preflight')
 b['decoder-bookkeeping-residual']=public['wall_ns']-sum(b.values())
 assert all(v>=0 for v in b.values()) and sum(b.values())==public['wall_ns']
 assert {k:seconds(v) for k,v in b.items()}==summ['restore_exclusive_seconds']
 for k,v in summ['restore_inclusive_seconds'].items():assert seconds(dur(k))==v
 if state=='M':
  detail={k:dur(k) for k in ['active-projection-fold','count-freeze','inert-retained-fold','source-keys']}
  detail['other-df-publication-bookkeeping']=dur('checked-restore-total')-sum(detail.values())
  assert {k:seconds(v) for k,v in detail.items()}==summ['checked_restore_detail_seconds']
 totals={};counts={}
 for scope in ['first']+[f'warm/{i}' for i in range(160)]:
  rs=[r for r in samples if r['phase'].startswith(scope+'/')]
  parent=one(scope+'/public-ranking');assert all(inside(r,parent) for r in rs)
  totals[scope]=collections.defaultdict(int);counts[scope]=collections.Counter()
  for r in rs:
   k=r['phase'][len(scope)+1:];totals[scope][k]+=r['wall_ns'];counts[scope][k]+=1
  for k in ['public-ranking','prepare','mepo-view','mepo','numeric','nb','knn','finish','pure-mesh','resolve']:assert counts[scope][k]==1
  assert counts[scope]['freshness']==5 and counts[scope]['mepo-context']==int(scope=='first')
 assert dict(counts['first'])==summ['first_call_counts']
 assert {k:seconds(v) for k,v in totals['first'].items()}==summ['first_inclusive_seconds']
 for g,values in summ['warm_per_goal_mean_inclusive_seconds'].items():
  j=fixed['goals'].index(g)
  for k,v in values.items():assert sum(D(totals[f'warm/{i}'][k]) for i in range(j,160,8))/20/10**9==v
 ev=[json.loads(x[6:],parse_float=D) for x in lines if x.startswith('HHREF ')]
 assert len(ev)==165 and ev[0]=={'event':'candidate-entered'}
 oracle=read(fixed['assets'][f'oracles/candidate-mesh-{state}.json']['source'])
 assert ev[1]['ranking']==oracle['rankings'][fixed['goals'][0]]
 for i,e in enumerate(ev[3:163]):
  g=fixed['goals'][i%8];assert e['event']=='warm' and e['goal']==g and e['round']==i//8 and e['ranking']==oracle['rankings'][g] and D(e['seconds'])>0
 assert ev[163]['snapshot']==pathlib.Path(fixed['assets'][f'qualification/states/{state}.txt']['source']).read_text()
 assert ev[-1]['cold_calls']==1 and ev[-1]['warm_calls']==160 and ev[-1]['nb_captures']==1 and ev[-1]['final_import_calls']==ev[1]['import_calls']
 clock=ev[2]['clock']; assert clock['valid'] and clock['active']==0 and clock['pools_empty'] and clock['main_thread'] and clock['ordinary_begins']==clock['ordinary_ends'] and clock['charge_begins']==clock['charge_ends']
 receipt=read(E/f'rows/{state}-diagnostic.json');firsttime=receipt['events'][0]['ns']
 offset=0
 for line in lines:
  offset+=len(line.encode())+1
  if line.startswith('HHREF ') and json.loads(line[6:]).get('event')=='public-first':break
 publictime=next(x['ns'] for x in receipt['events'] if x['end']==offset)
 parent=D(publictime-receipt['started_ns'])/10**9+D(ev[1]['preloaded_seconds'])
 assert parent==D(summ['parent_seconds'])
 # Parent clock includes receiver boundary overhead; subtract measured excluded time, add frozen image preload charge.
 assert D(firsttime-receipt['started_ns'])/10**9+D(clock['elapsed_seconds'])-D(clock['excluded_seconds'])+D(ev[1]['preloaded_seconds'])==D(summ['post_seconds'])
 out[state]={'profile_samples':len(samples),'events':len(ev),'warm_calls':160,'goals':8,'exclusive_sum_ns':sum(b.values()),'unattributed_ns':public['wall_ns']-union,'raw_sha256':sha(log),'summary_sha256':sha(E/f'SUMMARY-{state}.json')}
print(json.dumps({'status':'PASS_DIAGNOSTIC_REVIEW','acceptance':False,'current_module_bindings':40,'phases':6,'states':out},indent=2))
