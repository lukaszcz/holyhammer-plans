#!/usr/bin/env python3
"""Independent semantic preparation/readback. Never launches HOL or a build.

The native oracle uses pinned feature/kNN sources and retained slow MePo/MeSh
algorithms, not product scores or rankings. Raw checkpoints are parsed here,
without hhDeltaCodec. A prepared fixture is NOT a qualified fixture.
"""
import argparse
from collections import Counter, defaultdict
import hashlib
import json
import math
from pathlib import Path
import shutil
import struct
import tarfile
import zlib

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[4]
DEFAULT = (ROOT / '.agent-files/artifacts/task31/reference-refresh' /
           'reference-audit-003')
STATES = {'E': 0, 'R': 1024, 'G': 4096, 'M': 8192}
METHODS = ('knn', 'mepo', 'nb', 'mesh')
HASHES = {
    'retained.audit.jsonl':
        '7da77c6b4d4ab01f8ad88faa09008035a6a980dbd8fa2d91e59280cc44b6f480',
    'observations.tsv':
        'd859f4de9152ef19cae5932e42bd8b65252be6d9e75595816bd16eeed7bf46f3',
    'candidates.tsv':
        '5c36502a2f19f9ed74652a619c5d79e8ec9ca066d8905c22b44f1939154c7da9',
    'goals.tsv':
        'c50180dd6b54efc52aa343a137ae945db0e68344551c84227dde6feb254fe4ec',
    'theories.txt':
        '0638d201d63c0918f282ab02a0928f79f97ccd5442e8140d96a27973ac5c6f0d',
    'E.delta':
        '95090294e2c8c98f7928298dcc37b4d27716c50412ad2e30799b029f670359bb',
    'R.delta':
        'bb610b6a5ee4a1ca4b61b814a7e3a73e6cc202f396346042f1e7b8c5319bc6cf',
    'G.delta':
        '71b1e14befb13118196b5684ae460a16faba03e93c7d558417243bda843117a1',
    'M.delta':
        'cd571b2d0119f251711c298b0c569bf13faaf4924309710646cd405bce26fc5c',
}


def require(ok, message):
    if not ok:
        raise ValueError(message)


def sha(path):
    h = hashlib.sha256()
    with Path(path).open('rb') as stream:
        for block in iter(lambda: stream.read(1048576), b''):
            h.update(block)
    return h.hexdigest()


def put(path, value):
    with Path(path).open('x') as stream:
        json.dump(value, stream, indent=2, sort_keys=True)
        stream.write('\n')


def feature(text):
    value = 0
    for byte in text.encode():
        value = (263 * value + byte) % 792606555396977
    return value


def rows(path):
    with Path(path).open() as stream:
        return [json.loads(line) for line in stream]


def frame(text):
    return str(len(text.encode())) + ':' + text


def sequence(tag, values):
    return frame(tag) + ''.join(map(frame, values))


class Reader:
    """Bounded canonical unsigned LEB128 reader (not the product decoder)."""
    def __init__(self, data):
        self.data, self.pos = data, 0

    def take(self, n):
        require(0 <= n <= len(self.data) - self.pos, 'truncated wire')
        result = self.data[self.pos:self.pos + n]
        self.pos += n
        return result

    def u(self):
        value = 0
        for i in range(5):
            b = self.take(1)[0]
            require(i < 4 or b < 16, 'u32 overflow')
            value += (b & 127) << (7 * i)
            if b < 128:
                require(i == 0 or b != 0, 'noncanonical u32')
                return value
        raise ValueError('u32 overflow')

    def text(self):
        return self.take(self.u()).decode('utf-8')

    def many(self, fn):
        n = self.u()
        require(n <= 4194304 and n <= len(self.data) - self.pos,
                'wire count bound')
        return [fn() for _ in range(n)]


