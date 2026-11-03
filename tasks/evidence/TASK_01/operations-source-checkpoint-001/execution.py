#!/usr/bin/env python3
import hashlib
import json
import os
from pathlib import Path
import stat
import subprocess
import sys

W = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task25-operations-worktree')
R = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_01/operations-source-checkpoint-001')
BASE = b'003065a55e249324f1242a52619dfbb8cf31ee66'
INDEX = Path('/home/lukasz/work/HOL/repo/.git/worktrees/task25-operations-worktree/index')
INDEX_HASH = '0532bf32a78c811ab2f3ea2335a0f58a50c4688d666b615c20ea356a3512f997'
DATA = [('task25-operations/Clock.sml', '1644540be8a0d856950c82b548482452251ed797d40a91e7f1bb73ef011e2fa5', '39b74994dc830d5eb48af0bca414875ca400f209'), ('task25-operations/Reference.sml', '8cca7294f95dd3306779779a446d7863bc7ff455c1975ec4eb55ec763aab4a5a', 'bb6b9413735a85cd885d984a48f894677c684337'), ('task25-operations/clock.c', 'a4f6058ded9489652bcee14e23ac4e6a4b4e5544e159c5922b1bbfaf8c6b0f97', '3cb27c025b38b1b8078fda8f38b7fe31b9fb0a99'), ('task25-operations/clock.so', 'e0d475548e3c3b5d39b52f36fd3837c3f9fad632f79d717fbf5f1e6268fe265c', '4eeb973efa4256a149af5edebd3cf264ae5fdd9e'), ('task25-operations/coordinator.py', '2ab2aa1857a6168a1a7e1683c636ce36992b78c158cfa36afeda46b62e229515', 'a302c0bc2babdebcc6013145ee8617b370724390'), ('task25-operations/os_audit.py', 'ea39b083410744e62454c399d285b77f46317ac4d35d10f81d25b5dfbd5bc72a', '321e960689c7d406c5558a250ab5938914984731'), ('task25-operations/reader.sml', '5ce02c45bbf1d09e241029c4d195d0a9432331808dab4d2d198a4e3a5dbd50f8', '2ffd853c8df65367d5b1a1294c76dfbdb77250e8'), ('task25-operations/run.py', '2e0694931ffd70b357b00cf5f6b7af20a0f3ee1a01881e1bee9de243a3027bfa', '4e7b595b9048b01e8d6ee1205ff5eb79a9944235'), ('task25-operations/test_coordinator.py', 'a545fc7631750544bf8f2f78eccd01dca2cd1d9221d9a3e97e459005e835d2c5', '583c8384db13ba4da564c14624a0da1159b37179'), ('task25-operations/test_lock_lifetime.py', 'bca4169d693be7bf17bb84f06181bfeb1d5839277e6d3fb97cd59a8e7213d463', 'a0e082e2136664f48f42a15834a22e3b5a74f0ab'), ('task25-operations/trace_diagnostic.py', 'e7128aa3c14d151b680f72427107c704f2dba5cd2d951a9997c5ed438beebaae', '6e0bdfe897cc91d8e47c7ac19803749e2d11ce47'), ('task25-operations/writer.sml', '24e4784b76f4118dc1e375b8af6ef1e724d4de7fec32a0b2e787d53057c04428', 'ddd12a15fe655e902bff71af6d6f704fe76de13c')]
STATUSES = ['??', '??', '??', '??', '??', '??', '??', '??', '??', '??', '??', '??']
MODES = {'task25-operations/Clock.sml': 436, 'task25-operations/Reference.sml': 436, 'task25-operations/clock.c': 436, 'task25-operations/clock.so': 509, 'task25-operations/coordinator.py': 436, 'task25-operations/os_audit.py': 436, 'task25-operations/reader.sml': 436, 'task25-operations/run.py': 436, 'task25-operations/test_coordinator.py': 436, 'task25-operations/test_lock_lifetime.py': 436, 'task25-operations/trace_diagnostic.py': 436, 'task25-operations/writer.sml': 436}
EXPECTED_ATTRS = b'task25-operations/Clock.sml\x00filter\x00unspecified\x00task25-operations/Clock.sml\x00text\x00unspecified\x00task25-operations/Clock.sml\x00eol\x00unspecified\x00task25-operations/Clock.sml\x00ident\x00unspecified\x00task25-operations/Clock.sml\x00working-tree-encoding\x00unspecified\x00task25-operations/Reference.sml\x00filter\x00unspecified\x00task25-operations/Reference.sml\x00text\x00unspecified\x00task25-operations/Reference.sml\x00eol\x00unspecified\x00task25-operations/Reference.sml\x00ident\x00unspecified\x00task25-operations/Reference.sml\x00working-tree-encoding\x00unspecified\x00task25-operations/clock.c\x00filter\x00unspecified\x00task25-operations/clock.c\x00text\x00unspecified\x00task25-operations/clock.c\x00eol\x00unspecified\x00task25-operations/clock.c\x00ident\x00unspecified\x00task25-operations/clock.c\x00working-tree-encoding\x00unspecified\x00task25-operations/clock.so\x00filter\x00unspecified\x00task25-operations/clock.so\x00text\x00unspecified\x00task25-operations/clock.so\x00eol\x00unspecified\x00task25-operations/clock.so\x00ident\x00unspecified\x00task25-operations/clock.so\x00working-tree-encoding\x00unspecified\x00task25-operations/coordinator.py\x00filter\x00unspecified\x00task25-operations/coordinator.py\x00text\x00unspecified\x00task25-operations/coordinator.py\x00eol\x00unspecified\x00task25-operations/coordinator.py\x00ident\x00unspecified\x00task25-operations/coordinator.py\x00working-tree-encoding\x00unspecified\x00task25-operations/os_audit.py\x00filter\x00unspecified\x00task25-operations/os_audit.py\x00text\x00unspecified\x00task25-operations/os_audit.py\x00eol\x00unspecified\x00task25-operations/os_audit.py\x00ident\x00unspecified\x00task25-operations/os_audit.py\x00working-tree-encoding\x00unspecified\x00task25-operations/reader.sml\x00filter\x00unspecified\x00task25-operations/reader.sml\x00text\x00unspecified\x00task25-operations/reader.sml\x00eol\x00unspecified\x00task25-operations/reader.sml\x00ident\x00unspecified\x00task25-operations/reader.sml\x00working-tree-encoding\x00unspecified\x00task25-operations/run.py\x00filter\x00unspecified\x00task25-operations/run.py\x00text\x00unspecified\x00task25-operations/run.py\x00eol\x00unspecified\x00task25-operations/run.py\x00ident\x00unspecified\x00task25-operations/run.py\x00working-tree-encoding\x00unspecified\x00task25-operations/test_coordinator.py\x00filter\x00unspecified\x00task25-operations/test_coordinator.py\x00text\x00unspecified\x00task25-operations/test_coordinator.py\x00eol\x00unspecified\x00task25-operations/test_coordinator.py\x00ident\x00unspecified\x00task25-operations/test_coordinator.py\x00working-tree-encoding\x00unspecified\x00task25-operations/test_lock_lifetime.py\x00filter\x00unspecified\x00task25-operations/test_lock_lifetime.py\x00text\x00unspecified\x00task25-operations/test_lock_lifetime.py\x00eol\x00unspecified\x00task25-operations/test_lock_lifetime.py\x00ident\x00unspecified\x00task25-operations/test_lock_lifetime.py\x00working-tree-encoding\x00unspecified\x00task25-operations/trace_diagnostic.py\x00filter\x00unspecified\x00task25-operations/trace_diagnostic.py\x00text\x00unspecified\x00task25-operations/trace_diagnostic.py\x00eol\x00unspecified\x00task25-operations/trace_diagnostic.py\x00ident\x00unspecified\x00task25-operations/trace_diagnostic.py\x00working-tree-encoding\x00unspecified\x00task25-operations/writer.sml\x00filter\x00unspecified\x00task25-operations/writer.sml\x00text\x00unspecified\x00task25-operations/writer.sml\x00eol\x00unspecified\x00task25-operations/writer.sml\x00ident\x00unspecified\x00task25-operations/writer.sml\x00working-tree-encoding\x00unspecified\x00'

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
        expected=[str(W),'/home/lukasz/work/HOL/repo/.git/worktrees/task25-operations-worktree',
                  '/home/lukasz/work/HOL/repo/.git',str(INDEX)]
        if identities != expected or W.resolve()!=W or git('rev-parse','HEAD').strip()!=BASE or git('symbolic-ref','HEAD').strip()!=b'refs/heads/task25-operations': raise RuntimeError('repository identity drift')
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
        attrs=git('check-attr','-z','filter','text','eol','ident','working-tree-encoding','--',*paths)
        if attrs!=EXPECTED_ATTRS: raise RuntimeError('attribute drift')
        for (name,sha,_),path in zip(DATA,paths):
            item=W/path; info=item.lstat()
            if not stat.S_ISREG(info.st_mode) or stat.S_IMODE(info.st_mode)!=MODES[path] or hashbytes(item.read_bytes())!=sha: raise RuntimeError('source drift '+path)
        write('index-before',original); os.chmod(R/'index-before',0o664)
        if hashbytes((R/'index-before').read_bytes())!=INDEX_HASH or stat.S_IMODE((R/'index-before').stat().st_mode)!=0o664: raise RuntimeError('index copy verification')
        write('status-before',status); write('index-entries-before',entries)
        write('diff-before.patch',git('diff','--binary','--full-index','--no-ext-diff','--no-textconv'))
        write('git-version',git('--version')); write('author',git('var','GIT_AUTHOR_IDENT'))
        write('started.json',json.dumps({'base':BASE.decode(),'paths':paths,'index_sha256':INDEX_HASH}).encode())
        if (hashbytes(INDEX.read_bytes())!=INDEX_HASH or stat.S_IMODE(INDEX.stat().st_mode)!=0o664 or Path(str(INDEX)+'.lock').exists() or git('rev-parse','HEAD').strip()!=BASE or git('symbolic-ref','HEAD').strip()!=b'refs/heads/task25-operations' or git('status','--porcelain=v1','-z','--untracked-files=all')!=status): raise RuntimeError('state drift immediately before staging')
        git('add','--',*paths)
        staged=git('diff','--cached','--name-only','-z','--no-renames').split(b'\0')[:-1]
        if set(staged)!={os.fsencode(x) for x in paths} or len(staged)!=len(paths): raise RuntimeError('staged set mismatch')
        stage_rows=git('ls-files','--stage','-z','--',*paths).split(b'\0')[:-1]
        lookup={row.split(b'\t',1)[1]:row.split(b'\t',1)[0].split(b' ') for row in stage_rows}
        for (_,sha,oid),path in zip(DATA,paths):
            if lookup[os.fsencode(path)]!=[(b'100755' if MODES[path]&0o111 else b'100644'),oid.encode(),b'0'] or hashbytes(git('cat-file','blob',oid))!=sha or hashbytes((W/path).read_bytes())!=sha: raise RuntimeError('staged blob mismatch '+path)
        if git('diff','--name-only','-z') or git('ls-files','--others','--exclude-standard','-z') or git('rev-parse','HEAD').strip()!=BASE or git('symbolic-ref','HEAD').strip()!=b'refs/heads/task25-operations': raise RuntimeError('state drift before commit')
        write('staged.patch',git('diff','--cached','--binary','--full-index','--no-ext-diff','--no-textconv'))
        write('staged-entries',b'\0'.join(stage_rows)+b'\0')
        final_staged=git('ls-files','--stage','-z','--',*paths).split(b'\0')[:-1]
        final_paths=git('diff','--cached','--name-only','-z','--no-renames').split(b'\0')[:-1]
        if (final_staged!=stage_rows or len(final_paths)!=len(paths) or set(final_paths)!={os.fsencode(x) for x in paths} or git('diff','--name-only','-z') or git('ls-files','--others','--exclude-standard','-z') or git('rev-parse','HEAD').strip()!=BASE or git('symbolic-ref','HEAD').strip()!=b'refs/heads/task25-operations'): raise RuntimeError('state drift immediately before commit')
        git('commit','-m','WIP preservation: checkpoint operations source')
        head=git('rev-parse','HEAD').strip()
        if git('rev-parse','HEAD^').strip()!=BASE or git('symbolic-ref','HEAD').strip()!=b'refs/heads/task25-operations': raise RuntimeError('commit parent or branch mismatch')
        changed=git('diff-tree','--no-commit-id','--name-status','-r','-z','HEAD^','HEAD').split(b'\0')[:-1]
        if len(changed)!=len(paths)*2 or {changed[i+1] for i in range(0,len(changed),2)}!={os.fsencode(x) for x in paths} or {changed[i+1]:changed[i] for i in range(0,len(changed),2)}!={os.fsencode(path):(b'M' if kind==' M' else b'A') for kind,path in zip(STATUSES,paths)}: raise RuntimeError('committed changes mismatch')
        for (_,sha,oid),path in zip(DATA,paths):
            tree=git('ls-tree','HEAD','--',path).strip().split(b'\t',1)[0].split(b' ')
            if tree!=[(b'100755' if MODES[path]&0o111 else b'100644'),b'blob',oid.encode()] or hashbytes((W/path).read_bytes())!=sha or stat.S_IMODE((W/path).lstat().st_mode)!=MODES[path]: raise RuntimeError('postcommit mismatch '+path)
        if git('status','--porcelain=v1','-z','--untracked-files=all'): raise RuntimeError('postcommit dirty')
        write('complete.json',json.dumps({'commit':head.decode(),'parent':BASE.decode(),'paths':paths}).encode())
        print('COMMIT',head.decode())
    except BaseException as exc:
        try: write('FAILED.txt',repr(exc).encode())
        except BaseException: pass
        raise

if __name__=='__main__': main()
