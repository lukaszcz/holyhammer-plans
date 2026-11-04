import hashlib
import json
from pathlib import Path
import tempfile
import unittest
import profile_consumer_owner as owner

class ProfileOwnerTests(unittest.TestCase):
    def test_plan_binding_and_substitutions(self):
        runtime, result, work, entry, built = map(Path, ('/runtime','/result','/work','/entry','/built'))
        env = {'HOME': str(work), 'TMPDIR': '/tmp', 'HHQUAL_ENTRY': str(entry),
               'TASK07_BOOT_MODULE': str(built / 'module/boot')}
        plan = {'arm': 'candidate', 'runtime': str(runtime), 'maxheap_mib': 4096,
                'environment': env, 'output_plan': {'directory': str(result)}}
        owner.check_profile_plan(plan, 'candidate', runtime, result, work, entry, built)
        for key in list(env):
            old = env[key]; env[key] = '/wrong'
            with self.assertRaisesRegex(ValueError, 'binding'):
                owner.check_profile_plan(plan, 'candidate', runtime, result, work, entry, built)
            env[key] = old
        with self.assertRaisesRegex(ValueError, 'binding'):
            owner.check_profile_plan(plan, 'reference', runtime, result, work, entry, built)

    def test_read_pinned_returns_verified_bytes_and_rejects_drift(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / 'pinned.json'
            path.write_bytes(b'{"version":1}')
            digest = hashlib.sha256(path.read_bytes()).hexdigest()
            self.assertEqual(owner.read_pinned(path, digest), b'{"version":1}')
            path.write_bytes(b'{"version":2}')
            with self.assertRaisesRegex(ValueError, 'pinned input'):
                owner.read_pinned(path, digest)

    def test_loader_authority_rejects_substitution(self):
        evidence = Path('/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_07')
        built = evidence / 'cache-fix-module-build-candidate-001'
        authority = evidence / 'cache-fix-loader-authority-001/candidate'
        binding = evidence / 'cache-fix-preload-bindings-001/candidate.json'
        env, inputs = {}, {}
        for key, leaf in (('TASK07_PRELOAD_INITIAL','preload-initial.json'),
                          ('TASK07_STARTUP_SNAPSHOT','startup.json'),
                          ('TASK07_PRELOAD_CLOSURE','closure.json'),
                          ('TASK07_BOOTSTRAP_CLOSURE','closure.json'),
                          ('TASK07_PATHS','load-paths.txt'), ('HHQUAL_PATHS','load-paths.txt')):
            path = authority / leaf
            env[key] = str(path); inputs[str(path)] = owner.digest(path)
        env['TASK07_PRELOAD_BINDINGS'] = str(binding); inputs[str(binding)] = owner.digest(binding)
        for key, directory, name in (('FEATURE','module','mlFeature'), ('THMDATA','module','mlThmData'),
                                     ('KNN','module','mlNearestNeighbor'), ('SELFTEST','qualifier','RunSelftest')):
            stem = built / directory / name; source = stem.with_suffix('.sml')
            env['TASK07_' + key + '_STEM'] = str(stem)
            env['TASK07_' + key + '_SOURCE'] = str(source); inputs[str(source)] = owner.digest(source)
        boot = built / 'module/boot.sml'; env['TASK07_BOOT_SOURCE'] = str(boot); inputs[str(boot)] = owner.digest(boot)
        plan = {'environment': env, 'inputs': inputs}
        owner.check_loader_authority(plan, 'candidate', evidence, built)
        for key in ('TASK07_PRELOAD_INITIAL', 'TASK07_STARTUP_SNAPSHOT', 'TASK07_PRELOAD_CLOSURE',
                    'TASK07_BOOTSTRAP_CLOSURE', 'TASK07_PATHS', 'HHQUAL_PATHS',
                    'TASK07_PRELOAD_BINDINGS', 'TASK07_FEATURE_STEM', 'TASK07_BOOT_SOURCE'):
            old = env[key]; env[key] = '/wrong'
            with self.assertRaises(ValueError):
                owner.check_loader_authority(plan, 'candidate', evidence, built)
            env[key] = old

    def test_candidate_guard_and_dynamic_map(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            survey, complete, started, closure = [root / x for x in ('survey','completion','started','map')]
            sources = {}
            env = {'TASK07_MODULE_CLOSURE': str(closure)}
            for key, rel in (('SLICE', 'src/holyhammer/hhSlice'), ('DIRECT', 'src/holyhammer/hhDirectKnn'), ('ADAPTER', 'src/holyhammer/reference-direct/DirectReference')):
                stem = '/runtime/' + rel; source = stem + '.sml'
                env['TASK07_' + key + '_MODULE'] = stem; env['TASK07_' + key + '_SOURCE'] = source
                sources[source] = {'path': source, 'sha256': 'source-hash'}
            survey.write_text(json.dumps({'sources': sources}))
            digest = lambda p: hashlib.sha256(p.read_bytes()).hexdigest()
            complete.write_text(json.dumps({'survey_sha256': digest(survey)}))
            started.write_text(json.dumps({'argv':['owner','--guard-entry','/entry','--guard-entry-sha256','good']}))
            closure.write_text(json.dumps({'sources': sources}))
            plan = {'runtime': '/runtime', 'environment': env, 'inputs': {str(closure): digest(closure), **{path: 'source-hash' for path in sources}}}
            owner.check_candidate_authority(plan, Path('/entry'), 'good', survey, complete, started, digest(survey), digest(complete), digest(started))
            with self.assertRaisesRegex(ValueError, 'guard'):
                owner.check_candidate_authority(plan, Path('/wrong'), 'good', survey, complete, started, digest(survey), digest(complete), digest(started))
            with self.assertRaisesRegex(ValueError, 'pinned input'):
                owner.check_candidate_authority(plan, Path('/entry'), 'good', survey, complete, started, 'wrong', digest(complete), digest(started))
            old = env['TASK07_DIRECT_MODULE']; env['TASK07_DIRECT_MODULE'] = '/wrong'
            with self.assertRaisesRegex(ValueError, 'dynamic stem'):
                owner.check_candidate_authority(plan, Path('/entry'), 'good', survey, complete, started, digest(survey), digest(complete), digest(started))
            env['TASK07_DIRECT_MODULE'] = old
            closure.write_text('{}'); plan['inputs'][str(closure)] = digest(closure)
            with self.assertRaisesRegex(ValueError, 'closure'):
                owner.check_candidate_authority(plan, Path('/entry'), 'good', survey, complete, started, digest(survey), digest(complete), digest(started))
            complete.write_text(json.dumps({'survey_sha256':'wrong'}))
            with self.assertRaisesRegex(ValueError, 'predecessor'):
                owner.check_candidate_authority(plan, Path('/entry'), 'good', survey, complete, started, digest(survey), digest(complete), digest(started))

if __name__ == '__main__':
    unittest.main()
