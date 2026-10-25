#!/usr/bin/env python3
"""Static reference preparation only: never execute HOL, a build, or a timer.

prepare retains bounded TASK03/04/13/18 material in a new .agent-files epoch.
verify reads that epoch without predecessor paths. No native-launch command is
implemented. Prepared source/object manifests are UNQUALIFIED until selftests.
"""
import argparse
from collections import Counter
import hashlib
import json
import math
from pathlib import Path
import shutil
import subprocess
import tarfile

PIN = 'cccaa27d7099cbadc886983020cbe745db7793f3'
HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[4]
AGENT = ROOT / '.agent-files'
W = Path('/tmp/holyhammer-task18-repair')
E = Path('/tmp/holyhammer-task18-allocation-evidence')
PREV = Path('/tmp/holyhammer-task18-repair-evidence')
BASE = Path('/tmp/holyhammer-task04-evidence')
P = W / '.agent-files/tasks/evidence/TASK_18'


def digest(data):
    return hashlib.sha256(data).hexdigest()


def sha(path):
    h = hashlib.sha256()
    with Path(path).open('rb') as stream:
        for data in iter(lambda: stream.read(1024 * 1024), b''):
            h.update(data)
    return h.hexdigest()


def put(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open('x') as stream:
        json.dump(value, stream, indent=2, sort_keys=True)
        stream.write('\n')


def git_bytes(path):
    result = subprocess.run(['git', '-C', str(ROOT), 'show',
                             PIN + ':' + path], capture_output=True)
    return result.stdout if result.returncode == 0 else None


def graph_sources():
    """Follow actual retained text-object edges, with explicit old-tree mapping.

    This is not a compiler proof of the new graph: stale manifests are recorded
    and a later narrow build/selftest is mandatory. Never silently skip edges.
    """
    modules, files, edges, missing = {}, {}, [], []

    def locate(base, ext):
        for p in [Path(str(base) + ext),
                  base.parent / '.hol/objs' / (base.name + ext)]:
            resolved = p.resolve()
            text = str(resolved)
            if text.startswith('/tmp/holyhammer-') and '/src/' in text:
                resolved = W / ('src/' + text.split('/src/', 1)[1])
            if resolved.is_file():
                return resolved
        return None

    def visit(base):
        name = base.name
        if name in modules:
            return
        modules[name] = str(base)
        for ext in ('.ui', '.uo'):
            obj = locate(base, ext)
            if obj is None:
                missing.append(str(base) + ext)
                continue
            files[str(obj)] = sha(obj)
            for line in obj.read_text().splitlines():
                original = line
                line = line.replace('$(HOLDIR)', str(W))
                q = Path(line)
                if line.startswith('/tmp/holyhammer-') and '/src/' in line:
                    q = W / ('src/' + line.split('/src/', 1)[1])
                elif line.startswith('/tmp/holyhammer-') and '/sigobj/' in line:
                    q = W / ('sigobj/' + line.split('/sigobj/', 1)[1])
                if not q.is_absolute():
                    q = obj.parent / q
                edges.append([str(obj), original, str(q)])
                if q.suffix in ('.sml', '.sig', '.ML'):
                    resolved = str(q.resolve())
                    if resolved.startswith('/tmp/holyhammer-') and '/src/' in resolved:
                        q = W / ('src/' + resolved.split('/src/', 1)[1])
                    if not q.is_file():
                        q = q.parent / '.hol/objs' / q.name
                    if not q.is_file():
                        missing.append(str(q))
                        continue
                    q = q.resolve()
                    files[str(q)] = sha(q)
                    if q.name.endswith('Theory.sml') and q.name != 'Theory.sml':
                        data = q.with_suffix('.dat')
                        if data.is_file():
                            files[str(data)] = sha(data)
                        else:
                            missing.append(str(data))
                else:
                    visit(q)

    for name in ['mlThmData', 'mlNearestNeighbor']:
        visit(W / 'src/AI/machine_learning' / name)
    return dict(modules=modules, files=files, edges=edges, missing=missing)


def archive_check(path, expected):
    actual = {}
    with tarfile.open(path, 'r:gz') as archive:
        for member in archive:
            if not member.isfile():
                raise ValueError('non-file archive member: ' + member.name)
            if '/' + member.name in actual:
                raise ValueError('duplicate archive member: ' + member.name)
            data = archive.extractfile(member).read()
            actual['/' + member.name] = digest(data)
    if actual != expected:
        raise ValueError('consumed archive differs from frozen identities')
    return len(actual)


def audit_semantics(path, candidates):
    """Independent Python checks on retained semantic exports, NOT new timing.

    Checks admission, hash features, document frequencies and ordered dependency
    expansion. Does not claim a new HOL term extractor or score-heap oracle.
    """
    context, admitted, raw, rankings = None, [], [], []
    with path.open() as stream:
        for line in stream:
            row = json.loads(line)
            if row['kind'] == 'context':
                if context is not None:
                    raise ValueError('multiple contexts')
                context = row
            elif row['kind'] == 'candidate':
                admitted.append(row)
            elif row['kind'] == 'raw':
                raw.append(row)
            elif row['kind'] == 'ranking':
                rankings.append(row)
    assert context['current'] == 'ReferenceContext'
    assert len(admitted) == 27587 and len(raw) == 29376
    seen, expected = set(), []
    # Pinned add_thmfea marks even stale first representatives as seen.
    for row in raw:
        group = row['goal_group']
        if group not in seen and row['uptodate']:
            expected.append(row)
        seen.add(group)
    expected.reverse()  # pinned left folds prepend admitted facts
    assert [r['name'] for r in expected] == [r['name'] for r in admitted]

    def feature(text):
        value = 0
        for byte in text.encode('utf-8'):
            value = (value * 263 + byte) % 792606555396977
        return value

    for source, row in zip(expected, admitted):
        assert sorted(set(map(feature, source['string_features']))) == \
            row['features']
    encoded = ''.join(r['name'] + '\t' + ','.join(map(str, r['features'])) +
                      '\n' for r in admitted).encode()
    assert digest(encoded) == sha(candidates)
    counts = Counter(f for row in admitted for f in row['features'])
    weights = dict(context['weights'])
    assert counts.keys() == weights.keys()
    # The decimal JSON real printer is rounded; exact feature/count identities
    # above are stronger than float equality. This is explicitly a tolerance.
    errors = [abs(weights[f] - (math.log(27587)-math.log(n))**6)
              for f, n in counts.items()]
    assert all(math.isclose(weights[f],
        (math.log(27587)-math.log(n))**6, rel_tol=2e-10, abs_tol=2e-10)
        for f, n in counts.items())
    deps = {r['name']: r['dependencies'] for r in admitted}
    for row in rankings:
        expanded = []
        for name in row['neighbors']:
            for item in [name] + deps[name]:
                if item not in expanded:
                    expanded.append(item)
        assert expanded[:128] == row['expanded']
    return dict(admitted=len(admitted), raw=len(raw), goals=len(rankings),
                admission_order=True, feature_hashes=True, frequencies=True,
                candidate_tsv_exact=True, dependency_expansion_order=True,
                max_weight_absolute_rounding_error=max(errors),
                independent_term_extraction=False,
                independent_full_score_heap_order=False,
                independent_dependency_tag_resolution=False,
                note='retained exports, not a fresh runtime qualification')


def prepare(epoch):
    out = AGENT / 'artifacts/task31/reference-refresh' / epoch
    out.mkdir(parents=True, exist_ok=False)
    locations, retained = {}, {}

    def keep(path, relative, expected=None):
        path = Path(path)
        if expected is not None and sha(path) != expected:
            raise ValueError('input hash mismatch: ' + str(path))
        target = out / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        with path.open('rb') as source, target.open('xb') as dest:
            shutil.copyfileobj(source, dest)
        h = sha(path)
        if sha(target) != h:
            raise ValueError('copy readback mismatch')
        retained[str(target.relative_to(out))] = h
        locations[str(path)] = dict(path=str(target.relative_to(AGENT)),
                                     sha256=h, bytes=target.stat().st_size)
        return target

    public_plan = json.loads((E / 'public-v2/plan.json').read_text())
    workflow = json.loads((E / 'workflow-source.json').read_text())
    for filename, identities in [('public-consumed.tar.gz', public_plan['files']),
                                  ('workflow-consumed.tar.gz', workflow)]:
        archive = keep(E / filename, 'archives/' + filename)
        archive_check(archive, identities)
        for original, h in identities.items():
            locations.setdefault(original, dict(
                archive=str(archive.relative_to(AGENT)),
                member=original.lstrip('/'), sha256=h))
    # Raw first-result E/R/G/M receipts are feasibility/semantics only.
    for path in sorted((E / 'public-v2').iterdir()):
        if path.is_file():
            keep(path, 'predecessor/public-v2/' + path.name)
    keep(E / 'workflow-source.json', 'predecessor/workflow-source.json')
    for name in ['broad-build.log', 'selftest-corrected.log',
                 'final-runtime-workflow.log', 'clock-equivalence.json',
                 'candidate.patch', 'clock-run.sh']:
        keep(E / name, 'predecessor/' + name)
    for sub, names in {
        'allocation-followup': ['REPORT.md', 'coverage.json', 'public.py',
                               'verify.py', 'workflow.sh'],
        'repair': ['RUNTIME.md', 'run.sh', 'public-feasibility.py',
                   'prepare-public.py', 'reference-recovery.json'],
    }.items():
        for name in names:
            keep(P / sub / name, 'drivers/task18/' + sub + '/' + name)
    t13 = W / '.agent-files/tasks/evidence/TASK_13/repair'
    for name in ['screen.py', 'generate_screen.py', 'feature_extension.py']:
        keep(t13 / name, 'drivers/task13/' + name)
    ref = W / 'src/AI/machine_learning/reference'
    for name in ['Reference.sml', 'selftest.sml', 'driver.py', 'test_driver.py']:
        keep(ref / name, 'drivers/reference/' + name)

    fixed = json.loads((ROOT /
        '.agent-files/tasks/evidence/TASK_03/fixed-dispatch.json').read_text())
    contract = json.loads((ROOT /
        '.agent-files/tasks/evidence/TASK_04/contract-v1.json').read_text())
    assert len(fixed['theories']) == 279
    theories = keep(BASE / 'natural-plan-v5/theories.txt', 'inputs/theories.txt',
        '0638d201d63c0918f282ab02a0928f79f97ccd5442e8140d96a27973ac5c6f0d')
    goals = keep(E / 'goals.tsv', 'inputs/goals.tsv',
        'c50180dd6b54efc52aa343a137ae945db0e68344551c84227dde6feb254fe4ec')
    assert theories.read_text().splitlines() == fixed['theories']
    assert goals.read_text().splitlines() == contract['workload']['goals']
    observations = keep(Path('/tmp/holyhammer-task10-evidence/observations.tsv'),
                        'inputs/observations.tsv')
    assert len(observations.read_text().splitlines()) == 8192
    checkpoints = {}
    for state, count in public_plan['arms']:
        original = '/tmp/holyhammer-task17-evidence/acceptance-v2/' + state + '.delta'
        target = keep(original, 'inputs/' + state + '.delta',
                      public_plan['files'][original])
        checkpoints[state] = dict(observations=count, sha256=sha(target),
                                  bytes=target.stat().st_size)
    candidates = keep(BASE / 'natural-candidates.tsv', 'inputs/candidates.tsv')
    recovery = PREV / 'recovered/blobs'
    readiness = keep(recovery /
        'b4320edf78c6a72d1328556b8e9522d5af537afe9444a9e2fbac50b743535dcd',
        'inputs/readiness-goals.tsv',
        'b4320edf78c6a72d1328556b8e9522d5af537afe9444a9e2fbac50b743535dcd')
    assert len(readiness.read_text().splitlines()) == 32
    audit = keep(recovery /
        '7da77c6b4d4ab01f8ad88faa09008035a6a980dbd8fa2d91e59280cc44b6f480',
        'inputs/retained.audit.jsonl',
        '7da77c6b4d4ab01f8ad88faa09008035a6a980dbd8fa2d91e59280cc44b6f480')
    semantics = audit_semantics(audit, candidates)

    # Retain the complete ordinary theory attachment, never a historical plan.
    fixed_files = {k: v for k, v in public_plan['files'].items()
                   if k.startswith(str(PREV / 'fixed-theories') + '/')}
    assert len(fixed_files) == 2995
    for original, h in fixed_files.items():
        assert sha(original) == h
    # That graph is already preserved/readback-verified in public-consumed.
    graph = graph_sources()
    assert not graph['missing'], graph['missing']
    pinned_sources, changed, untracked = {}, {}, []
    graphout = out / 'prepared/reference-graph'
    graphout.mkdir(parents=True)
    by_basename = {}
    for original, h in graph['files'].items():
        source = Path(original)
        relative = str(source.relative_to(W))
        target = graphout / source.name
        data = source.read_bytes()
        if source.suffix not in ('.ui', '.uo', '.dat'):
            pinned = git_bytes(relative)
            if pinned is not None:
                pinned_sources[relative] = digest(pinned)
                if pinned != data:
                    changed[relative] = dict(retained=h, pinned=digest(pinned))
                data = pinned
            else:
                untracked.append(relative)
        if target.name in by_basename and by_basename[target.name] != data:
            raise ValueError('ambiguous flat source graph: ' + target.name)
        by_basename[target.name] = data
    # Rewrite ALL edges; no required dependency points at a /tmp tree.
    for name, data in by_basename.items():
        if Path(name).suffix in ('.ui', '.uo'):
            rows = []
            for line in data.decode().splitlines():
                leaf = Path(line).name
                rows.append(str(graphout / leaf))
            data = ('\n'.join(rows) + '\n').encode()
        target = graphout / name
        target.write_bytes(data)
        retained[str(target.relative_to(out))] = sha(target)
    # Pin the natural module implementation/signatures, not candidate's inert
    # mlFeature extension. No product module can be in this graph.
    assert not any(n.startswith('hh') for n in graph['modules'])
    for n in ['mlThmData', 'mlNearestNeighbor', 'mlFeature', 'aiLib',
              'mlTacticData', 'smlExecute', 'smlLexer', 'smlRedirect']:
        assert n in graph['modules'], n
    original_adapter = (ref / 'Reference.sml').read_text()
    # Keep only shared output/file helpers and the post-timing audit exporter.
    # Do not compile unused matched/fixture/reference phase-timer setup into
    # the measured natural arm. No timing ratios have been observed.
    utilities = original_adapter.split('fun process_io ()')[0]
    exporter = 'fun dump path goals' + original_adapter.split(
        'fun dump path goals', 1)[1].split('fun run () = let', 1)[0]
    adapter = utilities + exporter
    driver = (HERE / 'reference.sml.in').read_text()
    assert driver.count('@REFERENCE_STRUCTURE@') == 1
    source = driver.replace('@REFERENCE_STRUCTURE@', adapter + 'end\n')
    (out / 'prepared/reference.sml').write_text(source)
    retained['prepared/reference.sml'] = sha(out / 'prepared/reference.sml')
    keep(HERE / 'reference.py', 'preparation/reference.py')
    keep(HERE / 'reference.sml.in', 'preparation/reference.sml.in')
    # Exact current normal executable/ordinary heaps: the clock/code-only child
    # is CANDIDATE-ONLY. Do not use its bootstrap or product code in reference.
    runtime = {}
    for name in ['bin/hol', 'bin/hol.state', 'bin/hol.state0',
                 'src/num/termination/numheap']:
        p = W / name
        runtime[name] = dict(sha256=sha(p), bytes=p.stat().st_size,
                            location=locations[str(p)])
    loss = {p: h for p, h in fixed['source_files'].items()
            if not Path(p).is_file()}
    manifest = dict(schema='task18-reference-preparation-v1', epoch=epoch,
        scope='refreshed-reference engineering PREPARATION, no native launch',
        launch_ready=False, pin=PIN, locations=locations, retained=retained,
        runtime=runtime, checkpoints=checkpoints, semantic_checks=semantics,
        graph=graph, pinned_sources=pinned_sources,
        source_substitutions=changed, generated_or_configured_sources=untracked,
        missing_original_fixed_metadata=loss,
        missing_learning_workload=not (BASE / 'learning-workload.json').is_file(),
        prepared_source_sha256=retained['prepared/reference.sml'],
        ordinary_attachment_files=len(fixed_files),
        required_before_launch=[
            'materialize/relocate ordinary attachment and shared runtime',
            'audit saved-state parents, ELF/shared-library executable closure',
            'narrow reference build/selftests with pinned mlFeature substitution',
            'fresh full-profile untimed features/frequencies/order/deps parity',
            'independent checked-proof reconstruction and state/ranking oracles',
            'same compatible pinned ordinary heap/theories for both arms',
            'finish complete driver/checker synthetic and zero-launch restart tests',
            'freeze exact commands, slots, resource identities and budget'])
    put(out / 'manifest.json', manifest)
    print(json.dumps(dict(epoch=str(out.relative_to(AGENT)),
                          retained_files=len(retained), launch_ready=False,
                          manifest_sha256=sha(out / 'manifest.json'))))


def verify(epoch):
    out = AGENT / 'artifacts/task31/reference-refresh' / epoch
    manifest = json.loads((out / 'manifest.json').read_text())
    for name, h in manifest['retained'].items():
        assert sha(out / name) == h, name
    plan = json.loads((out / 'predecessor/public-v2/plan.json').read_text())
    workflow = json.loads((out / 'predecessor/workflow-source.json').read_text())
    for filename, identities in [('public-consumed.tar.gz', plan['files']),
                                  ('workflow-consumed.tar.gz', workflow)]:
        archive_check(out / 'archives' / filename, identities)
    checks = audit_semantics(out / 'inputs/retained.audit.jsonl',
                             out / 'inputs/candidates.tsv')
    assert checks == manifest['semantic_checks']
    print('PASS retained readback/semantic export audit; native launches=0; '
          'launch_ready=false')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=['prepare', 'verify'])
    parser.add_argument('--epoch', required=True)
    args = parser.parse_args()
    if Path(args.epoch).name != args.epoch or args.epoch in ('.', '..'):
        parser.error('epoch must be a single new directory name')
    {'prepare': prepare, 'verify': verify}[args.action](args.epoch)
