from pathlib import Path
import json,hashlib
E=Path(__file__).resolve().parent.parent
A=Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-lifecycle')
C=A/'.agent-files/task18-final-candidate-004'
def sha(p):return hashlib.file_digest(open(p,'rb'),'sha256').hexdigest()
def put(p,x):p.write_text(json.dumps(x,indent=2,sort_keys=True)+'\n')
pre=json.loads((E/'SOURCE-PRELAUNCH.json').read_text());S=Path(pre['stage'])
assert (E/'normal-metadata.exit').read_text()=='0\n'
# Reuse finite candidate004 bindings; no source traversal/discovery.
known=json.loads((C/'frozen-inputs.json').read_text())['files']
files={p:h for p,h in known.items() if not p.startswith(str(C)+'/')}
for p,h in pre['files'].items():
 assert sha(p)==h, 'reviewed source drift '+p
 files[p]=h
names = ['holyHammer','hhDeltaIO','hhLearnDelta','hhNBData','hhNB','hhMash','mlFeature','hhMesh','hhMePo','hhDirectKnn','mlThmData','hhRestoreCoarse','hhScreenRoles','hhStartupBenchBridge']
descriptors={}
for n in names:
 for ext in ['ui','uo']:
  p=S/'.hol/objs'/(n+'.'+ext)
  files[str(p)]=sha(p)
  lines=p.read_text().splitlines()
  descriptors[(n,ext)]=lines
  for line in lines:
   route=Path(line.replace('$(HOLDIR)',str(A)))
   if route.suffix in ['.sig','.sml']:
    expected=E/('materials' if n in ['hhScreenRoles','hhStartupBenchBridge'] else 'private')/route.name
    assert route.resolve()==expected.resolve(), 'source route '+line
    assert str(expected) in pre['files'], 'unfrozen local source '+line
   elif route.name in names:
    assert route.parent==S, 'nonlocal shadow route '+line
  if ext=='uo':
   assert str(S/(n+'.sml')) in lines, 'missing local implementation '+n
seen=set();entries=[];source_order=[]
def visit(n):
 if n in seen:return
 seen.add(n);entries.append(n)
 for ext in ['ui','uo']:
  for line in descriptors[(n,ext)]:
   route=Path(line.replace('$(HOLDIR)',str(A)))
   if route.suffix in ['.sig','.sml']:
    source_order.append({'module':n,'route':str(route),'source':str(route.resolve()),'sha256':sha(route)})
   elif route.name in names:visit(route.name)
visit('hhScreenRoles')
assert seen==set(names), 'unreached declared local module'
routes={'scope':'Only generated local28 descriptors; shared prefix/dependency route proof reused from candidate004/prefix002. Ordinary loader basename cache enters module before ui then uo; recursion and duplicate aliases suppressed.', 'local_entry_order':entries,'local_source_order':source_order,'descriptors':{str(S/'.hol/objs'/(n+'.'+ext)):files[str(S/'.hol/objs'/(n+'.'+ext))] for n in names for ext in ['ui','uo']}}
put(E/'MODULE-ROUTES.json',routes);files[str(E/'MODULE-ROUTES.json')]=sha(E/'MODULE-ROUTES.json')
for n in ['SOURCE-PRELAUNCH.json','normal-metadata.started','normal-metadata.log','normal-metadata.exit','normal-metadata.json','recipe/seal.py']:
 p=E/n;files[str(p)]=sha(p)
source={**pre,'metadata_status':'PASS','files':files,'prior_source_review':str(E/'SOURCE-PRELAUNCH.json')}
put(E/'SOURCE.json',source);files[str(E/'SOURCE.json')]=sha(E/'SOURCE.json')
binding={k:source[k] for k in ['source_root','source_revision','diagnostic_only','stage']}
put(E/'runtime-binding.json',binding);files[str(E/'runtime-binding.json')]=sha(E/'runtime-binding.json')
put(E/'frozen-inputs.json',{'files':files})
put(E/'frozen-inputs-seal.json',{'sha256':sha(E/'frozen-inputs.json')})
print('SOURCE',sha(E/'SOURCE.json'),'sealed pins',len(files))
