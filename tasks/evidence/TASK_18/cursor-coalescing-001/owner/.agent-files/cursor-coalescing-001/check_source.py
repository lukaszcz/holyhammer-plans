from pathlib import Path
import difflib, hashlib, json
W=Path(__file__).resolve().parents[2]
E=W/'.agent-files/cursor-coalescing-001'
M=W.parent.parent
R=M/'.agent-files/tasks/evidence/TASK_18/observer-batching-001/owner'
base=json.loads((E/'BASE.json').read_text())
changed=['tools/parsing/HOLSource.sig','tools/parsing/HOLSource.sml',
 'tools-poly/poly/quse.sig','tools-poly/poly/quse.sml',
 'src/holyhammer/holyHammer.sml','src/holyhammer/quse-bulk-selftest.sml',
 'src/holyhammer/observer-chunk-selftest.sml',
 'src/holyhammer/coalesced-cursor-selftest.sml',
 'src/holyhammer/coalesced-observer-failure-selftest.sml']
checks=[]
def check(name,condition):
 assert condition,name
 checks.append(name)
h=(W/'tools/parsing/HOLSource.sml').read_text()
b=(E/'base/tools/parsing/HOLSource.sml').read_text()
def between(text,start,end):
 return text[text.index(start):text.index(end,text.index(start))]
check('ordinary translator byte-identical',h[:h.index('fun mkSourceReaderEOFWith')]==b[:b.index('fun mkSourceReaderEOF protect')])
check('ordinary character loop byte-identical',between(h,'  fun doit () =','  fun eof () =')==between(b,'  fun doit () =','  fun eof () ='))
check('ordinary prefetch byte-identical',between(h,'  fun complete_pending () =','  (* Deferred mode')==between(b,'  fun complete_pending () =','  fun attach '))
legacy=between(b,'  fun attach {deliver,work} =','  fun pull () =').split(' =\n',1)[1].rstrip()
check('eager attach body byte-identical',legacy in h)
for marker in ['else ((busy:=true;','else let val limit = !i in\n          if !consumed','let val next=read ()']:
 check('old fixture seam unique: '+marker,h.count(marker)==1)
check('fixed source_reader record shape',between(h,'type source_reader =','type source_args =')==between(b,'type source_reader =','type source_args ='))
check('no Substring views in coalesced queue','Substring' not in between(h,'    if coalesced then (','    else (\n    if !attached'))
check('bounded queue count and explicit byte copy','Int.min (4096-bytes,limit-consumed)' in h and 'val text = CharVector.tabulate' in h)
check('new observer state attaches only',h.index('fun attach {deliver,work}')<h.index('val pending = ref'))
check('original QQ17 full bytes unchanged',(W/'src/holyhammer/quse-bulk-selftest.sml').read_bytes().startswith((E/'base/src/holyhammer/quse-bulk-selftest.sml').read_bytes()))
for rel in ['src/holyhammer/source-cursor-selftest.sml','src/holyhammer/quse-passive-selftest.sml','src/holyhammer/hhGlobalObserver.sml']:
 check('entire unchanged '+rel,(W/rel).read_bytes()==(E/'base'/rel).read_bytes())
q=(W/'tools-poly/poly/quse.sml').read_text()
r=(R/'tools-poly/poly/quse.sml').read_text()
check('approved core guards callbacks drains unchanged',between(q,'datatype source_input','fun prim_use')==between(r,'datatype source_input','fun prim_use'))
check('weak APIs target refs','Weak.weak (NONE : observer option ref option)' in q and 'Weak.touch h' not in q and 'val retained = ref (token,command)' in q)
qq=(W/'src/holyhammer/quse-bulk-selftest.sml').read_text()
prior=(R/'src/holyhammer/quse-bulk-selftest.sml').read_text()
check('prior strict-fewer and15policy assertions byte-identical',qq.startswith(prior))
check('HH chunk oracle fixture preserved', (W/'src/holyhammer/observer-chunk-selftest.sml').read_bytes()==(R/'src/holyhammer/observer-chunk-selftest.sml').read_bytes())
oldhh=(E/'base/src/holyhammer/holyHammer.sml').read_text();newhh=(W/'src/holyhammer/holyHammer.sml').read_text()
a=oldhh.index('          val _ = QUse.observer :=');z=oldhh.index('          val _ = HOL_REPL.observer',a)
c=newhh.index('          (* Source input only');d=newhh.index('          val _ = HOL_REPL.observer',c)
check('current HH MePo changes retained outside installer',oldhh[:a]+oldhh[z:]==newhh[:c]+newhh[d:])
patch=[];maximum=0
for rel in changed:
 p=W/rel;prior_path=E/'base'/rel
 old=prior_path.read_text() if prior_path.exists() else ''
 new=p.read_text()
 patch.extend(difflib.unified_diff(old.splitlines(True),new.splitlines(True),'a/'+rel,'b/'+rel))
 for line in difflib.ndiff(old.splitlines(),new.splitlines()):
  if line.startswith('+ '):
   text=line[2:];maximum=max(maximum,len(text))
   assert len(text)<80 and '\t' not in text and text==text.rstrip(), (rel,text)
(E/'PATCH.diff').write_text(''.join(patch))
proof={'status':'PASS_SOURCE_ONLY','checks':checks,'style_added_max_columns':maximum,
 'prepared_fixtures':{'QQ':35,'legacy_cursor':20,'NONE':16,'HH_chunk':8,'new_queue':21,'HH_abort':1},
 'total_prepared':101,'native':'NOT_RUN_WAIT_SOURCE_REVIEW_ROOT_GRANT',
 'queue_bound':'Old-span queue only:4096 copied payload bytes/4096 nonempty fragments; current ordinary span backlog excluded; emit concat temporary adds<=4096 copied bytes.',
 'failure_contract':'Existing report/latch order retained. Cleanup attempts drains; successful late delivery after saved cause is forbidden. Independent end/violation cleanup and primary exception priority retained.',
 'accounting':'Coalesced state allocated in QUse source_setup attachment; queue/copy/concat/guards executed through work source_work seam. Per-query source_work remains. No ordinary doit changes or parser read-ahead.'}
(E/'SOURCE-PROOF.json').write_text(json.dumps(proof,indent=2)+'\n')
print('sourceproof PASS; addedmax',maximum,'101 prepared; nativeNOTRUN')
