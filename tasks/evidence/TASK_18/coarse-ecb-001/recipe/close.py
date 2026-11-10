from pathlib import Path
import json,hashlib,subprocess,time
E=Path(__file__).resolve().parent.parent
A=Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-lifecycle')
def sha(p):return hashlib.file_digest(open(p,'rb'),'sha256').hexdigest()
def put(p,x):p.write_text(json.dumps(x,indent=2,sort_keys=True)+'\n')
cmd=['/usr/bin/python3','-B',str(E/'run_phase.py'),'verify'];started=time.time_ns()
put(E/'rows/completed-verify.started',{'argv':cmd,'started_ns':started})
with (E/'rows/completed-verify.log').open('wb') as out:r=subprocess.run(cmd,cwd=E,stdout=out,stderr=subprocess.STDOUT)
(E/'rows/completed-verify.exit').write_text(str(r.returncode)+'\n')
assert r.returncode==0
put(E/'rows/completed-verify.json',{'argv':cmd,'started_ns':started,'finished_ns':time.time_ns(),'returncode':r.returncode,'HOL_processes':0,'log_sha256':sha(E/'rows/completed-verify.log')})
r=json.loads((E/'rows/M-verification.log').read_text());p=r['profile'];samples=p['inclusive_samples'];pub=next(s for s in samples if s['phase']=='public-restore-total');names=['outer-io','v2-total','serial-full-prepare','numeric-compile-worker','model-attach']
spans=sorted((max(pub['start_ns'],s['start_ns']),min(pub['finish_ns'],s['finish_ns'])) for s in samples if s['phase'] in names)
union=0;start=end=None
for a,b in spans:
 if end is None:start,end=a,b
 elif a>end:union+=end-start;start,end=a,b
 else:end=max(end,b)
union+=end-start
goals=json.loads((E/'semantic-inputs.json').read_text())['goals'];legs=['public-ranking','prepare','freshness','mepo','numeric','nb','knn','finish','pure-mesh','resolve']
summary={'diagnostic_only':True,'latency_acceptance':False,'state':'M','complete_state_projection':True,'eight_goals':goals,'warm_calls':160,'event_count':165,'preload_calls':r['actual_preload_calls'],'preload_ns':r['actual_preload_ns'],'parent_seconds':r['parent_seconds'],'post_seconds':r['post_seconds'],'restore_exclusive_seconds':{k:v/1e9 for k,v in p['wall_ns'].items()},'observed_restore_seconds':p['observed_restore_ns']/1e9,'public_restore_seconds':p['actual_public_restore_ns']/1e9,'outside_public_seconds':p['outside_public_restore_ns']/1e9,'public_unattributed_outside_inclusive_child_union_seconds':(pub['wall_ns']-union)/1e9,'public_child_union_scope':names,'restore_inclusive_seconds':{s['phase']:s['wall_ns']/1e9 for s in samples if s['phase'] in names},'first_inclusive_seconds':{k:v/1e9 for k,v in p['requests']['first']['inclusive_wall_ns'].items()},'first_call_counts':p['requests']['first']['call_counts'],'warm_per_goal_mean_inclusive_seconds':{g:{leg:sum(p['requests']['warm/'+str(i)]['inclusive_wall_ns'].get(leg,0) for i in range(j,160,8))/20/1e9 for leg in legs} for j,g in enumerate(goals)},'checked_text_count':p['checked_text_count'],'checked_restore_detail_seconds':{k:v/1e9 for k,v in p['checked_restore_detail_ns'].items()},'nested_restore_detail_inclusive_totals':p['detail_inclusive_totals'],'actual_path_counters':p['actual_path_counters'],'expected_route_observed':p['expected_route_observed'],'zero_or_missing_route_counters':p['zero_or_missing_route_counters'],'missing_route_counters':p['missing_route_counters'],'overlap_warning':p['overlap_warning'],'overhead':'Every nested detail invocation adds wall/CPU timer creation/check plus aggregate update; no per-node timer. No uninstrumented overhead subtraction or performance credit. Nested parents/children overlap, never sum them.','raw_log_sha256':r['log_sha256']}
put(E/'SUMMARY-M.json',summary)
phases={}
for phase in json.loads((E/'commands.json').read_text()):
 f=E/'rows'/(phase+'.json');x=json.loads(f.read_text());phases[phase]={'path':str(f),'sha256':sha(f),'done_sha256':sha(f.with_suffix('.done')),'returncode':x['returncode'],'pid':x.get('pid'),'started_ns':x['started_ns'],'finished_ns':x['finished_ns'],'max_rss_kib':x['max_rss_kib']}
result={'status':'COMPLETE ONE DIAGNOSTIC; INDEPENDENT EXECUTION REVIEW PENDING','diagnostic_only':True,'latency_acceptance':False,'source_root':str(A),'source_revision':'ecb269e481aa8fd3bf32a27d5ceb7c39643e2dd0','SOURCE_sha256':sha(E/'SOURCE.json'),'SOURCE_PRELAUNCH_sha256':sha(E/'SOURCE-PRELAUNCH.json'),'SOURCE_REVIEW_sha256':sha(E/'SOURCE-REVIEW.md'),'frozen_input_count':len(json.loads((E/'frozen-inputs.json').read_text())['files']),'seal_sha256':sha(E/'frozen-inputs-seal.json'),'module_routes_sha256':sha(E/'MODULE-ROUTES.json'),'phases':phases,'summary':{'path':str(E/'SUMMARY-M.json'),'sha256':sha(E/'SUMMARY-M.json')},'completed_verification':{'path':str(E/'rows/completed-verify.json'),'sha256':sha(E/'rows/completed-verify.json'),'returncode':0,'HOL_processes':0},'diagnostic_processes':1,'diagnostic_order':['M'],'native_processes_closed':True,'native_lane':'RELEASED','production_source_changes':False,'image':{'path':str(E/'materials/hh-role.exe'),'sha256':sha(E/'materials/hh-role.exe')},'paths':{'stage':(E/'STAGE.txt').read_text().strip(),'worktree':str(E.parent.parent),'branch':'task18-coarse-ecb'},'notes':['No E/probe/qualification/corpus walk, new framework or optimization.','All full semantic165/160/M projection/oracle/clock checks passed; no latency acceptance.','F1/F2/F3 corrected before any native; rejected prelaunch controls retained.','First runner attempt failed before started receipt/HOL child because rows output directory absent; directory created, actual build then ran once.','Only own metadata/fresh state/export/oneM outputs written; A/runtime/FFI remain borrowed frozen.','Counters report actual paths and legitimate zero/fallback rather than require optimization.','Shared prefix002/current candidate004 finite44 module route proof and normal013 closure reused.']}
put(E/'RESULT.json',result)
print('RESULT',sha(E/'RESULT.json'),'SUMMARY',sha(E/'SUMMARY-M.json'))
print(json.dumps({k:summary[k] for k in ['public_restore_seconds','restore_exclusive_seconds','nested_restore_detail_inclusive_totals','actual_path_counters','first_inclusive_seconds']},indent=2))
