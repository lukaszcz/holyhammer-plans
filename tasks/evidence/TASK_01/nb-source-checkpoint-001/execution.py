#!/usr/bin/env python3
import hashlib
import json
import os
from pathlib import Path
import stat
import subprocess
import sys

W = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task25-nb-worktree')
R = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_01/nb-source-checkpoint-001')
BASE = b'003065a55e249324f1242a52619dfbb8cf31ee66'
INDEX = Path('/home/lukasz/work/HOL/repo/.git/worktrees/task25-nb-worktree/index')
INDEX_HASH = '34399386c784a0c593a920fafc66013d4127e73ffc43d549a177d600147520cc'
DATA = [('src/holyhammer/hhDeltaCodecSelftest.sml', '7374f810741e69148801bb26b209c7f828b0eb5dd8b7f93942add3358e7d29d3', 'a5850b56c0a9b81bb369123072314f36fc978cdf'), ('src/holyhammer/hhDeltaContext.sig', '5fca6a932106d1c81b9b5fc7129eaffecbcb90e3e380efb9708db82a7c79f12e', 'e9bbffb5de2cd814486da696eb150582514fd161'), ('src/holyhammer/hhDeltaContext.sml', 'ab120f0a76763d110562a0e5357d60beff420de069c2b7c02156a3c159295e9f', '0e5a6fb3e771d2bac2f13f1df13d4e8c7414e5bb'), ('src/holyhammer/hhLearnDelta.sig', 'bace179016a439af42ece7a735aaf5e4ebbc91804b3b7d3e5d83214e9e8954f0', 'f334b26f906b1b2033a2d0871e7305e4bfa59418'), ('src/holyhammer/hhLearnDelta.sml', 'c94f342482eec0692a6a0348c3ecc81d0cb34a2ebb27694624e54cecfdb38967', '744ab2cf3179c484406cc30f8cdad344321ae827'), ('src/holyhammer/hhLearnDeltaIdentitySelftest.sml', '68f19b001454e02fcfe6e2c2a1e379d5500b054e52ebc8c9e30ab1066af5aa64', 'be24e3316275f370bd61c8bf7add3194f6a5ec59'), ('src/holyhammer/hhNBData.sml', '0ac91afa00e7a71df086a9fef6e9b85bd7d865d74fb47df21fbbf1c12cb46b63', '92b3fe2a2d269a3d3ae613ccc635a2b14f970cb6'), ('src/holyhammer/hhNBPublicSelftest.sml', 'a0d14b439db6b2ee38ecaf92f2338f47c40de23e1c6b97d2ee303a325ea7dac8', '3d84738b71b59ff416d75c27e8f2e9d6a5adf7ed'), ('src/holyhammer/holyHammer.sml', 'd87998e116f4fc05655260c8167fe654adfbc05195970596b6f6c5c340f4f4cc', '697cd2c440b1f96741c642d8f196c48404cdc117')]
STATUSES = [' M', ' M', ' M', ' M', ' M', ' M', ' M', ' M', ' M']
MODES = {'src/holyhammer/hhDeltaCodecSelftest.sml': 436, 'src/holyhammer/hhDeltaContext.sig': 436, 'src/holyhammer/hhDeltaContext.sml': 436, 'src/holyhammer/hhLearnDelta.sig': 436, 'src/holyhammer/hhLearnDelta.sml': 436, 'src/holyhammer/hhLearnDeltaIdentitySelftest.sml': 436, 'src/holyhammer/hhNBData.sml': 436, 'src/holyhammer/hhNBPublicSelftest.sml': 436, 'src/holyhammer/holyHammer.sml': 436}
EXPECTED_ATTRS = b'src/holyhammer/hhDeltaCodecSelftest.sml\x00filter\x00unspecified\x00src/holyhammer/hhDeltaCodecSelftest.sml\x00text\x00unspecified\x00src/holyhammer/hhDeltaCodecSelftest.sml\x00eol\x00unspecified\x00src/holyhammer/hhDeltaCodecSelftest.sml\x00ident\x00unspecified\x00src/holyhammer/hhDeltaCodecSelftest.sml\x00working-tree-encoding\x00unspecified\x00src/holyhammer/hhDeltaContext.sig\x00filter\x00unspecified\x00src/holyhammer/hhDeltaContext.sig\x00text\x00unspecified\x00src/holyhammer/hhDeltaContext.sig\x00eol\x00unspecified\x00src/holyhammer/hhDeltaContext.sig\x00ident\x00unspecified\x00src/holyhammer/hhDeltaContext.sig\x00working-tree-encoding\x00unspecified\x00src/holyhammer/hhDeltaContext.sml\x00filter\x00unspecified\x00src/holyhammer/hhDeltaContext.sml\x00text\x00unspecified\x00src/holyhammer/hhDeltaContext.sml\x00eol\x00unspecified\x00src/holyhammer/hhDeltaContext.sml\x00ident\x00unspecified\x00src/holyhammer/hhDeltaContext.sml\x00working-tree-encoding\x00unspecified\x00src/holyhammer/hhLearnDelta.sig\x00filter\x00unspecified\x00src/holyhammer/hhLearnDelta.sig\x00text\x00unspecified\x00src/holyhammer/hhLearnDelta.sig\x00eol\x00unspecified\x00src/holyhammer/hhLearnDelta.sig\x00ident\x00unspecified\x00src/holyhammer/hhLearnDelta.sig\x00working-tree-encoding\x00unspecified\x00src/holyhammer/hhLearnDelta.sml\x00filter\x00unspecified\x00src/holyhammer/hhLearnDelta.sml\x00text\x00unspecified\x00src/holyhammer/hhLearnDelta.sml\x00eol\x00unspecified\x00src/holyhammer/hhLearnDelta.sml\x00ident\x00unspecified\x00src/holyhammer/hhLearnDelta.sml\x00working-tree-encoding\x00unspecified\x00src/holyhammer/hhLearnDeltaIdentitySelftest.sml\x00filter\x00unspecified\x00src/holyhammer/hhLearnDeltaIdentitySelftest.sml\x00text\x00unspecified\x00src/holyhammer/hhLearnDeltaIdentitySelftest.sml\x00eol\x00unspecified\x00src/holyhammer/hhLearnDeltaIdentitySelftest.sml\x00ident\x00unspecified\x00src/holyhammer/hhLearnDeltaIdentitySelftest.sml\x00working-tree-encoding\x00unspecified\x00src/holyhammer/hhNBData.sml\x00filter\x00unspecified\x00src/holyhammer/hhNBData.sml\x00text\x00unspecified\x00src/holyhammer/hhNBData.sml\x00eol\x00unspecified\x00src/holyhammer/hhNBData.sml\x00ident\x00unspecified\x00src/holyhammer/hhNBData.sml\x00working-tree-encoding\x00unspecified\x00src/holyhammer/hhNBPublicSelftest.sml\x00filter\x00unspecified\x00src/holyhammer/hhNBPublicSelftest.sml\x00text\x00unspecified\x00src/holyhammer/hhNBPublicSelftest.sml\x00eol\x00unspecified\x00src/holyhammer/hhNBPublicSelftest.sml\x00ident\x00unspecified\x00src/holyhammer/hhNBPublicSelftest.sml\x00working-tree-encoding\x00unspecified\x00src/holyhammer/holyHammer.sml\x00filter\x00unspecified\x00src/holyhammer/holyHammer.sml\x00text\x00unspecified\x00src/holyhammer/holyHammer.sml\x00eol\x00unspecified\x00src/holyhammer/holyHammer.sml\x00ident\x00unspecified\x00src/holyhammer/holyHammer.sml\x00working-tree-encoding\x00unspecified\x00'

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
        expected=[str(W),'/home/lukasz/work/HOL/repo/.git/worktrees/task25-nb-worktree',
                  '/home/lukasz/work/HOL/repo/.git',str(INDEX)]
        if identities != expected or W.resolve()!=W or git('rev-parse','HEAD').strip()!=BASE or git('symbolic-ref','HEAD').strip()!=b'refs/heads/task25-nb-repair': raise RuntimeError('repository identity drift')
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
        if (hashbytes(INDEX.read_bytes())!=INDEX_HASH or stat.S_IMODE(INDEX.stat().st_mode)!=0o664 or Path(str(INDEX)+'.lock').exists() or git('rev-parse','HEAD').strip()!=BASE or git('symbolic-ref','HEAD').strip()!=b'refs/heads/task25-nb-repair' or git('status','--porcelain=v1','-z','--untracked-files=all')!=status): raise RuntimeError('state drift immediately before staging')
        git('add','--',*paths)
        staged=git('diff','--cached','--name-only','-z','--no-renames').split(b'\0')[:-1]
        if set(staged)!={os.fsencode(x) for x in paths} or len(staged)!=len(paths): raise RuntimeError('staged set mismatch')
        stage_rows=git('ls-files','--stage','-z','--',*paths).split(b'\0')[:-1]
        lookup={row.split(b'\t',1)[1]:row.split(b'\t',1)[0].split(b' ') for row in stage_rows}
        for (_,sha,oid),path in zip(DATA,paths):
            if lookup[os.fsencode(path)]!=[(b'100755' if MODES[path]&0o111 else b'100644'),oid.encode(),b'0'] or hashbytes(git('cat-file','blob',oid))!=sha or hashbytes((W/path).read_bytes())!=sha: raise RuntimeError('staged blob mismatch '+path)
        if git('diff','--name-only','-z') or git('ls-files','--others','--exclude-standard','-z') or git('rev-parse','HEAD').strip()!=BASE or git('symbolic-ref','HEAD').strip()!=b'refs/heads/task25-nb-repair': raise RuntimeError('state drift before commit')
        write('staged.patch',git('diff','--cached','--binary','--full-index','--no-ext-diff','--no-textconv'))
        write('staged-entries',b'\0'.join(stage_rows)+b'\0')
        final_staged=git('ls-files','--stage','-z','--',*paths).split(b'\0')[:-1]
        final_paths=git('diff','--cached','--name-only','-z','--no-renames').split(b'\0')[:-1]
        if (final_staged!=stage_rows or len(final_paths)!=len(paths) or set(final_paths)!={os.fsencode(x) for x in paths} or git('diff','--name-only','-z') or git('ls-files','--others','--exclude-standard','-z') or git('rev-parse','HEAD').strip()!=BASE or git('symbolic-ref','HEAD').strip()!=b'refs/heads/task25-nb-repair'): raise RuntimeError('state drift immediately before commit')
        git('commit','-m','WIP preservation: checkpoint nb source')
        head=git('rev-parse','HEAD').strip()
        if git('rev-parse','HEAD^').strip()!=BASE or git('symbolic-ref','HEAD').strip()!=b'refs/heads/task25-nb-repair': raise RuntimeError('commit parent or branch mismatch')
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
