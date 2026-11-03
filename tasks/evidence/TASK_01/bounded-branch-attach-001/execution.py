#!/usr/bin/env python3
import hashlib
import json
import os
from pathlib import Path
import stat
import subprocess
import sys

W = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task25-bounded-kernel-worktree')
R = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_01/bounded-branch-attach-001')
BASE = b'003065a55e249324f1242a52619dfbb8cf31ee66'
INDEX = Path('/home/lukasz/work/HOL/repo/.git/worktrees/task25-bounded-kernel-worktree/index')
INDEX_HASH = '9baa105a7779970a50cf25e6ce05695547547a4658118ab646b2b3695af01c80'
DATA = [('src/0/Term.sml', '7eba5fe49a7213b34139ce89bfe8be25949569edb04493b7244101cdaa65a2ff', 'e87acca1b294b199a19f9c203ef06b69bb83c348'), ('src/experimental-kernel/Term.sml', '95b329230f27069aced162eaecfc0723ad6f74bc49f4d3bb3a1cf5fc5e9b36fe', '8e4e797b961f871a89cb21b50710d445eeda042a'), ('src/holyhammer/selftest.sml', '126a0dbad0a85e6918b35c9952d879245378e477befed883a79e426328896795', 'f551b9250cb68b34392af02da973220aa0c4c19c'), ('src/portableML/Redblackset.sig', 'c506cc04f29cbd8fd564d128a3e5792afd88f7e22a3690ff73337b13f7520444', '9a3334ed7f2321c0226476a8da1920cdfeecaaec'), ('src/portableML/Redblackset.sml', '8a8e83f0e66dfb10b7deafd6a6f1af829f424d66363621fa29a167fc2221d498', '90ea0ba9681cce5d2ad13328f2ba92bcab99aea0'), ('src/portableML/selftest.sml', '9ec5ac25e81cdc1a8fe538a7b07ac568c24e22fe2a608f8115b09b0c46369c24', '643cb16c28ea74c70fb5468ba1ff4daa73577416'), ('src/prekernel/FinalTerm-sig.sml', 'faf70b03e95bb50d1d78f6e16f66304fa1002ae180f181c98d4417f46dda0fc2', '95f3b46412fe8dcf31f2c2061a6e681219a4587d'), ('src/holyhammer/hhFootprintDiagnostic.sml', '8bd544639e8f53cc37cd380a89f2729f4bcb51b801519ebd6974cc058dedc4f3', '79996c5e425c8c2c83628d9397e1fda0e97ba8f9'), ('src/holyhammer/hhFootprintDiagnosticSelftest.sml', 'c051586544d56da86ce62eeb54ae87d69a964e0094d3cb3c587b6b870fdd2181', 'fe057ac263d4e2a3b4cde576b68732b151b9e09b'), ('src/holyhammer/hhFootprintGuardDiagnostic.sml', 'a973e3900c770daef718a2101fcb401a54e427feef3d3519cfd5c27ce1df3af7', '7ac1d53e2841de8081af54fee2f77fd3a1dd44a5')]
STATUSES = [' M', ' M', ' M', ' M', ' M', ' M', ' M', '??', '??', '??']

def git(*args, ok=(0,)):
    cmd = ['git','-C',str(W),'--literal-pathspecs','-c','core.hooksPath=/dev/null',
           '-c','core.fsmonitor=false','-c','core.autocrlf=false',
           '-c','commit.gpgsign=false',*args]
    p = subprocess.run(cmd,stdout=subprocess.PIPE,stderr=subprocess.PIPE,timeout=60)
    with (R/'commands.jsonl').open('ab') as f:
        f.write((json.dumps({'args':cmd,'exit':p.returncode,'stdout_sha256':hashbytes(p.stdout),'stderr_sha256':hashbytes(p.stderr)})+'\n').encode()); f.flush(); os.fsync(f.fileno())
    if p.returncode not in ok: raise RuntimeError(repr(cmd)+': '+repr(p.stderr))
    return p.stdout

def write(name,data):
    with (R / name).open('xb') as f:
        f.write(data); f.flush(); os.fsync(f.fileno())

def hashbytes(data): return hashlib.sha256(data).hexdigest()

