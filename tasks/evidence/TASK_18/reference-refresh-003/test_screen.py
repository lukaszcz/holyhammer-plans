#!/usr/bin/env python3
"""Synthetic integration only. No HOL, runtime build or timed sample."""
import copy
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest import mock

import checker
import controller as c
import screen
import semantics
import validator as v


def fixture(goals):
    # Deliberately synthetic fake qualification, NEVER a publishable receipt.
    return dict(native_qualified=True, comparisons=128,
        checked_list_conj_all8192=True, independent_term_extraction=True,
        independent_all_method_ranking_parity=True,
        snapshots={s: 'synthetic-only-' + s for s in semantics.STATES},
        rankings=[dict(state=s, method=m, goal=g, limit=128,
                       ranking=['fact-' + g] if m == 'knn' else
                       [] if m == 'mepo' and g == goals[0] else [s + m + g])
                  for s in semantics.STATES for m in semantics.METHODS
                  for g in goals])


def inputs(base):
    runtime, qualification = base / 'runtime', base / 'qualification'
    source = base / 'source'
    corpus = [dict(kind='raw', name='A.x', goal_group=1, uptodate=True),
              dict(kind='raw', name='namespace_tagTheory.x', goal_group=1,
                   uptodate=True),
              dict(kind='raw', name='namespace_tagTheory.y', goal_group=1,
                   uptodate=True)]
    corpus_data = b''.join(c.encode(row) for row in corpus)

    def put(path, data):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data if isinstance(data, bytes) else c.encode(data))

    for name, data in {
        'work/candidate/bin/hol': b'synthetic ELF',
        'work/candidate/bin/hol.state': b'synthetic ordinary heap',
        'work/candidate/bin/hol.state0': b'synthetic kernel heap',
        'work/candidate/src/holyhammer/a.sml': b'(* synthetic source *)',
        'work/reference-graph/a.sml': b'(* synthetic reference *)',
        'work/ordinary/a.sml': b'(* synthetic theory *)',
        'runtime/candidate-clock.state': b'synthetic clock heap',
        'runtime/closure.json': b'{}',
        'preparation.json': c.encode(dict(aliases=['task06-support'],
                                         candidate_commit='1' * 40)),
    }.items():
        put(runtime / name, data)
    (runtime / 'work/candidate/bin/hol').chmod(0o755)
    put(qualification / 'theories/a.sml', b'(* synthetic attachment *)')
    put(qualification / 'manifest.json', dict(synthetic_only=True))
    put(qualification / 'static.json', dict(synthetic_only=True))
    # Staging predates receipt-check corrections; it must NOT be rewritten.
    put(qualification / 'preparation/semantics.py', b'# older staged checker\n')
    for name in semantics.HASHES:
        put(source / 'inputs' / name, corpus_data if name ==
            'retained.audit.jsonl' else ('synthetic-only-' + name).encode())
    helper = source / 'drivers/reference/Reference.sml'
    put(helper, b'(* synthetic helper *)\nstructure Reference = struct\n'
        b'fun emit () = print ("HHREF ");\n'
        b'fun process_io () = ();\nfun dump path goals data = ();\n'
        b'fun run () = let val x = () in x end\nend\n')
    put(source / 'manifest.json', dict(retained={
        'drivers/reference/Reference.sml': c.sha(helper)}))
    oracle = base / 'oracle'
    put(oracle / 'corpus.jsonl', corpus_data)
    goals = ['goal-' + str(i) for i in range(8)]
    original_prep, original_runtime = base / 'original-prep', base / 'original-runtime'
    put(original_prep / 'manifest.json', dict(native=dict(
        labels=dict(oracle='original-oracle'))))
    for name in ('started.json', 'exit.json', 'output.log', 'time'):
        put(original_runtime / 'qualification/original-oracle' / name,
            ('synthetic original oracle ' + name).encode())
    f = fixture(goals)
    f.update(checker_sha256=c.sha(screen.HERE / 'semantics.py'),
             evidence={str(oracle / 'corpus.jsonl'): c.sha(oracle / 'corpus.jsonl')},
             receipt_controls=dict(oracle=str(oracle),
                                   candidate=str(base / 'candidate'),
                                   labels=dict(oracle='never-launched-oracle'),
                                   oracle_reuse=dict(preparation=str(original_prep),
                                                     runtime=str(original_runtime))))
    fp = base / 'fixture.json'
    put(fp, f)
    seal_path = runtime / 'seal.json'
    put(seal_path, dict(synthetic_only=True))
    seal = dict(files={str(p.relative_to(runtime)): dict(sha256=c.sha(p))
                      for p in runtime.rglob('*') if p.is_file()})
    put(runtime / 'retained-sources-v2/semantics.py',
        (screen.HERE / 'semantics.py').read_bytes())
    put(runtime / 'retained-sources-v2/controller.py',
        b'# original qualified controller, before empty-MePo integration fix\n')
    original_candidate = runtime / 'retained-sources-v2/candidate.sml.in'
    original_text = (screen.HERE / 'candidate.sml.in').read_text()
    begin = original_text.index('(* Bound escaping allocation')
    end = original_text.index('val _ = if learned then let', begin)
    original_text = original_text[:begin] + original_text[end:]
    original_text = original_text.replace('  in emit_snapshot current end',
        '  in emit (common "learned-state" @\n'
        '       [("snapshot",quote (snapshot current))]) end')
    put(original_candidate, original_text
        .replace('IntInf.toString captures_preimport',
                 'Int.toString captures_preimport')
        .replace('IntInf.toString (hhNBData.capture_count ())',
                 'Int.toString (hhNBData.capture_count ())').encode())
    put(runtime / 'qualified-fixture.json', fp.read_bytes())
    fp = runtime / 'qualified-fixture.json'
    put(runtime / 'qualification-seal-v2.json', dict(
        schema='TASK18-fixed-qualification-v1',
        candidate_commit=screen.revision(runtime), native_qualified=True,
        comparisons=128, public_processes=16, timed_matrix_launched=False,
        fixture_sha256=c.sha(fp), files={
            'qualified-fixture.json': dict(sha256=c.sha(fp)),
            'retained-sources-v2/candidate.sml.in': dict(
                sha256=c.sha(original_candidate)),
            'retained-sources-v2/semantics.py': dict(sha256=c.sha(
                runtime / 'retained-sources-v2/semantics.py')),
            'retained-sources-v2/controller.py': dict(sha256=c.sha(
                runtime / 'retained-sources-v2/controller.py'))},
        external_evidence={
            str(screen.HERE / 'candidate.sml.in'): c.sha(original_candidate),
            str(qualification / 'manifest.json'): c.sha(
                qualification / 'manifest.json'),
            str(screen.HERE / 'semantics.py'): c.sha(
                screen.HERE / 'semantics.py'),
            str(screen.HERE / 'controller.py'): c.sha(
                runtime / 'retained-sources-v2/controller.py')}))
    prepared = dict(source=str(source), files={
        'preparation/semantics.py': c.sha(
            qualification / 'preparation/semantics.py')})
    static = dict(goals=goals)
    return runtime, seal_path, qualification, fp, seal, f, prepared, static


