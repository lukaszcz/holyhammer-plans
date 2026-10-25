#!/usr/bin/env python3
"""Local predecessor retention. Python IO only; never launches HOL or builds.

prepare requires an unused epoch. verify uses ONLY .agent-files paths and
streams every retained archive member; it never resolves historical /tmp paths.
Original path/hash pairs identify versions, not mutable current pathnames.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import stat
import subprocess
import tarfile

HERE = Path(__file__).resolve().parent
AGENT = next(p for p in HERE.parents if p.name == '.agent-files')
BASE = AGENT / 'artifacts/task31/reference-refresh'
W = Path('/tmp/holyhammer-task18-repair')
E = Path('/tmp/holyhammer-task18-allocation-evidence')
W22 = Path('/tmp/holyhammer-task22')
E22 = Path('/tmp/holyhammer-task22-evidence')
HEX = re.compile(r'^[0-9a-f]{64}$')


def digest(stream):
    h = hashlib.sha256()
    size = 0
    while True:
        data = stream.read(1024 * 1024)
        if not data:
            return h.hexdigest(), size
        h.update(data)
        size += len(data)


def identity(path):
    with Path(path).open('rb') as f:
        return digest(f)


def save(path, value):
    with path.open('x') as f:
        json.dump(value, f, indent=2, sort_keys=True)
        f.write('\n')


def local(name):
    p = PurePosixPath(name)
    assert not p.is_absolute() and '..' not in p.parts, name
    return AGENT / name


def hash_pairs(obj):
    if isinstance(obj, dict):
        for k, v in obj.items():
            if k.startswith('/') and isinstance(v, str) and HEX.fullmatch(v):
                yield k, v
            yield from hash_pairs(v)
        for key in ('receipt_path', 'path'):
            value = obj.get(key)
            hash_key = 'receipt_sha256' if key == 'receipt_path' else 'sha256'
            h = obj.get(hash_key)
            if isinstance(value, str) and value.startswith('/') and \
                    isinstance(h, str) and HEX.fullmatch(h):
                yield value, h
    elif isinstance(obj, list):
        for value in obj:
            yield from hash_pairs(value)


class Retainer:
    def __init__(self, root):
        self.root = root
        self.files = {}
        self.locations = {}
        self.by_hash = {}
        self.archives = {}
        self.nonregular = {}
        self.directories = set()
        self.requirements = {}
        self.drift = []

    def loc(self, path):
        return str(path.relative_to(AGENT))

    def register(self, original, h, size, location):
        self.locations.setdefault(original, {})[h] = location
        self.by_hash.setdefault(h, location)

    def copy(self, source):
        source = Path(source)
        name = str(source)
        if name in self.files:
            return self.files[name]
        h, size = identity(source)
        target = self.root / 'files' / name.lstrip('/')
        target.parent.mkdir(parents=True, exist_ok=True)
        # Materialize bytes, not symlinks into disposable predecessor roots.
        shutil.copyfile(source, target)
        assert identity(target) == (h, size), name
        row = {'path': self.loc(target), 'sha256': h, 'bytes': size}
        self.files[name] = row
        self.register(name, h, size, {'file': row['path']})
        return row

    def tree(self, root):
        root = Path(root)
        assert root.is_dir(), root
        for directory, dirs, files in os.walk(root, followlinks=False):
            self.directories.add(str(Path(directory)))
            for name in dirs + files:
                p = Path(directory) / name
                mode = p.lstat().st_mode
                if stat.S_ISLNK(mode):
                    self.nonregular[str(p)] = {'kind': 'symlink',
                                               'target': os.readlink(p)}
                    if p.is_file():
                        self.copy(p)
                elif stat.S_ISREG(mode):
                    self.copy(p)
                elif not stat.S_ISDIR(mode):
                    self.nonregular[str(p)] = {
                        'kind': 'fifo' if stat.S_ISFIFO(mode) else 'special',
                        'mode': mode}

    def archive(self, source, expected=None, prefix='/'):
        row = self.copy(source)
        archive_path = row['path']
        if archive_path in self.archives:
            return
        members = {}
        with tarfile.open(local(archive_path), 'r:*') as tar:
            for m in tar:
                assert m.name not in members, ('duplicate', m.name)
                clean = PurePosixPath(m.name)
                assert not clean.is_absolute() and '..' not in clean.parts
                info = {'kind': m.type.decode('ascii'), 'bytes': m.size}
                if m.isfile() or m.islnk():
                    with tar.extractfile(m) as f:
                        h, size = digest(f)
                    info.update(sha256=h, bytes=size)
                    original = str(Path(prefix) / m.name)
                    self.register(original, h, size,
                                  {'archive': archive_path, 'member': m.name})
                elif m.issym():
                    info['target'] = m.linkname
                else:
                    assert m.isdir() or m.isfifo(), (source, m.name, m.type)
                members[m.name] = info
        if expected is not None:
            actual = {k: {'bytes': v['bytes'], 'sha256': v['sha256']}
                      for k, v in members.items() if 'sha256' in v}
            wanted = {k.lstrip('/'): ({'bytes': actual[k.lstrip('/')]['bytes'],
                                      'sha256': v}
                                     if isinstance(v, str) else v)
                      for k, v in expected.items()}
            assert actual == wanted, ('archive inventory mismatch', source)
        self.archives[archive_path] = {'sha256': row['sha256'],
                                       'bytes': row['bytes'],
                                       'members': members}

    def require(self, label, pairs):
        rows = []
        for name, h in sorted(set(pairs)):
            location = self.locations.get(name, {}).get(h)
            p = Path(name)
            if location is None and p.is_file():
                actual, size = identity(p)
                if actual == h:
                    row = self.copy(p)
                    location = {'file': row['path']}
                else:
                    self.drift.append({'label': label, 'original': name,
                                       'expected': h, 'current': actual})
            # A verified same-hash member is an exact-byte recovery, even when
            # originally consumed through a different predecessor alias.
            if location is None:
                location = self.by_hash.get(h)
            if location is not None:
                self.register(name, h, 0, location)
            rows.append({'original': name, 'sha256': h, 'location': location})
        self.requirements[label] = rows


def load(path):
    return json.loads(Path(path).read_text())


def prepare(epoch):
    root = BASE / epoch
    assert shutil.disk_usage(BASE).free >= 3 * 1024 ** 3, 'need 3 GiB headroom'
    root.mkdir()  # Refuse overwrite, including any partial/failed attempt.
    r = Retainer(root)
    try:
        r.tree(E)
        r.tree(W / '.agent-files/tasks/evidence/TASK_18')
        r.tree(W / '.agent-files/tasks/evidence/TASK_17')
        for task in ('17-accepted', '17-correction', '18-accepted'):
            d = Path('/tmp/holyhammer-task' + task + '-evidence')
            r.tree(d)
            r.archive(d / 'evidence.tar.gz', load(d / 'members.json'))
        r.archive(E / 'public-consumed.tar.gz',
                  load(E / 'public-v2/plan.json')['files'])
        r.archive(E / 'workflow-consumed.tar.gz',
                  load(E / 'workflow-source.json'))
        repair = Path('/tmp/holyhammer-task18-repair-evidence')
        for name in ('recovered', 'public-feasibility-v1', 'workflow'):
            r.tree(repair / name)
        for p in sorted(repair.iterdir()):
            if p.is_file():
                r.copy(p)
        r.archive(repair / 'public-consumed.tar.gz')
        # The complete current R1-R6 receipt epoch, not 3.4 GiB of superseded
        # repair diagnostics/state caches. Preserve its failed screen too.
        r.tree(E22 / 'current')
        r.tree(W22 / '.agent-files/tasks/evidence/TASK_22')
        for p in sorted(E22.iterdir()):
            if p.is_file():
                r.copy(p)
        for name in ('accepted', 'public', 'narrow-fixture'):
            r.tree(E22 / name)
        r.archive(E22 / 'current/source-fixtures.tar.gz', prefix=str(W22))
        # Retain inherited dependency manifests, not their obsolete raw caches.
        for task in ('19', '20'):
            r.tree(W22 / ('.agent-files/tasks/evidence/TASK_' + task))
        old20 = Path('/tmp/holyhammer-task20-evidence')
        for p in (old20 / 'correction/closure.json', old20 / 'closure.json'):
            if p.is_file():
                r.copy(p)
        # Exact authority/audit snapshots; current receiving sources are not
        # silently substituted for the fc999 candidate.
        for name in ('candidate-audit.md', 'runtime-report.md',
                     'reference-audit.md', 'reference-source-audit.json'):
            r.copy(HERE / name)
        r.copy(AGENT / 'tasks/REFERENCE_REFRESH.md')
        r.copy(HERE / 'retain.py')
        # Index already-retained archives without another large copy.
        for source in list(r.files):
            p = Path(source)
            if p.name.endswith(('.tar.gz', '.tgz')):
                r.archive(p, prefix=str(W22) if
                          p.name == 'untracked-sources.tar.gz' else '/')
        core = {
            'allocation-coverage': W / '.agent-files/tasks/evidence/TASK_18/'
            'allocation-followup/coverage.json',
            'allocation-public': E / 'public-v2/plan.json',
            'allocation-workflow': E / 'workflow-source.json',
            'TASK22-current': E22 / 'current/closure.json',
        }
        for label, source in core.items():
            obj = load(source)
            pairs = obj.items() if label == 'allocation-workflow' else \
                hash_pairs(obj)
            r.require(label, pairs)
        # Predecessor notes and public-receipt identities are explicit semantic
        # reuse dependencies, not just historical path strings.
        closure = load(E22 / 'current/closure.json')
        pairs = []
        for item in closure['reused_predecessors']:
            for key in ('evidence', 'handoff'):
                pairs.append((str(W22 / item[key]), item[key + '_sha256']))
        for item in closure['reused_public_receipts']:
            pairs.append((str(Path(item['receipt_path']).with_suffix('.log')),
                          item['sha256']))
        r.require('TASK22-reused-predecessors', pairs)
        broad = '/tmp/holyhammer-task07-repair-evidence/broad-v3-final.log'
        r.require('TASK22-foundation', [(broad, closure['broad_log_sha256'])])
        recovery = load(W / '.agent-files/tasks/evidence/TASK_18/repair/'
                        'reference-recovery.json')
        missing = {k: v for k, v in recovery['targets'].items()
                   if v['status'] == 'missing'}
        assert len(missing) == 26
        r.require('recovered-semantic-inputs',
                  [(v['path'], v['sha256']) for v in
                   recovery['targets'].values() if v['status'] == 'recovered'])
        # A stable already-local runtime seal is a reference, not a /tmp copy.
        retained = []
        for epoch_name in ('engineering-001', 'engineering-002'):
            d = BASE / epoch_name
            files = []
            for name in ('runtime/closure.json', 'handoff.json',
                         'handoff-v2.json'):
                p = d / name
                if p.is_file():
                    h, size = identity(p)
                    files.append({'path': str(p.relative_to(AGENT)),
                                  'sha256': h, 'bytes': size})
            retained.append({'epoch': epoch_name, 'present': d.is_dir(),
                             'seals': files,
                             'scope': 'runtime agent owns full verification'})
        manifest = {
            'schema': 1, 'status': 'retained, not engineering acceptance',
            'failure_domain': 'local .agent-files only; no off-host backup',
            'files': r.files, 'directories': sorted(r.directories),
            'nonregular': r.nonregular, 'locations': r.locations,
            'archives': r.archives, 'requirements': r.requirements,
            'current_path_drift': r.drift, 'missing_original_26': missing,
            'already_retained_runtime': retained,
            'native_launches': 0,
        }
        save(root / 'manifest.json', manifest)
        verify(epoch)
    except Exception as exc:
        save(root / 'RETENTION-FAILED.json', {'error': repr(exc)})
        raise


def supplement(epoch):
    """Add exact git bytes; keep the first manifest/receipt intact."""
    root = BASE / epoch
    assert not (root / 'manifest-v2.json').exists()
    m = load(root / 'manifest.json')
    r = Retainer(root)
    keys = ('files', 'locations', 'archives', 'nonregular', 'requirements')
    for key in keys:
        setattr(r, key, m[key])
    for versions in r.locations.values():
        for h, loc in versions.items():
            r.by_hash.setdefault(h, loc)
    recoveries = []
    for rows in r.requirements.values():
        for row in rows:
            name, h = row['original'], row['sha256']
            if row['location'] is not None or not name.startswith(str(W22)):
                continue
            rel = str(Path(name).relative_to(W22))
            if Path(rel).suffix not in ('.sml', '.sig') and \
                    Path(rel).name != 'README':
                continue  # Never fabricate historical generated object bytes.
            for commit in ('097a3642e', 'ad749c0cd'):
                result = subprocess.run(
                    ['git', '-C', str(W22), 'show', commit + ':' + rel],
                    capture_output=True, check=False)
                if result.returncode or \
                        hashlib.sha256(result.stdout).hexdigest() != h:
                    continue
                target = root / 'git-bytes' / commit / rel
                target.parent.mkdir(parents=True, exist_ok=True)
                if not target.exists():
                    with target.open('xb') as f:
                        f.write(result.stdout)
                assert identity(target)[0] == h
                loc = {'file': r.loc(target)}
                r.files['git:' + commit + ':' + rel] = {
                    'path': loc['file'], 'sha256': h,
                    'bytes': len(result.stdout)}
                r.register(name, h, len(result.stdout), loc)
                recoveries.append({'original': name, 'sha256': h,
                                   'commit': commit, 'git_path': rel})
                break
    for rows in r.requirements.values():
        for row in rows:
            if row['location'] is None:
                row['location'] = r.by_hash.get(row['sha256'])
    r.require('TASK22-failed-screen-raw-inventory',
              load(E22 / 'current/engineering/screen-v1/'
                   'raw-inventory.json').items())
    # Source equality is explicit for each R1-R6 boundary; newer allocation
    # sources may differ without erasing the old consumed version.
    groups = {
        'TASK11-shared-allocation': ['hhMePo.sml', 'hhMePoData.sml',
                                     'hhMePoSelftest.sml',
                                     'hhMePoComparisonSelftest.sml'],
        'R1': ['hhScheduleCore.sml', 'hhSupportSelftest.sml',
               'hhScheduleAdmissionSelftest.sml'],
        'R2': ['holyHammer.sml', 'hhSelectionSelftest.sml'],
        'R3': ['hhSelection.sml', 'hhSelection.sig', 'hhEval.sml',
               'hhEvalSelftest.sml'],
        'R4': ['holyHammer.sml', 'lifecycle/selftest.sml'],
        'R5': ['hhEval.sml', 'hhEvalSelftest.sml', 'evaluation/selftest.sml'],
        'R6': ['hhLearnDelta.sml', 'hhLearnDeltaIdentitySelftest.sml',
               'hhDeltaBoundsSelftest.sml'],
    }
    comparison = {}
    old = load(E22 / 'current/closure.json')['files']
    candidate = load(W / '.agent-files/tasks/evidence/TASK_18/'
                     'allocation-followup/coverage.json')['sha256']
    for label, names in groups.items():
        comparison[label] = []
        for name in names:
            a = str(W22 / 'src/holyhammer' / name)
            b = str(W / 'src/holyhammer' / name)
            h1, h2 = old.get(a), candidate.get(b)
            # Source can belong to public/workflow plan rather than coverage.
            if h2 is None:
                versions = r.locations.get(b, {})
                if Path(b).is_file():
                    live = identity(b)[0]
                    h2 = live if live in versions else None
            comparison[label].append({
                'source': name, 'TASK22_sha256': h1,
                'allocation_sha256': h2,
                'byte_identical': bool(h1 and h1 == h2),
                'TASK22_location': r.locations.get(a, {}).get(h1),
                'allocation_location': r.locations.get(b, {}).get(h2)})
    # Final tool bytes are a new version, not an overwrite of the first copy.
    tool = root / 'tools/retain.py'
    tool.parent.mkdir()
    shutil.copyfile(HERE / 'retain.py', tool)
    h, size = identity(tool)
    r.files['tool:final-retain.py'] = {
        'path': r.loc(tool), 'sha256': h, 'bytes': size}
    m.update(files=r.files, locations=r.locations,
             requirements=r.requirements, archives=r.archives,
             git_exact_byte_recoveries=recoveries,
             source_coverage_map=comparison,
             supersedes_manifest_sha256=identity(root / 'manifest.json')[0])
    save(root / 'manifest-v2.json', m)
    verify(epoch)


def dependency_audit(epoch, write=False):
    """Bounded legacy declarations, read exclusively from retained bytes.

    These historical closures are not substituted for the allocation epoch.
    Unavailable identities remain gaps, never reconstructed object manifests.
    """
    root = BASE / epoch
    m = load(root / 'manifest-v2.json')
    by_hash = {h: loc for versions in m['locations'].values()
               for h, loc in versions.items()}
    supplement = root / 'legacy-supplement.json'
    if supplement.exists():
        for row in load(supplement)['files'].values():
            expected = row['sha256'], row['bytes']
            assert identity(local(row['path'])) == expected
            by_hash[row['sha256']] = {'file': row['path']}

    def read_old(name):
        loc = next(iter(m['locations'][name].values()))
        if 'file' in loc:
            return local(loc['file']).read_bytes()
        with tarfile.open(local(loc['archive'])) as tar:
            return tar.extractfile(loc['member']).read()

    sources = [
        '/tmp/holyhammer-task18-evidence/verification.json',
        '/tmp/holyhammer-task18-evidence/public-faults/plan.json',
        str(W / '.agent-files/tasks/evidence/TASK_18/repair/coverage.json'),
        '/tmp/holyhammer-task17-correction-evidence/workflow-audit.json',
    ]
    rows = {}
    for source in sources:
        rows[source] = []
        for name, h in sorted(set(hash_pairs(json.loads(read_old(source))))):
            loc = m['locations'].get(name, {}).get(h) or by_hash.get(h)
            rows[source].append({'original': name, 'sha256': h,
                                 'location': loc})
    result = {'manifest_v2_sha256': identity(root / 'manifest-v2.json')[0],
              'scope': 'legacy closures, not refreshed acceptance',
              'requirements': rows,
              'identity_pairs': sum(map(len, rows.values())),
              'gaps': [{'declaration': source, **row}
                       for source, entries in rows.items() for row in entries
                       if row['location'] is None]}
    version = '-v2' if supplement.exists() else ''
    target = root / ('legacy-dependency-audit' + version + '.json')
    if write:
        save(target, result)
        tool = root / ('tools/retain-audit' + version + '.py')
        shutil.copyfile(HERE / 'retain.py', tool)
        save(root / ('tools/retain-audit-identity' + version + '.json'), {
            'path': str(tool.relative_to(AGENT)),
            'sha256': identity(tool)[0],
            'legacy_audit_sha256': identity(target)[0]})
    elif target.exists():
        assert load(target) == result, 'legacy dependency receipt drift'
        tool = load(root / ('tools/retain-audit-identity' + version + '.json'))
        assert identity(local(tool['path']))[0] == tool['sha256']
        assert identity(target)[0] == tool['legacy_audit_sha256']
    return result


def supplement_legacy(epoch):
    root = BASE / epoch
    first = load(root / 'legacy-dependency-audit.json')
    r = Retainer(root)
    unavailable = []
    for row in first['gaps']:
        p = Path(row['original'])
        if p.is_file() and identity(p)[0] == row['sha256']:
            r.copy(p)
        else:
            unavailable.append(row)
    save(root / 'legacy-supplement.json', {
        'files': r.files, 'unavailable': unavailable,
        'first_audit_sha256': identity(
            root / 'legacy-dependency-audit.json')[0]})
    return dependency_audit(epoch, write=True)


def semantic_readback(m):
    """Recheck old arithmetic/receipts through retained paths, without imports
    of predecessor runners or resolving any historical absolute path."""
    def text(original):
        return local(m['files'][str(original)]['path']).read_text()

    def obj(original):
        return json.loads(text(original))

    def oks(original):
        s = re.sub(r'\x1b\[[0-9;]*[a-zA-Z]', '', text(original))
        assert 'FAILED!' not in s, original
        return len(re.findall(r'\bOK\b', s))

    assert oks(E / 'selftest-corrected.log') == 13661
    for name in ('build-corrected', 'build-tests', 'selftest-corrected',
                 'broad-build', 'runtime-workflow', 'build-clock',
                 'final-runtime-workflow'):
        assert 'Exit status: 0' in text(E / (name + '.time'))
    assert oks(E / 'runtime-workflow.log') == 12
    assert oks(E / 'final-runtime-workflow.log') == 12
    assert text(E / 'pedant-directory.log') == ''
    lifecycle = [Path(p) for p in m['files'] if
                 p.startswith(str(E / 'workflow-v2') + '/') and
                 p.endswith('.log')]
    assert len(lifecycle) == 11 and sum(map(oks, lifecycle)) == 117
    for p in lifecycle:
        assert text(p.with_suffix('.complete')) == 'complete\n'
        assert 'Exit status: 0' in text(p.with_suffix('.time'))
    for state, n in (('E', 0), ('R', 1024), ('G', 4096), ('M', 8192)):
        row = obj(E / 'public-v2' / (state + '.json'))
        log = E / 'public-v2' / (state + '.log')
        assert row['returncode'] == 0 and row['passed'] and row['n'] == n
        assert hashlib.sha256(text(log).encode()).hexdigest() == \
            row['log_sha256']
        assert oks(log) == 6
        events = [json.loads(re.sub(r'([Ee])~', r'\1-', line[6:]))
                  for line in text(log).splitlines()
                  if line.startswith('HHREF ')]
        assert events == row['events'] and len(events) == 2
        extra = re.findall(r'^EXTRA bootstrap=(\S+) hook=(\S+)$',
                           text(log), re.M)
        assert len(extra) == 1
        boot, hook = map(float, extra[0])
        assert (boot, hook) == (row['bootstrap_seconds'], row['hook_seconds'])
        assert abs(events[0]['post_seconds'] + boot + hook -
                   row['charged_post_seconds']) < 1e-9
        assert events[1]['save_seconds'] <= 5
        prior = obj(Path('/tmp/holyhammer-task18-repair-evidence') /
                    'public-feasibility-v1' / (state + '.json'))
        assert events[0]['ranking'] == prior['events'][0]['ranking']
    assert 'native launches: 0' in text(E / 'public-restart.log')
    closure = obj(E22 / 'current/closure.json')
    assert oks(E22 / 'current/selftest-final.log') == closure['main_OKs']
    assert oks(E22 / 'current/bounds.log') == closure['bounds_OKs']
    public = [E22 / 'current/public' / (s + '.log') for s in
              ('volatile-provenance-absent', 'save-existing',
               'volatile-provenance-existing', 'volatile-existing')]
    assert sum(map(oks, public)) == closure['lifecycle_OKs']
    analysis = obj(E22 / 'current/engineering/screen-v1/analysis.json')
    assert analysis['inequalities'] == 560 and analysis['pass'] is False
    decisions = []

    def visit(value):
        if isinstance(value, dict):
            if 'candidate' in value and 'reference' in value and \
                    isinstance(value.get('pass'), bool):
                decisions.append(value['pass'])
            for child in value.values():
                visit(child)
        elif isinstance(value, list):
            for child in value:
                visit(child)

    visit(analysis['arms'])
    # Shared physical arms mean fewer distinct physical comparisons than 560
    # logical decisions. Preserve the analysis, not a fabricated count.
    return {'allocation_main_OKs': 13661, 'workflow_processes': 11,
            'workflow_OKs': 117, 'ordinary_runtime_OKs_each': 12,
            'public_states': 4, 'public_OKs_each': 6,
            'public_clock_arithmetic_and_prior_ranking_parity': True,
            'completed_predecessor_restart_native_launches': 0,
            'TASK22_main_OKs': closure['main_OKs'],
            'TASK22_bounds_OKs': closure['bounds_OKs'],
            'TASK22_public_OKs': closure['lifecycle_OKs'],
            'historical_engineering_pass': False,
            'historical_logical_decisions': 560,
            'distinct_retained_comparisons': len(decisions),
            'distinct_retained_failed_comparisons': decisions.count(False)}


def verify(epoch):
    root = BASE / epoch
    version = '-v2' if (root / 'manifest-v2.json').exists() else ''
    manifest_path = root / ('manifest' + version + '.json')
    m = load(manifest_path)
    verified = {}
    for row in m['files'].values():
        actual = identity(local(row['path']))
        assert actual == (row['sha256'], row['bytes']), row['path']
        verified[row['path']] = actual[0]
    members_read = 0
    member_bytes = 0
    for path, archive in m['archives'].items():
        assert verified[path] == archive['sha256'], path
        seen = set()
        with tarfile.open(local(path), 'r:*') as tar:
            for item in tar:
                assert item.name not in seen
                seen.add(item.name)
                expected = archive['members'][item.name]
                assert item.type.decode('ascii') == expected['kind']
                if 'sha256' in expected:
                    with tar.extractfile(item) as stream:
                        h, size = digest(stream)
                    assert (h, size) == (expected['sha256'], expected['bytes'])
                    members_read += 1
                    member_bytes += size
                elif item.issym():
                    assert item.linkname == expected['target']
        assert seen == set(archive['members']), path

    def check_location(h, loc):
        if 'file' in loc:
            assert verified[loc['file']] == h, loc
        else:
            a = m['archives'][loc['archive']]['members'][loc['member']]
            assert a['sha256'] == h, loc

    for versions in m['locations'].values():
        for h, loc in versions.items():
            check_location(h, loc)
    gaps = []
    for label, rows in m['requirements'].items():
        for row in rows:
            if row['location'] is None:
                gaps.append({'label': label, **row})
            else:
                check_location(row['sha256'], row['location'])
    for runtime in m['already_retained_runtime']:
        for seal in runtime['seals']:
            assert identity(local(seal['path'])) == \
                (seal['sha256'], seal['bytes']), seal['path']
    semantics = semantic_readback(m)
    if (root / 'legacy-dependency-audit.json').exists():
        dependency_audit(epoch)
    result = {'files': len(m['files']),
              'semantic_readback': semantics,
              'copied_bytes': sum(r['bytes'] for r in m['files'].values()),
              'archives': len(m['archives']),
              'archive_file_members_read_back': members_read,
              'uncompressed_member_bytes_read_back': member_bytes,
              'required_identity_pairs': sum(map(len,
                                                m['requirements'].values())),
              'gaps_requiring_regenerate_or_exact_recovery': gaps,
              'historical_missing_originals': len(m['missing_original_26']),
              'native_launches': 0,
              'manifest_sha256': identity(manifest_path)[0]}
    receipt = root / ('readback' + version + '.json')
    if receipt.exists():
        assert load(receipt) == result, 'sealed retention receipt drift'
    else:
        save(receipt, result)
    seal = root / 'final-seal.json'
    if seal.exists():
        for path, expected in load(seal)['sha256'].items():
            assert identity(local(path))[0] == expected, path
    print(json.dumps(result, indent=2, sort_keys=True))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=('prepare', 'supplement', 'audit',
                                           'audit-supplement', 'verify'))
    parser.add_argument('--epoch', default='predecessor-001')
    args = parser.parse_args()
    assert re.fullmatch(r'[a-z0-9][a-z0-9-]*', args.epoch)
    if args.action == 'audit':
        result = dependency_audit(args.epoch, write=True)
        print(json.dumps(result, indent=2, sort_keys=True))
    elif args.action == 'audit-supplement':
        result = supplement_legacy(args.epoch)
        print(json.dumps(result, indent=2, sort_keys=True))
    else:
        {'prepare': prepare, 'supplement': supplement,
         'verify': verify}[args.action](args.epoch)


if __name__ == '__main__':
    main()
