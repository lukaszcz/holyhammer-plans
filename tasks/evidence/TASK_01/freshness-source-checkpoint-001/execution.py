#!/usr/bin/env python3
import hashlib
import json
import os
from pathlib import Path
import stat
import subprocess
import sys

W = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task25-freshness-worktree')
R = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_01/freshness-source-checkpoint-001')
BASE = b'003065a55e249324f1242a52619dfbb8cf31ee66'
INDEX = Path('/home/lukasz/work/HOL/repo/.git/worktrees/task25-freshness-worktree/index')
INDEX_HASH = 'b8a8ea7e994510f3afc8794f40e7a7bee2cc3eb1c332d1cb8d36134fd5982525'
DATA = [('src/holyhammer/hhMePo.sig', '15876ece8ef474cfa030884aa45b82ade4276a064e8e9d5e1ff2d7ac1bb536c1', '7769617898cd8b085daaf24f754d4e8460797921'), ('src/holyhammer/hhMePo.sml', 'a368cb806189fe79ba7da5b5f6b77ed306c4c8f7626c731828e2f6f8dac5f389', '064b9b76784341ff59ef5c1ce07a38d60095e568'), ('src/holyhammer/hhMePoData.sig', 'f68b959cbe2369df94cfd685cda4fc3ef62a27ac7f009b2c043072817d156711', '17c491626a79b34cbc871c9f200b7943ebf55480'), ('src/holyhammer/hhMePoData.sml', 'eddf798e8a4e95cafa859ed9c02be7e6fa18638ec702aaf2c64924faf3b86f93', '9b5ba59f19b4a09b03b8ba0f65bbd119ee733384'), ('src/holyhammer/hhMePoSelftest.sml', 'f24efa78a5d316357af37589732ed222d79c57dd0b7f5b8fed510025731f0d0a', '269dc6713176658fd02f01b04c1a4ca682f3d395'), ('src/holyhammer/hhMeshData.sig', 'b0cd00510ca27743664c0edc81d8234bd4566205d179fd6f8293ac4e4a4adda2', '0c5d0cf1e1ee1c3d50d42ea4e879f02d49cd7b88'), ('src/holyhammer/hhMeshData.sml', '3522999f20495abd7dd127b4c96384580b6b0a27fe028f2a2657c2fcb38ae0c9', '814e52172b5a3f6a5488d3bfc4a9151d0ad6a1d3'), ('src/holyhammer/hhSelection.sig', 'b181a5184838133de5471708d8786fe7093722453d4e9555bebe893c2919b554', '95b7a4cb86b0a83ee3af6c9fa9b58920e32c128b'), ('src/holyhammer/hhSelection.sml', 'f495a182fa581cbc7aeb00e5baf98144a3dc58162547dfa339519398e6dfe61d', '390084db0954b4ef346559acda93d931f3a61837'), ('src/holyhammer/hhSelectionSelftest.sml', 'cd46d6cdea5b8a8eb542a9be21684161a3ff5b6f6d8cd6a906062b6beda8521a', '17080eab81783964d18df8e14dca2cf5cb157fd3'), ('src/holyhammer/holyHammer.sml', 'd0a3b746a55e640f3ca6a3a708080e726a12aecb9db23d10ececbc4ffabb620c', '40cdeeab86dad56ef6ceac0a88e0c6037224c072'), ('REPAIR_DESIGN.md', 'c8e5aed68cb3c66c6202667f160bc889670448438c1e5d6d153f7175e8a46421', 'e2a01cc32ec3ad1953f6035dc50acc0c42df0ae5')]
STATUSES = [' M', ' M', ' M', ' M', ' M', ' M', ' M', ' M', ' M', ' M', ' M', '??']
MODES = {'src/holyhammer/hhMePo.sig': 436, 'src/holyhammer/hhMePo.sml': 436, 'src/holyhammer/hhMePoData.sig': 436, 'src/holyhammer/hhMePoData.sml': 436, 'src/holyhammer/hhMePoSelftest.sml': 436, 'src/holyhammer/hhMeshData.sig': 436, 'src/holyhammer/hhMeshData.sml': 436, 'src/holyhammer/hhSelection.sig': 436, 'src/holyhammer/hhSelection.sml': 436, 'src/holyhammer/hhSelectionSelftest.sml': 436, 'src/holyhammer/holyHammer.sml': 436, 'REPAIR_DESIGN.md': 436}
EXPECTED_ATTRS = b'src/holyhammer/hhMePo.sig\x00filter\x00unspecified\x00src/holyhammer/hhMePo.sig\x00text\x00unspecified\x00src/holyhammer/hhMePo.sig\x00eol\x00unspecified\x00src/holyhammer/hhMePo.sig\x00ident\x00unspecified\x00src/holyhammer/hhMePo.sig\x00working-tree-encoding\x00unspecified\x00src/holyhammer/hhMePo.sml\x00filter\x00unspecified\x00src/holyhammer/hhMePo.sml\x00text\x00unspecified\x00src/holyhammer/hhMePo.sml\x00eol\x00unspecified\x00src/holyhammer/hhMePo.sml\x00ident\x00unspecified\x00src/holyhammer/hhMePo.sml\x00working-tree-encoding\x00unspecified\x00src/holyhammer/hhMePoData.sig\x00filter\x00unspecified\x00src/holyhammer/hhMePoData.sig\x00text\x00unspecified\x00src/holyhammer/hhMePoData.sig\x00eol\x00unspecified\x00src/holyhammer/hhMePoData.sig\x00ident\x00unspecified\x00src/holyhammer/hhMePoData.sig\x00working-tree-encoding\x00unspecified\x00src/holyhammer/hhMePoData.sml\x00filter\x00unspecified\x00src/holyhammer/hhMePoData.sml\x00text\x00unspecified\x00src/holyhammer/hhMePoData.sml\x00eol\x00unspecified\x00src/holyhammer/hhMePoData.sml\x00ident\x00unspecified\x00src/holyhammer/hhMePoData.sml\x00working-tree-encoding\x00unspecified\x00src/holyhammer/hhMePoSelftest.sml\x00filter\x00unspecified\x00src/holyhammer/hhMePoSelftest.sml\x00text\x00unspecified\x00src/holyhammer/hhMePoSelftest.sml\x00eol\x00unspecified\x00src/holyhammer/hhMePoSelftest.sml\x00ident\x00unspecified\x00src/holyhammer/hhMePoSelftest.sml\x00working-tree-encoding\x00unspecified\x00src/holyhammer/hhMeshData.sig\x00filter\x00unspecified\x00src/holyhammer/hhMeshData.sig\x00text\x00unspecified\x00src/holyhammer/hhMeshData.sig\x00eol\x00unspecified\x00src/holyhammer/hhMeshData.sig\x00ident\x00unspecified\x00src/holyhammer/hhMeshData.sig\x00working-tree-encoding\x00unspecified\x00src/holyhammer/hhMeshData.sml\x00filter\x00unspecified\x00src/holyhammer/hhMeshData.sml\x00text\x00unspecified\x00src/holyhammer/hhMeshData.sml\x00eol\x00unspecified\x00src/holyhammer/hhMeshData.sml\x00ident\x00unspecified\x00src/holyhammer/hhMeshData.sml\x00working-tree-encoding\x00unspecified\x00src/holyhammer/hhSelection.sig\x00filter\x00unspecified\x00src/holyhammer/hhSelection.sig\x00text\x00unspecified\x00src/holyhammer/hhSelection.sig\x00eol\x00unspecified\x00src/holyhammer/hhSelection.sig\x00ident\x00unspecified\x00src/holyhammer/hhSelection.sig\x00working-tree-encoding\x00unspecified\x00src/holyhammer/hhSelection.sml\x00filter\x00unspecified\x00src/holyhammer/hhSelection.sml\x00text\x00unspecified\x00src/holyhammer/hhSelection.sml\x00eol\x00unspecified\x00src/holyhammer/hhSelection.sml\x00ident\x00unspecified\x00src/holyhammer/hhSelection.sml\x00working-tree-encoding\x00unspecified\x00src/holyhammer/hhSelectionSelftest.sml\x00filter\x00unspecified\x00src/holyhammer/hhSelectionSelftest.sml\x00text\x00unspecified\x00src/holyhammer/hhSelectionSelftest.sml\x00eol\x00unspecified\x00src/holyhammer/hhSelectionSelftest.sml\x00ident\x00unspecified\x00src/holyhammer/hhSelectionSelftest.sml\x00working-tree-encoding\x00unspecified\x00src/holyhammer/holyHammer.sml\x00filter\x00unspecified\x00src/holyhammer/holyHammer.sml\x00text\x00unspecified\x00src/holyhammer/holyHammer.sml\x00eol\x00unspecified\x00src/holyhammer/holyHammer.sml\x00ident\x00unspecified\x00src/holyhammer/holyHammer.sml\x00working-tree-encoding\x00unspecified\x00REPAIR_DESIGN.md\x00filter\x00unspecified\x00REPAIR_DESIGN.md\x00text\x00set\x00REPAIR_DESIGN.md\x00eol\x00unspecified\x00REPAIR_DESIGN.md\x00ident\x00unspecified\x00REPAIR_DESIGN.md\x00working-tree-encoding\x00unspecified\x00'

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
        expected=[str(W),'/home/lukasz/work/HOL/repo/.git/worktrees/task25-freshness-worktree',
                  '/home/lukasz/work/HOL/repo/.git',str(INDEX)]
        if identities != expected or W.resolve()!=W or git('rev-parse','HEAD').strip()!=BASE or git('symbolic-ref','HEAD').strip()!=b'refs/heads/task25-freshness-repair': raise RuntimeError('repository identity drift')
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
        if (hashbytes(INDEX.read_bytes())!=INDEX_HASH or stat.S_IMODE(INDEX.stat().st_mode)!=0o664 or Path(str(INDEX)+'.lock').exists() or git('rev-parse','HEAD').strip()!=BASE or git('symbolic-ref','HEAD').strip()!=b'refs/heads/task25-freshness-repair' or git('status','--porcelain=v1','-z','--untracked-files=all')!=status): raise RuntimeError('state drift immediately before staging')
        git('add','--',*paths)
        staged=git('diff','--cached','--name-only','-z','--no-renames').split(b'\0')[:-1]
        if set(staged)!={os.fsencode(x) for x in paths} or len(staged)!=len(paths): raise RuntimeError('staged set mismatch')
        stage_rows=git('ls-files','--stage','-z','--',*paths).split(b'\0')[:-1]
        lookup={row.split(b'\t',1)[1]:row.split(b'\t',1)[0].split(b' ') for row in stage_rows}
        for (_,sha,oid),path in zip(DATA,paths):
            if lookup[os.fsencode(path)]!=[(b'100755' if MODES[path]&0o111 else b'100644'),oid.encode(),b'0'] or hashbytes(git('cat-file','blob',oid))!=sha or hashbytes((W/path).read_bytes())!=sha: raise RuntimeError('staged blob mismatch '+path)
        if git('diff','--name-only','-z') or git('ls-files','--others','--exclude-standard','-z') or git('rev-parse','HEAD').strip()!=BASE or git('symbolic-ref','HEAD').strip()!=b'refs/heads/task25-freshness-repair': raise RuntimeError('state drift before commit')
        write('staged.patch',git('diff','--cached','--binary','--full-index','--no-ext-diff','--no-textconv'))
        write('staged-entries',b'\0'.join(stage_rows)+b'\0')
        final_staged=git('ls-files','--stage','-z','--',*paths).split(b'\0')[:-1]
        final_paths=git('diff','--cached','--name-only','-z','--no-renames').split(b'\0')[:-1]
        if (final_staged!=stage_rows or len(final_paths)!=len(paths) or set(final_paths)!={os.fsencode(x) for x in paths} or git('diff','--name-only','-z') or git('ls-files','--others','--exclude-standard','-z') or git('rev-parse','HEAD').strip()!=BASE or git('symbolic-ref','HEAD').strip()!=b'refs/heads/task25-freshness-repair'): raise RuntimeError('state drift immediately before commit')
        git('commit','-m','WIP preservation: checkpoint freshness source')
        head=git('rev-parse','HEAD').strip()
        if git('rev-parse','HEAD^').strip()!=BASE or git('symbolic-ref','HEAD').strip()!=b'refs/heads/task25-freshness-repair': raise RuntimeError('commit parent or branch mismatch')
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
