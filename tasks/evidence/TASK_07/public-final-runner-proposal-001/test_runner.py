#!/usr/bin/env python3
"""Source-only checks for the instrumented public fixture runner."""
import shutil
import subprocess
import tempfile
import types
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
CANDIDATE = ROOT / 'task07-cache-exact-worktree'


class Tests(unittest.TestCase):
    def test_exact_lower_candidate_source_mapping(self):
        paths = (HERE / 'candidate-paths.txt').read_text().splitlines()
        actual = subprocess.run(['/usr/bin/git', '-C', str(CANDIDATE), 'diff',
            '--name-only', 'dcd9219fb78fb02882c2d50a537c7e041f7b75e7',
            '75fb0df9c0ae4e1d3131d61b1e0ceaf43ef2a1b9'],
            check=True, text=True, capture_output=True).stdout.splitlines()
        self.assertEqual(set(paths), {x for x in actual if x.startswith('src/')})
        self.assertIn('src/AI/machine_learning/mlFeature.sml', paths)
        self.assertIn('src/AI/machine_learning/mlThmData.sml', paths)

    def test_actual_fixture_and_both_graphs(self):
        script = (HERE / 'run.sh').read_text()
        self.assertIn('HOL4_HOLYHAMMER_EXTENDED_SELFTEST=task21', script)
        self.assertIn('TASK07_PROBE_CONTROLS=1', script)
        self.assertIn('public-final-fixture-proposal-001/derive.py', script)
        self.assertIn('closure-check.py', script)
        self.assertIn('loader-before.json', script)
        self.assertIn('loader-after.json', script)
        self.assertIn('./selftest.exe', script)
        self.assertIn('src/AI/machine_learning', script)
        self.assertIn('verify_sources.py', script)
        closure = (HERE / 'closure-check.py').read_text()
        self.assertIn("'mlFeature.sml'", closure)
        self.assertIn("'mlThmData.sml'", closure)
        launcher = (HERE / 'launch.py').read_text()
        self.assertIn('marker.validate(log)', launcher)

    def test_instrumented_source_identity_and_drift(self):
        path = HERE / 'verify_sources.py'
        mod = types.ModuleType('verify_sources')
        mod.__file__ = str(path)
        exec(compile(path.read_bytes(), str(path), 'exec'), mod.__dict__)
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            candidate, runtime = root / 'candidate', root / 'runtime'
            (candidate / 'src/holyhammer').mkdir(parents=True)
            (runtime / 'src/holyhammer').mkdir(parents=True)
            (candidate / 'src/holyhammer/selftest.sml').write_text('original')
            for name in mod.OVERRIDES:
                source = Path('/tmp/task07-public-final-derived-provisional-002') / name
                if not source.exists():
                    source = Path('/tmp/task07-public-final-source-provisional') / name
                shutil.copyfile(source, runtime / 'src/holyhammer' / name)
            paths = ['src/holyhammer/selftest.sml']
            mod.verify(candidate, runtime, paths)
            for name in mod.OVERRIDES:
                target = runtime / 'src/holyhammer' / name
                data = target.read_bytes()
                target.write_bytes(data + b'\n')
                with self.subTest(name=name), self.assertRaisesRegex(
                        ValueError, 'instrumented overlay source differs'):
                    mod.verify(candidate, runtime, paths)
                target.write_bytes(data)


if __name__ == '__main__':
    unittest.main()
