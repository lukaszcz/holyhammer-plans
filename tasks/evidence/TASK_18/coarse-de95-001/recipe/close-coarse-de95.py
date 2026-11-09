from pathlib import Path
import json,hashlib,subprocess,difflib,time
M=Path('/home/lukasz/work/HOL/worktrees/holyhammer');E=M/'.agent-files/task18-coarse-de95/.agent-files/coarse-de95-001';A=M/'.agent-files/task18-lifecycle';C=A/'.agent-files/task18-final-candidate-002';OLD=M/'.agent-files/task18-coarse-text/.agent-files/coarse-text-001'
def sha(p):
 with p.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
def put(p,x):p.write_text(json.dumps(x,indent=2,sort_keys=True)+'\n')
# Existing completed verifier; no HOL process is invoked here.
cmd=['/usr/bin/python3','-B',str(E/'run_phase.py'),'verify'];started=time.time_ns();(E/'rows/completed-verify.started').write_text(json.dumps({'argv':cmd,'started_ns':started})+'\n')
with (E/'rows/completed-verify.log').open('wb') as stream:r=subprocess.run(cmd,cwd=E,stdout=stream,stderr=subprocess.STDOUT)
(E/'rows/completed-verify.exit').write_text(str(r.returncode)+'\n')
assert r.returncode==0
put(E/'rows/completed-verify.json',{'argv':cmd,'started_ns':started,'finished_ns':time.time_ns(),'returncode':r.returncode,'HOL_processes':0,'log_sha256':sha(E/'rows/completed-verify.log')})
goals=json.loads((E/'semantic-inputs.json').read_text())['goals'];legs=['public-ranking','prepare','freshness','mepo','numeric','nb','knn','finish','pure-mesh','resolve']; summaries={}
for state in ['E','M']:
 r=json.loads((E/f'rows/{state}-verification.log').read_text());p=r['profile'];samples=p['inclusive_samples'];pub=next(s for s in samples if s['phase']=='public-restore-total');names=['outer-io','v2-total','serial-full-prepare','numeric-compile-worker','model-attach'];spans=sorted((max(pub['start_ns'],s['start_ns']),min(pub['finish_ns'],s['finish_ns'])) for s in samples if s['phase'] in names);union=0;start=end=None
 for a,b in spans:
  if end is None:start,end=a,b
  elif a>end:union+=end-start;start,end=a,b
  else:end=max(end,b)
 union+=end-start
 out={'diagnostic_only':True,'latency_acceptance':False,'state':state,'semantic_oracle_state':state,'complete_state_projection':True,'eight_goals':goals,'warm_calls':160,'event_count':165,'preload_calls':14,'preload_ns':r['actual_preload_ns'],'parent_seconds':r['parent_seconds'],'post_seconds':r['post_seconds'],'restore_exclusive_seconds':{k:v/1e9 for k,v in p['wall_ns'].items()},'observed_restore_seconds':p['observed_restore_ns']/1e9,'public_restore_seconds':p['actual_public_restore_ns']/1e9,'outside_public_seconds':p['outside_public_restore_ns']/1e9,'public_unattributed_outside_inclusive_child_union_seconds':(pub['wall_ns']-union)/1e9,'public_child_union_scope':names,'restore_inclusive_seconds':{s['phase']:s['wall_ns']/1e9 for s in samples if s['phase'] in names},'first_inclusive_seconds':{k:v/1e9 for k,v in p['requests']['first']['inclusive_wall_ns'].items()},'first_call_counts':p['requests']['first']['call_counts'],'warm_per_goal_mean_inclusive_seconds':{g:{leg:sum(p['requests']['warm/'+str(i)]['inclusive_wall_ns'].get(leg,0) for i in range(j,160,8))/20/1e9 for leg in legs} for j,g in enumerate(goals)},'note':p['overlap_warning'],'raw_log_sha256':r['log_sha256']}
 if state=='M':
  out['checked_text_count']=p['checked_text_count'];out['checked_restore_detail_seconds']={k:v/1e9 for k,v in p['checked_restore_detail_ns'].items()}
 put(E/f'SUMMARY-{state}.json',out);summaries[state]={'path':str(E/f'SUMMARY-{state}.json'),'sha256':sha(E/f'SUMMARY-{state}.json')}
