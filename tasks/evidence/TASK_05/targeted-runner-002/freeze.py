#!/usr/bin/env python3
import argparse,hashlib,json,os,types
from pathlib import Path
ap=argparse.ArgumentParser();ap.add_argument('--phase',required=True)
ap.add_argument('--runner-sha256',required=True);ap.add_argument('--output',type=Path,required=True)
a=ap.parse_args();p=Path(__file__).resolve().with_name('runner.py');raw=p.read_bytes()
if hashlib.sha256(raw).hexdigest()!=a.runner_sha256: raise ValueError('runner pin')
m=types.ModuleType('targeted_runner');m.__file__=str(p);exec(compile(raw,str(p),'exec'),m.__dict__)
if a.phase not in m.PHASES: raise ValueError('phase')
base=m.load_base();base.capacity('targeted',True);base.owner_module(base.OWNER_SHA)
result={'phase':a.phase,'runner_sha256':a.runner_sha256,
 'launcher_sha256':m.digest(p.with_name('launch.py')),
 'runtime':m.source_and_runtime(base,a.phase)}
with a.output.open('x') as f:
 json.dump(result,f,sort_keys=True,indent=2);f.write('\n');f.flush();os.fsync(f.fileno())
