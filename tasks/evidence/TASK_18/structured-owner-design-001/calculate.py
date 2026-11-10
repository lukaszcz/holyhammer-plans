"""One named V2 M.delta design calculation; no HOL or benchmark imports.

Usage: python3 -B calculate.py M.delta output.json
Grammar: hhLearnDelta.sml V2Syntax.parse and decode_snapshot_v2 at aa4ba.
This checks scalar structure/limits, not live theorem/authority semantics.
"""
from pathlib import Path
import hashlib
import json
import struct
import sys
import zlib

EXPECTED_BYTES = 26619754
EXPECTED_SHA = '6785fa0b206d2f11756e47d2941537d650f6ec412e061c1bc83eb64f899db883'
LIMIT = 285212672
SCRATCH = 33554432
OUTPUT = 134217728


def framed(n):
    assert n >= 0
    return len(str(n)) + 1 + n


def sequence(tag, fields):
    return framed(len(tag)) + sum(framed(n) for n in fields)


class Reader:
    def __init__(self, data, first, stop):
        self.data, self.at, self.stop = data, first, stop

    def u(self):
        assert self.at + 4 <= self.stop
        value = struct.unpack_from('>I', self.data, self.at)[0]
        self.at += 4
        return value

    def text(self):
        n = self.u()
        assert n <= self.stop - self.at
        value = self.data[self.at:self.at+n]
        self.at += n
        return value

    def many(self, maximum, read):
        n = self.u()
        assert n <= maximum and n <= (self.stop-self.at)//4
        return [read() for _ in range(n)]

    def ref(self, count):
        value = self.u()
        assert value < count
        return value


