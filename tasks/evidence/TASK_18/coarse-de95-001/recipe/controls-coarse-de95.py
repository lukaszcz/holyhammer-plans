from pathlib import Path
import json,hashlib,shutil,difflib
M=Path('/home/lukasz/work/HOL/worktrees/holyhammer'); A=M/'.agent-files/task18-lifecycle'; E=M/'.agent-files/task18-coarse-de95/.agent-files/coarse-de95-001'; OLD=M/'.agent-files/task18-coarse-text/.agent-files/coarse-text-001'; C=A/'.agent-files/task18-final-candidate-002'; S=Path((E/'STAGE.txt').read_text().strip()); P=A/'.agent-files/task18-coalesced-reader-runtime-002'
def put(p,s):p.write_text(s)
def sha(p):return hashlib.file_digest(open(p,'rb'),'sha256').hexdigest()
r=(OLD/'run_phase.py').read_text().replace('task18-coalesced-reader-runtime-001','task18-coalesced-reader-runtime-002')
r=r.replace("'M-diagnostic':[], 'M-verification':[]}","'E-diagnostic':[], 'E-verification':[],\n         'M-diagnostic':[], 'M-verification':[]}")
put(E/'run_phase.py',r)
# Keep the established eight-window M analysis and add only E shape and scoped legs.
s=(OLD/'analyze_coarse.py').read_text().replace('def analyze(path):','def analyze_m(path):')
s=s.replace("if line.startswith('COARSE_RESTORE ')]","if line.startswith('COARSE_RESTORE ')]\n    rows = [r for r in rows if '/' not in r['phase'] or\n            r['phase'] == 'rows-validate/rebind']\n    rows = [r for r in rows if r['phase'] != 'observed-restore-total']",1)
s+='''\n\ndef analyze(path, state):
    with Path(path).open() as stream:
        rows = [json.loads(line.split(' ',1)[1]) for line in stream
                if line.startswith('COARSE_RESTORE ')]
    for row in rows:
        need(set(row)==FIELDS and all(type(row[k]) is int and row[k]>=0
             for k in FIELDS-{'phase'}) and
             row['finish_ns']-row['start_ns']==row['wall_ns'], 'sample shape')
    observed=[r for r in rows if r['phase']=='observed-restore-total']
    public=[r for r in rows if r['phase']=='public-restore-total']
    need(len(observed)==len(public)==1 and contains(observed[0],public[0]),
         'actual outer/public restore intervals')
    if state=='M':
        result=analyze_m(path)
    else:
        restore=[r for r in rows if not r['phase'].startswith(('first/','warm/'))
                 and r['phase']!='observed-restore-total']
        expected={'public-restore-total':1,'outer-io':1,'crc':1,'v2-total':1,
                  'outer-projection':1,'serial-full-prepare':1,
                  'numeric-compile-worker':1,'model-attach':1}
        need(Counter(r['phase'] for r in restore)==Counter(expected),
             'exact empty restore shape')
        d={r['phase']:r for r in restore}; t={k:r['wall_ns'] for k,r in d.items()}
        need(all(contains(public[0],r) for r in restore) and
             contains(d['v2-total'],d['crc']) and
             contains(d['v2-total'],d['outer-projection']), 'empty placement')
        buckets={'outer-io/crc':t['outer-io']+t['crc'],
          'syntax-layout-lengths':0,'canonical-keys':0,
          'certification-row-assembly':0,'checked-state-publication':0,
          'outer-owner-projection':t['outer-projection'],
          'decoder-bookkeeping-residual':t['v2-total']-t['crc']-t['outer-projection'],
          'public-owner/model-residual':t['public-restore-total']-t['outer-io']-t['v2-total']}
        need(all(v>=0 for v in buckets.values()) and
             sum(buckets.values())==t['public-restore-total'],'empty eight buckets')
        result=dict(diagnostic_only=True,latency_acceptance=False,wall_ns=buckets,
                    inclusive_samples=restore)
    scoped=[r for r in rows if r['phase'].startswith(('first/','warm/'))]
    requests={}
    for scope in ['first']+['warm/'+str(i) for i in range(160)]:
        selected=[r for r in scoped if r['phase'].rsplit('/',1)[0]==scope]
        parents=[r for r in selected if r['phase'].endswith('/public-ranking')]
        need(len(parents)==1 and all(contains(parents[0],r) for r in selected),
             'request spans outside public call: '+scope)
        counts=Counter(r['phase'].rsplit('/',1)[1] for r in selected)
        need(counts['prepare']==counts['mepo-view']==counts['mepo']==
             counts['numeric']==counts['nb']==counts['knn']==counts['finish']==
             counts['pure-mesh']==counts['resolve']==1 and counts['freshness']>0,
             'actual provider call counts: '+scope)
        need(counts['mepo-context']==(1 if scope=='first' else 0),
             'cold context versus warm cache count')
        totals=Counter()
        for r in selected:totals[r['phase'].rsplit('/',1)[1]]+=r['wall_ns']
        requests[scope]=dict(call_counts=dict(counts),inclusive_wall_ns=dict(totals))
    need(len(scoped)==sum(sum(v['call_counts'].values()) for v in requests.values()),
         'extra scoped rows')
    result.update(observed_restore_ns=observed[0]['wall_ns'],
      actual_public_restore_ns=public[0]['wall_ns'],
      outside_public_restore_ns=observed[0]['wall_ns']-public[0]['wall_ns'],
      requests=requests,scoped_inclusive_samples=scoped,
      overlap_warning='Provider, freshness, numeric worker, CPU and GC spans are inclusive; never sum them or attribute worker time exclusively to the main thread.')
    return result
'''
put(E/'analyze_coarse.py',s)
fixed=json.loads((OLD/'semantic-inputs.json').read_text());fixed['scope']='Exactly two diagnostic E then M processes; no performance acceptance';fixed['checkpoints']={'M':{'path':fixed.pop('checkpoint'),'sha256':fixed.pop('checkpoint_sha256')},'E':{'path':str(A/'.agent-files/task18-v2-producer-005/materials/states/E.delta'),'sha256':'9b81219b29066e4ae41ad41363641db5b872a17a2ed04b15909e30f55872485a'}}
for key in ['oracles/candidate-mesh-E.json','qualification/states/E.txt']:
 p=Path(fixed['assets'][key.replace('-E','-M').replace('/E.txt','/M.txt')]['source'].replace('-M.json','-E.json').replace('/M.txt','/E.txt'))
 fixed['assets'][key]={'source':str(p),'sha256':sha(p)}
