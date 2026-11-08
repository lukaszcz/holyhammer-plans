"""Materialize source only; binding and native work need root's lane grant."""
from pathlib import Path
import hashlib
import json

ROOT = Path('/home/lukasz/work/HOL/worktrees/holyhammer')
A = ROOT / '.agent-files/task18-lifecycle'
P1 = A / '.agent-files/task18-paired-runtime-plan-001'
OUT = A / '.agent-files/task18-candidate-diagnostic-002'

def read(path):
    return json.loads(path.read_text())

def put(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open('x') as stream:
        stream.write(value)

def data(path, value):
    put(path, json.dumps(value, indent=2) + '\n')

OUT.mkdir(exist_ok=False)
shared = f"SHARED=Path({str(P1)!r})\nsys.path.insert(0,str(SHARED/'boundary'))"
runner = (P1 / 'run_phase.py').read_text()
runner = runner.replace("sys.path.insert(0,str(HERE/'boundary'))", shared)
start = runner.index('OUTPUTS=')
end = runner.index('\ndef read(', start)
runner = runner[:start] + '''OUTPUTS={
    'role-state':['roles/current.state'],
    'role-export':['roles/current.exe'],
    'M-diagnostic':[], 'M-verification':[]}
''' + runner[end:]
start = runner.index('def declared_inputs():')
end = runner.index('def verify_completed(', start)
runner = runner[:start] + '''def verify_inputs():
    frozen=read(HERE/'frozen-inputs.json')
    controller.require(digest(HERE/'frozen-inputs.json')==
        read(HERE/'frozen-inputs-seal.json')['sha256'],'input seal drift')
    binding=read(HERE/'runtime-binding.json')
    a=Path(binding['source_root'])
    revision=subprocess.check_output(['git','rev-parse','HEAD'],cwd=a,
                                     text=True).strip()
    status=subprocess.check_output(
        ['git','status','--porcelain','--untracked-files=no'],cwd=a,text=True)
    controller.require(revision==binding['source_revision'] and not status,
                       'final committed source revision/tree drift')
    for path,sha in frozen['files'].items():
        controller.require(digest(path)==sha,'input drift: '+path)

''' + runner[end:]
put(OUT / 'run_phase.py', runner)
verifier = (A / '.agent-files/task18-measurement-runtime-plan-001/verify_m.py').read_text()
verifier = verifier.replace("sys.path.insert(0,str(HERE/'boundary'))", shared)
verifier = verifier.replace("verify_completed(commands,6,in_flight=",
                            "verify_completed(commands,list(commands).index('M-verification'),in_flight=")
verifier = verifier.replace("epoch='current-M-diagnostic'",
                            "epoch='candidate-after-memo-002'")
verifier = verifier.replace("post_seconds=clocks['postload_seconds']",
    "post_seconds=clocks['postload_seconds'],\n        actual_preload_calls=calls,actual_preload_ns=ns")
put(OUT / 'verify_m.py', verifier)
fixed = read(P1 / 'semantic-inputs.json')
fixed['assets'] = {key: value for key, value in fixed['assets'].items()
                   if key in ['oracles/candidate-mesh-M.json',
                              'qualification/states/M.txt']}
for key in ['empty_checkpoint', 'reference_graph']:
    fixed.pop(key)
fixed['scope'] = 'One candidate M diagnostic; integration failed; no acceptance'
data(OUT / 'semantic-inputs.json', fixed)
roles = OUT / 'roles'
put(roles / 'hhCurrentRoles.sml', (P1 / 'roles/hhCurrentRoles.sml').read_text())
put(roles / '.hol/objs/hhCurrentRoles.ui', '')
uo = (P1 / 'roles/.hol/objs/hhCurrentRoles.uo').read_text()
put(roles / '.hol/objs/hhCurrentRoles.uo', uo.replace(str(P1 / 'roles'), str(roles)))
hmf = (P1 / 'roles/Holmakefile').read_text().replace(str(P1 / 'roles'), str(roles))
put(roles / 'Holmakefile', hmf)
put(OUT / 'Holmakefile', hmf)
old_commands = read(P1 / 'commands.json')
commands = {}
for phase in ['role-state', 'role-export', 'M-diagnostic', 'M-verification']:
    command = old_commands[phase]
    command['argv'] = [arg.replace(str(P1 / 'roles'), str(roles))
                       for arg in command['argv']]
    command['cwd'] = str(roles if phase.startswith('role-') else OUT)
    if phase == 'M-diagnostic':
        command['env']['HHREF_EPOCH'] = 'candidate-after-memo-002'
    if phase == 'M-verification':
        command['argv'] = ['/usr/bin/python3', '-B', str(OUT / 'verify_m.py')]
    commands[phase] = command
data(OUT / 'commands.json', commands)
# Reuse only immutable boundary/bridge/M inputs, not P1's old source guard.
old_inputs = read(P1 / 'frozen-inputs.json')['files']
immutable = {path: sha for path, sha in old_inputs.items()
             if path.startswith(str(P1 / 'boundary') + '/') or
             '/task18-next-screen-005/materials/' in path and
             not path.endswith('/states/E.delta')}
for path in [commands['M-diagnostic']['env'][key] for key in
             ['HHREF_PATHS', 'HHREF_THEORIES', 'HHREF_GOALS']]:
    immutable[path] = old_inputs[path]
for item in fixed['assets'].values():
    immutable[item['source']] = item['sha256']
for phase in ['launcher-link', 'zero-state']:
    immutable.update(read(P1 / 'rows' / (phase + '.json'))['images'])
data(OUT / 'immutable-inputs.json', {'files': immutable})
put(OUT / 'bind_runtime.py', '''"""Root-only binding, after final commit and explicit native lane grant.

Usage: python3 -B bind_runtime.py FINAL_REV ROOT_GRANT_RECEIPT RELEASE_RECEIPT
No native child is started. Creates the pre-build seal once; never rebases it.
"""
from pathlib import Path
import hashlib
import json
import subprocess
import sys

HERE=Path(__file__).resolve().parent
A=HERE.parent.parent
MODULES=['holyHammer','hhDeltaIO','hhLearnDelta','hhNBData','hhNB','hhMash']

def sha(path):
    result=hashlib.sha256()
    with Path(path).open('rb') as stream:
        for chunk in iter(lambda:stream.read(1024*1024),b''):
            result.update(chunk)
    return result.hexdigest()

def put(path,value):
    with path.open('x') as stream:
        json.dump(value,stream,indent=2)
        stream.write('\\n')

def git(*args):
    return subprocess.check_output(['git',*args],cwd=A)

def main():
    revision,grant,release=sys.argv[1:]
    assert not (HERE/'runtime-binding.json').exists(), 'already bound'
    assert not (HERE/'rows').exists(), 'started/output rows already present'
    assert git('rev-parse','HEAD').decode().strip()==revision
    assert not git('status','--porcelain','--untracked-files=no')
    assert all(Path(path).is_file() for path in [grant,release])
    immutable=json.loads((HERE/'immutable-inputs.json').read_text())['files']
    for path,expected in immutable.items():
        assert sha(path)==expected, 'immutable input drift: '+path
    files=dict(immutable)
    # Retain the exact actual 24 module files before any role-state build.
    for module in MODULES:
        for suffix in ['sig','sml','ui','uo']:
            parent=A/'src/holyhammer'
            if suffix in ['ui','uo']:
                parent=parent/'.hol/objs'
            path=parent/(module+'.'+suffix)
            content=path.read_bytes()
            if suffix in ['sig','sml']:
                assert content==git('show',revision+':'+str(path.relative_to(A)))
            retained=HERE/'consumed-modules'/path.relative_to(A/'src/holyhammer')
            retained.parent.mkdir(parents=True,exist_ok=True)
            with retained.open('xb') as stream:
                stream.write(content)
            files[str(path)]=sha(path)
            files[str(retained)]=sha(retained)
    binding=dict(source_root=str(A),source_revision=revision,
        status='BOUND AFTER ROOT GRANT; INTEGRATION REMAINS FAILED',
        diagnostic_only=True,root_grant_receipt=str(Path(grant).resolve()),
        release_receipt=str(Path(release).resolve()),modules=MODULES)
    put(HERE/'runtime-binding.json',binding)
    for path in [Path(grant).resolve(),Path(release).resolve()]:
        files[str(path)]=sha(path)
    for path in HERE.rglob('*'):
        if path.is_file():
            files[str(path)]=sha(path)
    put(HERE/'frozen-inputs.json',dict(files=files))
    put(HERE/'frozen-inputs-seal.json',dict(sha256=sha(HERE/'frozen-inputs.json')))
    (HERE/'rows').mkdir()
    print(json.dumps(dict(bound=True,native_started=False,module_files=24,
                         source_revision=revision)))

if __name__=='__main__':
    main()
''')
put(OUT / 'PLAN.txt', '''SOURCE ONLY: four-phase candidate M diagnostic, pending root grant/binding.
Final product commit: root supplies full 9737b3fe32 revision to binder.
Integration remains failed. This diagnostic is not acceptance evidence.

Reuse immutable P1 launcher, zero state, Cursor003 generated outputs, v2 clocks,
279-scope transport/FFI, producer005 M8192 checkpoint and existing oracles.
No launcher, heap-base, qualification, producer, R row or profile rebuild.
The unchanged role source loads A's current HH graph from P1's fresh zero base.
Local role metadata and Holmakefiles preserve approved path resolution.

After root's lane grant, bind_runtime.py FINAL_REV GRANT_RECEIPT RELEASE_RECEIPT
checks clean tracked A, immutable retained inputs and final source git blobs.
It seals/copies all six affected HH modules' .sig/.sml/.ui/.uo before role-state.
Neither this preparation nor binding executes native work. Binding is one-shot;
partial binding must be retained and diagnosed, never silently retried.

Then run each once with python3 -B run_phase.py PHASE:
  role-state
  role-export
  M-diagnostic
  M-verification
The approved controller retains failed started rows; unchanged retries fail.
New role-state must supply its own actual 14-call preload count AND elapsed ns;
no elapsed preload or candidate image is inherited from P1.
Verification checks M8192 full projection, first and 160 individual warm ranks,
279 import/final-count checks, fixed controls, resource bounds and v2 clocks.
Only the final source guard is replaced; old P1 guards are never invoked.
Stable plan paths have no dependency on the preparer's temporary worktree.
''')
print(json.dumps(dict(source_only=True,output=str(OUT),phases=list(commands),
                      immutable_files=len(immutable),native_started=False)))