def checkpoint(data):
    """Decode all seven wire tables and verify envelope, refs and features.

    Native checking additionally compares neutral goal DAGs to checked HOL
    LIST_CONJ proofs. A checksum alone does not establish semantic validity.
    """
    require(len(data) >= 20 and data[:8] == b'HHDLTA01', 'wire magic')
    require(struct.unpack('>I', data[8:12])[0] == len(data) - 20,
            'wire length')
    require(data[-8:] == ('%08x' % zlib.crc32(data[:-8])).encode(),
            'wire CRC')
    r = Reader(data[12:-8])

    def descriptor():
        require([r.u(), r.u(), r.u()] == [1, 1, 1], 'descriptor version')
        schema, current = r.text(), r.text()
        closure = r.many(lambda: [r.text(), r.text()])
        namespace = r.many(lambda: [r.text(), r.text(), r.text()])
        flag = r.u()
        require(flag in (0, 1), 'session tag')
        session = r.text() if flag else None
        return dict(schema=schema, current=current, closure=closure,
                    namespace=namespace, session=session)

    descriptors = r.many(descriptor)
    strings = []

    def front():
        n, k = r.u(), r.u()
        prev = strings[-1].encode() if strings else b''
        suffix = r.take(k)
        require(n <= len(prev), 'prefix bound')
        require(not suffix or n == len(prev) or prev[n] != suffix[0],
                'nonlongest prefix')
        s = (prev[:n] + suffix).decode()
        strings.append(s)
        return s

    r.many(front)
    require(len(set(strings)) == len(strings), 'duplicate wire strings')
    next_string = 0

    def string():
        nonlocal next_string
        i = r.u()
        require(i < len(strings) and i <= next_string, 'string ref order')
        next_string = max(next_string, i + 1)
        return strings[i]

    nodes = []

    def ref():
        i = r.u()
        require(i < len(nodes), 'node ref not backward')
        return i

    def node():
        tag = r.take(1).decode()
        if tag == 'v':
            result = (tag, string())
        elif tag == 't':
            result = (tag, string(), string(), tuple(r.many(ref)))
        elif tag == 'F':
            result = (tag, string(), ref())
        elif tag == 'B':
            result = (tag, r.u(), ref())
        elif tag == 'C':
            result = (tag, string(), string(), ref())
        elif tag in ('A', 'L'):
            result = (tag, ref(), ref())
        else:
            raise ValueError('node tag')
        nodes.append(result)
        return result

    r.many(node)

    def at(table, i):
        require(i < len(table), 'table ref out of range')
        return table[i]

    hints = r.many(lambda: (r.u(), r.u(), string()))
    for d, g, _ in hints:
        at(descriptors, d)
        at(nodes, g)  # Hints address neutral term nodes, not goal rows.
    goals = r.many(lambda: (r.many(lambda: at(nodes, r.u())),
                           at(nodes, r.u())))
    # Retain node numbers, not expanded trees, for exact independent rendering.
    # Re-read goals' roots through a node-to-index map (nodes are unique).
    require(len(set(nodes)) == len(nodes), 'duplicate neutral node')
    ids = {n: i for i, n in enumerate(nodes)}
    goals = [([ids[h] for h in hs], ids[c]) for hs, c in goals]

    def document():
        d, compatibility, g = r.u(), string(), r.u()
        at(descriptors, d)
        at(goals, g)
        fs = r.many(string)
        require(fs == sorted(set(fs)), 'document string features')
        return dict(descriptor=d, compatibility=compatibility, goal=g,
                    strings=fs, features=sorted(set(map(feature, fs))))

    documents = r.many(document)

    def proof():
        d = r.u()
        at(documents, d)
        ps = r.many(r.u)
        for g in ps:
            at(goals, g)
        provenance = r.many(string)
        return dict(document=d, premises=ps, provenance=provenance)

    proofs = r.many(proof)
    require(r.pos == len(r.data) and next_string == len(strings),
            'wire trailing bytes/unused strings')
    return dict(descriptors=descriptors, nodes=nodes, goals=goals,
                hints=hints, documents=documents, proofs=proofs)


def goal_text(image, index):
    """Independent bottom-up local DAG numbering and decimal framing."""
    definitions, interned, memo = [], {}, {}

    def emit(old):
        if old in memo:
            return memo[old]
        node = image['nodes'][old]
        tag, rest = node[0], list(node[1:])
        if tag == 't':
            rest = rest[:2] + [emit(i) for i in rest[2]]
        elif tag in ('F', 'B'):
            rest[1] = emit(rest[1])
        elif tag == 'C':
            rest[2] = emit(rest[2])
        elif tag in ('A', 'L'):
            rest = list(map(emit, rest))
        key = (tag, *rest)
        if key not in interned:
            interned[key] = len(definitions)
            definitions.append(frame(sequence(tag, list(map(str, rest)))))
        memo[old] = interned[key]
        return memo[old]

    hs, c = image['goals'][index]
    hyps = [str(emit(h)) for h in hs]
    conclusion = str(emit(c))
    return sequence('goal-dag', [frame('nodes') + ''.join(definitions),
                                  sequence('hyp', hyps), conclusion])


