#!/usr/bin/env python3
"""Synthetic test of branch attachment with dirty tracked and untracked files."""
import hashlib
import os
from pathlib import Path
import subprocess
import tempfile

env = {'PATH':'/usr/bin:/bin', 'HOME':'/tmp', 'LC_ALL':'C',
       'GIT_CONFIG_NOSYSTEM':'1', 'GIT_CONFIG_GLOBAL':'/dev/null',
       'GIT_OPTIONAL_LOCKS':'0'}
def git(root,*args,ok=(0,)):
    r=subprocess.run(['git','-C',str(root),'-c','core.hooksPath=/dev/null',
                      '-c','core.fsmonitor=false',*args],env=env,
                     stdout=subprocess.PIPE,stderr=subprocess.PIPE,timeout=20)
    if r.returncode not in ok: raise RuntimeError(repr(r.stderr))
    return r.stdout

with tempfile.TemporaryDirectory(prefix='task01-detached-test-') as td:
    root=Path(td)
    git(root,'init','-q')
    git(root,'config','user.name','Fixture')
    git(root,'config','user.email','fixture@example.invalid')
    (root/'tracked').write_bytes(b'old\n')
    git(root,'add','tracked');git(root,'commit','-qm','base')
    head=git(root,'rev-parse','HEAD').strip()
    git(root,'switch','--detach','-q')
    (root/'tracked').write_bytes(b'changed\n')
    (root/'untracked').write_bytes(b'\0fixture')
    status=git(root,'status','--porcelain=v1','-z','--untracked-files=all')
    index=(root/'.git/index').read_bytes()
    tracked=(root/'tracked').read_bytes(); untracked=(root/'untracked').read_bytes()
    git(root,'show-ref','--verify','--quiet','refs/heads/task01-test-wip',ok=(1,))
    git(root,'switch','-c','task01-test-wip')
    assert git(root,'rev-parse','HEAD').strip()==head
    assert git(root,'symbolic-ref','HEAD').strip()==b'refs/heads/task01-test-wip'
    assert git(root,'status','--porcelain=v1','-z','--untracked-files=all')==status
    assert (root/'.git/index').read_bytes()==index
    assert (root/'tracked').read_bytes()==tracked and (root/'untracked').read_bytes()==untracked
print('detached dirty-tree branch attachment preserves HEAD, index, status and file bytes')
