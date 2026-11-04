import json
from pathlib import Path
import tempfile
import unittest

import check_generated_bindings as subject


class GeneratedBindingTests(unittest.TestCase):
    def test_names_are_exact_prefix_and_multiset(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            audit, source = root / 'audit', root / 'source'
            audit.write_text(''.join(json.dumps(row) + '\n' for row in [
                {'kind': 'raw', 'name': 'fooTheory.x'},
                {'kind': 'raw', 'name': 'fooTheory.x'},
                {'kind': 'raw', 'name': 'barTheory.y'}]))
            source.write_text('TDB.find "x"\nTDB.find "x"\n')
            self.assertEqual(subject.read_raw(audit, 'foo'), subject.generated(source))
            self.assertEqual(subject.read_raw(audit, 'foo')['x'], 2)

    def test_output_is_fresh_task_owned_and_disjoint(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            evidence = root / 'evidence'
            evidence.mkdir()
            source = evidence / 'source'
            source.write_text('x')
            subject.validate_output(evidence / 'out', [source], evidence)
            for out in (source, root / 'outside', evidence):
                with self.subTest(out=out), self.assertRaises(ValueError):
                    subject.validate_output(out, [source], evidence)
            (evidence / 'alias').symlink_to(evidence, target_is_directory=True)
            with self.assertRaisesRegex(ValueError, 'unsafe'):
                subject.validate_output(evidence / 'alias/out', [source], evidence)


if __name__ == '__main__':
    unittest.main()
