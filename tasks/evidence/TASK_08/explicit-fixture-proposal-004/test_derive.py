#!/usr/bin/env python3
import hashlib
import types
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
SOURCE = (HERE.parents[3] / 'task08-explicit-fix/src/holyhammer/selftest.sml')
DERIVE = types.ModuleType('derive')
path = HERE / 'derive.py'
exec(compile(path.read_bytes(), str(path), 'exec'), DERIVE.__dict__)


class DerivationTests(unittest.TestCase):
    def test_exact_test_and_helpers(self):
        raw = SOURCE.read_bytes()
        output = DERIVE.extract(raw).decode('utf-8')
        for begin, end in DERIVE.RANGES:
            source = raw.decode('utf-8')
            self.assertIn(begin + source.split(begin, 1)[1].split(end, 1)[0],
                          output)
        self.assertEqual(output.count('val _ = test_explicit_callback_rebind ();'), 1)
        self.assertNotIn('fun test_public_mixed_filters', output)
        self.assertIn('nfacts = 2, filter = "none"', output)
        self.assertIn('changed := (not (PolyML.pointerEq', output)
        self.assertIn('[name, name] goal', output)
        self.assertIn('[(name, []), (name, [])]', output)
        self.assertIn('[("boolTheory.TRUTH", [])]', output)
        self.assertIn('val _ = test_main_hh_lemmas_hook task08_e_parser;', output)

    def test_source_drift_and_duplicate_anchor(self):
        raw = SOURCE.read_bytes()
        with self.assertRaisesRegex(ValueError, 'source differs'):
            DERIVE.extract(raw + b'\n')
        changed = raw + DERIVE.RANGES[0][0].encode('utf-8')
        previous = DERIVE.SOURCE_SHA
        try:
            DERIVE.SOURCE_SHA = hashlib.sha256(changed).hexdigest()
            with self.assertRaisesRegex(ValueError, 'boundary differs'):
                DERIVE.extract(changed)
        finally:
            DERIVE.SOURCE_SHA = previous


if __name__ == '__main__':
    unittest.main()
