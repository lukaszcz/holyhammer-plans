from pathlib import Path
import json,hashlib,difflib,subprocess
from cache_counters import instrument_cache_usage, instrument_public_load
from prepare_spans import instrument_prepare_spans
# INERT: root sets this only after independent review and the final A merge.
FINAL_REVISION = 'fe1ffd72515218bd0a08227b1dcac7484c17f9a2'
if FINAL_REVISION is None:
 raise SystemExit("INERT: final reviewed source revision is not bound")
assert subprocess.check_output(['git','-C',
 '/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-lifecycle',
 'rev-parse','HEAD'],text=True).strip()==FINAL_REVISION
M=Path('/home/lukasz/work/HOL/worktrees/holyhammer');A=M/'.agent-files/task18-lifecycle';E=M/'.agent-files/task18-restore-cache-use-009';E.mkdir(parents=True,exist_ok=True);S=Path('/tmp/task18-restore-cache-use-009');S.mkdir(exist_ok=True);P=A/'.agent-files/task18-coalesced-reader-runtime-003/boundary';C=A/'.agent-files/task18-final-candidate-008';src=E/'source';src.mkdir(parents=True,exist_ok=True);patch=[];baseline={}
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
def save(name,text):
 old=(A/'src/holyhammer'/name).read_text();baseline[str(A/'src/holyhammer'/name)]=sha(A/'src/holyhammer'/name);(src/name).write_text(text);(S/name).write_text(text);diff=subprocess.run(['git','diff','--no-index','--',str(A/'src/holyhammer'/name),str(src/name)],stdout=subprocess.PIPE,check=False);assert diff.returncode==1;patch.append(diff.stdout.decode())
def replace(text,a,b):
 assert text.count(a)==1,(a[:80],text.count(a));return text.replace(a,b)
s=(A/'src/holyhammer/hhLearnDelta.sml').read_text()
s=instrument_prepare_spans(s)
s=replace(s,'''        val arena = Codec.V2Syntax.parse owner_meter
          {owner=wire,start=start,len=n}''','''        val arena = hhRestoreCoarse.run "parse" (fn()=>
          Codec.V2Syntax.parse owner_meter {owner=wire,start=start,len=n})''')
s=replace(s,'''        val prepared = Codec.V2Syntax.prepare_with compact_allowed
          owner_meter arena''','''        val prepared = hhRestoreCoarse.run "prepare" (fn()=>
          Codec.V2Syntax.prepare_with compact_allowed owner_meter arena)''')
s=replace(s,'''      val restored_rows = map row (V2Syntax.vector_list rows)''','''      val restored_rows = hhRestoreCoarse.run "checked-rows" (fn()=>
        map row (V2Syntax.vector_list rows))''')
s=replace(s,'''      val loaded = restore_checked_with
        (SOME {binding_count=nb,rows=rows})
        (SOME meter) (#current proofs) ctx table''','''      val loaded = hhRestoreCoarse.run "replay-publication" (fn()=>
        restore_checked_with (SOME {binding_count=nb,rows=rows})
          (SOME meter) (#current proofs) ctx table)''')
