from pathlib import Path
import json,hashlib,difflib,subprocess
M=Path('/home/lukasz/work/HOL/worktrees/holyhammer');A=M/'.agent-files/task18-lifecycle';W=M/'.agent-files/task18-restore-coarse-001';E=W/'.agent-files/restore-coarse-001';E.mkdir(parents=True,exist_ok=True);S=Path('/tmp/task18-restore-coarse-001');S.mkdir(exist_ok=True);P=A/'.agent-files/task18-coalesced-reader-runtime-003/boundary';C=A/'.agent-files/task18-final-candidate-008';src=W/'src/holyhammer';src.mkdir(parents=True,exist_ok=True);patch=[];baseline={}
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
def save(name,text):
 old=(A/'src/holyhammer'/name).read_text();baseline[str(A/'src/holyhammer'/name)]=sha(A/'src/holyhammer'/name);(src/name).write_text(text);(S/name).write_text(text);diff=subprocess.run(['git','diff','--no-index','--',str(A/'src/holyhammer'/name),str(src/name)],stdout=subprocess.PIPE,check=False);assert diff.returncode==1;patch.append(diff.stdout.decode())
def replace(text,a,b):
 assert text.count(a)==1,(a[:80],text.count(a));return text.replace(a,b)
s=(A/'src/holyhammer/hhLearnDelta.sml').read_text()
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
fun decode_snapshot request wire =''');save('hhLearnDelta.sml',s)
s=(A/'src/holyhammer/hhNB.sml').read_text();s=replace(s,'fun project_rows {keys, weights, slot, frozen_index}','fun coarse_project_rows {keys, weights, slot, frozen_index}');s=replace(s,'fun projection_builder\n','''fun project_rows projection rows =
  hhRestoreCoarse.run "nb-model-projection" (fn()=>
    coarse_project_rows projection rows)
fun projection_builder
''');save('hhNB.sml',s)
s=(A/'src/holyhammer/holyHammer.sml').read_text();s=replace(s,'fun hh_learning_load {path, recorder, methods} =','fun coarse_hh_learning_load {path, recorder, methods} =');s=replace(s,'fun hh_learning_save {path, recorder} =','''fun hh_learning_load request =
  hhRestoreCoarse.run "public-restore" (fn()=>coarse_hh_learning_load request)
