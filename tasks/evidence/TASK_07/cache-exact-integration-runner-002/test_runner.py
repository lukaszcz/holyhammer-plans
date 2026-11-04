#!/usr/bin/env python3
"""Source-only guard tests; no HOL run."""
import subprocess
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
CANDIDATE = ROOT / 'task07-cache-exact-worktree'


class RunnerTests(unittest.TestCase):
    def test_exact_candidate_diff(self):
        paths = (HERE / 'candidate-paths.txt').read_text().splitlines()
        actual = subprocess.run(['/usr/bin/git', '-C', str(CANDIDATE), 'diff',
                                 '--name-only', 'dcd9219fb78fb02882c2d50a537c7e041f7b75e7',
                                 '75fb0df9c0ae4e1d3131d61b1e0ceaf43ef2a1b9'],
                                check=True, text=True, capture_output=True).stdout.splitlines()
        self.assertEqual([p for p in actual if not p.startswith('src/')],
                         ['developers/task31/TASK06-support.md'])
        self.assertEqual(paths, [p for p in actual if p.startswith('src/')])
        for name in paths:
            self.assertTrue((CANDIDATE / name).is_file(), name)

    def test_integration_command_and_markers(self):
        script = (HERE / 'run.sh').read_text()
        self.assertNotIn('instrumentation/prepare.py', script)
        self.assertNotIn('selftest-diagnostic.sml', script)
        self.assertIn('"$1/bin/build" -t --seq=tools/sequences/upto-parallel', script)
        self.assertIn('unset HOL4_HOLYHAMMER_EXTENDED_SELFTEST', script)
        self.assertIn('selftest.log', script)
        launcher = (HERE / 'launch.py').read_text()
        self.assertIn('Hol built successfully.', launcher)
        self.assertIn('ordinary public direct kNN exports exact premises', launcher)
        self.assertIn('log, 7200, started', launcher)

    def test_graph_requires_changed_sources_and_signatures(self):
        import ast
        tree = ast.parse((HERE / 'closure-check.py').read_text())
        value = next(n.value for n in tree.body if isinstance(n, ast.Assign)
                     and any(isinstance(t, ast.Name) and t.id == 'REQUIRED'
                             for t in n.targets))
        required = set(ast.literal_eval(value))
        self.assertTrue({'hhDirectKnn.sml', 'hhDirectKnn.sig',
                         'hhReconstruct.sml', 'hhReconstruct.sig',
                         'hhSchedule.sml', 'hhSchedule.sig',
                         'hhScheduleCore.sml', 'holyHammer.sml',
                         'selftest.sml'} <= required)

    def test_selftest_execution_and_evidence_substitution(self):
        import tempfile
        import types
        module = types.ModuleType('integration_evidence')
        path = HERE / 'evidence.py'
        exec(compile(path.read_bytes(), str(path), 'exec'), module.__dict__)
        with tempfile.TemporaryDirectory() as temp:
            directory = Path(temp)
            out = directory / 'output.log'
            body = ('Building directory src/AI/machine_learning [time]\n'
                    'Starting work on ai-ml-selftest.log\n'
                    'ai-ml-selftest.log (5s) OK\n'
                    'Building directory src/holyhammer [time]\n'
                    'Starting work on selftest.log\n'
                    'selftest.log (5s) OK\n')
            out.write_text(body)
            (directory / 'selftest.log').write_text('selftest')
            (directory / 'ai-ml-selftest.log').write_text('ai selftest')
            (directory / 'loader-after.json').write_text('{}')
            (directory / 'sources-after.json').write_text('{}')
            hashes = module.collect(directory)
            module.verify(directory, hashes)
            out.write_text(body.replace('Starting work on ai-ml-selftest.log\n', ''))
            with self.assertRaisesRegex(ValueError, 'machine-learning selftest launch'):
                module.collect(directory)
            out.write_text(body.replace('Starting work on ai-ml-selftest.log\n', '') +
                           '\nBuilding directory other\n'
                           'Starting work on ai-ml-selftest.log\n')
            with self.assertRaisesRegex(ValueError, 'machine-learning selftest launch'):
                module.collect(directory)
            out.write_text(body)
            for name in ('output.log', 'selftest.log', 'ai-ml-selftest.log', 'sources-after.json', 'loader-after.json'):
                file = directory / name
                old = file.read_bytes()
                file.write_bytes(old + b'x')
                with self.assertRaises(ValueError):
                    module.verify(directory, hashes)
                file.write_bytes(old)
            out.write_text('Building directory other\n'
                           'Starting work on selftest.log\n'
                           'Building directory src/holyhammer [time]\n')
            with self.assertRaisesRegex(ValueError, 'selftest.log launch'):
                module.collect(directory)
            out.write_text('Building directory src/holyhammer [time]\n'
                           'Starting work on selftest.log\n')
            with self.assertRaisesRegex(ValueError, 'selftest.log success'):
                module.collect(directory)

    def test_overlay_sources_and_graph_substitution(self):
        import hashlib
        import tempfile
        import types
        verify = types.ModuleType('verify_sources')
        path = HERE / 'verify_sources.py'
        exec(compile(path.read_bytes(), str(path), 'exec'), verify.__dict__)
        graph = types.ModuleType('closure_check')
        path = HERE / 'closure-check.py'
        exec(compile(path.read_bytes(), str(path), 'exec'), graph.__dict__)
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp); candidate = root / 'candidate'; runtime = root / 'runtime'
            candidate.mkdir(); runtime.mkdir()
            (candidate / 'x').write_text('reviewed'); (runtime / 'x').write_text('reviewed')
            verify.verify(candidate, runtime, ['x'])
            digest = hashlib.sha256((candidate / 'x').read_bytes()).hexdigest()
            graph.verify_graph_sources({str(runtime / 'x'): {'sha256': digest}},
                                       runtime, candidate, ['x'])
            with self.assertRaisesRegex(ValueError, 'graph source differs'):
                graph.verify_graph_sources({str(runtime / 'x'): {'sha256': 'wrong'}},
                                           runtime, candidate, ['x'])
            (runtime / 'x').write_text('substitution')
            with self.assertRaisesRegex(ValueError, 'overlay source differs'):
                verify.verify(candidate, runtime, ['x'])
            (runtime / 'x').write_text('reviewed'); (runtime / 'x').chmod(0o600)
            (candidate / 'x').chmod(0o644)
            with self.assertRaisesRegex(ValueError, 'overlay source differs'):
                verify.verify(candidate, runtime, ['x'])

    def test_candidate_path_change_is_detected(self):
        paths = (HERE / 'candidate-paths.txt').read_text().splitlines()
        self.assertEqual(len(paths), len(set(paths)))
        self.assertIn('src/AI/machine_learning/mlFeature.sml', paths)
        self.assertIn('src/AI/machine_learning/mlThmData.sml', paths)
        self.assertIn('src/AI/machine_learning/selftest.sml', paths)
        self.assertIn('src/holyhammer/selftest.sml', paths)
        self.assertIn('src/holyhammer/hhDirectKnn.sml', paths)
        self.assertIn('src/holyhammer/hhReconstruct.sml', paths)
        self.assertIn('src/holyhammer/hhSchedule.sml', paths)
        self.assertIn('src/holyhammer/holyHammer.sml', paths)


if __name__ == '__main__':
    unittest.main()