def owner(data, start, length):
    stop = start + length - 8
    assert data[start:start+8] == b'HHDLTA02'
    assert data[stop:stop+8] == ('%08x' % zlib.crc32(data[start:stop])).encode()
    r = Reader(data, start+8, stop)
    assert r.u() == stop-r.at
    atoms = r.many(4194304, r.text)
    assert all(a < b for a, b in zip(atoms, atoms[1:]))
    atom = lambda: r.ref(len(atoms))

    def descriptor():
        c, s, option = atom(), atom(), r.u()
        assert option in (0, 1)
        return c, s, atom() if option else None

    descriptors = r.many(8192, descriptor)
    types = []

    def typ():
        tag = r.u()
        assert tag in (0, 1)
        value = (tag, atom()) if tag == 0 else (
            tag, atom(), atom(), r.many(4194304, lambda: r.ref(len(types))))
        types.append(value)
        return value

    r.many(4194304, typ)
    terms = []

    def term():
        tag = r.u()
        assert tag in range(5)
        if tag == 0:
            value = tag, atom(), r.ref(len(types))
        elif tag == 1:
            value = tag, r.u(), r.ref(len(types))
        elif tag == 2:
            value = tag, atom(), atom(), r.ref(len(types))
        elif tag == 3:
            value = tag, r.ref(len(terms)), r.ref(len(terms))
        else:
            value = tag, r.ref(len(types)), r.ref(len(terms))
        terms.append(value)
        return value

    r.many(4194304-len(types), term)
    goals = r.many(8192*21, lambda: (
        r.many(4194304, lambda: r.ref(len(terms))), r.ref(len(terms))))
    bindings = r.many(8192*21, lambda: (
        r.ref(len(descriptors)), atom(), r.ref(len(goals))))
    assert all(atoms[n] for _, n, _ in bindings)

    def signed():
        raw = r.text().decode('ascii')
        value = int(raw.replace('~', '-', 1))
        assert raw == str(value).replace('-', '~', 1)
        assert -(2**62) <= value < 2**62
        return value

    def document():
        d, tag = r.ref(len(descriptors)), r.u()
        assert tag in (0, 1)
        subject = r.ref(len(goals) if tag == 0 else len(bindings))
        raw = r.many(512, atom)
        fs = r.many(512, signed)
        assert all(a < b for a, b in zip(raw, raw[1:]))
        assert all(a < b for a, b in zip(fs, fs[1:]))
        return d, tag, subject, raw, fs

    documents = r.many(8192, document)

    def row():
        d = r.ref(len(documents))
        premises = r.many(20, lambda: r.ref(len(bindings)))
        origins = r.many(4194304, atom)
        representative, size, incidences = atom(), r.u(), r.u()
        assert origins and representative in origins
        assert all(a < b for a, b in zip(origins, origins[1:]))
        assert size == 8*(1+len(premises))
        assert incidences == len(documents[d][3])*len(premises)
        assert incidences <= 4096
        return d, premises, origins, representative, size, incidences

    rows = r.many(8192, row)
    assert r.at == stop
    assert len({(d, tuple(ps)) for d, ps, *_ in rows}) == len(rows)
    assert sum(row[-1] for row in rows) <= 16777216
    type_heights = []
    for t in types:
        h = 1 if t[0] == 0 else 1+max((type_heights[x] for x in t[3]), default=0)
        assert h <= 4096
        type_heights.append(h)
    term_heights = []
    for t in terms:
        if t[0] in (0, 1, 2):
            h = 1+type_heights[t[-1]]
        elif t[0] == 3:
            h = 1+max(term_heights[t[1]], term_heights[t[2]])
        else:
            h = 1+max(type_heights[t[1]], term_heights[t[2]])
        assert h <= 4097
        term_heights.append(h)

    # No canonical strings or per-goal plans are retained: only scalar stats.
    stats = []
    for hypotheses, conclusion in goals:
        ids = {}
        fields = node_bytes = node_bodies = visits = 0
        stack = [(1, root, False) for root in reversed(hypotheses+[conclusion])]
        while stack:
            kind, index, finish = stack.pop()
            key = kind, index
            if not finish:
                visits += 1
                if key in ids:
                    continue
                node = (types if kind == 0 else terms)[index]
                if kind == 0:
                    children = [] if node[0] == 0 else [(0, x) for x in node[3]]
                elif node[0] in (0, 1, 2):
                    children = [(0, node[-1])]
                elif node[0] == 3:
                    children = [(1, node[1]), (1, node[2])]
                else:
                    children = [(0, node[1]), (1, node[2])]
                stack.append((kind, index, True))
                stack.extend((k, i, False) for k, i in reversed(children))
                continue
            node = (types if kind == 0 else terms)[index]
            number = lambda k, i: len(str(ids[(k, i)]))
            if kind == 0 and node[0] == 0:
                tag, lengths = 'v', [len(atoms[node[1]])]
            elif kind == 0:
                tag, lengths = 't', [len(atoms[node[1]]), len(atoms[node[2]])]
                lengths += [number(0, x) for x in node[3]]
            elif node[0] == 0:
                tag, lengths = 'F', [len(atoms[node[1]]), number(0, node[2])]
            elif node[0] == 1:
                tag, lengths = 'B', [len(str(node[1])), number(0, node[2])]
            elif node[0] == 2:
                tag, lengths = 'C', [len(atoms[node[1]]), len(atoms[node[2]]),
                                    number(0, node[3])]
            elif node[0] == 3:
                tag, lengths = 'A', [number(1, node[1]), number(1, node[2])]
            else:
                tag, lengths = 'L', [number(0, node[1]), number(1, node[2])]
            body = sequence(tag, lengths)
            assert body <= OUTPUT
            fields += len(lengths)
            node_bytes += framed(body)
            node_bodies += body
            ids[key] = len(ids)
        v, h = len(ids), len(hypotheses)
        nodes_size = framed(5)+node_bytes
        hyp_size = sequence('hyp', [len(str(ids[(1, x)])) for x in hypotheses])
        goal_size = sequence('goal-dag', [nodes_size, hyp_size,
                                         len(str(ids[(1, conclusion)]))])
        assert max(nodes_size, hyp_size, goal_size) <= OUTPUT
        words = 6+h+3*v+fields
        payload_bytes = 4*words
        p_raw = 32+payload_bytes
        p_aligned = 32+((payload_bytes+7)//8)*8
        metadata = 192*v+96*fields+32+96*h
        assert metadata <= SCRATCH
        stats.append(dict(V=v, F=fields, H=h, visits=visits,
            goal_length=goal_size, packed_words=words,
            P_raw=p_raw, P_word8_aligned=p_aligned,
            old_plan_metadata=metadata,
            expanded_output=node_bodies+nodes_size+hyp_size+goal_size))

    goal_lengths = [x['goal_length'] for x in stats]
    binding_lengths = [sequence('saved-premise',
        [len(atoms[descriptors[d][0]]), len(atoms[n]), goal_lengths[g]])
        for d, n, g in bindings]
    document_lengths = []
    document_extra_output = 0
    for d, tag, s, raw, _ in documents:
        c, sc, _ = descriptors[d]
        subject = sequence('anonymous' if tag == 0 else 'saved',
            [goal_lengths[s] if tag == 0 else binding_lengths[s]])
        fs = sequence('features', [len(atoms[x]) for x in raw])
        size = sequence('document', [len(atoms[c]), len(atoms[sc]), subject, fs])
        assert max(subject, fs, size) <= OUTPUT
        document_lengths.append(size)
        document_extra_output += subject+fs
    k, g = len(bindings)+len(documents), len(goals)
    L = sum(binding_lengths)+sum(document_lengths)
    assert L+4*k <= LIMIT
    seen_b, seen_d, payload = set(), set(), 0
    for d, ps, origins, _, size, _ in rows:
        payload += size+sum(framed(len(atoms[x])) for x in origins)
        for b in ps:
            if b not in seen_b:
                payload += framed(binding_lengths[b])
                seen_b.add(b)
        if d not in seen_d:
            payload += document_lengths[d]
            seen_d.add(d)
        assert payload <= 134217728
    sums = {key: sum(x[key] for x in stats) for key in stats[0]}
    maxima = {key: max(x[key] for x in stats) for key in stats[0]}
    directory = 32+8*g
    key_lengths = 32+8*k
    packed_plus_new_directories = sums['P_word8_aligned']+directory+key_lengths
    return dict(dimensions=dict(atoms=len(atoms), descriptors=len(descriptors),
        types=len(types), terms=len(terms), goals=g, bindings=len(bindings),
        documents=len(documents), rows=len(rows), keys=k),
        sums=sums, maxima=maxima,
        key_payload=dict(bindings=sum(binding_lengths),
            documents=sum(document_lengths), L=L, source_claim=L+4*k,
            semantic_payload=payload),
        components=dict(program_directory=directory, key_lengths=key_lengths,
            ranks=key_lengths, owner_key_pointer_vector=key_lengths,
            atom_pointer_vector=32+8*len(atoms),
            borrowed_atom_character_bytes=sum(map(len, atoms)),
            borrowed_wire_bytes=len(data),
            max_old_plan_plus_one_packed_candidate=max(
                x['old_plan_metadata']+x['P_word8_aligned'] for x in stats)),
        admission=dict(packed_plus_new_directories=packed_plus_new_directories,
            L_minus_packed_and_directories=L-packed_plus_new_directories,
            retained_dominance=packed_plus_new_directories<=L,
            program_payload_exceeds_scratch=sums['P_word8_aligned']>SCRATCH,
            fixed_directory_charge=directory,
            scratch_condition='B + existing_factory + program_directory + '
                'bounded_cursor_bytes + max(existing_validation_peak + '
                'one_packed_candidate, existing_sort_or_rows_peak) <= 33554432; '
                'B is the actual metered occupancy at admission, not inferred here'),
        virtual_expanded_output=sums['expanded_output']+L+document_extra_output,
        max_type_height=max(type_heights), max_term_height=max(term_heights))


def main():
    path = Path(sys.argv[1]).resolve()
    before = path.stat()
    data = path.read_bytes()
    digest = hashlib.sha256(data).hexdigest()
    assert len(data) == EXPECTED_BYTES and digest == EXPECTED_SHA
    assert data[:8] == b'HHDLTA02'
    assert data[-8:] == ('%08x' % zlib.crc32(data[:-8])).encode()
    r = Reader(data, 8, len(data)-8)
    assert r.u() == r.stop-r.at
    assert r.u() == 1
    count = r.u()
    assert count == 1
    results = []
    for _ in range(count):
        length = r.u()
        assert 16 <= length <= r.stop-r.at
        results.append(owner(data, r.at, length))
        r.at += length
    stamp_count = r.u()
    assert stamp_count <= 8192
    stamps = [(r.u(), r.u(), r.u(), r.u()) for _ in range(stamp_count)]
    assert r.at == r.stop
    assert all(i < count and row < results[i]['dimensions']['rows'] and time>0
               for i, row, origin, time in stamps)
    assert len({x[3] for x in stamps}) == stamp_count
    assert results[0]['dimensions']['rows'] == 8192
    assert (path.stat().st_size, path.stat().st_mtime_ns) == (
        before.st_size, before.st_mtime_ns)
    result = dict(status='STATIC_DESIGN_CALCULATION_ONLY', input=str(path),
        input_bytes=len(data), input_sha256=digest, owners=count,
        outer_stamps=stamp_count, owner=results[0],
        parser_source_sha256=hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
        packing='Word8 packed big-endian 4-byte fields; conservative 32B '
                'vector headers and 8B payload rounding; no Word32Vector assumption',
        scope='Scalar grammar/CRC/reference/ordering/depth/dimension/size checks. '
              'No live theorem/authority validation, HOL, qualification or timing.')
    with Path(sys.argv[2]).open('x') as stream:
        json.dump(result, stream, indent=2)
        stream.write('\n')
    print(json.dumps(result, indent=2))


if __name__ == '__main__':
    main()