def state_projection(image):
    """All active counts, DF, exact documents/proofs and payload arithmetic."""
    goals = {i: goal_text(image, i) for i in range(len(image['goals']))}
    documents = {}
    for i, d in enumerate(image['documents']):
        desc = image['descriptors'][d['descriptor']]
        documents[i] = sequence('document', [d['compatibility'],
            desc['schema'], goals[d['goal']],
            sequence('features', d['strings'])])
    df, counts, observations, premises_seen = Counter(), {}, [], set()
    payload, incidences = 0, 0
    for d in image['documents']:
        df.update(d['features'])
    for p in image['proofs']:
        d = image['documents'][p['document']]
        ps = sorted(goals[g] for g in p['premises'])
        require(len(set(ps)) == len(ps), 'duplicate proof premises')
        for g in p['premises']:
            # Fixed supports are independently checked non-pure natively.
            key = goals[g]
            total, freq = counts.setdefault(key, [0, Counter()])
            counts[key][0] = total + 1
            freq.update(d['features'])
        premises_seen.update(ps)
        observations.append(dict(document=documents[p['document']],
                                 premises=ps, effective=ps, active=True))
        incidences += len(ps) * len(d['features'])
        payload += 8 * (1 + len(ps))
        payload += sum(len(frame(s).encode()) for s in p['provenance'])
    payload += sum(len(frame(g).encode()) for g in premises_seen)
    payload += sum(len(d.encode()) for d in documents.values())
    return dict(usage=dict(observations=len(observations),
        documents=len(documents), active=len(observations),
        incidences=incidences, payload_bytes=payload),
        df=dict(total=len(documents), frequencies=sorted(df.items())),
        counts=[(g, dict(total=t, frequencies=sorted(f.items())))
                for g, (t, f) in sorted(counts.items())],
        documents=sorted((dict(identity=identity,
            features=image['documents'][i]['features'])
            for i, identity in documents.items()), key=lambda d: d['identity']),
        observations=sorted(observations, key=lambda o: (o['document'],
                                                        o['premises'])))


def snapshot_projection(p):
    """Exact framing consumed by candidate.sml.in, from independent counts."""
    def seq(fn, values):
        return frame(''.join(frame(fn(v)) for v in values))

    def num(n):
        return frame(str(n))

    def sparse(values):
        return seq(lambda v: num(v[0]) + num(v[1]), values)

    def premise(v):
        name, counts = v
        return (frame(name) + num(counts['total']) +
                sparse(counts['frequencies']))

    def observation(v):
        return (frame(v['document']) + seq(frame, v['premises']) +
                seq(frame, v['effective']) + ('1' if v['active'] else '0'))

    u = p['usage']
    return (seq(num, [u[k] for k in ('observations', 'documents', 'active',
                                    'incidences', 'payload_bytes')]) +
            num(p['df']['total']) + sparse(p['df']['frequencies']) +
            seq(premise, p['counts']) + seq(observation, p['observations']))


def static_audit(inputs):
    for name, expected in HASHES.items():
        require(sha(inputs / name) == expected, 'fixed input hash: ' + name)
    audit = rows(inputs / 'retained.audit.jsonl')
    context = [r for r in audit if r['kind'] == 'context']
    admitted = [r for r in audit if r['kind'] == 'candidate']
    raw = [r for r in audit if r['kind'] == 'raw']
    rankings = [r for r in audit if r['kind'] == 'ranking']
    require(len(context) == 1 and context[0]['current'] == 'ReferenceContext',
            'fixed context')
    require(len(admitted) == 27587 and len(raw) == 29376, 'population')
    seen, selected = set(), []
    for r in raw:
        if r['goal_group'] not in seen and r['uptodate']:
            selected.append(r)
        seen.add(r['goal_group'])
    selected.reverse()
    require([r['name'] for r in selected] == [r['name'] for r in admitted],
            'admission/native order')
    for a, b in zip(admitted, selected):
        expected = sorted(set(map(feature, b['string_features'])))
        require(a['features'] == expected,
                'literal features')
    encoded = ''.join(r['name'] + '\t' + ','.join(map(str, r['features'])) +
                      '\n' for r in admitted)
    require(encoded.encode() == (inputs / 'candidates.tsv').read_bytes(),
            'exact candidate TSV')
    df = Counter(f for r in admitted for f in r['features'])
    weights = dict(context[0]['weights'])
    require(df.keys() == weights.keys(), 'baseline DF keys')
    require(all(math.isclose(weights[f],
        (math.log(len(admitted)) - math.log(n)) ** 6,
        rel_tol=2e-10, abs_tol=2e-10) for f, n in df.items()), 'TFIDF')
    goalids = [s.split('\t')[0] for s in
               (inputs / 'goals.tsv').read_text().splitlines()]
    require([r['goal'] for r in rankings] == goalids, 'goal order')
    deps = {r['name']: r['dependencies'] for r in admitted}
    for r in rankings:
        expanded = list(dict.fromkeys(x for name in r['neighbors']
                                     for x in [name] + deps[name]))[:128]
        require(expanded == r['expanded'], 'ordinary dependency order')
    observations = [s.split('\t') for s in
                    (inputs / 'observations.tsv').read_text().splitlines()]
    require(len(observations) == 8192, 'full observations')
    states = {}
    for state, n in STATES.items():
        im = checkpoint((inputs / (state + '.delta')).read_bytes())
        require(len(im['proofs']) == n and len(im['documents']) == n,
                'checkpoint population')
        expected = Counter(tuple(map(int, row[1].split(',')))
                           for row in observations[:n])
        require(Counter(tuple(d['features']) for d in im['documents']) ==
                expected, 'checkpoint prefix feature multiset')
        states[state] = state_projection(im)
    return dict(launch_ready=False, native_qualified=False,
                admitted=len(admitted), raw=len(raw), goals=goalids,
                states=states, input_hashes=HASHES,
                independent_term_extraction=False,
                checked_list_conj_all8192=False,
                independent_all_method_ranking_parity=False)


