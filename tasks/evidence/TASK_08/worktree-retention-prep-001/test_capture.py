import hashlib
import json
import os
from pathlib import Path
import stat
import subprocess
import tempfile
import unittest
from unittest.mock import patch
import capture


class Tests(unittest.TestCase):
    def test_tracked_bytes_are_bound_and_dirty_tree_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp).resolve()
            tree = root / '.agent-files/example'
            tree.mkdir(parents=True)
            subprocess.run(['/usr/bin/git', 'init', '-q', '-b', 'audit', str(tree)], check=True)
            subprocess.run(['/usr/bin/git', '-C', str(tree), 'config', 'user.name', 'Test'], check=True)
            subprocess.run(['/usr/bin/git', '-C', str(tree), 'config', 'user.email', 'test@example.invalid'], check=True)
            source = tree / 'source.sml'
            source.write_bytes(b'example\n')
            subprocess.run(['/usr/bin/git', '-C', str(tree), 'add', 'source.sml'], check=True)
            subprocess.run(['/usr/bin/git', '-C', str(tree), 'commit', '-q', '-m', 'fixture'], check=True)
            commit = subprocess.check_output(['/usr/bin/git', '-C', str(tree), 'rev-parse', 'HEAD'], text=True).strip()
            evidence = root / 'evidence'
            evidence.mkdir()
            authority = {'candidate': commit, 'files': [{'path': str(source),
                'realpath': str(source), 'mode': stat.S_IMODE(source.stat().st_mode),
                'sha256': hashlib.sha256(source.read_bytes()).hexdigest()}]}
            (evidence / 'authority.json').write_text(json.dumps(authority))
            authority_hash = hashlib.sha256((evidence / 'authority.json').read_bytes()).hexdigest()
            cases = {'example': ('example', 'audit', commit, (('authority.json', authority_hash),))}
            with patch.object(capture, 'ROOT', root), patch.object(capture, 'E', evidence), \
                    patch.object(capture, 'CASES', cases):
                result = capture.capture()
                self.assertEqual(result['example']['files']['source.sml']['sha256'], authority['files'][0]['sha256'])
                self.assertEqual(len(result['example']['files']['source.sml']['git_blob']), 40)
                (evidence / 'authority.json').write_text(json.dumps({'candidate': commit, 'files': []}))
                with self.assertRaisesRegex(ValueError, 'authority bytes differ'):
                    capture.capture()
                (evidence / 'authority.json').write_text(json.dumps(authority))
                subprocess.run(['/usr/bin/git', '-C', str(tree), 'update-index', '--skip-worktree', 'source.sml'], check=True)
                with self.assertRaisesRegex(ValueError, 'index has'):
                    capture.capture()
                subprocess.run(['/usr/bin/git', '-C', str(tree), 'update-index', '--no-skip-worktree', 'source.sml'], check=True)
                subprocess.run(['/usr/bin/git', '-C', str(tree), 'update-index', '--assume-unchanged', 'source.sml'], check=True)
                with self.assertRaisesRegex(ValueError, 'index has'):
                    capture.capture()
                subprocess.run(['/usr/bin/git', '-C', str(tree), 'update-index', '--no-assume-unchanged', 'source.sml'], check=True)
                source.write_bytes(b'changed\n')
                with self.assertRaisesRegex(ValueError, 'not fully clean'):
                    capture.capture()


    def test_receipt_snapshot_and_preserving_ref_are_required(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp).resolve()
            tree = root / '.agent-files/example'
            tree.mkdir(parents=True)
            subprocess.run(['/usr/bin/git', 'init', '-q', '-b', 'audit', str(tree)], check=True)
            subprocess.run(['/usr/bin/git', '-C', str(tree), 'config', 'user.name', 'Test'], check=True)
            subprocess.run(['/usr/bin/git', '-C', str(tree), 'config', 'user.email', 'test@example.invalid'], check=True)
            source = tree / 'source.sml'
            source.write_bytes(b'example\n')
            subprocess.run(['/usr/bin/git', '-C', str(tree), 'add', 'source.sml'], check=True)
            subprocess.run(['/usr/bin/git', '-C', str(tree), 'commit', '-q', '-m', 'fixture'], check=True)
            commit = subprocess.check_output(['/usr/bin/git', '-C', str(tree), 'rev-parse', 'HEAD'], text=True).strip()
            evidence = root / 'evidence'
            evidence.mkdir()
            (evidence / 'test').mkdir()
            file = evidence / 'test/receipt.json'
            hashes = {str(source): hashlib.sha256(source.read_bytes()).hexdigest()}
            receipt = {'exit': 0, 'timeout': False, 'before': hashes, 'after': hashes}
            file.write_text(json.dumps(receipt))
            digest = hashlib.sha256(file.read_bytes()).hexdigest()
            cases = {'example': ('example', 'audit', commit, (('test/receipt.json', digest),))}
            with patch.object(capture, 'ROOT', root), patch.object(capture, 'E', evidence), \
                    patch.object(capture, 'CASES', cases):
                result = capture.capture()
                self.assertEqual(result['example']['files']['source.sml']['sha256'], hashes[str(source)])
                receipt['after'] = {}
                file.write_text(json.dumps(receipt))
                with self.assertRaisesRegex(ValueError, 'authority bytes differ'):
                    capture.capture()
                file.write_text(json.dumps({'exit': 0, 'timeout': False, 'before': hashes, 'after': hashes}))
                subprocess.run(['/usr/bin/git', '-C', str(tree), 'branch', '-m', 'other'], check=True)
                with self.assertRaises(subprocess.CalledProcessError):
                    capture.capture()


if __name__ == '__main__':
    unittest.main()
