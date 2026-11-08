from pathlib import Path
import hashlib,json,shutil,tempfile
M=Path('/home/lukasz/work/HOL/worktrees/holyhammer');A=M/'.agent-files/task18-lifecycle';W=M/'.agent-files/task18-cursor-coalescing';P=W/'.agent-files/cursor-coalescing-001';E=P/'native-001';E.mkdir();S=Path(tempfile.mkdtemp(prefix='hh-cursor-coalescing-001-'));(S/'core').mkdir();(E/'source').mkdir()
def pin(p):
 b=p.read_bytes();return {'path':str(p),'sha256':hashlib.sha256(b).hexdigest(),'bytes':len(b)}
source=json.loads((P/'SOURCE.json').read_text());assert pin(P/'SOURCE.json')['sha256']=='c9ef3074052eb0241c554b1964b9237e03c7b4008a00b15b293d189fcf99c3e9'
for x in source['changed_files']:
 assert pin(Path(x['path']))['sha256']==x['sha256'];q=E/'source'/x['relative_path'];q.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(x['path'],q)
for rel in ['src/holyhammer/source-cursor-selftest.sml','src/holyhammer/quse-passive-selftest.sml']:
 q=E/'source'/rel;q.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(W/rel,q)
core=['tools/parsing/HOLSource.sig','tools/parsing/HOLSource.sml','tools-poly/poly/quse.sig','tools-poly/poly/quse.sml']
pre='open HolKernel boolLib testutils\nval cursor_load = use\n'
for rel in core:
 q=S/'core'/Path(rel).name;shutil.copy2(W/rel,q);pre+=f'val _ = cursor_load "{q}"\nval _ = print "CURSOR-LOADED {q}\\n"\n'
stages=[];dependencies={}
for name,fixture,count in [('quse','quse-bulk-selftest.sml',35),('cursor','source-cursor-selftest.sml',20),('none','quse-passive-selftest.sml',16),('queue','coalesced-cursor-selftest.sml',21),('hhchunk','observer-chunk-selftest.sml',8),('hhabort','coalesced-observer-failure-selftest.sml',1)]:
 d=S/name;d.mkdir();f=(W/'src/holyhammer'/fixture).read_bytes();(d/'reviewed-fixture.sml').write_bytes(f);extra=''
 if name in ['hhchunk','hhabort']:
  for rel in ['hhAuthority.sig','hhAuthority.sml','hhGlobalObserver.sml','hhLocalWitness.sml']:
   p=A/'src/holyhammer'/rel;dependencies[str(p)]=pin(p);shutil.copy2(p,d/rel)
  hm=f'INCLUDES = {A}/src/holyhammer {A}/src/AI/machine_learning/reference\nhhLocalWitness.uo: hhGlobalObserver.uo\nhhAuthority.uo: hhLocalWitness.uo hhGlobalObserver.uo\nselftest.uo: hhAuthority.uo\n'
  if name=='hhchunk':
   shutil.copy2(W/'src/holyhammer/holyHammer.sml',d/'holyHammer-under-test.sml')
   extra='val _ = load "holyHammer"\nval _ = cursor_load "'+str(d/'holyHammer-under-test.sml')+'"\nval _ = print "CURSOR-CALLER-LOADED current-c98 holyHammer\\n"\n'
 else:hm='CLINE_OPTIONS = --no_prereqs\n'
 (d/'Holmakefile').write_text(hm);(d/'selftest.sml').write_bytes(pre.encode()+f+extra.encode())
 if name in ['cursor','queue']:shutil.copy2(W/'tools/parsing/HOLSource.sml',d/'HOLSource-under-test.sml')
 heap=A/'bin'/('hol.state0' if name in ['hhchunk','hhabort'] else 'hol.state')
 stages.append({'name':name,'cwd':str(d),'expected_checks':count,'fixture':pin(d/'reviewed-fixture.sml'),'fixture_offset':len(pre.encode()),'fixture_direct_exact':(d/'selftest.sml').read_bytes()[len(pre.encode()):len(pre.encode())+len(f)]==f,'caller_source':pin(d/'holyHammer-under-test.sml') if extra else None,'caller_compile_after_HH_oracles':bool(extra),'caller_scope':'Full actual current HH caller source compilation; HH fixture installs actual HH callbacks. No public startup/export qualification claimed.' if extra else None,'build':[str(A/'bin/Holmake'),'--holstate='+str(heap),'selftest.uo'],'run':[str(A/'bin/hol'),'--gcthreads=1','--maxheap=4096','run','--holstate='+str(heap),'selftest'],'timeout_seconds':180 if name in ['hhchunk','hhabort'] else 120,'heap':str(heap)})
I={'status':'PREPARED_NOT_RUN','source':pin(P/'SOURCE.json'),'A_revision':'c98c836282518a2f86fa875e7b34b35d56c92c1e','stage':str(S),'stages':stages,'input_files':[pin(p) for p in S.rglob('*') if p.is_file()],'owned_source_files':[pin(W/rel) for rel in [x['relative_path'] for x in source['changed_files']]+['src/holyhammer/source-cursor-selftest.sml','src/holyhammer/quse-passive-selftest.sml']],'borrowed_HH_source_files':list(dependencies.values()),'source_snapshots':[pin(p) for p in (E/'source').rglob('*') if p.is_file()],'runtime':[pin(A/'bin'/name) for name in ['Holmake','hol','hol.state0','hol.state']],'env':{'HOLDIR':str(A),'TMPDIR':'/tmp'},'expected_total':101,'legacy_original_checks':53,'native_yet':False}
(E/'INPUTS.json').write_text(json.dumps(I,indent=2)+'\n');print(E);print(S);print('101 expected, 6 stages; native not run')