def extract_oracles(source, destination):
    """Retain only independent algorithm/metadata definitions, not old drivers.

    OracleMeshData's product capture/cache tail and OracleMePo's unused product
    fetch constructor are excluded. Each edit is unique/fail-closed.
    """
    archive = source / 'archives/public-consumed.tar.gz'
    require(sha(archive) ==
        '1fd21b01c661fef30feb8f32305bd5f9b0239e6ab3750bd7cba894a8ee098b1a',
        'oracle archive hash')
    prefix = ('tmp/holyhammer-task18-repair/src/AI/machine_learning/'
              'reference/gate-oracle/')
    names = ['OracleMePo.sml', 'OracleMesh.sml', 'OracleMeshData.sml',
             'OracleNearestNeighbor.sml']
    provenance = {}
    with tarfile.open(archive) as tar:
        for name in names:
            data = tar.extractfile(prefix + name).read()
            text = data.decode()
            if name == 'OracleMeshData.sml':
                end = text.index('\nfun dependencies name =')
                text = text[:end] + '\nend\n'
            elif name == 'OracleMePo.sml':
                a = text.index('\nfun create_context_for current ')
                b = text.index('\nfun context_thmids ', a)
                text = text[:a] + text[b:]
                text = text.replace('hhStature.stature', 'QualStature.stature')
            elif name == 'OracleNearestNeighbor.sml':
                text = text[:text.index('\n(* ----------------------------',
                    text.index('fun thmknn_wdep'))] + '\nend\n'
            require('hhNB' not in text and 'hhThmData' not in text and
                    'hhStature' not in text, 'product oracle dependency')
            (destination / name).write_text(text)
            provenance[name] = dict(member=prefix + name,
                original_sha256=hashlib.sha256(data).hexdigest(),
                prepared_sha256=sha(destination / name))
    feature_source = source / 'prepared/reference-graph/mlFeature.sml'
    require(sha(feature_source) ==
        '817b5da556a1870ff8b8b84297a337ed52f81e70d2bb5e1a5bfc2f7da53e0d25',
        'pinned feature source')
    text = feature_source.read_text().replace(
        'structure mlFeature :> mlFeature =', 'structure QualFeature =')
    (destination / 'QualFeature.sml').write_text(text)
    # The only independent-feature change is a structure name/signature removal.
    provenance['QualFeature.sml'] = dict(original_sha256=sha(feature_source),
        prepared_sha256=sha(destination / 'QualFeature.sml'))
    helper = source / 'drivers/reference/Reference.sml'
    text = helper.read_text()
    # Exclude unused matched/timer/fixture/runner code.
    start = text.index('fun dump path goals ')
    end = text.index('\nfun run ()', start)
    helpers = text[text.index('fun lines path'):text.index('fun emit fields')]
    text = ('structure QualDump = struct\nopen HolKernel boolLib aiLib\n' +
            helpers + text[start:end] + '\nend\n')
    text = text.replace('mlFeature.', 'QualFeature.').replace(
        'mlNearestNeighbor.', 'OracleNearestNeighbor.')
    (destination / 'QualDump.sml').write_text(text)
    product = text.replace('structure QualDump =', 'structure ProductDump =')
    product = product.replace('QualFeature.', 'mlFeature.').replace(
        'OracleNearestNeighbor.', 'mlNearestNeighbor.')
    (destination / 'ProductDump.sml').write_text(product)
    provenance['QualDump.sml'] = dict(original_sha256=sha(helper),
        prepared_sha256=sha(destination / 'QualDump.sml'))
    return provenance


