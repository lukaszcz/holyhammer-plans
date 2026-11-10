from pathlib import Path
import json,hashlib,difflib,tempfile
M=Path('/home/lukasz/work/HOL/worktrees/holyhammer');A=M/'.agent-files/task18-lifecycle'
E=Path(__file__).resolve().parent.parent;R=M/'.agent-files/tasks/evidence/TASK_18/coarse-de95-001'; C=A/'.agent-files/task18-final-candidate-004'
def put(p,s):p.write_text(s)
def sha(p):return hashlib.file_digest(open(p,'rb'),'sha256').hexdigest()
S=Path(tempfile.mkdtemp(prefix='task18-coarse-ecb-'));put(E/'STAGE.txt',str(S)+'\n')
for p in (E/'private').iterdir():
 if p.suffix in ['.sig','.sml']:(S/p.name).symlink_to(p)
for name in ['hhScreenRoles.sml','hhStartupBenchBridge.sml']:
 p=E/'materials'/name
 if name=='hhScreenRoles.sml':
  lines=p.read_text().splitlines(True);lines[0]='val _ = loadPath := '+json.dumps(str(S))+' :: !loadPath;\n';p.write_text(''.join(lines))
 (S/name).symlink_to(p)
put(S/'Holmakefile','INCLUDES = '+str(A/'src/holyhammer')+' '+str(A/'src/AI/machine_learning')+' '+str(A/'src/AI/machine_learning/reference')+'\n')
put(E/'PLAN.txt','''Current-ecb diagnostic only; no acceptance or optimization claim.
Reuse reviewed coarse-de95 framework, prefix002 zero/new-hol, current candidate004
44-module SOURCE/map and normal013 closure. Exactly one metadata command, two
untimed fresh build/export phases, ONE MeSh/M process, zero-HOL verification.
All eight fixed goals/160 warm calls/n128/preload14/rotation0/M/oracles unchanged.
Each image/diagnostic has 600s bound, 4GiB heap, GC1. No E/probe/qualification.
No A source/runtime writes. Own stage/image only, retain image once and cleanup.

Eight exclusive outer restore buckets sum exactly to actual public load.
Nested detail totals are INCLUSIVE and may overlap; never sum nested parents,
workers, CPU, GC or main-thread estimates. Whole graph definition loops have one
clock interval. Goal and uncached row timers aggregate immediately (no retained
per-node/per-goal samples); no per-node clocks/logging. This adds diagnostic
overhead (CPU timer+wall timer+small aggregate update per invocation), so timings
carry no performance acceptance credit. Warm provider intervals remain original.
Same-run counters read actual SharedWorld, checked texts, node/work/scratch totals,
bulk branches and existing MePo profile refs/miss branches. No extra queries,
authority/freshness checks, key/corpus walks or activation process.
Before any native work: root and independent source/control review required.
After approval: normal metadata then freeze exact generated stage descriptors;
run build-state,export-image,M-diagnostic,M-verification,verify serial; stop first
failure and preserve actual raw exit. Ordinary compile corrections retain failures.
''')
r=(R/'run_phase.py').read_text().replace("         'E-diagnostic':[], 'E-verification':[],\n",'')
r=r.replace("'src/AI/machine_learning/mlFeature.sig'],cwd=a,text=True)","'src/AI/machine_learning/mlFeature.sig',\n         'src/AI/machine_learning/mlThmData.sml',\n         'src/AI/machine_learning/mlThmData.sig'],cwd=a,text=True)")
put(E/'run_phase.py',r)
v=(R/'verify_state.py').read_text().replace(str(M/'.agent-files/task18-coarse-de95/.agent-files/coarse-de95-001'),str(E)).replace('coarse-de95-','coarse-ecb-').replace('need(state in ("E","M"),','need(state=="M",')
put(E/'verify_state.py',v)
a=(R/'analyze_coarse.py').read_text()
a=a.replace("'v2-parse': 1, 'v2-layout': 1,", "'v2-parse': 1, 'v2-layout': 1, 'v2-control-preflight': 1,")
a=a.replace("children = ['v2-parse', 'v2-layout', 'canonical-keys',", "children = ['v2-parse', 'v2-layout', 'v2-control-preflight', 'canonical-keys',")
a=a.replace("[parse, single['v2-layout']]", "[parse, single['v2-layout'], single['v2-control-preflight']]")
a=a.replace("totals['v2-layout'] + totals['v2-length-preflight']", "totals['v2-layout'] + totals['v2-control-preflight'] + totals['v2-length-preflight']")
# Detail aggregates are separate records and cannot enter the exclusive algebra.
a=a.replace("    return result\n",'''    with Path(path).open() as stream:
        details = [json.loads(line.split(' ',1)[1]) for line in stream
                   if line.startswith('COARSE_DETAIL ')]
    with Path(path).open() as stream:
        counters = [json.loads(line.split(' ',1)[1]) for line in stream
                    if line.startswith('COARSE_COUNTER ')]
    need(len({r['phase'] for r in details})==len(details), 'duplicate detail')
    need(all(set(r)=={'phase','calls','wall_ns','usr_ns','sys_ns','gc_ns'} and
         all(type(r[k]) is int and r[k]>=0 for k in r if k!='phase')
         for r in details), 'detail shape')
    need(len({r['name'] for r in counters})==len(counters) and
         all(set(r)=={'name','value'} and type(r['value']) is int and
             r['value']>=0 for r in counters), 'counter shape')
    counts={r['name']:r['value'] for r in counters}
    need(counts.get('outer-shared-world')==1 and
         counts.get('active-bulk')==counts.get('retained-bulk')==1 and
         counts.get('static-definition-count',0)>0 and
         counts.get('goal-plan-nodes',0)>0 and
         counts.get('goal-length-nodes',0)>0, 'actual optimized path counters')
    result.update(detail_inclusive_totals=details, actual_path_counters=counts)
    return result
''')
put(E/'analyze_coarse.py',a)
f=json.loads((R/'semantic-inputs.json').read_text());f['scope']='Exactly ONE MeSh/M diagnostic, no performance acceptance';f['checkpoints']={k:v for k,v in f['checkpoints'].items() if k=='M'};f['assets']={k:v for k,v in f['assets'].items() if '-E.' not in k and '/E.' not in k};put(E/'semantic-inputs.json',json.dumps(f,indent=2)+'\n')
x=json.loads((R/'commands.json').read_text());out={}
old=str(M/'.agent-files/task18-coarse-de95/.agent-files/coarse-de95-001')
for name in ['build-state','export-image','M-diagnostic','M-verification']:
 d=json.loads(json.dumps(x[name]).replace(old,str(E)).replace('coarse-de95-M','coarse-ecb-M'));d['cwd']=str(E) if name=='M-verification' else str(S)
 if name=='build-state':d['argv'][-1]=str(S/'hhScreenRoles.uo')
 out[name]=d
