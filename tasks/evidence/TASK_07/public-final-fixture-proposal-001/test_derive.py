#!/usr/bin/env python3
import shutil
import tempfile
import types
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
DERIVE = types.ModuleType('fixture_derive')
DERIVE.__file__ = str(HERE / 'derive.py')
exec(compile((HERE / 'derive.py').read_bytes(), DERIVE.__file__, 'exec'),
     DERIVE.__dict__)
INPUT = Path('/tmp/task07-public-final-source-provisional')


class DerivationTests(unittest.TestCase):
    def test_final_input_and_single_public_control(self):
        with tempfile.TemporaryDirectory() as tmp:
            target = Path(tmp) / 'output'
            DERIVE.derive(INPUT, target)
            text = (target / 'selftest.sml').read_text()
            self.assertEqual(text.count('TASK07 boundary zero checks passed'), 2)
            self.assertEqual(text.count('TASK07 all per-site positive controls passed'), 1)
            self.assertLess(text.rindex('TASK07 boundary zero checks passed'),
                            text.index('in task07_controls () end) else ()'))
            self.assertEqual(text.count('then run_extended_task21 (fn () =>'), 1)
            self.assertIn('(!extended_phase4_tests = 1)', text)
            for name in ('learning-fork-5', 'learning-fork-6', 'cache-binary-read'):
                self.assertIn('"' + name + '"', text)
            with self.assertRaises(FileExistsError):
                DERIVE.derive(INPUT, target)

    def test_changed_input_rejected(self):
        for changed in DERIVE.INPUTS:
            with self.subTest(changed=changed), tempfile.TemporaryDirectory() as tmp:
                source = Path(tmp) / 'input'
                source.mkdir()
                for name in DERIVE.INPUTS:
                    shutil.copyfile(INPUT / name, source / name)
                with (source / changed).open('ab') as out:
                    out.write(b'\n')
                with self.assertRaisesRegex(ValueError, 'digest mismatch'):
                    DERIVE.derive(source, Path(tmp) / 'output')
                self.assertFalse((Path(tmp) / 'output').exists())


if __name__ == '__main__':
    unittest.main()