def prepare(source, out):
    out.mkdir(parents=True, exist_ok=False)
    audit = static_audit(source / 'inputs')
    (out / 'oracle').mkdir()
    (out / 'preparation').mkdir()
    for name in ('semantics.py', 'test_semantics.py'):
        shutil.copyfile(HERE / name, out / 'preparation' / name)
    provenance = extract_oracles(source, out / 'oracle')
    shutil.copyfile(HERE / 'qualification.sml', out / 'qualification.sml')
    shutil.copyfile(HERE / 'qualification-candidate.sml',
                    out / 'qualification-candidate.sml')
    common = (HERE / 'qualification.sml').read_text().split(
        '(* Ordinary simp metadata,')[0]
    (out / 'qualification-common.sml').write_text(common)
    # A native runner loads the ordinary modules before use; no compiled driver
    # or oracle is silently reused from a predecessor object tree.
    prefix = '\n'.join('val _ = load ' + json.dumps(m) + ';' for m in
        ['mlThmData', 'mlNearestNeighbor', 'testutils', 'BasicProvers',
         'DefnBaseCore', 'TypeBase', 'ThmSetData']) + '\n'
    prefix += 'val _ = use "qualification.sml";\n'
    graph = ('val _ = loadPath := valOf (OS.Process.getEnv "HHSEM_GRAPH")'
             ' :: !loadPath;\n')
    (out / 'selftest.sml').write_text(graph + prefix)
    (out / 'candidate-selftest.sml').write_text(prefix.replace(
        'use "qualification.sml"', 'use "qualification-candidate.sml"'))
    put(out / 'static.json', audit)
    identities = {str(p.relative_to(out)): sha(p) for p in out.rglob('*')
                  if p.is_file()}
    put(out / 'manifest.json', dict(schema=1, launch_ready=False,
        native_qualified=False, source=str(source.resolve()), files=identities,
        inputs={str((source / 'inputs' / n).resolve()): h
                for n, h in HASHES.items()}, oracle_provenance=provenance,
        driver_sha256=sha(HERE / 'semantics.py')))
    return dict(prepared=str(out), launch_ready=False, native_qualified=False)


def verify_preparation(out):
    m = json.loads((out / 'manifest.json').read_text())
    for p, h in m['files'].items():
        require(sha(out / p) == h, 'prepared identity: ' + p)
    for p, h in m['inputs'].items():
        require(sha(p) == h, 'input identity: ' + p)
    return m


def duplicate_namespace_rows(records):
    """Only rejected namespace aliases may differ in global hash-table order.

    Every such goal group must already occur in the ordinary raw traversal;
    no namespace row may be admitted. All fields remain exact per name.
    Ordinary raw/admitted traversal and every ranking stay order-sensitive.
    """
    groups = set()
    ordinary, aliases = [], []
    for row in records:
        name = row.get('name', '')
        if row['kind'] == 'raw' and name.startswith('namespace_tagTheory.'):
            require(row['goal_group'] in groups and row['uptodate'] is True,
                    'namespace row is not a rejected ordinary alias')
            aliases.append(row)
        else:
            require(not (row['kind'] == 'candidate' and
                    name.startswith('namespace_tagTheory.')),
                    'namespace admission is order-sensitive')
            ordinary.append(row)
            if row['kind'] == 'raw':
                groups.add(row['goal_group'])
    require(len({r['name'] for r in aliases}) == len(aliases),
            'duplicate namespace alias name')
    return ordinary + sorted(aliases, key=lambda r: r['name'])


def compare_export(fixed, fresh):
    """Exact semantic rows; rejected namespace aliases keyed by name only."""
    wanted = duplicate_namespace_rows(rows(fixed))
    got = duplicate_namespace_rows(rows(fresh))
    require(len(wanted) == len(got), 'export row count')
    for i, (a, b) in enumerate(zip(wanted, got)):
        if a['kind'] == 'context':
            a, b = dict(a), dict(b)
            wa, wb = a.pop('weights'), b.pop('weights')
            require(len(wa) == len(wb) and all(
                f == g and math.isclose(x, y, rel_tol=2e-10, abs_tol=2e-10)
                for (f, x), (g, y) in zip(wa, wb)), 'export TFIDF')
        require(a == b, 'export exact mismatch at row ' + str(i))


