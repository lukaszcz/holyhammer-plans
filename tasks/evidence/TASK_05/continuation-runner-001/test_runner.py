#!/usr/bin/env python3
"""Focused checks for the TASK05 build owner without running the build."""
import hashlib
import json
import os
import py_compile
from pathlib import Path
import subprocess
import sys
import signal
import threading
import time
import tempfile
import unittest
from unittest.mock import Mock, patch

HERE = Path(__file__).resolve().parent
source = globals().get('VERIFIED_RUNNER_BYTES')
if source is None:
    raise RuntimeError('source-bound test entry is required')
runner = {'__file__': str(HERE / 'runner.py'), '__name__': 'task05_runner_test'}
exec(compile(source, str(HERE / 'runner.py'), 'exec'), runner)


class RunnerTests(unittest.TestCase):
    def test_source_authority_rejects_content_and_index_drift(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            subprocess.run(['git', 'init', '-q', str(root)], check=True)
            subprocess.run(['git', '-C', temp, 'config', 'user.name', 'test'], check=True)
            subprocess.run(['git', '-C', temp, 'config', 'user.email', 'test@example.invalid'], check=True)
            (root / 'source.txt').write_text('original\n')
            subprocess.run(['git', '-C', temp, 'add', 'source.txt'], check=True)
            subprocess.run(['git', '-C', temp, 'commit', '-qm', 'fixture'], check=True)
            def rev(name):
                return subprocess.check_output(['git', '-C', temp, 'rev-parse', name], text=True).strip()
            (root / 'src/holyhammer').mkdir(parents=True)
            (root / 'src/holyhammer/hhMonotonic.so').write_bytes(b'fixture')
            with patch.dict(runner, WORKTREE=root, COMMIT=rev('HEAD'), TREE=rev('HEAD^{tree}')):
                self.assertEqual(runner['source_authority']()['count'], 1)
                runner['source_state'](False)
                (root / 'source.txt').write_text('changed\n')
                with self.assertRaises(ValueError):
                    runner['source_authority']()
                with self.assertRaises(ValueError):
                    runner['source_state'](False)
                subprocess.run(['git', '-C', temp, 'add', 'source.txt'], check=True)
                with self.assertRaises(subprocess.CalledProcessError):
                    runner['source_authority']()

    def test_freeze_rejects_unreviewed_runner_before_output(self):
        with tempfile.TemporaryDirectory() as temp:
            output = Path(temp) / 'authority.json'
            result = subprocess.run(
                ['/usr/bin/python3', '-B', str(HERE / 'freeze.py'),
                 '--runner-sha256', '0' * 64, '--output', str(output)],
                capture_output=True, text=True)
            self.assertNotEqual(result.returncode, 0)
            self.assertFalse(output.exists())

    def test_launcher_executes_only_reviewed_bytes(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            (root / 'launch.py').write_bytes((HERE / 'launch.py').read_bytes())
            script = root / 'runner.py'
            script.write_text('from pathlib import Path\nPath("ran").write_text("yes")\n')
            good = hashlib.sha256(script.read_bytes()).hexdigest()
            bad = subprocess.run(['/usr/bin/python3', '-B', str(root / 'launch.py'),
                                  '--runner-sha256', '0' * 64], cwd=root,
                                 capture_output=True, text=True)
            self.assertNotEqual(bad.returncode, 0)
            self.assertFalse((root / 'ran').exists())
            ok = subprocess.run(['/usr/bin/python3', '-B', str(root / 'launch.py'),
                                 '--runner-sha256', good], cwd=root,
                                capture_output=True, text=True)
            self.assertEqual(ok.returncode, 0, ok.stderr)
            self.assertEqual((root / 'ran').read_text(), 'yes')
            (root / 'ran').unlink()
            script.write_text(
                'import subprocess\n'
                'subprocess.run(["/usr/bin/touch", "child-ran"], check=True)\n')
            changed = subprocess.run(
                ['/usr/bin/python3', '-B', str(root / 'launch.py'),
                 '--runner-sha256', good], cwd=root, capture_output=True,
                text=True)
            self.assertNotEqual(changed.returncode, 0)
            self.assertFalse((root / 'child-ran').exists())

    def test_source_bound_test_entry_ignores_stale_runner_pyc(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            for name in ('test_entry.py', 'launch.py', 'freeze.py'):
                (root / name).write_bytes((HERE / name).read_bytes())
            target = root / 'runner.py'
            target.write_text('from pathlib import Path\nPath("poison").write_text("bad")\n')
            cache = root / '__pycache__'
            cache.mkdir()
            py_compile.compile(str(target), cfile=str(cache / 'runner.cpython-312.pyc'),
                               doraise=True)
            target.write_text('from pathlib import Path\nPath("good").write_text("yes")\n')
            tests = root / 'test_runner.py'
            tests.write_text('exec(compile(VERIFIED_RUNNER_BYTES, "runner.py", "exec"))\n')
            sha = lambda path: hashlib.sha256(path.read_bytes()).hexdigest()
            result = subprocess.run(['/usr/bin/python3', '-B', str(root / 'test_entry.py'),
                '--runner-sha256', sha(target), '--test-sha256', sha(tests),
                '--entry-sha256', sha(root / 'test_entry.py'), '--output', str(root / 'receipt')],
                cwd=root, capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertTrue((root / 'good').exists())
            self.assertFalse((root / 'poison').exists())
            self.assertEqual(json.loads((root / 'receipt/RESULT.json').read_text())['exit'], 0)

    def test_generated_inventory_detects_drift_and_escapes(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            subprocess.run(['git', 'init', '-q', str(root)], check=True)
            (root / '.gitignore').write_text('generated*\n')
            path = root / 'generated-output'
            path.write_text('first')
            with patch.dict(runner, WORKTREE=root):
                first = runner['generated_inventory']()
                path.write_text('second')
                self.assertNotEqual(first, runner['generated_inventory']())
                path.unlink()
                path.symlink_to('/etc/passwd')
                with self.assertRaisesRegex(ValueError, 'escapes worktree'):
                    runner['generated_inventory']()

    def test_preflight_failure_reserves_attempt_without_launch(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp) / 'evidence'
            current_hash = hashlib.sha256((HERE / 'runner.py').read_bytes()).hexdigest()
            argv = ['runner.py', '--stage', 'integration', '--runner-sha256', current_hash,
                    '--authority', str(Path(temp) / 'missing.json'),
                    '--authority-sha256', '0' * 64]
            with patch.dict(runner, EVIDENCE=root,
                            VERIFIED_RUNNER_SHA256=current_hash,
                            capacity=lambda stage, initial: {'ok': True}), \
                 patch.object(sys, 'argv', argv):
                with self.assertRaises(FileNotFoundError):
                    runner['main']()
                stage = root / 'integration'
                self.assertTrue((stage / 'STARTED.json').exists())
                self.assertTrue((stage / 'FAILED.json').exists())
                self.assertFalse((stage / 'PID.json').exists())
                with self.assertRaises(FileExistsError):
                    runner['main']()

    def test_generated_drift_between_checks_stops_before_spawn(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            worktree = root / 'worktree'
            worktree.mkdir()
            subprocess.run(['git', 'init', '-q', str(worktree)], check=True)
            (worktree / '.gitignore').write_text('generated*\n')
            generated = worktree / 'generated-file'
            generated.write_text('original')
            evidence = root / 'evidence'
            stage = evidence / 'configure'
            stage.mkdir(parents=True)
            owner_sha = runner['OWNER_SHA']
            current_hash = hashlib.sha256((HERE / 'runner.py').read_bytes()).hexdigest()
            launcher_hash = hashlib.sha256((HERE / 'launch.py').read_bytes()).hexdigest()
            authority = {'commit': runner['COMMIT'], 'tree': runner['TREE'],
                         'owner_sha256': owner_sha, 'launcher_sha256': launcher_hash,
                         'runner_sha256': current_hash, 'env': {}, 'tools': {}}
            authority_path = root / 'authority.json'
            authority_path.write_text(json.dumps(authority))
            authority_hash = hashlib.sha256(authority_path.read_bytes()).hexdigest()
            good_exit = {'returncode': 0, 'timeout': False, 'interrupted_signal': None,
                         'error': None, 'group_clean': True,
                         'surviving_group_after_leader': False,
                         'observed_live_or_unknown_descendants': [],
                         'clock_monitor': {'stable': True}}
            for name in ('STARTED.json', 'PREFLIGHT.json', 'RECHECK.json',
                         'PID.json', 'output.log', 'SAMPLES.json'):
                (stage / name).write_text(name)
            (stage / 'EXIT.json').write_text(json.dumps(good_exit))
            with patch.dict(runner, WORKTREE=worktree):
                initial = runner['generated_inventory']()
            (stage / 'GENERATED.json').write_text(json.dumps(initial))
            names = ('STARTED.json', 'PREFLIGHT.json', 'RECHECK.json', 'PID.json',
                     'output.log', 'SAMPLES.json', 'EXIT.json', 'GENERATED.json')
            receipts = {name: hashlib.sha256((stage / name).read_bytes()).hexdigest()
                        for name in names}
            completed = stage / 'COMPLETED.json'
            completed.write_text(json.dumps({'authority_sha256': authority_hash,
                'generated_sha256': receipts['GENERATED.json'],
                'receipts': receipts, 'bootstrap': {}}))
            completed_hash = hashlib.sha256(completed.read_bytes()).hexdigest()
            argv = ['runner.py', '--stage', 'integration', '--runner-sha256', current_hash,
                    '--authority', str(authority_path), '--authority-sha256', authority_hash,
                    '--configure-completed-sha256', completed_hash]
            launch = Mock(side_effect=AssertionError('must not launch'))
            def mutate():
                generated.write_text('changed after first verification')
                return {'tracked': 'unchanged'}
            def verify():
                if runner['generated_inventory']() != initial:
                    raise ValueError('generated files drifted')
                return {}
            with patch.dict(runner, WORKTREE=worktree, EVIDENCE=evidence,
                            VERIFIED_RUNNER_SHA256=current_hash,
                            capacity=lambda stage, initial: {'ok': True},
                            source_state=lambda allow: {}, source_authority=mutate,
                            tool_identities=lambda: {}, execution_env=lambda: {},
                            owner_module=lambda sha: object(),
                            verify_continuation=verify,
                            bootstrap_identities=lambda stage: {}, run_owned=launch), \
                 patch.object(sys, 'argv', argv):
                with self.assertRaisesRegex(ValueError, 'generated files drifted'):
                    runner['main']()
            launch.assert_not_called()
            attempt = evidence / 'integration'
            self.assertTrue((attempt / 'STARTED.json').exists())
            self.assertTrue((attempt / 'PREFLIGHT.json').exists())
            self.assertTrue((attempt / 'FAILED.json').exists())
            self.assertFalse((attempt / 'PID.json').exists())

    def test_configure_receipt_chain_rejects_tamper(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            stage = root / 'configure'
            stage.mkdir()
            good_exit = {'returncode': 0, 'timeout': False, 'interrupted_signal': None,
                         'error': None, 'group_clean': True,
                         'surviving_group_after_leader': False,
                         'observed_live_or_unknown_descendants': [],
                         'clock_monitor': {'stable': True}}
            for name in ('STARTED.json', 'PREFLIGHT.json', 'RECHECK.json', 'PID.json', 'output.log', 'SAMPLES.json'):
                (stage / name).write_text(name)
            (stage / 'EXIT.json').write_text(json.dumps(good_exit))
            (stage / 'GENERATED.json').write_text('{}')
            names = ('STARTED.json', 'PREFLIGHT.json', 'RECHECK.json', 'PID.json',
                     'output.log', 'SAMPLES.json', 'EXIT.json', 'GENERATED.json')
            hashes = {name: hashlib.sha256((stage / name).read_bytes()).hexdigest()
                      for name in names}
            completed = stage / 'COMPLETED.json'
            completed.write_text(json.dumps({'authority_sha256': 'authority',
                'generated_sha256': hashes['GENERATED.json'],
                'receipts': hashes, 'bootstrap': {}}))
            expected = hashlib.sha256(completed.read_bytes()).hexdigest()
            with patch.dict(runner, EVIDENCE=root, generated_inventory=lambda: {},
                            bootstrap_identities=lambda stage: {}):
                runner['verify_configure'](expected, 'authority')
                (stage / 'output.log').write_text('tampered')
                with self.assertRaisesRegex(ValueError, 'receipt drift'):
                    runner['verify_configure'](expected, 'authority')

    def test_owner_pin_rejects_changed_bytes(self):
        owner = runner['owner_module'](runner['OWNER_SHA'])
        self.assertTrue(callable(owner.run))
        with tempfile.TemporaryDirectory() as temp:
            fake = Path(temp) / 'owner.py'
            fake.write_text('raise RuntimeError("must not execute")\n')
            with patch.dict(runner, OWNER=fake):
                with self.assertRaisesRegex(ValueError, 'owner source drift'):
                    runner['owner_module'](runner['OWNER_SHA'])

    def test_clean_requires_all_owner_flags(self):
        value = {'returncode': 0, 'timeout': False, 'interrupted_signal': None,
                 'error': None, 'group_clean': True, 'surviving_group_after_leader': False,
                 'observed_live_or_unknown_descendants': [], 'clock_monitor': {'stable': True}}
        self.assertTrue(runner['clean'](value))
        for key, bad in [('timeout', True), ('interrupted_signal', 15),
                         ('group_clean', False), ('surviving_group_after_leader', True),
                         ('observed_live_or_unknown_descendants', [123]),
                         ('clock_monitor', {'stable': False})]:
            changed = dict(value, **{key: bad})
            self.assertFalse(runner['clean'](changed), key)

    def test_real_short_child_and_resource_breach_cleanup(self):
        owner = runner['owner_module'](runner['OWNER_SHA'])
        old = Path.cwd()
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            env = {'PATH': '/usr/bin:/bin', 'LC_ALL': 'C'}
            try:
                os.chdir(root)
                with patch.dict(runner, WORKTREE=root, INTERVAL=0.02,
                                capacity=lambda stage, initial: {'ok': True}):
                    ok = root / 'ok'
                    ok.mkdir()
                    result = runner['run_owned'](owner, 'test', ['/bin/true'], env, ok, 3)
                    self.assertTrue(runner['clean'](result))
                    self.assertTrue((ok / 'EXIT.json').exists())
                def exhausted(stage, initial):
                    raise ValueError('injected resource breach')
                with patch.dict(runner, WORKTREE=root, INTERVAL=0.02, capacity=exhausted):
                    failed = root / 'failed'
                    failed.mkdir()
                    with self.assertRaisesRegex(ValueError, 'owner, resource or cleanup'):
                        runner['run_owned'](owner, 'test', ['/bin/sleep', '10'], env, failed, 3)
                    import json
                    receipt = json.loads((failed / 'EXIT.json').read_text())
                    self.assertTrue(receipt['group_clean'])
                    self.assertIsNotNone(receipt['interrupted_signal'])
                    self.assertTrue(json.loads((failed / 'SAMPLES.json').read_text())['failures'])
            finally:
                os.chdir(old)

    def test_timeout_external_signal_and_fast_log_limit(self):
        owner = runner['owner_module'](runner['OWNER_SHA'])
        old = Path.cwd()
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            env = {'PATH': '/usr/bin:/bin', 'LC_ALL': 'C'}
            try:
                os.chdir(root)
                with patch.dict(runner, WORKTREE=root, INTERVAL=0.02,
                                capacity=lambda stage, initial: {'ok': True}):
                    timed = root / 'timed'
                    timed.mkdir()
                    with self.assertRaisesRegex(ValueError, 'owner, resource or cleanup'):
                        runner['run_owned'](owner, 'test', ['/bin/sleep', '10'],
                                            env, timed, 0.1)
                    import json
                    value = json.loads((timed / 'EXIT.json').read_text())
                    self.assertTrue(value['timeout'])
                    self.assertTrue(value['group_clean'])
                    signalled = root / 'signalled'
                    signalled.mkdir()
                    def interrupt():
                        time.sleep(0.1)
                        os.kill(os.getpid(), signal.SIGTERM)
                    sender = threading.Thread(target=interrupt)
                    sender.start()
                    with self.assertRaisesRegex(ValueError, 'owner, resource or cleanup'):
                        runner['run_owned'](owner, 'test', ['/bin/sleep', '10'],
                                            env, signalled, 3)
                    sender.join()
                    value = json.loads((signalled / 'EXIT.json').read_text())
                    self.assertEqual(value['interrupted_signal'], signal.SIGTERM)
                    self.assertTrue(value['group_clean'])
                with patch.dict(runner, WORKTREE=root, INTERVAL=10, LOG_LIMIT=8,
                                capacity=lambda stage, initial: {'ok': True}):
                    large = root / 'large'
                    large.mkdir()
                    with self.assertRaisesRegex(ValueError, 'final log threshold'):
                        runner['run_owned'](owner, 'test',
                                            ['/bin/echo', 'exceeds-eight-bytes'],
                                            env, large, 3)
                    self.assertTrue((large / 'EXIT.json').exists())
            finally:
                os.chdir(old)

if __name__ == '__main__':
    unittest.main()