def materialized(base):
    r, sp, q, fp, seal, f, prep, static = inputs(base)
    out, epoch = base / 'materials', base / 'epoch'
    with (mock.patch.object(screen, 'inventory_seal', return_value=seal),
          mock.patch.object(screen, 'semantic_receipt',
                            return_value=(f, prep, static)),
          mock.patch.object(semantics, 'static_audit'),
          mock.patch.object(semantics, 'verify_preparation'),
          mock.patch.object(semantics, 'check_native_receipts'),
          mock.patch.object(c, 'preflight'),
          mock.patch.object(screen, 'external_runtime', return_value={
              str(Path(sys.executable).resolve()): c.sha(sys.executable),
              '/bin/bash': c.sha('/bin/bash')})):
        screen.materialize(r, sp, q, fp, out, epoch,
                           r / 'qualification-seal-v2.json')
    return out, epoch


def events(frozen, slot):
    goals = frozen['manifest']['goals']
    order = goals[slot['rotation']:] + goals[:slot['rotation']]
    root = Path(frozen['root'])
    oracle = c.load(root / frozen['launch'][slot['slot_id']]['oracle'])
    learned = slot['role'] == 'candidate' and slot['method'] in ('NB', 'MeSh')
    common = dict(epoch=frozen['manifest']['epoch'], row=slot['slot_id'],
                  method=c.METHOD[slot['method']], state=slot['state'],
                  rotation=slot['rotation'], n=128)
    first = dict(common, event='public-first', goal=order[0],
        ranking=oracle['rankings'][order[0]],
        load_result='loaded' if learned else 'none' if slot['role'] ==
            'reference' else 'skipped', active_expected=semantics.STATES[slot['state']],
        preimport_hook_calls=0, preimport_hook_seconds='0', preimport_captures=0,
        hook_calls=279, hook_seconds='0.01')
    result = [dict(event=slot['role'] + '-entered'), first]
    result.extend(dict(common, event='warm', round=r, goal=g,
                       ranking=oracle['rankings'][g])
                  for r in range(20) for g in order)
    if learned:
        result.append(dict(common, event='learned-state',
                           snapshot=oracle['learned_snapshot']))
    result.append(dict(common, event='complete', cold_calls=1, warm_calls=160,
        nb_captures=oracle['nb_captures'], final_hook_calls=279,
        final_hook_seconds='0.01'))
    return result