def native_rows(path):
    # Native stdout is retained separately. Semantic files are JSONL only.
    result = rows(path)
    require(result and result[-1] == {'kind': 'complete'},
            'missing qualification completion')
    return result[:-1]


def check_oracle(out, directory):
    """Validate full native oracle output, not candidate-generated fixtures."""
    manifest = verify_preparation(out)
    inputs = Path(manifest['source']) / 'inputs'
    compare_export(inputs / 'retained.audit.jsonl', directory / 'corpus.jsonl')
    records = native_rows(directory / 'oracle.jsonl')
    facts = [r for r in records if r['kind'] == 'fact']
    obs = [r for r in records if r['kind'] == 'observation']
    ranks = [r for r in records if r['kind'] == 'ranking']
    candidates = (inputs / 'candidates.tsv').read_text().splitlines()
    names = [line.split('\t')[0] for line in candidates]
    require([r['name'] for r in facts] == names,
            'native fact order')
    require(len(obs) == 8192 and [r['index'] for r in obs] == list(range(8192)),
            'all checked observations')
    original = (inputs / 'observations.tsv').read_text().splitlines()
    for r, line in zip(obs, original):
        require(r['checked'] is True and r['anonymous'] is True,
                'unchecked observation')
        require(','.join(r['premises']) + '\t' +
                ','.join(map(str, r['features'])) == line,
                'checked prefix differs from fixed observations')
    named = {r['name']: r for r in facts}
    for state, n in STATES.items():
        image = checkpoint((inputs / (state + '.delta')).read_bytes())
        expected = set()
        for r in obs[:n]:
            ps = tuple(sorted(named[name]['goal'] for name in r['premises']))
            require(all(not named[name]['pure'] for name in r['premises']),
                    'fixed support purity')
            expected.add((r['goal'], tuple(r['strings']), ps))
        actual = set((goal_text(image,
            image['documents'][p['document']]['goal']),
            tuple(image['documents'][p['document']]['strings']),
            tuple(sorted(goal_text(image, g) for g in p['premises'])))
            for p in image['proofs'])
        require(len(expected) == n and actual == expected,
                'raw checkpoint differs from checked prefix: ' + state)
    goalids = json.loads((out / 'static.json').read_text())['goals']
    expected_keys = {(s, m, g) for s in STATES for m in METHODS
                     for g in goalids}
    keys = [(r['state'], r['method'], r['goal']) for r in ranks]
    require(len(keys) == 128 and set(keys) == expected_keys,
            'independent 16-arm/eight-goal coverage')
    require(all(r['limit'] == 128 for r in ranks), 'rank limit')
    fixed_goals = {r['goal']: sorted(set(map(feature, r['string_features'])))
                   for r in rows(inputs / 'retained.audit.jsonl')
                   if r['kind'] == 'ranking'}
    require(all(r['features'] == fixed_goals[r['goal']] for r in ranks),
            'oracle goal features')
    allowed = ('fact', 'observation', 'ranking')
    require(all(r['kind'] in allowed for r in records),
            'unexpected oracle records')
    return ranks


def check_candidate(out, oracle, candidate, arms=None, oracle_rankings=None):
    """All singleton public-file-restore arms, including ordinary isolation.

    oracle_rankings, when supplied by main, is its just-verified native oracle.
    """
    ranks = (check_oracle(out, oracle) if oracle_rankings is None
             else oracle_rankings)
    expected = {(r['state'], r['method'], r['goal']): r['ranking']
                for r in ranks}
    features = {r['goal']: r['features'] for r in ranks}
    static = json.loads((out / 'static.json').read_text())
    manifest = verify_preparation(out)
    compare_export(Path(manifest['source']) / 'inputs/retained.audit.jsonl',
                   candidate / 'corpus.jsonl')
    compared = 0
    for state, n in STATES.items():
        for method in METHODS:
            if arms is not None and (state, method) not in arms:
                continue
            path = candidate / (state + '-' + method + '.jsonl')
            rr = native_rows(path)
            ranks = [r for r in rr if r['kind'] == 'public-ranking']
            require([r['goal'] for r in ranks] == static['goals'],
                    'public full8/order')
            for r in ranks:
                require(r['ranking'] == expected[state, method, r['goal']] and
                        r['features'] == features[r['goal']],
                        'independent public ranking/goal feature parity')
                compared += 1
            control = [r for r in rr if r['kind'] == 'restore']
            require(control == [dict(kind='restore', state=state, method=method,
                result='loaded' if method in ('nb', 'mesh') else 'skipped',
                active=n if method in ('nb', 'mesh') else 0)], 'public restore')
            if method in ('nb', 'mesh'):
                values = [r for r in rr if r['kind'] == 'state']
                require(len(values) == 1, 'one exact state')
                actual = values[0]['projection']
                want = static['states'][state]
                # Native diagnostics may have a different map traversal order.
                require(actual == want, 'independent exact state/counts/DF')
            else:
                require([r for r in rr if r['kind'] == 'isolation'] ==
                        [dict(kind='isolation', captures=0)],
                        'ordinary learned isolation')
    full = compared == 128
    return dict(native_qualified=full, launch_ready=False, comparisons=compared,
                checked_list_conj_all8192=True,
                independent_term_extraction=True,
                independent_all_method_ranking_parity=full,
                note='semantic qualification only; runtime/clock/controller '
                     'and resource preflight remain separate')


