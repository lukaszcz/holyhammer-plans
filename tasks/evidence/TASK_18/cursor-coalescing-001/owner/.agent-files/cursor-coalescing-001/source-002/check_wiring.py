from pathlib import Path
import hashlib,json,re
W=Path(__file__).resolve().parents[3]
E=W/'.agent-files/cursor-coalescing-001'
F=E/'source-002'
A=W.parent/'task18-lifecycle'
original=json.loads((E/'SOURCE.json').read_text())
checks=[]
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def check(name,condition):
 assert condition,name
 checks.append(name)
for x in original['changed_files']:
 check('original9 bytes: '+x['relative_path'],sha(Path(x['path']))==x['sha256'])
old=(E/'base-wiring-002/src/holyhammer/persistence-test/run.sh').read_text()
new=(W/'src/holyhammer/persistence-test/run.sh').read_text()
newnames=['coalesced-cursor','coalesced-observer-failure']
oldcalls=re.findall(r'^run_case ([^ ]+)',old,re.MULTILINE)
newcalls=re.findall(r'^run_case ([^ ]+)',new,re.MULTILINE)
check('all existing cases retain original order',[n for n in newcalls if n not in newnames]==oldcalls)
check('exactly two cases added',len(newcalls)==len(oldcalls)+2)
for name in newnames:
 check('state0 '+name,'run_case '+name+' "$HOLDIR/bin/hol.state0" \\\n' in new)
check('shared helper unchanged',new[:new.index('run_case filesystem')].replace('replay|observer-limit|observer-chunk|coalesced-observer-failure)','replay|observer-limit|observer-chunk)').replace('source-cursor|coalesced-cursor)','source-cursor)')==old[:old.index('run_case filesystem')])
check('coalesced cursor copies exact parser source','source-cursor|coalesced-cursor)' in new and '"$case_dir/HOLSource-under-test.sml"' in new)
check('coalesced abort selects authority source/dependency branch','replay|observer-limit|observer-chunk|coalesced-observer-failure)' in new)
def deps(text):
 a=text.index('persistence-selftest.log:');b=text.index('\n\t',a)
 return text[a:b].replace('\\\n',' ').split()[1:]
oldhm=(E/'base-wiring-002/src/holyhammer/Holmakefile').read_text()
newhm=(W/'src/holyhammer/Holmakefile').read_text()
added=['coalesced-cursor-selftest.sml','coalesced-observer-failure-selftest.sml']
check('both fixtures are target prerequisites',all(deps(newhm).count(x)==1 for x in added))
check('all old target prerequisites unchanged',[x for x in deps(newhm) if x not in added]==deps(oldhm))
check('no task-only paths',all(x not in new+newhm for x in ['.agent-files/task18','cursor-coalescing-001','retained-stage']))
N=E/'native-001';I=json.loads((N/'INPUTS.json').read_text())
for name,fixture in [('queue','coalesced-cursor-selftest.sml'),('hhabort','coalesced-observer-failure-selftest.sml')]:
 stage=next(x for x in I['stages'] if x['name']==name)
 d=N/'retained-stage'/name
 raw=(W/'src/holyhammer'/fixture).read_bytes()
 check('normal direct fixture equals passed '+name,raw==(d/'reviewed-fixture.sml').read_bytes())
 composed=(d/'selftest.sml').read_bytes();offset=stage['fixture_offset']
 check('passed top-level fixture exact '+name,composed[offset:offset+len(raw)]==raw)
 if name=='queue':
  check('parser-under-test source equals passed queue21',(W/'tools/parsing/HOLSource.sml').read_bytes()==(d/'HOLSource-under-test.sml').read_bytes())
 else:
  for rel in ['hhAuthority.sig','hhAuthority.sml','hhGlobalObserver.sml','hhLocalWitness.sml']:
   check('abort dependency equals passed '+rel,(A/'src/holyhammer'/rel).read_bytes()==(d/rel).read_bytes())
  expected='INCLUDES = '+str(A)+'/src/holyhammer '+str(A)+'/src/AI/machine_learning/reference\nhhLocalWitness.uo: hhGlobalObserver.uo\nhhAuthority.uo: hhLocalWitness.uo hhGlobalObserver.uo\nselftest.uo: hhAuthority.uo\n'
  check('normal abort generated dependency file identical',expected==(d/'Holmakefile').read_text())
proof={'status':'PASS_SOURCE_ONLY_WIRING','checks':checks,'sh_n':{'argv':['sh','-n',str(W/'src/holyhammer/persistence-test/run.sh')],'observed_tool_exit':0,'observation':'Executed before freeze; no HOL/native tests run.'},'reused_evidence':str(N/'RESULT.json'),'composition_scope':'Normal case direct fixture and auxiliary source bytes equal passing queue21/HHabort1. Reviewed four-core source preload is omitted because matching rebuilt normal heaps/binhol supply it. Normal queue uses standard INCLUDES resolver instead of focused no_prereqs; both new normal stages use state0.','native_rerun':False,'normal_rebuilt_workflow':'Pending final affected build; no old normal005 workflow pass claimed.'}
(F/'WIRING-PROOF.json').write_text(json.dumps(proof,indent=2)+'\n')
print('PASS',len(checks),'wiring/dependency/composition checks; sh-n0; nativeNOTRUN')
