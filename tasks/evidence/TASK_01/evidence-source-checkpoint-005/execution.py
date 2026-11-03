#!/usr/bin/env python3
"""Narrow nested-repository evidence checkpoint; review before executing."""
import hashlib
import json
import os
from pathlib import Path
import re
import stat
import subprocess

W = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files')
R = W/'tasks/evidence/TASK_01/evidence-source-checkpoint-005'
INDEX = W/'.git/index'
MANIFEST = Path('/tmp/task01-evidence-checkpoint-manifest.json')
MANIFEST_SHA = '58cf08c6f90ff50e892cd21cce5b6bf2520da7b36984b5ce1d078b0a402ca37d'
INDEX_SHA = 'eed12a0f9c52c3990c62e685d10497440c9a85a82485826234293b40e8190642'
DIFF_SHA = 'a8ad8742471aede41379b23659a5474c686a9a86b9f092bb7ed8e7adb5edff7f'
STATUS_SHA = '05ddab6542cace38429c3acb9078e66f4d08eaf49111eb6e99c2e6bae4613e5a'
BASE = b'bb6ef430794261d4959424d2d1a96a128bb225a4'
BRANCH = b'refs/heads/task24-v11-closure'
ENV = {'PATH':'/usr/bin:/bin','HOME':'/tmp','LC_ALL':'C',
       'GIT_CONFIG_NOSYSTEM':'1','GIT_CONFIG_GLOBAL':'/dev/null',
       'GIT_OPTIONAL_LOCKS':'0','GIT_AUTHOR_NAME':'Lukasz Czajka',
       'GIT_AUTHOR_EMAIL':'lukasz.c@sequent.inc',
       'GIT_COMMITTER_NAME':'Lukasz Czajka',
       'GIT_COMMITTER_EMAIL':'lukasz.c@sequent.inc'}
DIRS = ['indexed-source-checkpoint-001','slice-source-checkpoint-001',
        'slice-source-checkpoint-004','certificate-source-checkpoint-001',
        'freshness-source-checkpoint-001','nb-source-checkpoint-001',
        'operations-source-checkpoint-001','bounded-branch-attach-001',
        'bounded-source-checkpoint-001']
DOCS = ['tasks/handoffs/TASK_01.md','tasks/evidence/TASK_01/CURRENT_REAUDIT.md',
        'tasks/evidence/TASK_01/RECOVERY_CANDIDATES.md']

def sha(data): return hashlib.sha256(data).hexdigest()

def write(name,data):
    with (R/name).open('xb') as f:
        f.write(data);f.flush();os.fsync(f.fileno())

def git(*args, data=None, ok=(0,), literal=True):
    cmd=['git','-C',str(W)]+(['--literal-pathspecs'] if literal else [])+['-c','core.hooksPath=/dev/null',
         '-c','core.fsmonitor=false','-c','core.autocrlf=false',
         '-c','commit.gpgsign=false',*args]
    p=subprocess.run(cmd,input=data,stdout=subprocess.PIPE,stderr=subprocess.PIPE,timeout=60)
    with (R/'commands.jsonl').open('ab') as f:
        f.write((json.dumps({'args':cmd,'exit':p.returncode,
                  'stdout_sha256':sha(p.stdout),'stderr_sha256':sha(p.stderr)})+'\n').encode())
        f.flush();os.fsync(f.fileno())
    if p.returncode not in ok:raise RuntimeError('Git command failed: '+repr(cmd)+' '+repr(p.stderr))
    return p.stdout

def unrelated():
    return git('diff','--binary','--full-index','--no-ext-diff','--no-textconv')

