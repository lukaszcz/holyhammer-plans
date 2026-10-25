#!/usr/bin/env python3
"""Small preparation tests. No HOL/build/process measurement is launched."""
import io
import json
from pathlib import Path
import tarfile
import tempfile
import unittest

import reference as r


class PreparationTests(unittest.TestCase):
    def test_archive_exact_readback(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / 'consumed.tar.gz'
            with tarfile.open(path, 'w:gz') as archive:
                member = tarfile.TarInfo('tmp/input')
                member.size = 3
                archive.addfile(member, io.BytesIO(b'abc'))
            self.assertEqual(r.archive_check(path,
                {'/tmp/input': r.digest(b'abc')}), 1)
            with self.assertRaises(ValueError):
                r.archive_check(path, {'/tmp/input': r.digest(b'abd')})
            with self.assertRaises(ValueError):
                r.archive_check(path, {})

    def test_duplicate_archive_members_rejected(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / 'duplicate.tar.gz'
            with tarfile.open(path, 'w:gz') as archive:
                for _ in range(2):
                    archive.addfile(tarfile.TarInfo('duplicate'), io.BytesIO())
            with self.assertRaisesRegex(ValueError, 'duplicate'):
                r.archive_check(path, {})

    def test_new_json_never_overwrites(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / 'receipt.json'
            r.put(path, {'first': True})
            before = path.read_bytes()
            with self.assertRaises(FileExistsError):
                r.put(path, {'second': True})
            self.assertEqual(path.read_bytes(), before)
            self.assertEqual(json.loads(before), {'first': True})

    def test_prepared_reference_call_shape(self):
        text = (r.HERE / 'reference.sml.in').read_text()
        self.assertEqual(text.count('@REFERENCE_STRUCTURE@'), 1)
        self.assertIn('mlThmData.create_thmdata ()', text)
        self.assertIn('mlFeature.fea_of_goal true goal', text)
        self.assertIn('mlNearestNeighbor.thmknn_wdep data n features', text)
        self.assertIn('List.tabulate (20,fn i => i)', text)
        self.assertNotIn('hh_learning_load', text)
        self.assertNotIn('Reference.natural', text)
        self.assertNotIn('one "batch"', text)
        self.assertLess(text.index('val (first,rank_seconds)'),
                        text.index('fun warm round'))
        self.assertLess(text.index('fun warm round'),
                        text.index('val _ = dump'))

    def test_preparation_module_has_no_native_runner(self):
        text = Path(r.__file__).read_text()
        self.assertNotIn("subprocess.Popen", text)
        self.assertNotIn("check_output", text)
        self.assertNotIn("'run':", text)
        self.assertIn("'git', '-C'", text)


if __name__ == '__main__':
    unittest.main()