put(E/'semantic-inputs.json',json.dumps(fixed,indent=2)+'\n')
v=(OLD/'verify_m.py').read_text().replace(str(OLD),str(E)).replace('task18-coalesced-reader-runtime-001','task18-coalesced-reader-runtime-002')
v=v.replace('def main():','def main():\n    state=sys.argv[1]\n    need(state in ("E","M"),"declared state")\n    phase=state+"-diagnostic"')
v=v.replace("commands['M-diagnostic']","commands[phase]").replace("HERE/'rows/M-diagnostic.started'","HERE/('rows/'+phase+'.started')").replace("HERE/'rows/M-diagnostic.json'","HERE/('rows/'+phase+'.json')").replace("HERE/'rows/M-diagnostic.log'","HERE/('rows/'+phase+'.log')")
v=v.replace("fixed['checkpoint']","fixed['checkpoints'][state]['path']").replace("fixed['checkpoint_sha256']","fixed['checkpoints'][state]['sha256']")
v=v.replace("'oracles/candidate-mesh-M.json'","'oracles/candidate-mesh-'+state+'.json'").replace("'qualification/states/M.txt'","'qualification/states/'+state+'.txt'")
v=v.replace("'M-verification'","state+'-verification'").replace("epoch='current-M-coarse-text'","epoch='coarse-de95-'+state").replace("state='M'","state=state").replace("first['active_expected']==8192","first['active_expected']==(8192 if state=='M' else 0)")
v=v.replace('analyze_coarse.analyze(log)','analyze_coarse.analyze(log,state)')
put(E/'verify_state.py',v)
commands=json.loads((C/'commands.json').read_text());out={}
for n in ['build-state','export-image']:
 d=commands[n];d=json.loads(json.dumps(d).replace(str(C),str(E)));d['cwd']=str(S)
 if n=='build-state':d['argv'][-1]=str(S/'hhScreenRoles.uo')
 out[n]=d