# Exact instrumentation deltas, with original candidate body retained by source receipt.
for n,before,after in [('helper',OLD/'private/hhRestoreCoarse.sml',E/'private/hhRestoreCoarse.sml'),('role',C/'materials/hhScreenRoles.sml',E/'materials/hhScreenRoles.sml')]:
 (E/(n+'.delta')).write_text(''.join(difflib.unified_diff(before.read_text().splitlines(True),after.read_text().splitlines(True),fromfile='current-approved/'+n,tofile='instrumented/'+n)))
phases=list(json.loads((E/'commands.json').read_text()));receipts={}
for phase in phases:
 p=E/'rows'/phase;row=json.loads(p.with_suffix('.json').read_text());receipts[phase]={'raw_receipt':str(p.with_suffix('.json')),'sha256':sha(p.with_suffix('.json')),'done_sha256':sha(p.with_suffix('.done')),'returncode':row['returncode'],'pid':row.get('pid'),'started_ns':row['started_ns'],'finished_ns':row['finished_ns'],'max_rss_kib':row['max_rss_kib']}
result={'diagnostic_only':True,'latency_acceptance':False,'status':'COMPLETE TWO DIAGNOSTICS; INDEPENDENT REVIEW PENDING','source_root':str(A),'source_revision':'de95f9e463c559e8494e999fc0b1506cfbe14c0b','SOURCE_sha256':sha(E/'SOURCE.json'),'frozen_input_count':len(json.loads((E/'frozen-inputs.json').read_text())['files']),'seal_sha256':sha(E/'frozen-inputs-seal.json'),'phases':receipts,'profile_summaries':summaries,'completed_verification':{'path':str(E/'rows/completed-verify.json'),'sha256':sha(E/'rows/completed-verify.json'),'exit_path':str(E/'rows/completed-verify.exit'),'returncode':0,'HOL_processes':0},'production_source_changes':False,'native_processes_closed':True,'native_lane':'RELEASED','diagnostic_processes':2,'diagnostic_order':['E','M'],'one_image':str(E/'materials/hh-role.exe'),'same_image_sha256':sha(E/'materials/hh-role.exe'),'prelaunch_control_corrections':'Prefix002 supplies runtime; Python controller/validator reuse prefix001 boundary. Missing rows directory and Python import errors launched no HOL child. First metadata shell wrapper failed assigning zsh readonly status; second declared metadata command has retained actual EXIT0. All final consumed source/control pins frozen before build.','copied_verifier_label_scope':'Inherited complete_M_projection JSON label is true for both; the E execution actually selects and exactly compares independent E oracle and full E projection. These summaries use complete_state_projection with explicit semantic_oracle_state.','paths':{'stage':(E/'STAGE.txt').read_text().strip(),'worktree':str(M/'.agent-files/task18-coarse-de95'),'branch':'task18-coarse-de95'},'notes':['No performance pass credit, new qualification, activation probe or optimization.','Eight restore buckets sum exactly to actual public hh_learning_load.','Public unattributed value subtracts the interval UNION of known children; it never sums overlapping worker times.','No extra query, provider, freshness or corpus walk was executed.','A/runtime/FFI and original003 inputs were not edited.']}
put(E/'RESULT.json',result)
print('RESULT',sha(E/'RESULT.json'));print('SOURCE',result['SOURCE_sha256']);print('Completed verify',result['completed_verification']);print('M',json.dumps(json.loads((E/'SUMMARY-M.json').read_text()),indent=2)[:4200])
