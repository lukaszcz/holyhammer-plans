"""Layout/charged-scratch walk of one already-public-validated R owner.

This is not a semantic validator, qualification, heap measurement or profiler.
It mirrors V2Syntax.parse reserve/release order without materializing tables.
"""
from pathlib import Path
from collections import Counter
import hashlib
import json

MAIN = Path('/home/lukasz/work/HOL/worktrees/holyhammer')
A = MAIN / '.agent-files/task18-lifecycle'
HERE = Path(__file__).resolve().parent
INPUT = A / '.agent-files/task18-v2-producer-001/materials/states/R.delta'
COUNTS = MAIN / ('.agent-files/tasks/evidence/TASK_18/structured-codec-001/'
                 'producer-scratch-analysis-001/R-COUNTS.json')
data = INPUT.read_bytes()
digest = hashlib.sha256(data).hexdigest()
assert digest == ('106c49030571797f1887d44ad5dc6aca15'
                  'b59093a754a0c01e12948891a49bf8')
assert data[:8] == b'HHDLTA02'
word = lambda pos: int.from_bytes(data[pos:pos+4], 'big')
assert word(8) == len(data)-20 and word(12) == 1 and word(16) == 1
start, length = 24, word(20)
assert word(start+length) == 0 and start+length+12 == len(data)
assert data[start:start+8] == b'HHDLTA02'
pos, stop = start+12, start+length-8
assert word(start+8) == stop-(start+12)

live = peak = 0
peak_at = None
charges = Counter()
counts = Counter()
snapshots = []


def reserve(n, label):
    global live, peak, peak_at
    assert 0 <= n <= 33554432-live
    live += n
    charges[label] += n
    if live > peak:
        peak, peak_at = live, dict(label=label, position=pos)


def release(n, label):
    global live
    assert 0 <= n <= live
    live -= n
    charges[label] -= n


def u():
    global pos
    assert pos+4 <= stop
    value = word(pos)
    pos += 4
    return value


def text(label, signed=False):
    global pos
    n = u()
    assert n <= stop-pos
    reserve(n+64, label)
    pos += n
    if signed:
        counts['numeric_feature_text_bytes'] += n
        release(n+64, label)
    else:
        counts['atom_bytes'] += n


def many(label, read):
    n = u()
    assert n <= (stop-pos)//4
    reserve(56*n+32, label)
    for i in range(n):
        read(i)
    release(48*n, label)
    return n


def table(label, read):
    counts[label] = many(label+'.vector', read)
    snapshots.append(dict(after=label, retained=live, peak=peak))


reserve(4096, 'checksum')
release(4096, 'checksum')
table('atoms', lambda _: text('atoms.payload'))


def descriptor(_):
    reserve(64, 'descriptors.payload')
    u(); u()
    present = u()
    assert present in (0, 1)
    if present:
        u()


table('descriptors', descriptor)


def typ(_):
    reserve(64, 'types.payload')
    tag = u()
    if tag == 0:
        u()
    else:
        assert tag == 1
        counts['type_operators'] += 1
        u(); u()
        counts['type_edges'] += many('types.arguments', lambda _: u())


table('types', typ)


def term(_):
    reserve(64, 'terms.payload')
    tag = u()
    assert tag in range(5)
    for _ in range(3 if tag == 2 else 2):
        u()


table('terms', term)


def goal(_):
    reserve(48, 'goals.payload')
    counts['hyp_edges'] += many('goals.hypotheses', lambda _: u())
    u()


table('goals', goal)


def binding(_):
    reserve(48, 'bindings.payload')
    u(); u(); u()


table('bindings', binding)


def document(_):
    reserve(80, 'documents.payload')
    u()
    assert u() in (0, 1)
    u()
    counts['raw_edges'] += many('documents.raw', lambda _: u())
    counts['feature_edges'] += many('documents.numeric',
        lambda _: text('documents.signed_text', signed=True))


table('documents', document)


def row(_):
    reserve(80, 'rows.payload')
    u()
    counts['premise_edges'] += many('rows.premises', lambda _: u())
    counts['origin_edges'] += many('rows.origins', lambda _: u())
    u(); u(); u()


table('rows', row)
assert pos == stop
prior = json.loads(COUNTS.read_text())
assert all(counts[k] == v for k, v in prior['counts'].items())
assert live == prior['parser_retained_charge_total']
source = A / 'src/holyhammer/hhLearnDelta.sml'
result = dict(
    input=str(INPUT), sha256=digest, wire_bytes=len(data),
    source=str(source), source_sha256=hashlib.sha256(
        source.read_bytes()).hexdigest(),
    prior_counts=str(COUNTS), counts=dict(counts),
    retained_charge_bytes=live, peak_charge_bytes=peak,
    peak_at=peak_at, table_snapshots=snapshots,
    net_charges_by_site=dict(charges), limit=33554432,
    scope='Exact current V2Syntax.parse meter charges, first/only owner. '
          'Excludes later prepare/materializer/certificates and actual heap.',
    extrapolation={
        'G4096_naive_4x_R_peak': peak*4,
        'M8192_naive_8x_R_peak': peak*8,
        'warning': 'Linear scenarios only, not actual G/M counts or bounds. '
                   'Shared atoms/types/terms can grow sublinearly; refs vary.'})
target = HERE / 'R-PARSE-SCRATCH.json'
with target.open('x') as stream:
    json.dump(result, stream, indent=2)
    stream.write('\n')
print(json.dumps(dict(retained=live, peak=peak, peak_at=peak_at,
                      counts=dict(counts)), sort_keys=True))