def log_bytes(records, role):
    return b''.join((('HHREF' if i == 0 or role == 'candidate' else 'REFRESH') +
                    ' ').encode() + c.encode(event)
                    for i, event in enumerate(records))


class MaterializerTests(unittest.TestCase):
    def test_explicit_audited_revision_mismatch_fails_before_creation(self):
        with tempfile.TemporaryDirectory(prefix='screen-pin-') as t:
            base = Path(t) / '.agent-files'
            r, sp, q, fp, _, _, _, _ = inputs(base)
            out, epoch = base / 'materials', base / 'epoch'
            with self.assertRaisesRegex(ValueError, 'explicit audited revision'):
                screen.materialize(r, sp, q, fp, out, epoch,
                                   r / 'qualification-seal-v2.json',
                                   candidate_revision='2' * 40)
            self.assertFalse(out.exists())
            self.assertFalse(epoch.exists())

    def test_revision_is_full_and_owned_by_runtime_not_receiving_git(self):
        with tempfile.TemporaryDirectory(prefix='screen-revision-') as t:
            runtime = Path(t)
            for value in ['003065a55', '', None, 'x' * 40]:
                (runtime / 'preparation.json').write_bytes(c.encode(dict(
                    candidate_commit=value)))
                with self.assertRaises(ValueError):
                    screen.revision(runtime)
            (runtime / 'preparation.json').write_bytes(c.encode(dict(
                candidate_commit='3' * 40)))
            self.assertEqual(screen.revision(runtime), '3' * 40)

    def test_exact_new_epoch_candidate_template_needs_no_old_inverse(self):
        with tempfile.TemporaryDirectory(prefix='screen-template-') as t:
            r, _, q, fp, _, _, _, _ = inputs(Path(t) / '.agent-files')
            seal_path = r / 'qualification-seal-v2.json'
            seal = c.load(seal_path)
            name = 'retained-sources-v2/candidate.sml.in'
            (r / name).write_bytes((screen.HERE / 'candidate.sml.in').read_bytes())
            digest = c.sha(r / name)
            seal['files'][name]['sha256'] = digest
            seal['external_evidence'][str(screen.HERE /
                                           'candidate.sml.in')] = digest
            seal_path.write_bytes(c.encode(seal))
            self.assertTrue(screen.qualification_seal(r, seal_path, q, fp))

    def test_exact_57_config_prepare_frozen_tools_commands_and_modes(self):
        with tempfile.TemporaryDirectory(prefix='screen-') as t:
            base = Path(t) / '.agent-files'
            out, epoch = materialized(base)
            conf = c.load(out / 'config.json')
            self.assertEqual(len(conf['launch']), 57)
            self.assertEqual(conf['manifest']['resources'], screen.RESOURCES)
            self.assertEqual(conf['policy'], screen.POLICY)
            frozen = c.prepare(out / 'config.json', epoch)
            self.assertEqual(len(frozen['manifest']['slots']), 57)
            self.assertEqual(c.verify_frozen(epoch), frozen)
            self.assertTrue((epoch / 'payload/candidate/bin/hol').stat().st_mode
                            & 0o111)
            self.assertEqual(screen.verify(out)['physical_slots'], 57)
            refs = [x for x in frozen['manifest']['slots']
                    if x['role'] == 'reference']
            self.assertEqual(len(refs), 9)
            exports = [frozen['launch'][r['slot_id']]['outputs'][0] for r in refs]
            self.assertEqual(len(set(exports)), 9)
            for name in c.TOOLS:
                self.assertIn('tools/' + name, frozen['files'])
            candidate = (epoch / 'drivers/candidate.sml').read_text()
            reference = (epoch / 'drivers/reference.sml').read_text()
            for driver in (candidate, reference):
                self.assertLess(driver.index('open boolTheory;'),
                                driver.index('val setup_seconds'))
            for slot in frozen['manifest']['slots']:
                cmd = frozen['launch'][slot['slot_id']]['command']
                self.assertEqual(cmd['argv'][:2], ['/bin/bash',
                                                  str(epoch / 'drivers/run.sh')])
                self.assertEqual(cmd['env']['HHREF_CHECKPOINT'],
                                 str(epoch / 'inputs' / (slot['state'] + '.delta')))

    def test_post_staging_checker_is_frozen_from_qualified_v2_seal(self):
        with tempfile.TemporaryDirectory(prefix='screen-checker-') as t:
            out, epoch = materialized(Path(t) / '.agent-files')
            staged = out / 'qualification/prepared/preparation/semantics.py'
            current = out / 'qualification/semantics.qualified.py'
            self.assertEqual(staged.read_bytes(), b'# older staged checker\n')
            self.assertNotEqual(c.sha(staged), c.sha(current))
            self.assertEqual(c.sha(current), c.sha(screen.HERE / 'semantics.py'))
            self.assertNotEqual(c.sha(out / 'qualification/controller.qualified.py'),
                                c.sha(out / 'implementation/controller.py'))
            receipt = c.load(out / 'preflight.json')
            self.assertEqual(receipt['checker_sha256'], c.sha(current))
            original = out / 'qualification/receipts/oracle/started.json'
            self.assertEqual(original.read_bytes(),
                             b'synthetic original oracle started.json')
            self.assertTrue((out / 'qualification/oracle-reuse-manifest.json').is_file())
            self.assertEqual(receipt['qualification_seal_sha256'], c.sha(
                out / 'qualification/qualification-seal.json'))
            c.prepare(out / 'config.json', epoch)
            self.assertTrue(screen.verify(out)['verified'])
            self.assertEqual(c.verify_frozen(epoch)['root'], str(epoch))

    def test_unsealed_changed_or_wrong_qualification_fails_before_creation(self):
        for mutation in ('source', 'fixture', 'preparation', 'retained'):
            with self.subTest(mutation=mutation), tempfile.TemporaryDirectory(
                    prefix='screen-seal-') as t:
                base = Path(t) / '.agent-files'
                r, sp, q, fp, seal, _, _, _ = inputs(base)
                qsp = r / 'qualification-seal-v2.json'
                bad = c.load(qsp)
                if mutation == 'source':
                    bad['external_evidence'][str(
                        screen.HERE / 'semantics.py')] = '0' * 64
                elif mutation == 'fixture':
                    fp.write_bytes(fp.read_bytes() + b'\n')
                elif mutation == 'preparation':
                    (q / 'manifest.json').write_bytes(b'{}\n')
                else:
                    (r / 'retained-sources-v2/semantics.py').write_bytes(b'bad')
                qsp.write_bytes(c.encode(bad))
                out, epoch = base / 'materials', base / 'epoch'
                with (mock.patch.object(screen, 'inventory_seal',
                                        return_value=seal),
                      mock.patch.object(screen, 'semantic_receipt') as check):
                    with self.assertRaises(ValueError):
                        screen.materialize(r, sp, q, fp, out, epoch, qsp)
                    check.assert_not_called()
                self.assertFalse(out.exists())
                self.assertFalse(epoch.exists())

    def test_partial_semantics_never_creates_materials_or_config(self):
        with tempfile.TemporaryDirectory(prefix='screen-block-') as t:
            base = Path(t) / '.agent-files'
            r, sp, q, fp, seal, _, _, _ = inputs(base)
            out, epoch = base / 'materials', base / 'epoch'
            with (mock.patch.object(screen, 'inventory_seal', return_value=seal),
                  mock.patch.object(screen, 'external_runtime', return_value={}),
                  mock.patch.object(screen, 'semantic_receipt',
                                    side_effect=ValueError('partial fixture'))):
                with self.assertRaisesRegex(ValueError, 'partial'):
                    screen.materialize(r, sp, q, fp, out, epoch,
                                       r / 'qualification-seal-v2.json')
            self.assertFalse(out.exists())
            self.assertFalse(epoch.exists())

    def test_wrapper_elf_closure_uses_host_architecture_and_all_dependencies(self):
        # Metadata only: no ldd, shell, HOL or other child is launched.
        with mock.patch.object(screen.subprocess, 'Popen',
                               side_effect=AssertionError('child forbidden')):
            paths = screen.wrapper_libraries()
        self.assertIn('/bin/bash', paths)
        self.assertIn('/usr/bin/bwrap', paths)
        self.assertTrue(any('libtinfo.so.' in p for p in paths))
        self.assertTrue(any('libcap.so.' in p for p in paths))
        for path in paths:
            interpreters, needed = screen.elf_dependencies(path)
            self.assertTrue(set(interpreters) <= paths)
            for name in needed:
                self.assertTrue(any(Path(p).name == name for p in paths), name)

    def test_semantic_oracle_is_checked_once_and_reused_for_candidate(self):
        with tempfile.TemporaryDirectory(prefix='screen-oracle-') as t:
            base = Path(t) / '.agent-files'
            r, _, q, fp, _, f, prep, static = inputs(base)
            controls = f['receipt_controls']
            controls['epoch'] = str(r)
            prep['native'] = controls
            f['preparation_sha256'] = c.sha(q / 'manifest.json')
            oracle, candidate = Path(controls['oracle']), Path(controls['candidate'])
            paths = [oracle / 'oracle.jsonl', candidate / 'corpus.jsonl']
            paths.extend(candidate / (s + '-' + m + '.jsonl')
                         for s in semantics.STATES for m in semantics.METHODS)
            for path in paths:
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(b'synthetic-only\n')
                f['evidence'][str(path)] = c.sha(path)
            fp.write_bytes(c.encode(f))
            static['states'] = {s: f['snapshots'][s] for s in semantics.STATES}
            (q / 'static.json').write_bytes(c.encode(static))
            with (mock.patch.object(semantics, 'verify_preparation',
                                    return_value=prep),
                  mock.patch.object(semantics, 'check_native_receipts'),
                  mock.patch.object(semantics, 'check_oracle',
                                    return_value=f['rankings']) as check,
                  mock.patch.object(semantics, 'check_candidate',
                                    return_value={}) as parity,
                  mock.patch.object(semantics, 'snapshot_projection',
                                    side_effect=lambda p: p)):
                self.assertEqual(screen.semantic_receipt(q, fp, r)[0], f)
            check.assert_called_once_with(q, oracle)
            parity.assert_called_once_with(q, oracle, candidate,
                                           oracle_rankings=f['rankings'])

    def test_wrapper_frozen_resource_and_namespace_policy(self):
        wrapper = (screen.HERE / 'screen.sh.in').read_text()
        for text in ('--minheap=4096 --maxheap=4096 --gcthreads=1',
                     '--ro-bind "$E/payload/candidate"',
                     '--bind "$S" "$S"', '"$S/launched"'):
            self.assertIn(text, wrapper)
        self.assertNotIn('--bind "$E" "$E"', wrapper)


class ValidatorTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix='validator-')
        self.base = Path(self.temp.name) / '.agent-files'
        out, self.root = materialized(self.base)
        self.frozen = c.prepare(out / 'config.json', self.root)
        self.hashes = {name: c.sha(self.root / 'inputs' / name)
                       for name in semantics.HASHES}
        self.patch = mock.patch.object(semantics, 'HASHES', self.hashes)
        self.patch.start()

    def tearDown(self):
        self.patch.stop()
        self.temp.cleanup()

    def validate(self, slot, records=None, corpus=None):
        records = events(self.frozen, slot) if records is None else records
        log = self.root / 'rows' / (slot['slot_id'] + '.log')
        log.write_bytes(log_bytes(records, slot['role']))
        outputs = {}
        for name in self.frozen['launch'][slot['slot_id']]['outputs']:
            path = self.root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes((self.root / 'inputs/retained.audit.jsonl').read_bytes()
                             if corpus is None else corpus)
            outputs[name] = c.sha(path)
        return v.validate(self.root, self.frozen, slot, log, outputs)

    def test_all_arms_rotations_and_exact_projection(self):
        for slot in self.frozen['manifest']['slots']:
            self.assertTrue(self.validate(slot)['valid'])

    def test_reference_all_rows_and_only_rejected_alias_order_exception(self):
        slot = self.frozen['manifest']['slots'][0]
        raw = semantics.rows(self.root / 'inputs/retained.audit.jsonl')
        alias_order = [raw[0], raw[2], raw[1]]
        self.assertTrue(self.validate(slot, corpus=b''.join(
            c.encode(row) for row in alias_order))['valid'])
        for changed in ([dict(raw[0], goal_group=99)] + raw[1:], raw[:-1],
                        list(reversed(raw))):
            with self.assertRaises(ValueError):
                self.validate(slot, corpus=b''.join(c.encode(row)
                                                   for row in changed))

    def test_every_call_restore_capture_preimport_and_final_hooks_exact(self):
        slot = next(x for x in self.frozen['manifest']['slots']
                    if x['method'] == 'NB')
        original = events(self.frozen, slot)
        mutations = [lambda x: x[1].update(load_result='skipped'),
                     lambda x: x[1].update(active_expected=999),
                     lambda x: x[1].update(preimport_hook_calls=1),
                     lambda x: x[1].update(preimport_captures=1),
                     lambda x: x[1].update(preimport_hook_seconds='0.1'),
                     lambda x: x[1].update(hook_calls=0),
                     lambda x: x[2].update(round=1),
                     lambda x: x[90].update(goal='wrong'),
                     lambda x: x[161].update(ranking=['wrong']),
                     lambda x: x[162].update(snapshot='count-only'),
                     lambda x: x[-1].update(nb_captures=2),
                     lambda x: x[-1].update(final_hook_calls=280),
                     lambda x: x[-1].update(final_hook_seconds='0.02'),
                     lambda x: x[-1].update(warm_calls=True),
                     lambda x: x.pop(12)]
        for mutate in mutations:
            changed = copy.deepcopy(original)
            mutate(changed)
            with self.assertRaises(ValueError):
                self.validate(slot, changed)

    def test_partial_fixture_and_duplicate_json_fields_rejected(self):
        f = fixture(self.frozen['manifest']['goals'])
        f['native_qualified'] = False
        with self.assertRaises(ValueError):
            v.qualified(f, self.frozen['manifest']['goals'])
        with self.assertRaises(ValueError):
            json.loads('{"valid":true,"valid":false}', object_pairs_hook=v.unique)


if __name__ == '__main__':
    unittest.main()
