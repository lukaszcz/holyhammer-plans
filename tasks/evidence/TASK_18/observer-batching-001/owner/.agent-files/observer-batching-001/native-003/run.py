from pathlib import Path
import os,json,hashlib,subprocess,sys,datetime
E=Path(__file__).resolve().parent;I=json.loads((E/'INPUTS.json').read_text());A=Path(I['env']['HOLDIR'])
def stamp():return datetime.datetime.now(datetime.timezone.utc).isoformat()
def verify():
 for x in I['input_files']+I['runtime']+[I['source']]:
  p=Path(x['path']);assert hashlib.sha256(p.read_bytes()).hexdigest()==x['sha256'],str(p)
 assert subprocess.check_output(['git','rev-parse','HEAD'],cwd=A,text=True).strip()==I['A_revision']
def run(name,argv,cwd):
 verify();r={'name':name,'argv':argv,'cwd':str(cwd),'started':stamp()};(E/(name+'.started.json')).write_text(json.dumps(r,indent=2)+'\n')
 env=os.environ.copy();env.update(I['env']);env['HOL4_HAMMER_DIR']=str(Path(I['stage'])/'hammer');env['HOL4_SCRATCH']=str(Path(I['stage'])/'scratch')
 with (E/(name+'.log')).open('wb') as log:
  p=subprocess.run(['/usr/bin/time','-v','-o',str(E/(name+'.resources')),'timeout','--kill-after=5s','120s']+argv,cwd=cwd,env=env,stdout=log,stderr=subprocess.STDOUT)
 r.update(exit_code=p.returncode,finished=stamp());(E/(name+'.result.json')).write_text(json.dumps(r,indent=2)+'\n');verify();print(name,'EXIT',p.returncode,flush=True)
 assert p.returncode==0,name
name=sys.argv[1]
if name=='weak':run('weak',I['weak_command'],I['stage'])
else:
 stage=next(x for x in I['stages'] if x['name']==name)
 for kind in ['build','run']:run(name+'-'+kind,stage[kind],stage['cwd'])