s=replace(s,'fun decode_snapshot_v2 {','fun coarse_decode_snapshot_v2 {')
s=replace(s,'fun decode_snapshot request wire =','''fun decode_snapshot_v2 request wire =
  hhRestoreCoarse.run "outer-decode" (fn()=>
    coarse_decode_snapshot_v2 request wire)
fun decode_snapshot request wire =''');s=instrument_cache_usage(s);save('hhLearnDelta.sml',s)
s=(A/'src/holyhammer/hhNB.sml').read_text();s=replace(s,'fun project_rows {keys, weights, slot, frozen_index}','fun coarse_project_rows {keys, weights, slot, frozen_index}');s=replace(s,'fun projection_builder\n','''fun project_rows projection rows =
  hhRestoreCoarse.run "nb-model-projection" (fn()=>
    coarse_project_rows projection rows)
fun projection_builder
''');save('hhNB.sml',s)
s=(A/'src/holyhammer/holyHammer.sml').read_text();s=replace(s,'fun hh_learning_load {path, recorder, methods} =','fun coarse_hh_learning_load {path, recorder, methods} =');s=replace(s,'fun hh_learning_save {path, recorder} =','''fun hh_learning_load request =
  hhRestoreCoarse.run "public-restore" (fn()=>coarse_hh_learning_load request)
fun hh_learning_save {path, recorder} =''');s=instrument_public_load(s);save('holyHammer.sml',s)
for n in ['hhLearnDelta.sig','hhNB.sig','holyHammer.sig',
          'hhReadinessMetrics.sig','hhReadinessMetrics.sml',
          'hhMePo.sig','hhMePo.sml']:
 text=(A/'src/holyhammer'/n).read_text()
 if n=='hhLearnDelta.sig':
  assert text.endswith('end\n')
  text=text[:-4]+'  val diagnostic_reset_cache_counts : unit -> unit\n  val diagnostic_cache_counts : unit -> (string * int) list\nend\n'
 (src/n).write_text(text);(S/n).write_text(text);baseline[str(A/'src/holyhammer'/n)]=sha(A/'src/holyhammer'/n)

role=(C/'materials/hhScreenRoles.sml').read_text();first=role.splitlines(True)[0];assert 'loadPath' in first;role=role.replace(first,'val _ = loadPath := "'+str(S)+'" :: !loadPath;\n',1);role=replace(role,'ensure "public load outcome/active population"','ensure ("public load outcome/active population: " ^ PolyML.makestring loaded)');anchor='''val _ = emit (common "complete"''';assert role.count(anchor)==1;role=role.replace(anchor,'val _ = hhRestoreCoarse.emit ()\nval _ = hhRestoreCoarse.counters(hhLearnDelta.diagnostic_cache_counts())\n'+anchor);(S/'hhScreenRoles.sml').write_text(role);(S/'hhStartupBenchBridge.sml').write_bytes((C/'materials/hhStartupBenchBridge.sml').read_bytes())
helper=(M/'.agent-files/tasks/evidence/TASK_18/restore-coarse-001/stage/hhRestoreCoarse.sml').read_text();a=helper.index('    in List.app output (rev (!rows));');helper=helper[:a]+'''    in List.app output (rev (!rows));
       TextIO.flushOut TextIO.stdErr end
end
''';helper=helper[:-4]+'''  fun counters values = let
    fun field (name,n) = "\\\"" ^ name ^ "\\\":" ^ Int.toString n
  in TextIO.output(TextIO.stdErr,"CACHE_USE {" ^
       String.concatWith "," (map field values) ^ "}\\n");
     TextIO.flushOut TextIO.stdErr end
end
''';(S/'hhRestoreCoarse.sml').write_text(helper)
(S/'Holmakefile').write_text('INCLUDES = '+str(A/'src/holyhammer')+' '+str(A/'src/AI/machine_learning/reference')+'\nhhMePo.uo: hhReadinessMetrics.uo\nhhLearnDelta.uo: hhRestoreCoarse.uo\nhhNB.uo: hhRestoreCoarse.uo hhLearnDelta.uo\nholyHammer.uo: hhRestoreCoarse.uo hhReadinessMetrics.uo hhMePo.uo hhLearnDelta.uo hhNB.uo\nhhStartupBenchBridge.uo: holyHammer.uo\nhhScreenRoles.uo: hhRestoreCoarse.uo holyHammer.uo hhStartupBenchBridge.uo\n')
base=[str(P/'new-hol'),'--minheap=4096','--maxheap=4096','--gcthreads=1'];env={'HOLDIR':str(A),'HOL_LEARNING_HEAP_BUILD':'1','HOME':'/home/lukasz','LANG':'C.UTF-8','PATH':'/usr/bin:/bin'};old=json.loads((M/'.agent-files/artifacts/task31/reference-refresh/epochs/task18-engineering-final-011/manifest.json').read_text());slot=next(x for x in old['manifest']['slots'] if (x['role'],x['method'],x['state'],x['rotation'])==('candidate','MeSh','M',0));command=old['launch'][slot['slot_id']]['command'];command['argv']=[str(E/'hh-role.exe'),'--minheap=4096','--maxheap=4096','--gcthreads=1'];command['cwd']=str(E);command['env']['HHREF_EPOCH']='task18-restore-cache-use-009';command['env']['HHREF_ROW']='M-cache-use-009';command['timeout_seconds']=600
command.pop('executable_sha256',None)
commands={'metadata':{'argv':[str(A/'bin/Holmake'),'--holdir='+str(A),'--holstate='+str(A/'bin/hol.state'),'--no_prereqs','hhScreenRoles.uo'],'cwd':str(S),'env':{'HOLDIR':str(A)},'timeout_seconds':300},'build-state':{'argv':base+['buildheap','-b',str(P/'zero.state'),'-o',str(E/'hh-role.state')]+[str(S/(n+'.uo')) for n in ['hhRestoreCoarse','hhReadinessMetrics','hhLearnDelta','hhNB',
                         'holyHammer','hhScreenRoles']],'cwd':str(S),'env':env,'timeout_seconds':300},'export-image':{'argv':base+['buildheap','-b',str(E/'hh-role.state'),'--exe=Task18ScreenEntry.main','-o',str(E/'hh-role.exe')],'cwd':str(S),'env':env,'timeout_seconds':180},'M-diagnostic':command,'verify':{'argv':['python3','-B',str(E/'verify.py')],'cwd':str(E),'env':{},'timeout_seconds':120}}