fun hh_learning_save {path, recorder} =''');save('holyHammer.sml',s)
for n in ['hhLearnDelta.sig','hhNB.sig','holyHammer.sig']:(src/n).write_bytes((A/'src/holyhammer'/n).read_bytes());(S/n).write_bytes((src/n).read_bytes());baseline[str(A/'src/holyhammer'/n)]=sha(A/'src/holyhammer'/n)
role=(C/'materials/hhScreenRoles.sml').read_text();first=role.splitlines(True)[0];assert 'loadPath' in first;role=role.replace(first,'val _ = loadPath := "'+str(S)+'" :: !loadPath;\n',1);anchor='''val _ = emit (common "complete"''';assert role.count(anchor)==1;role=role.replace(anchor,'val _ = hhRestoreCoarse.emit ()\n'+anchor);(S/'hhScreenRoles.sml').write_text(role);(S/'hhStartupBenchBridge.sml').write_bytes((C/'materials/hhStartupBenchBridge.sml').read_bytes())
helper=(M/'.agent-files/tasks/evidence/TASK_18/current-M-001/stage/hhRestoreCoarse.sml').read_text();a=helper.index('    in List.app output (rev (!rows));');helper=helper[:a]+'''    in List.app output (rev (!rows));
       TextIO.flushOut TextIO.stdErr end
end
''';(S/'hhRestoreCoarse.sml').write_text(helper)
(S/'Holmakefile').write_text('INCLUDES = '+str(A/'src/holyhammer')+' '+str(A/'src/AI/machine_learning/reference')+'\nhhLearnDelta.uo: hhRestoreCoarse.uo\nhhNB.uo: hhRestoreCoarse.uo hhLearnDelta.uo\nholyHammer.uo: hhRestoreCoarse.uo hhLearnDelta.uo hhNB.uo\nhhStartupBenchBridge.uo: holyHammer.uo\nhhScreenRoles.uo: hhRestoreCoarse.uo holyHammer.uo hhStartupBenchBridge.uo\n')
base=[str(P/'new-hol'),'--minheap=4096','--maxheap=4096','--gcthreads=1'];env={'HOLDIR':str(A),'HOL_LEARNING_HEAP_BUILD':'1','HOME':'/home/lukasz','LANG':'C.UTF-8','PATH':'/usr/bin:/bin'};old=json.loads((M/'.agent-files/artifacts/task31/reference-refresh/epochs/task18-engineering-final-011/manifest.json').read_text());slot=next(x for x in old['manifest']['slots'] if (x['role'],x['method'],x['state'],x['rotation'])==('candidate','MeSh','M',0));command=old['launch'][slot['slot_id']]['command'];command['argv']=[str(E/'hh-role.exe'),'--minheap=4096','--maxheap=4096','--gcthreads=1'];command['cwd']=str(E);command['env']['HHREF_EPOCH']='task18-restore-coarse-001';command['env']['HHREF_ROW']='M-001';command['timeout_seconds']=600
commands={'metadata':{'argv':[str(A/'bin/Holmake'),'--holdir='+str(A),'--holstate='+str(A/'bin/hol.state'),'--no_prereqs','hhScreenRoles.uo'],'cwd':str(S),'env':{'HOLDIR':str(A)},'timeout_seconds':300},'build-state':{'argv':base+['buildheap','-b',str(P/'zero.state'),'-o',str(E/'hh-role.state')]+[str(S/(n+'.uo')) for n in ['hhRestoreCoarse','hhLearnDelta','hhNB','holyHammer','hhScreenRoles']],'cwd':str(S),'env':env,'timeout_seconds':300},'export-image':{'argv':base+['buildheap','-b',str(E/'hh-role.state'),'--exe=Task18ScreenEntry.main','-o',str(E/'hh-role.exe')],'cwd':str(S),'env':env,'timeout_seconds':180},'M-diagnostic':command,'verify':{'argv':['python3','-B',str(E/'verify.py')],'cwd':str(E),'env':{},'timeout_seconds':120}}
(E/'commands.json').write_text(json.dumps(commands,indent=2,sort_keys=True)+'\n');verify=(M/'.agent-files/tasks/evidence/TASK_18/current-M-001/owner/image-control-002/verify.py').read_text().replace('task18-engineering-final-010','task18-engineering-final-011');(E/'verify.py').write_text(verify);(E/'observer.patch').write_text(''.join(patch));(E/'BASELINE.json').write_text(json.dumps(baseline,indent=2,sort_keys=True)+'\n');files=[S/n for n in ['hhLearnDelta.sml','hhLearnDelta.sig','hhNB.sml','hhNB.sig','holyHammer.sml','holyHammer.sig','hhScreenRoles.sml','hhStartupBenchBridge.sml','hhRestoreCoarse.sml','Holmakefile']]+[E/n for n in ['commands.json','verify.py','observer.patch','BASELINE.json']];source={'revision':subprocess.check_output(['git','-C',str(A),'rev-parse','HEAD'],text=True).strip(),'files':{str(p):sha(p) for p in files},'scope':'ONE currentM only; proven BUILDHEAP checkpoint+export, privatehelper/D/NB/H first, original165/160/fullM semanticvalidator. Seven coarse labels only, CPU/GC inclusive, no warm spans/counters. Original273MB semanticraw retained once; no performance acceptance. No sourceA/runtime edits or native at preparation.'};(E/'SOURCE.json').write_text(json.dumps(source,indent=2,sort_keys=True)+'\n');print('E',E);print('SOURCE',sha(E/'SOURCE.json'));print('COMMANDS',sha(E/'commands.json'));print('PATCH',sha(E/'observer.patch'));print('REV',source['revision'])
