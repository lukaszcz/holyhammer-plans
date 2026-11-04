import hashlib
import json
from pathlib import Path
import tempfile
import types
import unittest
from unittest.mock import patch

import compare
import codec_fixture
import consumer
import guard_fixture
import metrics
import preload
import prepare_modules
import prepare_loader_authority
import prepare_profile_plans
import provider_preflight_fixture
import prepare_dynamic_map
import reference_entry
import reference_stage
import stage


class ToolsTests(unittest.TestCase):
    def test_bool_provider_preflight_extracts_exact_changed_block(self):
        base = reference_entry.BASE.read_text()
        changed = stage.provider_preload_transform(base).encode()
        fixture = provider_preflight_fixture.derive(changed,
            provider_preflight_fixture.PROVIDERS.read_bytes(),
            provider_preflight_fixture.DIAGNOSTIC.read_bytes()).decode()
        self.assertTrue(fixture.startswith('open HolKernel boolLib aiLib testutils\n'))
        self.assertIn('fn item => item = name) task07_initial', fixture)
        self.assertIn('not initial andalso (already orelse Qualification.sourceAllowed', fixture)
        self.assertIn('task07_load_provider ("bool",', fixture)
        self.assertIn('TASK07 bool preload provider preflight OK', fixture)
        with self.assertRaisesRegex(ValueError, 'guard differs'):
            provider_preflight_fixture.derive(changed.replace(b'already orelse', b'false orelse'),
                provider_preflight_fixture.PROVIDERS.read_bytes(),
                provider_preflight_fixture.DIAGNOSTIC.read_bytes())

    def test_plan_inputs_reject_conflicting_closure_hashes(self):
        inputs = {}
        prepare_profile_plans.add_input(inputs, '/runtime/source.sml', 'one')
        prepare_profile_plans.add_input(inputs, '/runtime/source.sml', 'one')
        with self.assertRaisesRegex(ValueError, 'conflicting input'):
            prepare_profile_plans.add_input(inputs, '/runtime/source.sml', 'other')
        with self.assertRaisesRegex(ValueError, 'conflicting input'):
            prepare_profile_plans.add_input(inputs, 'relative.sml', 'one')

    def test_codec_fixture_extracts_exact_roundtrip_check(self):
        metrics = (codec_fixture.HERE / 'metrics.sml').read_bytes()
        diagnostic = codec_fixture.DIAGNOSTIC.read_bytes()
        fixture = codec_fixture.derive(metrics, diagnostic).decode()
        self.assertIn('Real.fmt (StringCvt.GEN (SOME 17))', fixture)
        self.assertIn('[0.0, ~0.0, 1.0, ~1.0, 0.1, ~0.1]', fixture)
        self.assertIn('TASK07 exact real codec preflight OK', fixture)
        self.assertNotIn('fun task07_metrics path', fixture)
        with self.assertRaises(ValueError):
            codec_fixture.derive(metrics + b' ', diagnostic)

    def test_dynamic_map_requires_guard_and_survey_identity(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp).resolve()
            source = root / 'source'
            source.mkdir()
            def write(name, value):
                raw = (json.dumps(value) + '\n').encode()
                (source / name).write_bytes(raw)
                return hashlib.sha256(raw).hexdigest()
            survey = {'schema': 'task07-private-static-closure-candidate-v3',
                      'sources': {'s': {'path': '/s', 'sha256': 'x'}}}
            survey_hash = write('SURVEY.json', survey)
            complete = {'before_graph_sha256': 'g', 'after_graph_sha256': 'g',
                        'survey_sha256': survey_hash}
            owner = {'returncode': 0, 'timeout': False, 'interrupted_signal': None,
                     'error': None, 'group_clean': True, 'surviving_group_after_leader': False,
                     'observed_live_or_unknown_descendants': [], 'clock_monitor': {'stable': True}}
            start = {'argv': ['owner', '--guard-entry-sha256', prepare_dynamic_map.GUARD_SHA]}
            pins = {'COMPLETED.json': write('COMPLETED.json', complete),
                    'EXIT.json': write('EXIT.json', owner),
                    'STARTED.json': write('STARTED.json', start)}
            with patch.object(prepare_dynamic_map, 'ROOT', root), \
                    patch.object(prepare_dynamic_map, 'SOURCE', source), \
                    patch.object(prepare_dynamic_map, 'PINS', pins), \
                    patch.object(prepare_dynamic_map.sys, 'argv',
                                 ['prepare', str(root / 'cache-fix-dynamic-map-good')]):
                prepare_dynamic_map.main()
            start['argv'][-1] = 'wrong'
            pins['STARTED.json'] = write('STARTED.json', start)
            with patch.object(prepare_dynamic_map, 'ROOT', root), \
                    patch.object(prepare_dynamic_map, 'SOURCE', source), \
                    patch.object(prepare_dynamic_map, 'PINS', pins), \
                    patch.object(prepare_dynamic_map.sys, 'argv',
                                 ['prepare', str(root / 'cache-fix-dynamic-map-bad')]):
                with self.assertRaisesRegex(ValueError, 'guard identity'):
                    prepare_dynamic_map.main()

    def test_provider_callback_sources_are_graph_bound(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp).resolve()
            descriptor, source, callback = (root / x for x in ('p.uo', 'p.sml', 'dependency.sml'))
            for path in (descriptor, source, callback):
                path.write_bytes(path.name.encode())
            providers = ''.join('T\t' + str(descriptor) + '\t' + str(source) + '\tfresh\n'
                                for _ in range(279)).encode()
            row = {'theory': 'T', 'descriptor': str(descriptor), 'source': str(source),
                   'already': False, 'used': [str(callback)]}
            raw = (json.dumps(row) + '\n').encode() * 279
            graph = {'files': {str(callback): hashlib.sha256(callback.read_bytes()).hexdigest(),
                               str(source): hashlib.sha256(source.read_bytes()).hexdigest()}}
            self.assertEqual(consumer.provider_loads(raw, providers, graph, [str(source)], [], [])['count'], 279)
            with self.assertRaisesRegex(ValueError, 'callback source'):
                consumer.provider_loads(raw, providers, {'files': {}}, [str(source)], [], [])
            with self.assertRaisesRegex(ValueError, 'unobserved'):
                consumer.provider_loads(raw, providers, graph, [], [], [])
            with self.assertRaisesRegex(ValueError, 'initially loaded'):
                consumer.provider_loads(raw, providers, graph, [str(source)], [], ['TTheory'])
            with self.assertRaisesRegex(ValueError, 'unobserved'):
                consumer.provider_loads(raw, providers, graph, ['/wrong'], [], [])
            alias = root / 'alias.sml'
            alias.symlink_to(source)
            aliased = {**row, 'source': str(alias)}
            alias_raw = (json.dumps(aliased) + '\n').encode() * 279
            alias_graph = {'files': {**graph['files'], str(alias): graph['files'][str(source)]}}
            with self.assertRaisesRegex(ValueError, 'unobserved'):
                consumer.provider_loads(alias_raw, providers, alias_graph, [str(alias)], [], [])
            callback.write_bytes(b'drift')
            with self.assertRaisesRegex(ValueError, 'callback source'):
                consumer.provider_loads(raw, providers, graph, [str(source)], [], [])

    def test_extracted_guard_fixture_pins_all_missing_cases(self):
        entry = stage.derive_entry(stage.BASE.read_bytes(), stage.KNN.read_bytes(),
                                   (stage.HERE / 'metrics.sml').read_bytes())
        fixture = guard_fixture.derive(entry).decode()
        self.assertIn('task07_check task07_all', fixture)
        self.assertIn('List.filter (fn name => name <> missing)', fixture)
        self.assertIn('TASK07 protected-module guard cases OK', fixture)
        for name in guard_fixture.NAMES:
            self.assertEqual(fixture.count('"' + name + '"'), 2)
        with self.assertRaises(ValueError):
            guard_fixture.derive(entry.replace(b'"TieWitness"', b'"wrong"', 1))

    def test_bootstrap_requires_qualifier_dependencies_loaded(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp).resolve() / 'numLib.sml'
            path.write_bytes(b'numlib')
            item = {'path': str(path), 'sha256': hashlib.sha256(path.read_bytes()).hexdigest()}
            row = {'initial_loaded': ['base', 'RunSelftest'], 'sources': [str(path)],
                   'canonical_sources': [str(path)],
                   'before_theories': ['base', 'RunSelftest', 'numLib', 'Qualification',
                                       'testutils', 'Reference', 'TrackedLoad', 'TieWitness']}
            encode = lambda value: (json.dumps(value) + '\n').encode()
            snapshot = {'modules': ['base']}
            closure = {'sources': {str(path): item}}
            inputs = {str(path): path.read_bytes()}
            consumer.bootstrap_record(encode(row), snapshot, closure, inputs, [], [])
            for name in ('Reference', 'TrackedLoad', 'TieWitness'):
                changed = {**row, 'before_theories': [x for x in row['before_theories'] if x != name]}
                with self.assertRaisesRegex(ValueError, 'bootstrap module state'):
                    consumer.bootstrap_record(encode(changed), snapshot, closure, inputs, [], [])
            with self.assertRaisesRegex(ValueError, 'initially loaded'):
                consumer.bootstrap_record(encode(row), snapshot, closure, inputs, ['T'], ['TTheory'])

    def test_loader_authority_rejects_callback_substitution(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp).resolve()
            survey_dir = root / 'cache-fix-loader-survey-reference-001'
            diag_dir = root / 'cache-fix-loader-diag-reference-001'
            survey_dir.mkdir(); diag_dir.mkdir()
            names = ('mlFeature', 'mlThmData', 'mlNearestNeighbor', 'RunSelftest')
            rows = [{'kind': 'initial', 'modules': ['core', 'boot']}]
            rows += [{'name': name, 'sources': [name], 'canonical_sources': ['/x/' + name]}
                     for name in names[:3]]
            rows += [{'kind': 'before-selftest', 'modules': ['core', 'boot']},
                     {'name': names[3], 'sources': [names[3]], 'canonical_sources': ['/x/' + names[3]]}]
            boot = {'initial_loaded': ['core', 'boot', 'RunSelftest'], 'sources': ['qualifier'],
                    'canonical_sources': ['/x/qualifier']}
            callbacks = {name: {'path': '/x/' + name} for name in (*names, 'qualifier')}
            survey = {'schema': 'task07-private-static-closure-v1', 'sources': {}, 'callbacks': callbacks}
            def write(path, data):
                raw = data if isinstance(data, bytes) else (json.dumps(data) + '\n').encode()
                path.write_bytes(raw)
                return hashlib.sha256(raw).hexdigest()
            preload_hash = write(diag_dir / 'preload.jsonl',
                                 ''.join(json.dumps(row) + '\n' for row in rows).encode())
            boot_hash = write(diag_dir / 'bootstrap.json', boot)
            paths_hash = write(diag_dir / 'load-paths.txt', b'/paths\n')
            survey_hash = write(survey_dir / 'SURVEY.json', survey)
            request = {'initial_loaded': ['core', 'boot'], 'paths': ['/paths'],
                       'callbacks': [*names, 'qualifier'],
                       'canonical_callbacks': ['/x/' + name for name in (*names, 'qualifier')]}
            request_hash = write(survey_dir / 'REQUEST.json', request)
            owner = {'returncode': 0, 'timeout': False, 'interrupted_signal': None,
                     'error': None, 'group_clean': True, 'surviving_group_after_leader': False,
                     'observed_live_or_unknown_descendants': [], 'clock_monitor': {'stable': True}}
            diag = {'descriptors_sha256': 'd', 'before_graph_sha256': 'g', 'after_graph_sha256': 'g',
                    'preload_sha256': preload_hash, 'bootstrap_sha256': boot_hash,
                    'load_paths_sha256': paths_hash}
            completion = {'descriptors_sha256': 'd', 'before_graph_sha256': 'g',
                          'after_graph_sha256': 'g', 'survey_sha256': survey_hash,
                          'request_sha256': request_hash}
            pins = {'reference': {'survey': write(survey_dir / 'COMPLETED.json', completion),
                                  'survey_owner': write(survey_dir / 'EXIT.json', owner),
                                  'diagnostic': write(diag_dir / 'COMPLETED.json', diag),
                                  'diagnostic_owner': write(diag_dir / 'EXIT.json', owner)}}
            with patch.object(prepare_loader_authority, 'ROOT', root), \
                    patch.object(prepare_loader_authority, 'PINS', pins):
                result = prepare_loader_authority.prepare('reference', {})
                self.assertEqual(result[0]['preload-initial.json']['modules'], ['core'])
                self.assertEqual(result[0]['startup.json']['modules'], ['core', 'boot'])
                request['paths'] = ['/wrong']
                completion['request_sha256'] = write(survey_dir / 'REQUEST.json', request)
                pins['reference']['survey'] = write(survey_dir / 'COMPLETED.json', completion)
                with self.assertRaisesRegex(ValueError, 'survey request'):
                    prepare_loader_authority.prepare('reference', {})
                request['paths'] = ['/paths']
                completion['request_sha256'] = write(survey_dir / 'REQUEST.json', request)
                survey['callbacks']['qualifier']['path'] = '/wrong'
                completion['survey_sha256'] = write(survey_dir / 'SURVEY.json', survey)
                pins['reference']['survey'] = write(survey_dir / 'COMPLETED.json', completion)
                with self.assertRaisesRegex(ValueError, 'callback mapping'):
                    prepare_loader_authority.prepare('reference', {})

    def test_dynamic_callbacks_reject_preloaded_reference_reload(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp).resolve()
            inputs, sources, rows = {}, {}, []
            for name in ('hhSlice', 'hhDirectKnn', 'DirectReference'):
                path = root / (name + '.sml')
                path.write_bytes(name.encode())
                inputs[str(path)] = path.read_bytes()
                sources[str(path)] = {'path': str(path), 'sha256': hashlib.sha256(path.read_bytes()).hexdigest()}
                rows.append({'module': name, 'sources': [str(path)], 'canonical_sources': [str(path)]})
            encode = lambda data: ''.join(json.dumps(row) + '\n' for row in data).encode()
            self.assertEqual(consumer.module_records(encode(rows), {'sources': sources}, inputs)['count'], 3)
            path = root / 'Reference.sml'
            path.write_bytes(b'reference')
            inputs[str(path)] = path.read_bytes()
            sources[str(path)] = {'path': str(path), 'sha256': hashlib.sha256(path.read_bytes()).hexdigest()}
            rows[-1]['sources'].append(str(path))
            rows[-1]['canonical_sources'].append(str(path))
            with self.assertRaisesRegex(ValueError, 'previously loaded'):
                consumer.module_records(encode(rows), {'sources': sources}, inputs)

    def test_consumer_exercises_both_arm_output_paths(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp).resolve()
            for arm in ('develop', 'candidate'):
                target = root / arm
                target.mkdir()
                names = consumer.module('outputs').NAMES[arm]
                reserved = {name: str(target / name) for name in names}
                common = {'HHQUAL_ENTRY': 'entry', 'HHQUAL_PATHS': 'paths',
                          'TASK07_PATHS': 'paths', 'TASK07_THEORIES': 'theories',
                          'TASK07_PROVIDERS': 'providers', 'TASK07_GOALS': 'goals',
                          'TASK07_COUNTS': 'counts', 'TASK07_STARTUP_SNAPSHOT': 'startup',
                          'TASK07_PROVIDER_GRAPH': 'provider-graph',
                          'TASK07_BOOTSTRAP_CLOSURE': 'bootstrap-closure',
                          'TASK07_PRELOAD_INITIAL': 'initial', 'TASK07_PRELOAD_CLOSURE': 'closure',
                          'TASK07_BOOT_SOURCE': 'boot-source', 'TASK07_PRELOAD_BINDINGS': 'bindings',
                          'TASK07_BOOT_MODULE': str(root / 'boot'), 'HOLDIR': str(root)}
                outputs = {'TASK07_GOAL_IDENTITIES': 'goal-identities.jsonl',
                           'TASK07_MATRIX': 'matrix.jsonl', 'TASK07_PROVIDER_LOADS': 'provider-loads.jsonl',
                           'TASK07_BOOTSTRAP': 'bootstrap.json', 'TASK07_PRELOAD_TRACE': 'preload.jsonl',
                           'TASK07_REFERENCE_METRICS': 'reference-metrics.jsonl'}
                if arm == 'develop':
                    outputs.update({'TASK07_REFERENCE_AUDIT': 'reference-audit.jsonl',
                                    'TASK07_REFERENCE_ROWS': 'reference-rows.tsv'})
                else:
                    outputs.update({'TASK07_NATURAL_AUDIT': 'natural-audit.jsonl',
                                    'TASK07_DIRECT_AUDIT': 'direct-audit.jsonl',
                                    'TASK07_DIRECT_RANKINGS': 'direct-rankings.jsonl',
                                    'TASK07_MODULE_LOADS': 'module-loads.jsonl',
                                    'TASK07_DIRECT_METRICS': 'direct-metrics.jsonl'})
                    for key in ('SLICE_SOURCE', 'DIRECT_SOURCE',
                                'ADAPTER_SOURCE', 'MODULE_CLOSURE'):
                        common['TASK07_' + key] = key
                    for key in ('SLICE_MODULE', 'DIRECT_MODULE', 'ADAPTER_MODULE'):
                        common['TASK07_' + key] = str(root / key)
                common.update({key: reserved[name] for key, name in outputs.items()})
                inputs = {v: b'{}' for k, v in common.items() if not v.startswith('/')}
                inputs.update({'goals': b'g\tt\tn\tx\n', 'counts': b'1\n',
                               'initial': b'{"modules":[]}',
                               'bindings': json.dumps({'variant': 'reference' if arm == 'develop'
                                                       else 'candidate'}).encode()})
                plan = {'arm': arm, 'runtime': str(root), 'cwd': str(root), 'maxheap_mib': 64,
                        'environment': common, 'inputs': {},
                        'output_plan': {'arm': arm, 'directory': str(target)}}
                variants = types.SimpleNamespace(validate_bindings=lambda b, e, i: b['variant'],
                                                 validate=lambda *a: {'modules': 4})
                fake_modules = {'outputs': types.SimpleNamespace(ROOT=root,
                                    verify=lambda *a: reserved),
                                'matrix': types.SimpleNamespace(validate=lambda *a: {},
                                    validate_direct=lambda *a: {}),
                                'metrics': types.SimpleNamespace(validate=lambda *a: {'sha256': 'equal'}),
                                'preload': variants,
                                'identities': types.SimpleNamespace(identity=lambda *a: {})}
                def run(argv, **kwargs):
                    self.assertEqual(argv[-1], str(root / 'boot'))
                    for name, path in reserved.items():
                        Path(path).write_bytes(b'{}\n')
                    Path(reserved['preload.jsonl']).write_bytes(
                        b'{}\n{"canonical_sources":[]}\n{"canonical_sources":[]}\n'
                        b'{"canonical_sources":[]}\n{}\n{"canonical_sources":[]}\n')
                    Path(reserved['bootstrap.json']).write_bytes(b'{"canonical_sources":[]}\n')
                    return types.SimpleNamespace(returncode=0)
                with patch.object(consumer, 'module', side_effect=lambda n: fake_modules[n]), \
                        patch.object(consumer, 'input_bytes', return_value=inputs), \
                        patch.object(consumer, 'bootstrap_record', return_value={}), \
                        patch.object(consumer, 'module_records', return_value={}), \
                        patch.object(consumer, 'provider_loads', return_value={}):
                    checks = consumer.execute(plan, run=run)
                self.assertEqual(checks['preload']['variant'],
                                 'reference' if arm == 'develop' else 'candidate')

    def test_reference_only_entry_preserves_full_population_and_metrics(self):
        base = reference_entry.BASE.read_bytes()
        knn = stage.KNN.read_bytes()
        metrics = (Path(stage.HERE) / 'metrics.sml').read_bytes()
        derived = reference_entry.derive(base, knn, metrics, stage.derive_score,
                                         stage.provider_preload_transform).decode()
        self.assertIn('fn item => item = name) task07_initial', derived)
        self.assertIn('not initial andalso (already orelse Qualification.sourceAllowed', derived)
        self.assertIn('val data = mlThmData.create_thmdata ()', derived)
        self.assertIn('task07_metrics (env "TASK07_REFERENCE_METRICS") data', derived)
        self.assertNotIn('TASK07_DIRECT_METRICS', derived)
        self.assertNotIn('hhDirectKnn', derived)
        self.assertIn('Reference.dump (fresh (env "TASK07_REFERENCE_AUDIT")) checks data', derived)
        self.assertIn('map (fn n => (id, g, n)) counts', derived)
        with self.assertRaises(ValueError):
            reference_entry.derive(base + b' ', knn, metrics, stage.derive_score,
                                   stage.provider_preload_transform)
        with self.assertRaises(ValueError):
            reference_entry.derive(base, knn, metrics + b' ', stage.derive_score,
                                   stage.provider_preload_transform)

    def test_module_stage_selection_and_drift(self):
        def fake_git(name, key):
            return ('git:' + name + ':' + key).encode()
        def fake_original(name, key):
            return ('original:' + name + ':' + key).encode()
        with tempfile.TemporaryDirectory() as tmp:
            boot = Path(tmp).resolve() / 'boot.sml'
            boot.write_bytes(b'boot')
            with patch.object(prepare_modules, 'git_source', fake_git), \
                    patch.object(prepare_modules, 'original', fake_original), \
                    patch.object(prepare_modules, 'BOOT', boot), \
                    patch.dict(prepare_modules.PINS, {'boot': hashlib.sha256(b'boot').hexdigest()}):
                arms = prepare_modules.snapshots()
                for name in ('mlFeature.sml', 'mlFeature.sig',
                             'mlNearestNeighbor.sml', 'mlNearestNeighbor.sig', 'boot.sml'):
                    self.assertEqual(arms['reference'][name], arms['candidate'][name])
                for name in ('mlThmData.sml', 'mlThmData.sig'):
                    self.assertTrue(arms['reference'][name].startswith(b'original:'))
                    self.assertTrue(arms['candidate'][name].startswith(b'git:'))
                boot.write_bytes(b'drift')
                with self.assertRaisesRegex(ValueError, 'source differs'):
                    prepare_modules.snapshots()
        with patch.object(prepare_modules.sys, 'argv', ['prepare', '/tmp/unsafe']):
            with self.assertRaisesRegex(ValueError, 'unsafe output'):
                prepare_modules.main()

    def test_preload_approved_binding_substitution(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp).resolve()
            modules, inputs, env, digests = {}, {}, {}, {}
            for key in ('FEATURE', 'THMDATA', 'KNN', 'BOOT', 'SELFTEST'):
                stem = str(root / key)
                source = stem + '.sml'
                raw = key.encode()
                Path(source).write_bytes(raw)
                digest = hashlib.sha256(raw).hexdigest()
                inputs[source] = raw
                modules[key] = {'stem': stem, 'source': source, 'sha256': digest}
                env['TASK07_BOOT_MODULE' if key == 'BOOT' else 'TASK07_' + key + '_STEM'] = stem
                env['TASK07_' + key + '_SOURCE'] = source
                digests[key] = digest
            authority = {'variant': 'reference', 'modules': modules}
            with patch.dict(preload.SOURCE_SHA, {'reference': digests}), \
                    patch.object(preload, 'BOOT_SHA', digests['BOOT']):
                self.assertEqual(preload.validate_bindings(authority, env, inputs), 'reference')
                for key in ('FEATURE', 'THMDATA', 'KNN', 'SELFTEST'):
                    with self.assertRaises(ValueError):
                        preload.validate_bindings(authority,
                            {**env, 'TASK07_' + key + '_STEM': str(root / 'other')}, inputs)
                with self.assertRaises(ValueError):
                    preload.validate_bindings(authority,
                        {**env, 'TASK07_BOOT_MODULE': str(root / 'other')}, inputs)
                with self.assertRaises(ValueError):
                    preload.validate_bindings(authority, env,
                        {**inputs, modules['FEATURE']['source']: b'drift'})
                altered = json.loads(json.dumps(authority))
                altered['modules']['THMDATA']['sha256'] = digests['KNN']
                with self.assertRaises(ValueError):
                    preload.validate_bindings(altered, env, inputs)
                with patch.dict(preload.SOURCE_SHA, {'reference': {**digests, 'KNN': '0' * 64}}):
                    with self.assertRaises(ValueError):
                        preload.validate_bindings(authority, env, inputs)

    def test_preload_order_source_binding_and_snapshots(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp).resolve()
            names = ['mlFeature', 'mlThmData', 'mlNearestNeighbor']
            inputs, sources = {}, {}
            rows = [{'kind': 'initial', 'modules': ['core', 'boot']}]
            for name in names + ['RunSelftest']:
                path = root / (name + '.sml')
                raw = name.encode()
                path.write_bytes(raw)
                inputs[str(path)] = raw
                logical = 'logical/' + name
                sources[logical] = {'path': str(path), 'sha256': hashlib.sha256(raw).hexdigest()}
                row = {'kind': 'module', 'name': name, 'sources': [logical],
                       'canonical_sources': [str(path)]}
                if name == 'RunSelftest':
                    selftest_row = row
                else:
                    rows.append(row)
            rows.append({'kind': 'before-selftest', 'modules': ['core', 'boot'] + names})
            rows.append(selftest_row)
            initial, closure = {'modules': ['core', 'selftest']}, {'sources': sources}
            bootstrap = {'initial_loaded': ['core', 'boot', 'RunSelftest'] + names}
            bindings = {'modules': {key: {'source': str(root / (name + '.sml'))}
                for key, name in (('FEATURE', 'mlFeature'), ('THMDATA', 'mlThmData'),
                                  ('KNN', 'mlNearestNeighbor'), ('SELFTEST', 'RunSelftest'))}}
            encode = lambda rs: ''.join(json.dumps(r) + '\n' for r in rs).encode()
            self.assertEqual(preload.validate(encode(rows), initial, closure, inputs, bootstrap, bindings)['modules'], 4)
            for bad in ([rows[0], rows[2], rows[1], *rows[3:]],
                        [rows[0], dict(rows[1], canonical_sources=[str(root / 'wrong')]), *rows[2:]],
                        [*rows[:4], dict(rows[4], modules=rows[4]['modules'] + ['RunSelftest']), rows[5]],
                        [*rows[:5], dict(rows[5], canonical_sources=[str(root / 'wrong')])],
                        [dict(rows[0], modules=['unexpected']), *rows[1:]], rows[:-1]):
                with self.assertRaises(ValueError):
                    preload.validate(encode(bad), initial, closure, inputs, bootstrap, bindings)
            with self.assertRaises(ValueError):
                preload.validate(encode(rows), initial, closure,
                                 {**inputs, str(root / 'mlFeature.sml'): b'tampered'}, bootstrap, bindings)
            with self.assertRaisesRegex(ValueError, 'already in initial heap'):
                preload.validate(encode([dict(rows[0], modules=rows[0]['modules'] + ['mlFeature']),
                                         *rows[1:]]),
                                 {'modules': initial['modules'] + ['mlFeature']}, closure,
                                 inputs, bootstrap, bindings)

    def test_derived_scorer_and_profile_preserve_anchors(self):
        knn, base = stage.KNN.read_bytes(), stage.BASE.read_bytes()
        derived = stage.derive_score(knn).decode()
        self.assertIn('fun task07_score symweight feao feap =', derived)
        self.assertIn('inter_increasing feao feap', derived)
        self.assertIn('sum_real weightl', derived)
        with self.assertRaisesRegex(ValueError, 'score source differs'):
            stage.derive_score(knn + b' ')
        entry = stage.derive_entry(base, knn, b'(* METRICS SENTINEL *)\n').decode()
        self.assertIn('fn item => item = name) task07_initial', entry)
        self.assertIn('not initial andalso (already orelse Qualification.sourceAllowed', entry)
        self.assertLess(entry.index('clean_goalsubfea_cache'), entry.index('val reference ='))
        self.assertLess(entry.index('val (direct, _, _)'), entry.index('METRICS SENTINEL'))
        self.assertLess(entry.index('METRICS SENTINEL'), entry.index('Reference.dump'))
        self.assertLess(entry.index('protected module missing before dynamic loads'),
                        entry.index('task07_load_pinned "hhSlice"'))
        guard = entry.split('val _ = if List.all (fn name =>', 1)[1].split('then () else raise Fail', 1)[0]
        for name in ('mlFeature', 'mlThmData', 'mlNearestNeighbor', 'Reference',
                     'TrackedLoad', 'TieWitness', 'Qualification', 'testutils', 'numLib'):
            self.assertIn('"' + name + '"', guard)
        with self.assertRaisesRegex(ValueError, 'profile entry differs'):
            stage.derive_entry(base + b' ', knn, b'')
        with self.assertRaisesRegex(ValueError, 'provider preload anchors'):
            stage.provider_preload_transform(base.decode().replace('val initial = List.exists',
                                                                   'val changed = List.exists', 1))
        with patch.object(stage.sys, 'argv', ['stage', 'wrong', stage.KNN_SHA,
                str(stage.ROOT / 'cache-fix-profile-stage-never-created')]):
            with self.assertRaisesRegex(ValueError, 'pin'):
                stage.main()

    def test_metric_order_type_completeness_and_sign(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            audit = root / 'audit'
            sidecar = root / 'metrics'
            audit_rows = [{'kind': 'context', 'candidates': 2, 'weights': [[1, 1.0], [2, 2.0]]},
                          {'kind': 'candidate', 'name': 'A'}, {'kind': 'candidate', 'name': 'B'}]
            audit.write_text(''.join(json.dumps(r) + '\n' for r in audit_rows))
            data = [{'kind': 'weight', 'feature': 1, 'real': '1.0', 'negative': False},
                    {'kind': 'weight', 'feature': 2, 'real': '~0.0', 'negative': True},
                    {'kind': 'score', 'goal': 'g', 'index': 0, 'name': 'A', 'real': '0.0'},
                    {'kind': 'score', 'goal': 'g', 'index': 1, 'name': 'B', 'real': '2.5'}]
            def write(rows):
                sidecar.write_text(''.join(json.dumps(r) + '\n' for r in rows))
            write(data)
            result = metrics.validate(sidecar, audit, ['g'])
            self.assertEqual(result['scores'], 2)
            self.assertEqual(result['sha256'], hashlib.sha256(sidecar.read_bytes()).hexdigest())
            for bad in (data[:-1], [data[1], data[0], *data[2:]],
                        [dict(data[0], real='nan'), *data[1:]],
                        [data[0], dict(data[1], negative=False), *data[2:]],
                        [*data[:2], dict(data[2], name='wrong'), data[3]]):
                write(bad)
                with self.assertRaises(ValueError):
                    metrics.validate(sidecar, audit, ['g'])

    def test_reference_file_identity_and_symlink_refusal(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp).resolve()
            (root / 'reference').mkdir()
            for name in reference_stage.PINS:
                (root / name).write_bytes(name.encode())
            pins = {name: hashlib.sha256(name.encode()).hexdigest()
                    for name in reference_stage.PINS}
            with patch.object(reference_stage, 'PINS', pins):
                self.assertEqual(len(reference_stage.prepare(root)), 5)
                (root / 'mlThmData.sml').write_text('changed')
                with self.assertRaisesRegex(ValueError, 'source differs'):
                    reference_stage.prepare(root)
                (root / 'mlThmData.sml').unlink()
                (root / 'mlThmData.sml').symlink_to(root / 'mlThmData.sig')
                with self.assertRaisesRegex(ValueError, 'unsafe'):
                    reference_stage.prepare(root)

    def test_cross_arm_differences_are_not_hidden(self):
        output = {key: key for key in compare.FILES}
        output['direct-audit.jsonl'] = output['natural-audit.jsonl']
        output['direct-metrics.jsonl'] = output['reference-metrics.jsonl']
        reference = {key: key for key in compare.REFERENCE_FILES}
        reference['reference-audit.jsonl'] = output['direct-audit.jsonl']
        left = {'outputs': reference, 'identity_sha256': 'identity'}
        right = {'outputs': dict(output), 'identity_sha256': 'identity'}
        self.assertEqual(compare.compare(left, right)['differences'], [])
        right['outputs']['direct-audit.jsonl'] = 'changed'
        self.assertIn('reference/candidate direct audit',
                      compare.compare(left, right)['differences'])

    def test_owner_pair_and_distinct_arms(self):
        existing = compare.EVIDENCE / 'direct-comparison-candidate-004'
        arm = {'directory': str(existing),
               'completion': {'path': '/tmp/first/COMPLETED.json', 'sha256': 'x'},
               'owner_exit': {'path': '/tmp/second/EXIT.json', 'sha256': 'y'},
               'matrix': {}, 'identities': {}}
        with self.assertRaisesRegex(ValueError, 'pairing'):
            compare.result(arm, 'reference')
        with self.assertRaisesRegex(ValueError, 'distinct'):
            compare.distinct_arms({'reference': arm, 'candidate': arm})


if __name__ == '__main__':
    unittest.main()
