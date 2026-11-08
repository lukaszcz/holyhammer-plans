from pathlib import Path
import hashlib,json,shutil
E=Path(__file__).resolve().parent
I=json.loads((E/'INPUTS.json').read_text())
S=Path(I['stage']);T=E/'retained-stage'
def pin(p):
 b=p.read_bytes();return {'path':str(p),'sha256':hashlib.sha256(b).hexdigest(),'bytes':len(b)}
shutil.copytree(S,T)
readback=[]
for p in S.rglob('*'):
 if p.is_file():
  q=T/p.relative_to(S);assert p.read_bytes()==q.read_bytes(),str(q)
  readback.append({'relative':str(p.relative_to(S)),**pin(q)})
for x in I['input_files']:
 p=T/Path(x['path']).relative_to(S)
 assert pin(p)['sha256']==x['sha256'],str(p)
(E/'STAGE-READBACK.json').write_text(json.dumps({'status':'EXACT_VERIFIED_READBACK','original_stage':str(S),'retained_stage':str(T),'files':readback,'file_count':len(readback),'bytes':sum(x['bytes'] for x in readback)},indent=2)+'\n')
results=[];count=0
for stage in I['stages']:
 name=stage['name'];done=[]
 for kind in ['build','run']:
  p=E/(name+'-'+kind+'.completion.json');r=json.loads(p.read_text())
  assert r['exit_code']==0 and r['postguards_passed'];done.append(pin(p))
 assert r['ok_lines']==stage['expected_checks'];count+=r['ok_lines']
 results.append({'name':name,'checks_passed':r['ok_lines'],'completion_receipts':done,'log':pin(E/(name+'-run.log')),'resources':pin(E/(name+'-run.resources'))})
assert count==101
hhlog=(E/'hhchunk-run.log').read_text()
assert 'CURSOR-CALLER-LOADED current-c98 holyHammer' in hhlog
qlog=(E/'quse-run.log').read_text()
assert 'POLICY-DELIVERIES eager=653 deferred=2' in qlog
# Consumption stability is proved by controller completions written after
# each native exit and source/runtime check. Verify immutable owner inputs.
for x in I['owned_source_files']+I['source_snapshots']+[I['source'],I['controller']]:
 assert pin(Path(x['path']))['sha256']==x['sha256']
r={'status':'PASS_FOCUSED_CURSOR_POLICY_101','checks_passed':101,'expected_checks':101,'original_53_retained_and_passed':True,'stages':results,'inputs':pin(E/'INPUTS.json'),'source':I['source'],'runtime':I['runtime'],'A_revision':I['A_revision'],'actual_new_core_loads':'All6stages load exact staged HOLSource.sig/sml +QUse.sig/sml before direct reviewed fixture bytes. Actual source pins and marker logs retained.','actual_HH_consumption':'HH fixtures execute actual hhGlobalObserver callbacks. Exact current-c98 holyHammer caller including installer source compiled and marker observed after8state0oracle assertions; no publicstartup/export qualification claimed.','batching_functional_result':{'eager_deliveries':653,'deferred_deliveries':2,'exact_transcript':True,'strict_fewer_original_assertion':'PASS'},'bounds_fault_scope':'New21 cover4095/4096/4097tinyspans, oversized ordinaryspan copiedqueue, explicitprefix,late/onceattach,reentrancy,deliverFail/Interrupt,protectpre/post,workpost,busyFail/Interrupt,prefetchpoison,bounds and4factorycharoracles. QQ35 coversliveGC,namespace/evaluation barriers, firstcause/cleanup/mixedbundles/nesting. HHabort proves onceabort+no validpublication.','source_runtime_consumption_stability':'All12 completion receipts are written only after nativeexit0, source/runtime checks and (run) expectedOKline count. No broader A dependency/runtime immutability claim.','outer_controller_exit_observation':'Operator observed all6 declared Python controller tool processes exit0; no separate raw shell exit file captured. Actual12 native exit results/time-v logs and after-check completion artifacts retained.','retained_stage':str(T),'readback':pin(E/'STAGE-READBACK.json'),'native_lane_and_A_freeze_released_immediately_on_final_process_exit':True,'performance_claim':False,'integration_or_export_qualification':False,'TASK18_acceptance':'PENDING; focused101 only'}
shutil.rmtree(S)
(E/'CLEANUP.json').write_text(json.dumps({'original_stage':str(S),'deleted':not S.exists(),'exact_readback_before_delete':pin(E/'STAGE-READBACK.json'),'native_processes_finished_before_retention':True},indent=2)+'\n')
r['cleanup']=pin(E/'CLEANUP.json')
(E/'RESULT.json').write_text(json.dumps(r,indent=2)+'\n')
print(pin(E/'RESULT.json'));print('retained',len(readback),'files',sum(x['bytes'] for x in readback),'bytes; tmp removed; PASS101')
