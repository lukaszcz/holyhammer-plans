from pathlib import Path
import datetime,hashlib,json,os,re,subprocess,sys
E=Path(__file__).resolve().parent
I=json.loads((E/'INPUTS.json').read_text())
A=Path(I['env']['HOLDIR'])
def stamp():return datetime.datetime.now(datetime.timezone.utc).isoformat()
def verify():
 for x in I['input_files']+I['owned_source_files']+I['source_snapshots']+I['borrowed_HH_source_files']+I['runtime']+[I['source'],I['controller']]:
  p=Path(x['path']);assert hashlib.sha256(p.read_bytes()).hexdigest()==x['sha256'],str(p)
 assert subprocess.check_output(['git','rev-parse','HEAD'],cwd=A,text=True).strip()==I['A_revision']
def run(stage,kind):
 name=stage['name']+'-'+kind;verify()
 r={'name':name,'argv':stage[kind],'cwd':stage['cwd'],'started':stamp()}
 (E/(name+'.started.json')).write_text(json.dumps(r,indent=2)+'\n')
 env=os.environ.copy();env.update(I['env'])
 env['HOL4_HAMMER_DIR']=str(Path(I['stage'])/'hammer')
 env['HOL4_SCRATCH']=str(Path(I['stage'])/'scratch')
 with (E/(name+'.log')).open('wb') as log:
  p=subprocess.run(['/usr/bin/time','-v','-o',str(E/(name+'.resources')),'timeout','--kill-after=5s',str(stage['timeout_seconds'])+'s']+stage[kind],cwd=stage['cwd'],env=env,stdout=log,stderr=subprocess.STDOUT)
 r.update(exit_code=p.returncode,finished=stamp())
 (E/(name+'.result.json')).write_text(json.dumps(r,indent=2)+'\n')
 verify();assert p.returncode==0,name
 if kind=='run':
  r['ok_lines']=len(re.findall(r'\bOK\s*$',(E/(name+'.log')).read_text(),re.MULTILINE))
  assert r['ok_lines']==stage['expected_checks'],(name,r['ok_lines'],stage['expected_checks'])
 r['postguards_passed']=True
 (E/(name+'.completion.json')).write_text(json.dumps(r,indent=2)+'\n')
 print('CONTROLLER COMPLETE',name,'exit0',r.get('ok_lines',''),flush=True)
stage=next(x for x in I['stages'] if x['name']==sys.argv[1])
for kind in ['build','run']:run(stage,kind)
