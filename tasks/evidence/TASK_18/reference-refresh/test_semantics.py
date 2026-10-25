"""Python/static only: no HOL, compiler, prover or native runner."""
import importlib.util
import json
import os
from pathlib import Path
import struct
import tempfile
import unittest
from unittest.mock import patch
import zlib

HERE = Path(__file__).resolve().parent
SPEC = importlib.util.spec_from_file_location(
    'semantics', HERE / 'semantics.py')
s = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(s)


def envelope(body):
    data = b'HHDLTA01' + struct.pack('>I', len(body)) + body
    return data + ('%08x' % zlib.crc32(data)).encode()


class SemanticsTests(unittest.TestCase):
    def test_empty_wire(self):
        im = s.checkpoint(envelope(b'\0' * 7))
        self.assertEqual(im['proofs'], [])
        p = s.state_projection(im)
        self.assertEqual(p['usage'], dict(observations=0, documents=0,
            active=0, incidences=0, payload_bytes=0))
        self.assertEqual(p['df'], dict(total=0, frequencies=[]))

    def test_crc_length_magic_and_trailing_are_checked(self):
        data = envelope(b'\0' * 7)
        for altered in [data[:-1] + b'X', b'BADMAGIC' + data[8:],
                        data + b'x', envelope(b'\0' * 8),
                        envelope(b'\1' + b'\0' * 6)]:
            with self.assertRaises(ValueError):
                s.checkpoint(altered)

    def test_hints_address_arena_not_goal_rows(self):
        def text(s):
            b = s.encode()
            return bytes([len(b)]) + b
        descriptor = b'\1\1\1\1' + text('schema') + text('C') + b'\0\0\0'
        strings = b'\3' + b'\0' + text('a') + b'\0' + text('b')
        strings += b'\0' + text('hint')
        nodes = b'\2v\0v\1'
        hints = b'\1\0\1\2'
        image = s.checkpoint(envelope(descriptor + strings + nodes + hints +
                                      b'\0\0\0'))
        self.assertEqual(image['hints'], [(0, 1, 'hint')])
        self.assertEqual(image['goals'], [])

    def test_u32_spelling_bounds(self):
        for bad in [b'\x80\0', b'\xff\xff\xff\xff\x10', b'\x80']:
            with self.assertRaises(ValueError):
                s.Reader(bad).u()
        self.assertEqual(s.Reader(b'\xff\xff\xff\xff\x0f').u(),
                         4294967295)

    def test_dag_uses_local_postorder_and_shares_children(self):
        image = dict(nodes=[('v', 'unused'), ('t', 'min', 'bool', ()),
            ('C', 'bool', 'T', 1), ('A', 2, 2)], goals=[([], 3)])
        want = s.sequence('goal-dag', [s.frame('nodes') +
            s.frame(s.sequence('t', ['min', 'bool'])) +
            s.frame(s.sequence('C', ['bool', 'T', '0'])) +
            s.frame(s.sequence('A', ['1', '1'])), s.sequence('hyp', []), '2'])
        self.assertEqual(s.goal_text(image, 0), want)
        renumbered = dict(nodes=[('t', 'min', 'bool', ()),
            ('C', 'bool', 'T', 0), ('A', 1, 1)], goals=[([], 2)])
        self.assertEqual(s.goal_text(renumbered, 0), want)

    def test_framing_is_byte_not_character_length(self):
        self.assertEqual(s.frame('\u03bb'), '2:\u03bb')
        self.assertNotEqual(s.sequence('a', ['bc']), s.sequence('ab', ['c']))

    def test_hash_literal(self):
        self.assertEqual(s.feature('A.w'), (65 * 263 + 46) * 263 + 119)
        self.assertEqual(s.feature(''), 0)

    def test_counts_document_df_and_proof_incidence_are_different(self):
        image = dict(nodes=[('t', 'min', 'bool', ()),
            ('C', 'bool', 'T', 0), ('C', 'bool', 'F', 0)],
            goals=[([], 1), ([], 2)],
            descriptors=[dict(schema='schema')],
            documents=[dict(descriptor=0, compatibility='rev', goal=0,
                            strings=['A.w'], features=[s.feature('A.w')])],
            proofs=[dict(document=0, premises=[1], provenance=['proof'])])
        result = s.state_projection(image)
        self.assertEqual(result['df']['total'], 1)
        self.assertEqual(result['df']['frequencies'], [(s.feature('A.w'), 1)])
        self.assertEqual(result['counts'][0][1]['total'], 1)
        self.assertEqual(result['usage']['incidences'], 1)
        image['proofs'][0]['premises'] = [1, 1]
        with self.assertRaises(ValueError):
            s.state_projection(image)

    def test_timing_snapshot_framing_comes_from_independent_projection(self):
        empty = s.state_projection(s.checkpoint(envelope(b'\0' * 7)))
        self.assertEqual(s.snapshot_projection(empty),
                         '25:' + '3:1:0' * 5 + '1:0' + '0:' * 3)
        changed = dict(empty, usage=dict(empty['usage'], payload_bytes=1))
        self.assertNotEqual(s.snapshot_projection(changed),
                            s.snapshot_projection(empty))

    def test_export_exact_features_order_dependencies_goals(self):
        fixed = [dict(kind='context', weights=[[1, 2.0]], current='C'),
                 dict(kind='candidate', name='a', features=[1, 2],
                      dependencies=['a', 'b'])]
        with tempfile.TemporaryDirectory() as tmp:
            a, b = Path(tmp) / 'a', Path(tmp) / 'b'
            def write(path, rr):
                path.write_text(''.join(json.dumps(r) + '\n' for r in rr))
            write(a, fixed)
            write(b, fixed)
            s.compare_export(a, b)
            for changed in [dict(fixed[1], features=[2, 1]),
                            dict(fixed[1], dependencies=['b', 'a'])]:
                write(b, [fixed[0], changed])
                with self.assertRaises(ValueError):
                    s.compare_export(a, b)

    def test_only_rejected_namespace_alias_order_is_immaterial(self):
        raw = dict(kind='raw', name='boolTheory.A', goal_group=0,
                   uptodate=True, string_features=['A'])
        a = dict(raw, name='namespace_tagTheory.A')
        b = dict(raw, name='namespace_tagTheory.B')
        self.assertEqual(s.duplicate_namespace_rows([raw, a, b]),
                         s.duplicate_namespace_rows([raw, b, a]))
        for records in ([a, raw], [raw, a, a],
                [raw, dict(a, goal_group=1)],
                [raw, dict(a, uptodate=False)],
                [raw, dict(kind='candidate', name=a['name'])]):
            with self.assertRaises(ValueError):
                s.duplicate_namespace_rows(records)
        changed = dict(a, string_features=['changed'])
        self.assertNotEqual(s.duplicate_namespace_rows([raw, a]),
                            s.duplicate_namespace_rows([raw, changed]))

    def test_partial_public_coverage_cannot_be_promoted(self):
        goals = ['goal' + str(i) for i in range(8)]
        oracle = [dict(state='E', method='knn', goal=g, ranking=['a'],
                       features=[1]) for g in goals]
        public = [dict(kind='restore', state='E', method='knn',
                       result='skipped', active=0)] + [
            dict(kind='public-ranking', goal=g, ranking=['a'], features=[1])
            for g in goals] + [dict(kind='isolation', captures=0)]
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / 'static.json').write_text(json.dumps(dict(goals=goals)))
            with patch.object(s, 'check_oracle', return_value=oracle), \
                 patch.object(s, 'verify_preparation',
                              return_value={'source': tmp}), \
                 patch.object(s, 'compare_export'), \
                 patch.object(s, 'native_rows', return_value=public):
                result = s.check_candidate(root, root, root,
                                           arms=[('E', 'knn')])
            self.assertEqual(result['comparisons'], 8)
            self.assertFalse(result['native_qualified'])
            self.assertFalse(result['launch_ready'])
            self.assertFalse(result['independent_all_method_ranking_parity'])

    def test_oracle_reuse_requires_original_receipt_and_equal_sources(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            old, new = root / 'old', root / 'new'
            before, after = root / 'before', root / 'after'
            oracle = root / 'oracle'
            oracle.mkdir()
            controls = dict(epoch=str(before), oracle=str(oracle),
                            candidate=str(root / 'candidate'),
                            labels={'oracle': 'original'})
            manifest = dict(native=controls, inputs={'fixed': 'digest'})
            for base in (old, new):
                base.mkdir()
                for name in ['qualification.sml', 'qualification-common.sml',
                             'selftest.sml', 'static.json',
                             'attachment-audit.json']:
                    (base / name).write_text(name)
                (base / 'oracle').mkdir()
                (base / 'oracle/Independent.sml').write_text('independent')
            (old / 'manifest.json').write_text(json.dumps(manifest))
            (new / 'parent-manifest.json').write_text(json.dumps(manifest))
            for base in (before, after):
                for name in ['bin/hol', 'bin/hol.state', 'bin/hol.state0',
                             'src/num/termination/numheap']:
                    path = base / 'work/candidate' / name
                    path.parent.mkdir(parents=True, exist_ok=True)
                    path.write_text(name)
                (base / 'work/reference-graph').mkdir()
                (base / 'work/reference-graph/Ref.sml').write_text('pinned')
            receipt = before / 'qualification/original'
            receipt.mkdir(parents=True)
            (receipt / 'exit.json').write_text('{"returncode":0}')
            (oracle / 'oracle.jsonl').write_text('unchanged expectations')
            with patch.object(s, 'verify_preparation', return_value=manifest), \
                 patch.object(s, 'check_native_receipts') as audit, \
                 patch.object(s, 'check_oracle') as check:
                frozen = s.freeze_oracle_reuse(new, old, after)
                audit.assert_called_once_with(old, oracle,
                    Path(controls['candidate']), before, arms=[])
                check.assert_not_called()
                self.assertIn(str(oracle / 'oracle.jsonl'),
                              frozen['identities'])
                relative = s.freeze_oracle_reuse(
                    Path(os.path.relpath(new)), Path(os.path.relpath(old)),
                    Path(os.path.relpath(after)))
                self.assertEqual(frozen, relative)
                (new / 'oracle/Independent.sml').write_text('changed')
                with self.assertRaises(ValueError):
                    s.freeze_oracle_reuse(new, old, after)

    def test_reuse_attestation_cannot_drop_identity_pairs(self):
        controls = dict(oracle='original', epoch='current',
            oracle_reuse=dict(schema=1, oracle='original',
                preparation='prepared', runtime='previous',
                identities={}, equal_pairs=[]))
        prior = dict(native=dict(epoch='previous', oracle='original'))
        with patch.object(s, 'verify_preparation', return_value=prior), \
             patch.object(s, 'freeze_oracle_reuse', return_value={'full': True}):
            with self.assertRaises(ValueError):
                s.validate_oracle_reuse(Path('current'), controls)

    def test_reused_oracle_does_not_bypass_new_public_receipts(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / 'qualification').mkdir()
            (root / 'qualification/complete.json').write_text(
                '{"qualified":true}')
            paths = root / 'paths'
            paths.write_text('theories')
            controls = dict(epoch=str(root), oracle=str(root / 'oracle'),
                candidate=str(root / 'candidate'), paths=str(paths),
                paths_sha256=s.sha(paths), oracle_reuse={},
                labels={'R-nb': 'required-new-public-process'})
            with patch.object(s, 'verify_preparation', return_value=dict(
                    source=str(root), native=controls)), \
                 patch.object(s, 'validate_oracle_reuse'):
                with self.assertRaises(FileNotFoundError):
                    s.check_native_receipts(root, root / 'oracle',
                        root / 'candidate', root, arms=[('R', 'nb')])

    def test_immutable_first_json(self):
        with tempfile.TemporaryDirectory() as tmp:
            p = Path(tmp) / 'receipt.json'
            s.put(p, dict(first=True))
            before = p.read_bytes()
            with self.assertRaises(FileExistsError):
                s.put(p, dict(first=False))
            self.assertEqual(before, p.read_bytes())

    def test_native_completion_not_inferred_from_rows(self):
        with tempfile.TemporaryDirectory() as tmp:
            p = Path(tmp) / 'native.jsonl'
            p.write_text('{"kind":"fact"}\n')
            with self.assertRaises(ValueError):
                s.native_rows(p)
            p.write_text('{"kind":"complete"}\n')
            self.assertEqual(s.native_rows(p), [])

    def test_oracle_preparation_is_product_free(self):
        with tempfile.TemporaryDirectory() as tmp:
            p = Path(tmp)
            provenance = s.extract_oracles(s.DEFAULT, p)
            self.assertEqual(len(provenance), 6)
            for name in ['QualFeature', 'OracleMePo', 'OracleMesh',
                         'OracleMeshData', 'OracleNearestNeighbor']:
                text = (p / (name + '.sml')).read_text()
                for forbidden in ['hhNB.', 'hhNBData.', 'holyHammer.',
                                  'hhThmData.', 'hhStature.']:
                    self.assertNotIn(forbidden, text)
            self.assertNotIn('fun capture library',
                             (p / 'OracleMeshData.sml').read_text())
            self.assertIn('mlFeature.fea_of_goal',
                          (p / 'ProductDump.sml').read_text())
            self.assertIn('QualFeature.fea_of_goal',
                          (p / 'QualDump.sml').read_text())

    def test_sources_no_product_score_or_in_memory_restore_or_gc(self):
        text = (HERE / 'qualification.sml').read_text()
        for bad in ['hhNB.scores', 'hhNB.counts', 'nb_initialize',
                    'mesh_initialize', 'PolyML.fullGC']:
            self.assertNotIn(bad, text)
        self.assertIn('LIST_CONJ (map fetch supports)', text)
        self.assertIn('!accepted=8192', text)
        candidate = (HERE / 'qualification-candidate.sml').read_text()
        self.assertEqual(candidate.count('H.hh_learning_load'), 1)
        self.assertIn('H.select_current [(method,n)] goal', candidate)
        self.assertIn('hhNBData.capture_count ()=0', candidate)
        self.assertNotIn('D.add', candidate)


if __name__ == '__main__':
    unittest.main()