def freeze_oracle_reuse(out, parent, epoch):
    """Explicit, immutable reuse of a product-independent successful process.

    No candidate result participates in this decision or changes an oracle.
    Object path relocations belong to the separately verified runtime closure.
    """
    out, parent, epoch = out.resolve(), parent.resolve(), epoch.resolve()
    old = verify_preparation(parent)
    c = old['native']
    require('oracle_reuse' not in c, 'reuse must name original native oracle')
    previous = Path(c['epoch'])
    oracle = Path(c['oracle'])
    check_native_receipts(parent, oracle, Path(c['candidate']), previous,
                          arms=[])
    # Full oracle semantics are checked once by check_candidate, using these
    # identical independent sources. Do not repeat that expensive audit here.
    current = json.loads((out / 'parent-manifest.json').read_text())
    require(current['inputs'] == old['inputs'], 'reuse fixed input identities')
    pairs = []
    names = ['qualification.sml', 'qualification-common.sml',
             'selftest.sml', 'static.json', 'attachment-audit.json']
    names += [str(p.relative_to(parent))
              for p in sorted((parent / 'oracle').glob('*.sml'))]
    for name in names:
        pairs.append([str(parent / name), str(out / name)])
    for name in ['bin/hol', 'bin/hol.state', 'bin/hol.state0',
                 'src/num/termination/numheap']:
        pairs.append([str(previous / 'work/candidate' / name),
                      str(epoch / 'work/candidate' / name)])
    graph = previous / 'work/reference-graph'
    for path in sorted(graph.rglob('*')):
        if path.is_file() and path.suffix not in ('.ui', '.uo'):
            pairs.append([str(path), str(epoch / 'work/reference-graph' /
                                        path.relative_to(graph))])
    identities = {}
    for left, right in pairs:
        require(sha(left) == sha(right), 'oracle reuse unequal: ' + right)
        identities[left], identities[right] = sha(left), sha(right)
    receipt = previous / 'qualification' / c['labels']['oracle']
    retained = [parent / 'manifest.json']
    retained += list(oracle.glob('*.jsonl')) + list(receipt.iterdir())
    for root in (previous, epoch):
        retained += [root / name for name in (
            'preparation.json', 'qualification/complete.json',
            'runtime/build.json', 'runtime/closure.json')]
    for path in retained:
        if path.is_file():
            identities[str(path)] = sha(path)
    return dict(schema=1, preparation=str(parent), runtime=str(previous),
        oracle=str(oracle), identities=identities, equal_pairs=pairs,
        reason='identical fixed inputs, independent oracle sources, ordinary '
               'runtime, reference source graph and theory attachment; '
               'candidate-only namespace identity fix is not oracle input')


def validate_oracle_reuse(out, controls):
    reuse = controls['oracle_reuse']
    require(reuse['schema'] == 1 and
            reuse['oracle'] == controls['oracle'], 'oracle reuse controls')
    for path, digest in reuse['identities'].items():
        require(sha(path) == digest, 'oracle reuse identity: ' + path)
    for left, right in reuse['equal_pairs']:
        require(sha(left) == sha(right), 'oracle reuse equality: ' + right)
    parent = Path(reuse['preparation'])
    prior = verify_preparation(parent)['native']
    require('oracle_reuse' not in prior and
            prior['epoch'] == reuse['runtime'] and
            prior['oracle'] == controls['oracle'], 'original oracle controls')
    # Reconstruct the whole attestation, not just caller-supplied pairs.
    expected = freeze_oracle_reuse(out, parent, Path(controls['epoch']))
    require(reuse == expected, 'incomplete oracle reuse attestation')


