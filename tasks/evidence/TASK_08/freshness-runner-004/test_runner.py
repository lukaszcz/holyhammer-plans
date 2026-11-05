#!/usr/bin/env python3
"""Source-only checks for the exact TASK08 selftest runner."""
import subprocess
import tempfile
import types
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
CANDIDATE = ROOT / 'task08-local-freshness'


class Tests(unittest.TestCase):
    def test_exact_lower_candidate_source_mapping(self):
        paths = (HERE / 'candidate-paths.txt').read_text().splitlines()
        actual = subprocess.run(['/usr/bin/git', '-C', str(CANDIDATE), 'diff',
            '--name-only', 'dcd9219fb78fb02882c2d50a537c7e041f7b75e7',
            '1c0bbc4116'],
            check=True, text=True, capture_output=True).stdout.splitlines()
        self.assertEqual(set(paths), {x for x in actual if x.startswith('src/')})
        self.assertIn('src/AI/machine_learning/mlFeature.sml', paths)
        self.assertIn('src/AI/machine_learning/mlThmData.sml', paths)

    def test_actual_fixture_and_both_graphs(self):
        script = (HERE / 'run.sh').read_text()
        self.assertIn('hh08FreshLoadTheory.uo', script)
        self.assertIn('selftest.uo', script)
        self.assertIn('closure-check.py', script)
        self.assertIn('loader-before.json', script)
        self.assertIn('loader-after.json', script)
        self.assertIn('./selftest.exe', script)
        self.assertIn('src/AI/machine_learning', script)
        self.assertIn('verify_sources.py', script)
        launcher = (HERE / 'launch.py').read_text()
        self.assertIn('owner.run(command, env, str(ROOT), log, 2400, started)',
                      launcher)
        for marker in ('task08 namespace rebinding invalidates capture',
                       'task08 loaded theory enters current ancestry',
                       'task08 reserved namespace collision fails safely'):
            self.assertIn(marker, launcher)

    def test_context_mutation_is_after_other_tests_before_cleanup(self):
        text = (CANDIDATE / 'src/holyhammer/selftest.sml').read_text()
        call = 'val _ = run_primary test_task08_freshness'
        self.assertEqual(text.count(call), 1)
        self.assertLess(text.index('val _ = run_extended_task29 test_hhReadiness_native'),
                        text.index(call))
        self.assertLess(text.index(call),
                        text.index('val _ = holyhammer_finish_output ()'))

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

    def test_dynamic_theory_requires_exact_generated_sources(self):
        checker = types.ModuleType('fresh_closure')
        path = HERE / 'closure-check.py'
        exec(compile(path.read_bytes(), str(path), 'exec'), checker.__dict__)
        tool = types.ModuleType('loader_closure')
        path = CANDIDATE / 'tools/task04-qualification/loader_closure.py'
        exec(compile(path.read_bytes(), str(path), 'exec'), tool.__dict__)
        with tempfile.TemporaryDirectory() as directory:
            runtime = Path(directory)
            work = runtime / 'holyhammer'
            objects = work / '.hol/objs'
            objects.mkdir(parents=True)
            stem = 'hh08FreshLoadTheory'
            for suffix in ('.ui', '.uo', '.sig', '.sml', '.dat'):
                (objects / (stem + suffix)).write_text('fixture')
            (work / 'hh08FreshLoadScript.sml').write_text('script')
            files = [objects / (stem + suffix) for suffix in
                     ('.ui', '.uo', '.sig', '.sml')]
            namespace = {'closure': lambda *a, **kw: files,
                         'physical': tool.physical,
                         'identities': tool.identities}
            checker.fresh_fixture(runtime, work, [work], namespace, [])
            with self.assertRaisesRegex(ValueError, 'initial heap'):
                checker.fresh_fixture(runtime, work, [work], namespace,
                                      ['hh08FreshLoadTheory'])
            namespace['closure'] = lambda *a, **kw: files[:-1]
            with self.assertRaisesRegex(ValueError, 'generated source'):
                checker.fresh_fixture(runtime, work, [work], namespace, [])
            namespace['closure'] = lambda *a, **kw: files
            (objects / (stem + '.dat')).unlink()
            with self.assertRaises(FileNotFoundError):
                checker.fresh_fixture(runtime, work, [work], namespace, [])


if __name__ == '__main__':
    unittest.main()
