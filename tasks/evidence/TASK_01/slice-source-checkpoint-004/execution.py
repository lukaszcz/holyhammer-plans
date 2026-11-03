#!/usr/bin/env python3
import hashlib
import json
import os
from pathlib import Path
import stat
import subprocess
import sys

W = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task17-slice-worktree')
R = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_01/slice-source-checkpoint-004')
BASE = b'003065a55e249324f1242a52619dfbb8cf31ee66'
INDEX = Path('/home/lukasz/work/HOL/repo/.git/worktrees/task17-slice-worktree/index')
INDEX_HASH = '01f7124e24b3848bb71a300798be9cce27c002deb23bc9ce5ba432019cd39363'
DATA = [('hhDeltaCodec.sig', 'e9a0f7b4f5adae2f8acfd2248b698d41e7a42b002aa6f8965ecf6e739d390ec8', '7e5cf046e5df840f5949393000a61945e7808c22'), ('hhDeltaCodec.sml', '9b38f70de91d49750341a39768cdb0bc6f6bbf8cd4ba6ebb1b8814ca0b04bbbc', '39d943359691ca629685bb4fd8d258ba27a36837'), ('hhDeltaCodecSelftest.sml', '9bedb4acdee59721232cafccbbeb3419fde063216d63ed5c11178a7cea8d61b7', '647a73f26d83206b2db9e423a6bdc7438c1ca66e'), ('hhDeltaContext.sig', '77a1b4e39952cf0b7fb76786079e9da7d4d107833d90103bfb1f68813b4ba666', 'd7958aa5fd736f9f8cc3e5b77c95713d56dfa900'), ('hhDeltaContext.sml', '710ef2b37fcad69b543bd16b13bd8357844969b2f91ebebabae53e7bce1d3720', '32ce6b4982093f77c3b577ab118b227453cce7b3'), ('holyHammer.sml', 'ded4b0c43a26b788cc32f726d5ad57f2787ed2d7d084bdffccc1cbfe198cb0d3', 'c0d2d74b76fd738b8e574299fde5e26c94eaf248'), ('lifecycle/selftest.sml', 'ab74d3eaa0ac2a846114b593d470bb0a25cb208f7d8e328e624d391f8e02c97f', '7a487c6b499ba09c9551251a4e86ab89eda4b51b'), ('slice-oracle/Holmakefile', '4bf046f87ed82c46aecbb01a98ca2944f332e5849bff5912a5fea9c4906f7e51', '0f7194ded4d4dd43c7aa6a0f79f603007444f8e0'), ('slice-oracle/OldDeltaCodec.sml', 'e0f8d3979da91a38af9caffecebd923e9b9e8ce9bc60264e1a9574a4a08534db', 'd24297e1b4fc97151dc3ca26d16fdc808a794a68'), ('slice-oracle/selftest.sml', 'dc0e8c9f78a4c9d668b12a3839ab99d5582d3d5a4d8f547795938b7d40c30dbf', 'da128f921fd1984e730cded1c2ae8b82ea46f756'), ('witness-oracle/Holmakefile', '4bf046f87ed82c46aecbb01a98ca2944f332e5849bff5912a5fea9c4906f7e51', '0f7194ded4d4dd43c7aa6a0f79f603007444f8e0'), ('witness-oracle/WitnessGate.sml', 'f70628db296ab6f59de5ef9bc13020e7c6a03ff7f6c6adfe08397e2480148c95', 'c82a8c556b94d613fabd1f1f882d09ccbcb8d13a'), ('witness-oracle/hhDeltaContext.sml', '995e29ea54c4f09584c2b3418f2bdcc80b2ec991443ce34a374ae864ba1a83ba', 'f303bd485e2d6b1120329c20fc1d6156a1f2eee3'), ('witness-oracle/selftest.sml', '1bfe5ec48c0a9cd629711a44f106676cda0e7ef93f3fc621d8d4fd4f69683420', '9d1a4a1b54c58678a3d20c53f5baee5f8e7c07bd')]
STATUSES = [' M', ' M', ' M', ' M', ' M', ' M', ' M', '??', '??', '??', '??', '??', '??', '??']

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
        paths=['src/holyhammer/'+name for name,_,_ in DATA]
        identities=git('rev-parse','--show-toplevel','--git-dir','--git-common-dir','--git-path','index').decode().splitlines()
        expected=[str(W),'/home/lukasz/work/HOL/repo/.git/worktrees/task17-slice-worktree',
                  '/home/lukasz/work/HOL/repo/.git',str(INDEX)]
        if identities != expected or W.resolve()!=W or git('rev-parse','HEAD').strip()!=BASE or git('symbolic-ref','HEAD').strip()!=b'refs/heads/task17-slice-repair': raise RuntimeError('repository identity drift')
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
        if (hashbytes(INDEX.read_bytes())!=INDEX_HASH or stat.S_IMODE(INDEX.stat().st_mode)!=0o664 or Path(str(INDEX)+'.lock').exists() or git('rev-parse','HEAD').strip()!=BASE or git('symbolic-ref','HEAD').strip()!=b'refs/heads/task17-slice-repair' or git('status','--porcelain=v1','-z','--untracked-files=all')!=status): raise RuntimeError('state drift immediately before staging')
        git('add','--',*paths)
        staged=git('diff','--cached','--name-only','-z','--no-renames').split(b'\0')[:-1]
        if set(staged)!={os.fsencode(x) for x in paths} or len(staged)!=len(paths): raise RuntimeError('staged set mismatch')
        stage_rows=git('ls-files','--stage','-z','--',*paths).split(b'\0')[:-1]
        lookup={row.split(b'\t',1)[1]:row.split(b'\t',1)[0].split(b' ') for row in stage_rows}
        for (_,sha,oid),path in zip(DATA,paths):
            if lookup[os.fsencode(path)]!=[b'100644',oid.encode(),b'0'] or hashbytes(git('cat-file','blob',oid))!=sha or hashbytes((W/path).read_bytes())!=sha: raise RuntimeError('staged blob mismatch '+path)
        if git('diff','--name-only','-z') or git('ls-files','--others','--exclude-standard','-z') or git('rev-parse','HEAD').strip()!=BASE or git('symbolic-ref','HEAD').strip()!=b'refs/heads/task17-slice-repair': raise RuntimeError('state drift before commit')
        write('staged.patch',git('diff','--cached','--binary','--full-index','--no-ext-diff','--no-textconv'))
        write('staged-entries',b'\0'.join(stage_rows)+b'\0')
        final_staged=git('ls-files','--stage','-z','--',*paths).split(b'\0')[:-1]
        final_paths=git('diff','--cached','--name-only','-z','--no-renames').split(b'\0')[:-1]
        if (final_staged!=stage_rows or len(final_paths)!=len(paths) or set(final_paths)!={os.fsencode(x) for x in paths} or git('diff','--name-only','-z') or git('ls-files','--others','--exclude-standard','-z') or git('rev-parse','HEAD').strip()!=BASE or git('symbolic-ref','HEAD').strip()!=b'refs/heads/task17-slice-repair'): raise RuntimeError('state drift immediately before commit')
        git('commit','-m','WIP preservation: checkpoint slice source')
        head=git('rev-parse','HEAD').strip()
        if git('rev-parse','HEAD^').strip()!=BASE or git('symbolic-ref','HEAD').strip()!=b'refs/heads/task17-slice-repair': raise RuntimeError('commit parent or branch mismatch')
        changed=git('diff-tree','--no-commit-id','--name-status','-r','-z','HEAD^','HEAD').split(b'\0')[:-1]
        if len(changed)!=len(paths)*2 or {changed[i+1] for i in range(0,len(changed),2)}!={os.fsencode(x) for x in paths} or {changed[i+1]:changed[i] for i in range(0,len(changed),2)}!={os.fsencode(path):(b'M' if kind==' M' else b'A') for kind,path in zip(STATUSES,paths)}: raise RuntimeError('committed changes mismatch')
        for (_,sha,oid),path in zip(DATA,paths):
            tree=git('ls-tree','HEAD','--',path).strip().split(b'\t',1)[0].split(b' ')
            if tree!=[b'100644',b'blob',oid.encode()] or hashbytes((W/path).read_bytes())!=sha or stat.S_IMODE((W/path).lstat().st_mode)!=0o664: raise RuntimeError('postcommit mismatch '+path)
        if git('status','--porcelain=v1','-z','--untracked-files=all'): raise RuntimeError('postcommit dirty')
        write('complete.json',json.dumps({'commit':head.decode(),'parent':BASE.decode(),'paths':paths}).encode())
        print('COMMIT',head.decode())
    except BaseException as exc:
        try: write('FAILED.txt',repr(exc).encode())
        except BaseException: pass
        raise

if __name__=='__main__': main()
