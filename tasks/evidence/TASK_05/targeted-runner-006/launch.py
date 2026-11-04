#!/usr/bin/env python3
import argparse,hashlib,sys
from pathlib import Path
ap=argparse.ArgumentParser(add_help=False);ap.add_argument('--runner-sha256',required=True)
args,_=ap.parse_known_args();path=Path(__file__).resolve().with_name('runner.py')
raw=path.read_bytes()
if hashlib.sha256(raw).hexdigest()!=args.runner_sha256:
 raise ValueError('runner differs from reviewed bytes')
exec(compile(raw,str(path),'exec'),{'__name__':'__main__','__file__':str(path),
 'VERIFIED_RUNNER_SHA256':args.runner_sha256})
