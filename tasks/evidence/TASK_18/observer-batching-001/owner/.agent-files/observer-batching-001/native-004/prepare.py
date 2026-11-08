from pathlib import Path
import json,hashlib,tempfile,shutil
M=Path('/home/lukasz/work/HOL/worktrees/holyhammer');W=M/'.agent-files/task18-observer-batching';A=M/'.agent-files/task18-lifecycle';E=W/'.agent-files/observer-batching-001/native-004';E.mkdir()
S=Path(tempfile.mkdtemp(prefix='hh-observer-batching-004-'));(S/'core').mkdir()
def pin(p):
 b=p.read_bytes();return {'path':str(p),'sha256':hashlib.sha256(b).hexdigest(),'bytes':len(b)}
core=['tools/parsing/HOLSource.sig','tools/parsing/HOLSource.sml','tools-poly/poly/quse.sig','tools-poly/poly/quse.sml']
for p in core: shutil.copyfile(W/p,S/'core'/Path(p).name)
shutil.copyfile(W/'.agent-files/observer-batching-001/source-003/weak-bundle-selftest.sml',S/'weak.sml')
pre='open HolKernel boolLib testutils\nval batching_load = use\n'
for p in core:
 q=S/'core'/Path(p).name
 pre+=f'val _ = batching_load "{q}"\nval _ = print "BATCHING-LOADED {q}\\n"\n'
stages=[]
for name,fixture,count in [('quse','quse-bulk-selftest.sml',32),('cursor','source-cursor-selftest.sml',20),('none','quse-passive-selftest.sml',16),('hhchunk','observer-chunk-selftest.sml',8)]:
 d=S/name;d.mkdir(exist_ok=True);f=(W/'src/holyhammer'/fixture).read_bytes();(d/'reviewed-fixture.sml').write_bytes(f)
 extra=''
 if name=='hhchunk':
  for p in ['hhAuthority.sig','hhAuthority.sml','hhGlobalObserver.sml','hhLocalWitness.sml']:shutil.copyfile(A/'src/holyhammer'/p,d/p)
  # Compile the actual public caller against the new QUse binding, without
  # changing its source or invoking any learning method.
  shutil.copyfile(W/'src/holyhammer/holyHammer.sml',d/'holyHammer-under-test.sml')
  extra='val _ = load "holyHammer"\nval _ = batching_load "'+str(d/'holyHammer-under-test.sml')+'"\nval _ = print "BATCHING-CALLER-LOADED holyHammer\\n"\n'
  hm=f'INCLUDES = {A}/src/holyhammer {A}/src/AI/machine_learning/reference\nhhLocalWitness.uo: hhGlobalObserver.uo\nhhAuthority.uo: hhLocalWitness.uo hhGlobalObserver.uo\nselftest.uo: hhAuthority.uo\n'
 else:hm='CLINE_OPTIONS = --no_prereqs\n'
 (d/'Holmakefile').write_text(hm)
 (d/'selftest.sml').write_bytes(pre.encode()+f+extra.encode())
 if name=='cursor':shutil.copyfile(W/'tools/parsing/HOLSource.sml',d/'HOLSource-under-test.sml')
 heap=A/'bin'/('hol.state0' if name=='hhchunk' else 'hol.state')
 stages.append({'name':name,'cwd':str(d),'expected_checks':count,'fixture':pin(d/'reviewed-fixture.sml'),'direct_fixture_exact':(d/'selftest.sml').read_bytes()[len(pre.encode()):len(pre.encode())+len(f)]==f,'caller_tail_after_all_HH_assertions':bool(extra),'build':[str(A/'bin/Holmake'),'--holstate='+str(heap),'selftest.uo'],'run':[str(A/'bin/hol'),'--gcthreads=1','--maxheap=4096','run','--holstate='+str(heap),'selftest'],'heap':str(heap)})
data={'A_revision':'92bfb24e97a69b0c03f2793bea3a87e34a13abbc','source':pin(W/'.agent-files/observer-batching-001/source-003/SOURCE.json'),'stage':str(S),'stages':stages,'input_files':[pin(p) for p in S.rglob('*') if p.is_file()],'runtime':[pin(A/'bin'/p) for p in ['hol','Holmake','hol.state0','hol.state']]+[pin(Path('/usr/local/bin/poly'))],'weak_command':['/usr/local/bin/poly','--gcthreads','1','--maxheap','4096','--script',str(S/'weak.sml')],'env':{'HOLDIR':str(A),'TMPDIR':'/tmp'},'timeouts_seconds':120,'expected_total':76}
(E/'INPUTS.json').write_text(json.dumps(data,indent=2)+'\n');print(E);print(S)