def check_files(items):
    expected={x['path'] for x in items}
    if len(items)!=135 or len(expected)!=135:raise RuntimeError('manifest path count')
    found=set(DOCS)
    expected_dirs=set()
    roots=[W/'tasks/evidence/TASK_01'/directory for directory in DIRS]
    for root in roots:
        rel=str(root.relative_to(W)); expected_dirs.add(rel)
        for item in expected:
            candidate=Path(item)
            for parent in candidate.parents:
                text=str(parent)
                if text.startswith(rel+'/'):expected_dirs.add(text)
    found_dirs=set()
    for root in roots:
        root_info=root.lstat()
        if not stat.S_ISDIR(root_info.st_mode):raise RuntimeError('invalid evidence root')
        stack=[root]
        while stack:
            directory=stack.pop();found_dirs.add(str(directory.relative_to(W)))
            with os.scandir(directory) as stream:
                for entry in stream:
                    info=entry.stat(follow_symlinks=False);p=Path(entry.path)
                    if stat.S_ISDIR(info.st_mode):stack.append(p)
                    elif stat.S_ISREG(info.st_mode):found.add(str(p.relative_to(W)))
                    else:raise RuntimeError('nonregular evidence path')
    if found_dirs!=expected_dirs:raise RuntimeError('scoped directory population drift')
    if found!=expected:raise RuntimeError('scoped file population drift')
    for item in items:
        path=item['path'];parts=Path(path).parts
        if not parts or any(x in ('','.','..','.git') for x in parts) or path.startswith('/'):
            raise RuntimeError('unsafe path')
        p=W/path;info=p.lstat();data=p.read_bytes()
        if (not stat.S_ISREG(info.st_mode) or stat.S_IMODE(info.st_mode)!=0o664 or
            len(data)!=item['size'] or sha(data)!=item['sha256']):raise RuntimeError('file drift: '+path)

def verify_identities(author,committer):
    prefix=b'Lukasz Czajka <lukasz.c@sequent.inc> '
    if not author.startswith(prefix) or not committer.startswith(prefix): raise RuntimeError('Git author/committer identity drift')

