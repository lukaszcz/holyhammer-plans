#!/usr/bin/env python3
"""Source-only checks for the documented nonancestor fixture runner."""
import ast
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
        self.assertIn('src/holyhammer/task07_direct_test', script)
        self.assertIn('direct-closure.py', script)
        self.assertIn('loader-before.json', script)
        self.assertIn('loader-after.json', script)
        self.assertIn('./selftest.exe', script)
        self.assertIn('src/AI/machine_learning', script)
        self.assertIn('verify_sources.py', script)
        closure = (HERE / 'direct-closure.py').read_text()
        self.assertIn('machine_learning/mlFeature.sml', closure)
        self.assertIn('machine_learning/mlThmData.sml', closure)
        launcher = (HERE / 'launch.py').read_text()
        for marker in ('nonancestor dependency captured OK',
                       'expanded nonancestor ranking parity OK',
                       'nonancestor inventory mutation rejected OK'):
            self.assertIn(marker, launcher)

    def test_closure_source_tampering_rejected(self):
        path = HERE / 'direct-closure.py'
        mod = types.ModuleType('direct_closure')
        mod.__file__ = str(path)
        exec(compile(path.read_bytes(), str(path), 'exec'), mod.__dict__)
        with tempfile.TemporaryDirectory() as directory:
            target = Path(directory) / 'closure.py'
            target.write_text('raise RuntimeError("must not execute")')
            with self.assertRaisesRegex(ValueError, 'closure source mismatch'):
                mod.load(target, '0' * 64)


if __name__ == '__main__':
    unittest.main()
