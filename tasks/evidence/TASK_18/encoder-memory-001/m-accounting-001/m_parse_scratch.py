"""Layout/charged-scratch walk of the retained diagnostic M wire.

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
INPUT = A / '.agent-files/task18-v2-producer-005/materials/states/M.rejected-wire'
data = INPUT.read_bytes()
digest = hashlib.sha256(data).hexdigest()
assert digest == ('6785fa0b206d2f11756e47d2941537d65'
                  '0f6ec412e061c1bc83eb64f899db883')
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
first_failure = None
charges = Counter()
counts = Counter()
snapshots = []


def reserve(n, label):
    global live, peak, peak_at, first_failure
    assert n >= 0
    if first_failure is None and n > 33554432-live:
        first_failure = dict(label=label, position=pos, retained_before=live,
                             requested=n, would_be=live+n, limit=33554432)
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
source = A / 'src/holyhammer/hhLearnDelta.sml'
old_source = A / ('.agent-files/task18-v2-producer-001/'
                  'consumed-modules/hhLearnDelta.sml')
def parse_slice(path):
    text = path.read_text()
    start = text.index('    fun checksum_view meter')
    stop = text.index('    fun materializer meter', start)
    return text[start:stop].encode()
assert parse_slice(source) == parse_slice(old_source)
function_sha = hashlib.sha256(parse_slice(source)).hexdigest()
mark_cells = counts['types'] + counts['terms']
cache_cells = counts['goals'] + counts['bindings'] + counts['documents']
materializer_phases = []
material_live = live
for label, cells in [('epoch_marks', mark_cells),
                     ('text_caches', cache_cells),
                     ('length_caches', cache_cells)]:
    amount = 32*cells+32
    materializer_phases.append(dict(label=label, retained_before=material_live,
        requested=amount, would_be=material_live+amount,
        fits=amount <= 33554432-material_live))
    material_live += amount
result = dict(
    input=str(INPUT), sha256=digest, wire_bytes=len(data),
    source=str(source), source_sha256=hashlib.sha256(
        source.read_bytes()).hexdigest(),
    counts=dict(counts),
    retained_charge_bytes=live, peak_charge_bytes=peak,
    peak_at=peak_at, table_snapshots=snapshots,
    net_charges_by_site=dict(charges), limit=33554432,
    scope='Exact current V2Syntax.parse meter charges, first/only owner. '
          'Excludes later prepare/materializer/certificates and actual heap.',
    raw_parse_fits=first_failure is None,
    first_raw_parse_failure=first_failure,
    parse_function_identity_sha256=function_sha,
    old_source=str(old_source),
    materializer_fixed_formula=32*mark_cells+64*cache_cells,
    materializer_cells_header_bytes=96,
    materializer_fixed_total=32*mark_cells+64*cache_cells+96,
    materializer_phases=materializer_phases,
    first_materializer_failure=next((x for x in materializer_phases
                                    if not x['fits']), None),
    scope_note='Charge model only. If a guard is crossed, later totals are '
               'hypothetical accounting, not an executed parser trace. '
               'Materializer phases exclude all later dynamic allocations.')
target = HERE / 'M-PARSE-SCRATCH.json'
with target.open('x') as stream:
    json.dump(result, stream, indent=2)
    stream.write('\n')
print(json.dumps(dict(retained=live, peak=peak, peak_at=peak_at,
                      counts=dict(counts)), sort_keys=True))