def main():
    if dict(os.environ)!=ENV:raise RuntimeError('unexpected execution environment')
    R.mkdir()
    try:
        write('execution.py',Path(__file__).read_bytes());write('environment.json',json.dumps(ENV,sort_keys=True).encode())
        raw=MANIFEST.read_bytes()
        if sha(raw)!=MANIFEST_SHA:raise RuntimeError('manifest drift')
        write('manifest.json',raw);m=json.loads(raw);items=m['files'];paths=[x['path'] for x in items]
        if m['count']!=135 or m['total_bytes']!=15059896 or any(not p.startswith('tasks/') for p in paths):raise RuntimeError('manifest count/size/path')
        ids=git('rev-parse','--path-format=absolute','--show-toplevel','--git-dir','--git-common-dir','--git-path','index').decode().splitlines()
        if ids!=[str(W),str(W/'.git'),str(W/'.git'),str(INDEX)] or W.resolve()!=W:raise RuntimeError('repository identity')
        if git('rev-parse','HEAD').strip()!=BASE or git('symbolic-ref','HEAD').strip()!=BRANCH:raise RuntimeError('head/ref drift')
        old=INDEX.read_bytes()
        if sha(old)!=INDEX_SHA or stat.S_IMODE(INDEX.stat().st_mode)!=0o664 or Path(str(INDEX)+'.lock').exists():raise RuntimeError('index drift')
        entries=git('ls-files','--stage','-z').split(b'\0')[:-1]
        if len(entries)!=743 or any(x.split(b'\t',1)[0].split()[2]!=b'0' for x in entries):raise RuntimeError('index stages')
        flags=re.findall(rb'\tflags: ([0-9a-fA-F]+)\n',git('ls-files','--debug','-z'))
        if len(flags)!=743 or any(int(x,16) for x in flags):raise RuntimeError('index flags')
        if git('diff','--cached','--name-only','-z') or git('ls-files','-z','--',*paths):raise RuntimeError('staged or already tracked scoped files')
        diff=unrelated();status=git('status','--porcelain=v1','-z','--untracked-files=no')
        if sha(diff)!=DIFF_SHA or sha(status)!=STATUS_SHA:raise RuntimeError('unrelated tracked changes drift')
        check_files(items)
        attrs=git('check-attr','-z','filter','text','eol','ident','working-tree-encoding','--',*paths).split(b'\0')[:-1]
        if len(attrs)!=len(paths)*15 or any(attrs[i]!=b'unspecified' for i in range(2,len(attrs),3)):raise RuntimeError('attribute drift')
        if git('config','--get-regexp',r'^filter\.',ok=(0,1)):raise RuntimeError('filter config')
        rawpaths=b''.join(os.fsencode(p)+b'\0' for p in paths)
        if git('check-ignore','-z','--stdin',data=rawpaths,ok=(0,1),literal=False):raise RuntimeError('ignored scoped path')
        write('index-before',old);os.chmod(R/'index-before',0o664)
        if sha((R/'index-before').read_bytes())!=INDEX_SHA or stat.S_IMODE((R/'index-before').stat().st_mode)!=0o664:raise RuntimeError('backup verification')
        write('unrelated-diff-before.patch',diff);write('tracked-status-before',status)
        write('index-entries-before',b'\0'.join(entries)+b'\0');write('paths.nul',rawpaths)
        write('git-version',git('--version'))
        author=git('var','GIT_AUTHOR_IDENT');committer=git('var','GIT_COMMITTER_IDENT')
        verify_identities(author,committer);write('author',author);write('committer',committer)
        if (sha(INDEX.read_bytes())!=INDEX_SHA or stat.S_IMODE(INDEX.stat().st_mode)!=0o664 or
            Path(str(INDEX)+'.lock').exists() or git('rev-parse','HEAD').strip()!=BASE or
            git('symbolic-ref','HEAD').strip()!=BRANCH or unrelated()!=diff or
            git('status','--porcelain=v1','-z','--untracked-files=no')!=status):raise RuntimeError('pre-add drift')
        check_files(items)
        git('add','--pathspec-from-file='+str(R/'paths.nul'),'--pathspec-file-nul')
        staged=git('diff','--cached','--name-only','-z','--no-renames').split(b'\0')[:-1]
        if len(staged)!=len(paths) or set(staged)!={os.fsencode(p) for p in paths}:raise RuntimeError('staged path set')
        rows=git('ls-files','--stage','-z','--',*paths).split(b'\0')[:-1]
        lookup={x.split(b'\t',1)[1]:x.split(b'\t',1)[0].split() for x in rows}
        for item in items:
            p=item['path'];oid=item['git_blob_sha1']
            if lookup[os.fsencode(p)]!=[b'100644',oid.encode(),b'0'] or sha(git('cat-file','blob',oid))!=item['sha256']:raise RuntimeError('staged blob: '+p)
        if unrelated()!=diff:raise RuntimeError('unrelated diff changed')
        check_files(items)
        write('staged.patch',git('diff','--cached','--binary','--full-index','--no-ext-diff','--no-textconv'))
        write('staged-entries',b'\0'.join(rows)+b'\0')
        final_rows=git('ls-files','--stage','-z','--',*paths).split(b'\0')[:-1]
        final_paths=git('diff','--cached','--name-only','-z','--no-renames').split(b'\0')[:-1]
        if (final_rows!=rows or len(final_paths)!=len(paths) or set(final_paths)!={os.fsencode(p) for p in paths} or
            unrelated()!=diff or git('rev-parse','HEAD').strip()!=BASE or git('symbolic-ref','HEAD').strip()!=BRANCH):raise RuntimeError('precommit drift')
        check_files(items)
        git('commit','-m','WIP preservation: retain TASK01 checkpoint evidence')
        head=git('rev-parse','HEAD').strip()
        changed=git('diff-tree','--no-commit-id','--name-status','-r','-z','HEAD^','HEAD').split(b'\0')[:-1]
        if (git('rev-parse','HEAD^').strip()!=BASE or git('symbolic-ref','HEAD').strip()!=BRANCH or
            len(changed)!=len(paths)*2 or any(changed[i]!=b'A' for i in range(0,len(changed),2)) or
            {changed[i+1] for i in range(0,len(changed),2)}!={os.fsencode(p) for p in paths}):raise RuntimeError('commit identity/path set')
        for item in items:
            tree=git('ls-tree','HEAD','--',item['path']).strip().split(b'\t',1)[0].split()
            if tree!=[b'100644',b'blob',item['git_blob_sha1'].encode()]:raise RuntimeError('committed blob/mode')
        check_files(items)
        if unrelated()!=diff or git('status','--porcelain=v1','-z','--untracked-files=no')!=status:raise RuntimeError('unrelated tracked state changed')
        write('complete.json',json.dumps({'commit':head.decode(),'parent':BASE.decode(),'paths':paths}).encode())
        print('COMMIT',head.decode())
    except BaseException as e:
        try:write('FAILED.txt',repr(e).encode())
        except BaseException:pass
        raise

if __name__=='__main__':main()
