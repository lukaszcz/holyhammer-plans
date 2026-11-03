# TASK_01 audit commands (2026-10-21)

Working directory: `/home/lukasz/dev/HOL/worktrees/holyhammer`.
No HOL executable, worker controller, build, benchmark, preparation command,
or historical runner was invoked. This is a read-only preservation check;
its only output is the small audit receipt `verification.json`.

Initial inspection used `git status --short`, `git worktree list --porcelain`,
`git rev-parse HEAD origin/develop`, and `ps -eo user,pid,ppid,lstart,stat,args
-ww`. The first `ps` invocation used unsupported `--ww` and exited 1; corrected
`-ww` exited 0. PID 1 is bwrap with `--unshare-pid --proc /proc`: this is NOT a
host process census. No absence claim about host workers follows from it.

The following block is the exact consolidated check. It reads the existing
compact report inventory, explicitly pinned files and runtime metadata, not
an unrestricted recursive corpus inventory. Large binaries are streamed only
for their two necessary current consumer identities. Runtime files otherwise
receive existence checks; source/alias checks are bounded to the old cohort.
It does not execute the old cohort verifier or replay a journal.

```python
import collections
import datetime
import hashlib
import json
import os
from pathlib import Path
import pwd
import subprocess

root = Path('/home/lukasz/dev/HOL/worktrees/holyhammer')
cp_path = root / '.agent-files/tasks_phase_4/REASSESSMENT_CHECKPOINT.json'
cp = json.loads(cp_path.read_text())
archive = Path(cp['archive'])
e32 = Path('/tmp/holyhammer-task32-evidence-20261016')
w30 = Path('/tmp/holyhammer-task30-streaming-preparation-20261014')
r30 = w30 / '.phase4-preflight/final-serial'
r31 = Path('/tmp/holyhammer-task31-readiness-20261015')
pred = r31 / 'prepared-full279-derived-thin-996086c93-20261020'
u31 = r31 / 'prepared-public-full279-20261020'
supp = (r31 / 'evidence/prepared-selector-public-20261019/'
        'production-integration-20261020/full279-prepared/'
        'query-index/prediction-supplement')


def git(*args):
    return subprocess.check_output(
        ['git', '--no-optional-locks', *args], cwd=root, text=True).strip()


def digest(path):
    h = hashlib.sha256()
    with Path(path).open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            h.update(block)
    return h.hexdigest()


def metadata(path):
    p = Path(path)
    result = {'path': str(p), 'exists': p.exists()}
    if p.exists():
        s = p.stat()
        result.update(uid=s.st_uid, owner=pwd.getpwuid(s.st_uid).pw_name,
                      mode=oct(s.st_mode & 0o7777), bytes=s.st_size,
                      mtime_ns=s.st_mtime_ns)
    return result


def binding(path, expected=None):
    result = metadata(path)
    if result['exists']:
        result['sha256'] = digest(path)
    if expected is not None:
        result['expected_sha256'] = expected
        result['matches'] = result.get('sha256') == expected
    return result


out = {'checked_utc': datetime.datetime.now(datetime.timezone.utc).isoformat(),
       'status': 'blocked-host-worker-ownership-unverified',
       'checkpoint': binding(cp_path), 'source_worktrees': [],
       'origin_develop': git('rev-parse', 'origin/develop')}
for w in cp['worktrees']:
    item = dict(w)
    item['ref_actual'] = git('rev-parse', w['checkpoint_ref'])
    item['ref_matches'] = item['ref_actual'] == w['head']
    item['exists_now'] = Path(w['path']).is_dir()
    if item['exists_now']:
        item['head_actual'] = git('-C', w['path'], 'rev-parse', 'HEAD')
        item['head_matches'] = item['head_actual'] == w['head']
        item['status_porcelain'] = git('-C', w['path'], 'status',
                                        '--porcelain=v1')
        item['uid'] = Path(w['path']).stat().st_uid
    out['source_worktrees'].append(item)
out['retained_roots'] = [metadata(p) for p in cp['retained_sources']]
reports = json.loads(Path(cp['report_inventory']['path']).read_text())
out['reports'] = binding(cp['report_inventory']['path'],
                         cp['report_inventory']['sha256'])
out['reports'].update(count=len(reports),
                      declared_bytes=sum(e['bytes'] for e in reports),
                      copy_errors=[], missing_originals=[], differences=[])
for e in reports:
    copy, source = archive / e['copy'], Path(e['source'])
    if not copy.is_file() or copy.stat().st_size != e['bytes']:
        out['reports']['copy_errors'].append(str(copy))
    if not source.is_file():
        out['reports']['missing_originals'].append(str(source))
    elif copy.is_file() and source.read_bytes() != copy.read_bytes():
        out['reports']['differences'].append(str(source))

out['task30'] = {name: binding(r30 / name) for name in
                 ['seal.json', 'readiness/seal.json', 'inputs.json',
                  'readiness-goals.tsv', 'theories', 'preparation-complete.json']}
out['task30']['suite'] = metadata(r30 / 'suite.json')
out['task30']['archived_certificates'] = []
for p in (archive / 'task30-certificates').rglob('*'):
    if p.is_file():
        original = w30 / '.phase4-preflight' / p.relative_to(
            archive / 'task30-certificates')
        out['task30']['archived_certificates'].append(
            {'copy': str(p), 'original': str(original),
             'same_bytes': original.is_file() and
                           p.read_bytes() == original.read_bytes()})
image = json.loads((supp / 'IMAGE-GATE-RESULT.json').read_text())
b = image['binding']
out['task31'] = {
    'image_result': binding(supp / 'IMAGE-GATE-RESULT.json'),
    'registry': binding(pred / 'HHPreparedRegistry.sml', b['registry_after']),
    'consumer': binding(b['consumer']['path'], b['consumer']['sha256']),
    'prediction_root': metadata(pred / 'prediction' / b['prediction_root']),
    'image_root': metadata(pred / 'prediction-images' /
                           image['image_quote']['image_root']),
    'raw_diagnostic': metadata(image['gate']['raw']),
    'worker_log': metadata(image['gate']['worker_log'])}

epoch_path = e32 / 'encoding-rollback-epoch-20261018.json'
epoch = json.loads(epoch_path.read_text())
cohort = json.loads(Path(epoch['consumer_cohort']['path']).read_text())
stop = json.loads((e32 / 'rollback-checkpoint-stop-joined.json').read_text())
run = json.loads((e32 / 'rollback-paired.result.json').read_text())
checks32 = {'epoch': binding(epoch_path, run['epoch']['sha256']),
            'epoch_identity': epoch['identity'],
            'cohort': binding(**{'path': epoch['consumer_cohort']['path'],
                                'expected': epoch['consumer_cohort']['sha256']}),
            'stopped_boundary': binding(stop['boundary']['path'],
                                        stop['boundary']['sha256'])}
for name in ['driver', 'consumer_driver', 'reporter', 'worker_owner',
             'root_envelope', 'predecessor', 'qualification', 'stop_receipt']:
    rec = epoch[name]
    checks32[name] = binding(rec['path'], rec['sha256'])
checks32['consumer'] = binding(
    run['cohort_verification']['phase4_executable']['path'],
    run['cohort_verification']['phase4_executable']['sha256'])
checks32['crypto'] = binding(run['provider']['path'], run['provider']['sha256'])
checks32['joined_evidence'] = {
    k: binding(v['path'], v['sha256']) for k, v in stop['evidence'].items()}
checks32['runtime_files_present'] = len(cohort['files'])
checks32['missing_runtime_files'] = [p for p in cohort['files']
                                     if not Path(p).is_file()]
checks32['source_files_checked'] = len(cohort['source_files'])
checks32['source_hash_mismatches'] = [
    p for p, h in cohort['source_files'].items()
    if not Path(p).is_file() or digest(p) != h]
checks32['alias_count'] = len(cohort['holyhammer_aliases'])
checks32['alias_kinds'] = dict(collections.Counter(
    'symlink' if Path(p).is_symlink() else 'regular'
    for p in cohort['holyhammer_aliases']))
checks32['alias_byte_mismatches'] = [
    p for p, target in cohort['holyhammer_aliases'].items()
    if Path(p).read_bytes() != Path(target).read_bytes()]
checkpoint_root = Path(stop['boundary']['path']).parent.parent
checks32['pointers'] = {n: (checkpoint_root / n).read_text()
                        for n in ['HEAD', 'PENDING']}
checks32['journals'] = []
for episode, rec in stop['journal_end'].items():
    item = metadata(rec['path'])
    item.update(episode=episode, expected_bytes=rec['bytes'],
                size_matches=(item.get('bytes', 0) == rec['bytes']))
    checks32['journals'].append(item)
out['task32'] = checks32
out['authentication_metadata_only'] = [
    metadata(p) for p in ['/home/lukasz/.hol4-selector-auth-v1',
                         '/tmp/.hol4-selector-auth-v1-1003',
                         '/tmp/.hol4-selector-auth-v1-1003/key']]
# Never read or hash authentication secrets.
out['process_visibility'] = {
    'pid_namespace': os.readlink('/proc/self/ns/pid'),
    'pid1_name': Path('/proc/1/comm').read_text().strip(),
    'pid1_uses_private_namespace': b'--unshare-pid' in
                                 Path('/proc/1/cmdline').read_bytes(),
    'host_visibility': False,
    'visible_processes': subprocess.check_output(
        ['ps', '-eo', 'user,pid,ppid,lstart,stat,comm'], text=True),
    'signals_sent': [], 'workers_started': [],
    'required_action': 'Host owner must verify current workers/runs with '
                       'PID/start identity and cwd/exe/fd ownership; '
                       'do not reuse old PIDs as signal targets.'}
known = {w['path'] for w in cp['worktrees']}
out['unrelated_worktree_status'] = []
for line in git('worktree', 'list', '--porcelain').splitlines():
    if line.startswith('worktree '):
        p = line[len('worktree '):]
        if p in known or p == '/tmp/holyhammer-task01-audit-20261021':
            continue
        if not Path(p, '.git').is_file() and p != '/home/lukasz/dev/HOL/repo':
            out['unrelated_worktree_status'].append(
                {'path': p, 'status': 'stale registration; untouched'})
            continue
        out['unrelated_worktree_status'].append(
            {'path': p, 'status': git('-C', p, 'status', '--porcelain=v1')})
print(json.dumps(out, indent=2, ensure_ascii=False))
```