def main():
    expected_env={'PATH':'/usr/bin:/bin','HOME':'/tmp','LC_ALL':'C', 'GIT_CONFIG_NOSYSTEM':'1','GIT_CONFIG_GLOBAL':'/dev/null','GIT_OPTIONAL_LOCKS':'0'}
    if dict(os.environ)!=expected_env: raise RuntimeError('unexpected execution environment')
    R.mkdir()
    write('execution.py',Path(__file__).read_bytes())
    write('environment.json',json.dumps(dict(os.environ),sort_keys=True).encode())
    try:
        paths=[name for name,_,_ in DATA]
        identities=git('rev-parse','--show-toplevel','--git-dir','--git-common-dir','--git-path','index').decode().splitlines()
        expected=[str(W),'/home/lukasz/work/HOL/repo/.git/worktrees/task25-bounded-kernel-worktree',
                  '/home/lukasz/work/HOL/repo/.git',str(INDEX)]
        if identities != expected or W.resolve()!=W or git('rev-parse','HEAD').strip()!=BASE or git('symbolic-ref','-q','HEAD',ok=(1,)).strip()!=b'': raise RuntimeError('repository identity drift')
        original=INDEX.read_bytes()
        if hashbytes(original)!=INDEX_HASH or stat.S_IMODE(INDEX.stat().st_mode)!=0o664 or Path(str(INDEX)+'.lock').exists(): raise RuntimeError('index drift or lock')
        status=git('status','--porcelain=v1','-z','--untracked-files=all')
        if set(status.split(b'\0')[:-1])!={os.fsencode(kind)+b' '+os.fsencode(path) for kind,path in zip(STATUSES,paths)}: raise RuntimeError('status path set drift')
        if git('diff','--cached','--name-only','-z'): raise RuntimeError('index already staged')
        entries=git('ls-files','--stage','-z'); rows=entries.split(b'\0')[:-1]
        if any(row.split(b'\t',1)[0].split(b' ')[2]!=b'0' for row in rows): raise RuntimeError('unmerged index')
        import re
        flags=re.findall(rb'\tflags: ([0-9a-fA-F]+)\n',git('ls-files','--debug','-z'))
        if len(flags)!=len(rows) or any(int(f,16) for f in flags): raise RuntimeError('unsupported index flags')
        if git('config','--get-regexp',r'^filter\.',ok=(0,1)): raise RuntimeError('filter config')
        attrs=git('check-attr','-z','filter','text','eol','ident','working-tree-encoding','--',*paths).split(b'\0')[:-1]
        if len(attrs)!=len(paths)*15 or any(attrs[i]!=b'unspecified' for i in range(2,len(attrs),3)): raise RuntimeError('attribute drift')
        for (name,sha,_),path in zip(DATA,paths):
            item=W/path; info=item.lstat()
            if not stat.S_ISREG(info.st_mode) or stat.S_IMODE(info.st_mode)!=0o664 or hashbytes(item.read_bytes())!=sha: raise RuntimeError('source drift '+path)
        write('index-before',original); os.chmod(R/'index-before',0o664)
        if hashbytes((R/'index-before').read_bytes())!=INDEX_HASH or stat.S_IMODE((R/'index-before').stat().st_mode)!=0o664: raise RuntimeError('index copy verification')
        write('status-before',status); write('index-entries-before',entries)
        write('diff-before.patch',git('diff','--binary','--full-index','--no-ext-diff','--no-textconv'))
        write('git-version',git('--version')); write('author',git('var','GIT_AUTHOR_IDENT'))
        write('started.json',json.dumps({'base':BASE.decode(),'paths':paths,'index_sha256':INDEX_HASH}).encode())
        if (hashbytes(INDEX.read_bytes())!=INDEX_HASH or stat.S_IMODE(INDEX.stat().st_mode)!=0o664 or Path(str(INDEX)+'.lock').exists() or git('rev-parse','HEAD').strip()!=BASE or git('symbolic-ref','-q','HEAD',ok=(1,)).strip()!=b'' or git('status','--porcelain=v1','-z','--untracked-files=all')!=status): raise RuntimeError('state drift immediately before staging')
        git('show-ref','--verify','--quiet','refs/heads/task01-bounded-kernel-preservation',ok=(1,))
        git('switch','-c','task01-bounded-kernel-preservation')
        if (git('rev-parse','HEAD').strip()!=BASE or git('symbolic-ref','HEAD').strip()!=b'refs/heads/task01-bounded-kernel-preservation' or hashbytes(INDEX.read_bytes())!=INDEX_HASH or stat.S_IMODE(INDEX.stat().st_mode)!=0o664 or git('status','--porcelain=v1','-z','--untracked-files=all')!=status): raise RuntimeError('branch attachment changed source/index/status')
        for (_,sha,_),path in zip(DATA,paths):
            item=W/path
            if not stat.S_ISREG(item.lstat().st_mode) or stat.S_IMODE(item.lstat().st_mode)!=0o664 or hashbytes(item.read_bytes())!=sha: raise RuntimeError('source drift after attachment '+path)
        write('complete.json',json.dumps({'head':BASE.decode(),'branch':'refs/heads/task01-bounded-kernel-preservation','paths':paths}).encode())
        print('ATTACHED task01-bounded-kernel-preservation',BASE.decode())
    except BaseException as exc:
        try: write('FAILED.txt',repr(exc).encode())
        except BaseException: pass
        raise

if __name__=='__main__': main()
