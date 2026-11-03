#!/usr/bin/env python3
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile
import types
import unittest
from unittest import mock

p = Path(__file__).with_name('verify-sanitized-merge-capture-004.py')
m = types.ModuleType('verifier'); m.__file__ = str(p)
exec(compile(p.read_bytes(), str(p), 'exec'), m.__dict__)

class Tests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(); self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name); self.files = self.root / 'files'; self.files.mkdir()
        self.payload = self.files / 'data'; self.payload.write_bytes(b'data')
        self.payload.chmod(0o600)
        capture_mode = self.payload.stat().st_mode & 0o7777
        self.payload.chmod(0o644)  # Git checkout representation of non-executable mode.
        h = hashlib.sha256(b'data').hexdigest()
        original = self.root / 'ORIGINAL_MANIFEST.json'
        original.write_text(json.dumps({'files': {'data': {'sha256': h, 'size': 4},
                                                   'git-config.txt': {'sha256': 'unused'}}}))
        self.original_hash = m.sha(original)
        self.orig = mock.patch.object(m, 'EXPECTED_ORIGINAL', self.original_hash)
        self.orig.start(); self.addCleanup(self.orig.stop)
        self.sanitized = {'original_manifest_sha256': self.original_hash,
                          'excluded': ['git-config.txt'],
                          'mode_policy': 'Git 0644/0755 by capture executable bits; original modes recorded',
                          'members': {'data': {'sha256': h, 'size': 4,
                                               'mode': 0o644, 'capture_mode': capture_mode,
                                               'source_mode': None}}}
        self.write_receipts()

    def write_receipts(self):
        (self.root/'STARTED.json').write_text(json.dumps({
            'original_manifest_sha256': self.original_hash,
            'script_sha256': m.EXPECTED_PRODUCER}))
        (self.root/'SANITIZED.json').write_text(json.dumps(self.sanitized))
        (self.root/'COMPLETED.json').write_text(json.dumps({
            'sanitized_sha256': m.sha(self.root/'SANITIZED.json'),
            'members': len(self.sanitized['members'])}))

    def test_payload_mutation_and_extra(self):
        self.assertEqual(m.verify(self.root), 1)
        self.payload.write_bytes(b'evil')
        with self.assertRaises(ValueError): m.verify(self.root)
        self.payload.write_bytes(b'data'); (self.files/'extra').write_bytes(b'x')
        with self.assertRaises(ValueError): m.verify(self.root)

    def test_private_nonexecutable_checkout_mode(self):
        self.assertEqual(self.sanitized['members']['data']['capture_mode'], 0o600)
        self.assertEqual(self.payload.stat().st_mode & 0o7777, 0o644)
        self.assertEqual(m.verify(self.root), 1)
        self.payload.chmod(0o600)
        self.assertEqual(m.verify(self.root), 1)

    def test_git_checkout_with_restrictive_umask(self):
        repo = self.root / 'repo'; repo.mkdir()
        env = {'PATH': '/usr/bin:/bin', 'HOME': str(self.root),
               'GIT_CONFIG_NOSYSTEM': '1', 'LC_ALL': 'C'}
        subprocess.run(['/usr/bin/git', 'init', '-q', str(repo)], check=True, env=env)
        candidate = repo / 'data'; candidate.write_bytes(b'data'); candidate.chmod(0o644)
        subprocess.run(['/usr/bin/git', '-C', str(repo), 'add', 'data'], check=True, env=env)
        candidate.unlink()
        subprocess.run(['/usr/bin/git', '-C', str(repo), 'checkout-index', '-a'],
                       check=True, env=env, preexec_fn=lambda: os.umask(0o077))
        self.assertEqual(candidate.stat().st_mode & 0o777, 0o600)
        self.payload.unlink(); self.payload.write_bytes(candidate.read_bytes())
        self.payload.chmod(candidate.stat().st_mode & 0o777)
        self.assertEqual(m.verify(self.root), 1)

    def test_git_executable_mode(self):
        self.payload.chmod(0o755)
        self.sanitized['members']['data']['capture_mode'] = 0o700
        self.sanitized['members']['data']['mode'] = 0o755
        self.write_receipts()
        self.assertEqual(m.verify(self.root), 1)
        self.payload.chmod(0o644)
        with self.assertRaises(ValueError): m.verify(self.root)

    def test_authority_and_missing_marker(self):
        (self.root/'ORIGINAL_MANIFEST.json').write_text('{}')
        with self.assertRaises(ValueError): m.verify(self.root)
        (self.root/'COMPLETED.json').unlink()
        with self.assertRaises(ValueError): m.verify(self.root)

    def test_failed_marker_and_completion_tampering(self):
        (self.root/'FAILED.json').symlink_to('missing')
        with self.assertRaises(ValueError): m.verify(self.root)
        (self.root/'FAILED.json').unlink()
        (self.root/'COMPLETED.json').write_text(json.dumps({'members': 9,
            'sanitized_sha256': m.sha(self.root/'SANITIZED.json')}))
        with self.assertRaises(ValueError): m.verify(self.root)

    def test_unsafe_directory_and_member_size(self):
        (self.files/'evil').symlink_to(self.root, target_is_directory=True)
        with self.assertRaises(ValueError): m.verify(self.root)
        (self.files/'evil').unlink(); self.sanitized['members']['data']['size'] = 5
        self.write_receipts()
        with self.assertRaises(ValueError): m.verify(self.root)

    def test_unsafe_member_name(self):
        self.sanitized['members']['../data'] = self.sanitized['members'].pop('data')
        self.write_receipts()
        with self.assertRaisesRegex(ValueError, 'unsafe member name'):
            m.verify(self.root)

if __name__ == '__main__':
    unittest.main(verbosity=2)