Execution: extract the fenced Python block and pass it to `python3`, redirecting
stdout to `verification.json` in this directory. The receipt records the
actual timestamp and process visibility, not a fabricated host all-clear.
The inventory/handoff interpret these checks; no full backup, complete runtime
rehash, semantic checkpoint replay, or new performance evidence is claimed.

A separate `source-and-resource-checks.json` records the later narrow source
identity discrepancy check and explicit external-resource/cursor metadata.
The exact additional command is:

```python
import json
from pathlib import Path
import subprocess

revisions = [
    'cccaa27d7099cbadc886983020cbe745db7793f3',
    '5652a314a9aa7990eed191f17f77a75bf9ac7ba3',
    '1757e2270387de6bc6d81767a4797b055bddb155']
files = ['src/AI/machine_learning/mlNearestNeighbor.sml',
         'src/AI/machine_learning/mlThmData.sml']
blobs = {p: {r: subprocess.check_output(
    ['git', 'rev-parse', r + ':' + p], text=True).strip()
    for r in revisions} for p in files}
r30 = Path('/tmp/holyhammer-task30-streaming-preparation-20261014/'
           '.phase4-preflight/final-serial')
e32 = Path('/tmp/holyhammer-task32-evidence-20261016')
config = json.loads((r30 / 'seal.json').read_text())['config']
stop = json.loads((e32 / 'rollback-held-resolution-v2.json').read_text())
paths = sorted(set(config['kernel_files'] +
    [config['executable'], config['phase4_executable'],
     str(r30 / 'evidence/runtime-files.json')] +
    [config['phase4_environment'][n] for n in
     ['HOL4_EPROVER_EXECUTABLE', 'HOL4_VAMPIRE_EXECUTABLE',
      'HOL4_ZIPPERPOSITION_EXECUTABLE']]))
resources = []
for name in paths:
    p = Path(name)
    item = {'path': name, 'exists': p.exists()}
    if p.exists():
        s = p.stat()
        item.update(bytes=s.st_size, uid=s.st_uid,
                    mode=oct(s.st_mode & 0o7777))
    resources.append(item)
cursors = []
for condition, record in stop['store_cursors_while_frozen'].items():
    p = Path(record['path'])
    size = p.stat().st_size if p.exists() else 0
    cursors.append({'condition': condition, 'path': str(p),
                    'exists': p.exists(), 'bytes': size,
                    'expected_bytes': record['bytes'],
                    'size_matches': size == record['bytes']})
archive = Path('/home/lukasz/dev/HOL/worktrees/holyhammer/'
               '.phase4-checkpoints/phase4-reassessment-20261021T085910Z')
checkpoint = Path('.agent-files/tasks_phase_4/REASSESSMENT_CHECKPOINT.json')
print(json.dumps({'source_blobs': blobs, 'required_resources': resources,
                  'store_cursors': cursors,
                  'archived_checkpoint_same_bytes':
                      (archive / 'CHECKPOINT.json').read_bytes() ==
                      checkpoint.read_bytes()}, indent=2))
```

Both command blocks exited 0. The additional checks do not reread the data
corpus, restart recovery, validate learned stores, or certify host ownership.

Final documentation checks (output: `validation.txt`): parse both JSON receipts;
assert all recorded hash/size checks and expected counts; use
`git cat-file -e REF^{commit}` and `git cat-file -e REF^{tree}` for each of the
20 refs (including absent worktree shells); check new/edited audit Markdown
for tabs/trailing whitespace; verify PROGRESS still says blocked and has no
TASK_01 completion entry. `git diff --cached --check` and a name-only comparison
against pinned develop check the landing commit. No source or test suite is
built for documentation-only changes.