for state in ['E','M']:
 d=json.loads(json.dumps(commands['M-diagnostic']).replace(str(C),str(E)));d['cwd']=str(S);d['env'].update(HHREF_STATE=state,HHREF_CHECKPOINT=fixed['checkpoints'][state]['path'],HHREF_EPOCH='coarse-de95-'+state)
 out[state+'-diagnostic']=d
 out[state+'-verification']={'argv':['/usr/bin/python3','-B',str(E/'verify_state.py'),state],'cwd':str(E),'env':{'HOLDIR':str(A),'HOME':'/home/lukasz','LANG':'C.UTF-8','PATH':'/usr/bin:/bin'}}
put(E/'commands.json',json.dumps(out,indent=2)+'\n')
# Reuse the approved finite current runtime map, excluding candidate-specific controls.
old=json.loads((C/'frozen-inputs.json').read_text());files={p:h for p,h in old['files'].items() if not p.startswith(str(C)+'/')}
# Current candidate receipt itself pins the established 40-module map and body.
for p in [C/'SOURCE.json',C/'module-preimages.json',C/'PREFIX-TRANSPORT.json',E/'PLAN.txt',E/'semantic-inputs.json',E/'commands.json',E/'run_phase.py',E/'verify_state.py',E/'analyze_coarse.py',E/'STAGE.txt',E/'normal-metadata.log',E/'normal-metadata-002.log',E/'normal-metadata-002.exit',S/'Holmakefile']:
 files[str(p)]=sha(p)
for directory in [E/'baseline',E/'private',E/'materials',S/'.hol/objs']:
 for p in directory.iterdir():
  if p.is_file():files[str(p)]=sha(p)
for item in fixed['assets'].values():files[item['source']]=item['sha256']
for item in fixed['checkpoints'].values():files[item['path']]=item['sha256']
source={'source_root':str(A),'source_revision':'de95f9e463c559e8494e999fc0b1506cfbe14c0b','diagnostic_only':True,'acceptance':False,'stage':str(S),'files':files,'prior_current_candidate_source':str(C/'SOURCE.json'),'phase_order':list(out)}
put(E/'SOURCE.json',json.dumps(source,indent=2,sort_keys=True)+'\n');files[str(E/'SOURCE.json')]=sha(E/'SOURCE.json')
put(E/'runtime-binding.json',json.dumps({k:source[k] for k in ['source_root','source_revision','diagnostic_only','stage']},indent=2)+'\n');files[str(E/'runtime-binding.json')]=sha(E/'runtime-binding.json')
put(E/'frozen-inputs.json',json.dumps({'files':files},indent=2,sort_keys=True)+'\n');put(E/'frozen-inputs-seal.json',json.dumps({'sha256':sha(E/'frozen-inputs.json')})+'\n')
patch=''
for n in ['hhDeltaIO','hhLearnDelta','hhNBData','holyHammer','hhMash']:
 patch+=''.join(difflib.unified_diff((E/'baseline'/f'{n}.sml').read_text().splitlines(True),(E/'private'/f'{n}.sml').read_text().splitlines(True),fromfile='actual-de95/'+n+'.sml',tofile='profile/'+n+'.sml'))
put(E/'coarse-profile.patch',patch)
print('SOURCE',sha(E/'SOURCE.json'),'pins',len(files),'stage',S)