(E/'commands.json').write_text(json.dumps(commands,indent=2,sort_keys=True)+'\n');verify=(M/'.agent-files/tasks/evidence/TASK_18/restore-coarse-001/owner/verify.py').read_text().replace('task18-engineering-final-010','task18-engineering-final-011');(E/'verify.py').write_text(verify);(E/'observer.patch').write_text(''.join(patch));(E/'BASELINE.json').write_text(json.dumps(baseline,indent=2,sort_keys=True)+'\n');files=[S/n for n in ['hhLearnDelta.sml','hhLearnDelta.sig','hhNB.sml','hhNB.sig','holyHammer.sml','holyHammer.sig','hhReadinessMetrics.sig','hhReadinessMetrics.sml','hhMePo.sig','hhMePo.sml','hhScreenRoles.sml','hhStartupBenchBridge.sml','hhRestoreCoarse.sml','Holmakefile']]+[E/n for n in ['commands.json','verify.py','observer.patch','BASELINE.json','cache_counters.py','prepare_spans.py']];source={'revision':subprocess.check_output(['git','-C',str(A),'rev-parse','HEAD'],text=True).strip(),'files':{str(p):sha(p) for p in files},'scope':'ONE currentM only; proven BUILDHEAP checkpoint+export, privatehelper/Readiness/D/NB/H first; localMePo viaoriginalH dependencyposition, original165/160/fullM semanticvalidator. Seven original coarse labels plus four once-per-prepare nested labels and one40-scalar cache-use aggregate. Plain native refs only; no per-node logs/locks. Counts observe actual branches; no causal latency or acceptance claim. Original273MB semanticraw retained once; no performance acceptance. No sourceA/runtime edits or native at preparation.'};(E/'SOURCE.json').write_text(json.dumps(source,indent=2,sort_keys=True)+'\n');print('E',E);print('SOURCE',sha(E/'SOURCE.json'));print('COMMANDS',sha(E/'commands.json'));print('PATCH',sha(E/'observer.patch'));print('REV',source['revision'])