def check_native_receipts(out, oracle, candidate, runtime, arms=None):
    """Read-only runtime.py.run receipt audit; never invoke its runner."""
    complete = json.loads((runtime / 'qualification/complete.json').read_text())
    require(complete['qualified'] is True, 'runtime qualification incomplete')
    manifest = verify_preparation(out)
    source = manifest['source']
    controls = manifest['native']
    require(Path(controls['epoch']) == runtime and
            Path(controls['oracle']) == oracle.resolve() and
            Path(controls['candidate']) == candidate.resolve(),
            'frozen native output/runtime controls')
    require(sha(controls['paths']) == controls['paths_sha256'],
            'frozen theory paths')
    inputs = str((Path(source) / 'inputs').resolve())
    selected = [(s, m) for s in STATES for m in METHODS] if arms is None \
        else arms
    require(len(set(selected)) == len(selected) and
            all(s in STATES and m in METHODS for s, m in selected),
            'invalid/duplicate receipt arms')
    if 'oracle_reuse' in controls:
        validate_oracle_reuse(out, controls)
        processes = selected
    else:
        processes = [(None, None)] + selected
    for state, method in processes:
        arm = 'oracle' if state is None else state + '-' + method
        label = controls['labels'][arm]
        receipt = runtime / 'qualification' / label
        start = json.loads((receipt / 'started.json').read_text())
        end = json.loads((receipt / 'exit.json').read_text())
        require(end['returncode'] == 0 and end['output_sha256'] ==
                sha(receipt / 'output.log'), 'native completion/log identity')
        require(Path(start['cwd']).resolve() == out.resolve(), 'native cwd')
        heap = runtime / ('work/candidate/bin/hol.state' if state is None else
                          'runtime/candidate-clock.state')
        expected = [str(runtime / 'work/candidate/bin/hol'), 'run',
                    '--holstate=' + str(heap), '--minheap=4096',
                    '--maxheap=4096', '--gcthreads=1',
                    'selftest' if state is None else 'candidate-selftest']
        require(start['inner_argv'] == expected, 'native command/heap boundary')
        env = start['environment']
        require(env['HHSEM_INPUTS'] == inputs and
                env['HHREF_PATHS'] == controls['paths'] and
                env['HHSEM_OUTPUT'] ==
                str((oracle if state is None else candidate).resolve()),
                'native fixed inputs/output')
        if state is None:
            require(env['HHSEM_GRAPH'] == str(runtime / 'work/reference-graph'),
                    'pinned ordinary graph')
        else:
            require(env['HHREF_STATE'] == state and
                    env['HHREF_METHOD'] == method,
                    'native singleton state/method controls')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest='command', required=True)
    p = sub.add_parser('prepare')
    p.add_argument('--source', type=Path, default=DEFAULT)
    p.add_argument('--out', type=Path, required=True)
    p = sub.add_parser('verify')
    p.add_argument('--out', type=Path, required=True)
    p = sub.add_parser('check')
    p.add_argument('--out', type=Path, required=True)
    p.add_argument('--oracle', type=Path, required=True)
    p.add_argument('--candidate', type=Path, required=True)
    p.add_argument('--runtime', type=Path, required=True)
    p.add_argument('--fixture', type=Path, required=True)
    args = parser.parse_args()
    if args.command == 'prepare':
        value = prepare(args.source, args.out)
    elif args.command == 'verify':
        verify_preparation(args.out)
        value = dict(identities_verified=True, native_qualified=False,
                     launch_ready=False)
    else:
        check_native_receipts(args.out, args.oracle, args.candidate,
                              args.runtime.resolve())
        rankings = check_oracle(args.out, args.oracle)
        value = check_candidate(args.out, args.oracle, args.candidate,
                                oracle_rankings=rankings)
        static = json.loads((args.out / 'static.json').read_text())
        evidence = {str(p.resolve()): sha(p)
                    for directory in (args.oracle, args.candidate)
                    for p in directory.glob('*.jsonl')}
        fixture = dict(value, evidence=evidence,
            checker_sha256=sha(Path(__file__)),
            receipt_controls=verify_preparation(args.out)['native'],
            preparation_sha256=sha(args.out / 'manifest.json'),
            rankings=rankings,
            snapshots={s: snapshot_projection(v)
                       for s, v in static['states'].items()})
        # A qualified fixture is published only after every independent check.
        put(args.fixture, fixture)
    print(json.dumps(value, sort_keys=True))


if __name__ == '__main__':
    main()