put(E/'commands.json',json.dumps(out,indent=2)+'\n')
metadata={'argv':['/usr/bin/env','HOLDIR='+str(A),str(A/'bin/Holmake'),'--holdir='+str(A),'--holstate='+str(A/'bin/hol.state'),'--no_prereqs','--rebuild_deps','hhScreenRoles.uo'],'cwd':str(S)}
put(E/'metadata-command.json',json.dumps(metadata,indent=2)+'\n')
patch=''
for p in sorted((E/'private').glob('*.sml')):
 if p.name=='hhRestoreCoarse.sml':continue
 patch+=''.join(difflib.unified_diff((E/'baseline'/p.name).read_text().splitlines(True),p.read_text().splitlines(True),fromfile='current-ecb/'+p.name,tofile='profile/'+p.name))
put(E/'instrumentation.patch',patch)
put(E/'helper.delta',''.join(difflib.unified_diff((R/'private/hhRestoreCoarse.sml').read_text().splitlines(True),(E/'private/hhRestoreCoarse.sml').read_text().splitlines(True),fromfile='prior/helper',tofile='current/helper')))
source={'source_root':str(A),'source_revision':'ecb269e481aa8fd3bf32a27d5ceb7c39643e2dd0','diagnostic_only':True,'acceptance':False,'stage':str(S),'metadata_status':'NOT_STARTED_BEFORE_SOURCE_REVIEW','prior_current_candidate_source':str(C/'SOURCE.json'),'prior_current_candidate_body_sha256':'69940ca5079e4769ea220b486ec00c30f16a84aa65576d53143825bf7f25c738','phase_order':list(out),'files':{}}
for directory in [E/'baseline',E/'private',E/'recipe']:
 for p in directory.iterdir():
  if p.is_file():source['files'][str(p)]=sha(p)
for p in [E/n for n in ['PLAN.txt','commands.json','metadata-command.json','run_phase.py','verify_state.py','analyze_coarse.py','semantic-inputs.json','STAGE.txt','instrumentation.patch','helper.delta']]+[E/'materials/hhScreenRoles.sml',E/'materials/hhStartupBenchBridge.sml',S/'Holmakefile',C/'SOURCE.json',C/'module-preimages.json',A/'.agent-files/task18-normal-workflow-013/NORMAL-CLOSURE.json',A/'.agent-files/task18-normal-workflow-013/runtime-final.json']:
 source['files'][str(p)]=sha(p)
put(E/'SOURCE-PRELAUNCH.json',json.dumps(source,indent=2,sort_keys=True)+'\n')
print('source review ready',E,'SHA',sha(E/'SOURCE-PRELAUNCH.json'),'finite pins',len(source['files']),'stage',S)
