"""Exercise retention across outcomes without launching benchmark processes."""
import json
from pathlib import Path
import subprocess
import tempfile
from types import SimpleNamespace
import unittest
from unittest import mock

import retain_final as retain


class RetentionTests(unittest.TestCase):
    def exercise(self, status, marker, live=False, wrong_report=False,
                 low_space=False):
        with tempfile.TemporaryDirectory() as tmp:
            base = Path(tmp)
            here = base / 'evidence'
            here.mkdir()
            root = base / 'epoch'
            (root / 'rows').mkdir(parents=True)
            (root / 'manifest.json').write_text('{}\n')
            (root / 'execution.json').write_text('{}\n')
            (root / 'rows/slot-000.json').write_text('{"status":"saved"}\n')
            report = {'status': status, 'valid': status != 'INVALID'}
            if marker:
                (root / marker).write_text('{}\n')
            if marker == 'complete.json':
                (root / 'analysis.json').write_text(json.dumps({'report': report}))
            code = {'PASS': 0, 'FAIL': 1, 'INVALID': 2}[status]
            (here / 'supervisor.exit').write_text(str(code) + '\n')
            (here / 'run.exit').write_text(str(code) + '\n')
            (here / 'archive-receipt.json').write_text('{}\n')
            (here / 'monitor.log').write_text('monitor output\n')
            (here / 'monitor.exit').write_text('2\n')
            (here / 'final-scope-error.txt').write_text('MONITOR_FAILED\n')
            scope = base / 'test.scope'
            scope.mkdir()
            (scope / 'cgroup.procs').write_text('123\n' if live else '')
            (here / 'prelaunch-capacity.json').write_text(json.dumps(
                {'scope': str(scope)}))
            archive = base / 'retained.tar.gz'
            stage = base / 'replay'
            snapshot = base / 'snapshot'
            real_run = subprocess.run
            def run(argv, **kwargs):
                if argv[0] == '/usr/bin/strace':
                    self.assertTrue(root.exists(), 'original root was removed')
                    Path(argv[argv.index('-o') + 1]).write_text(
                        'execve("/usr/bin/bwrap", [], 0) = 0\n' +
                        'execve("' + retain.sys.executable + '", [], 0) = 0\n')
                    if marker == 'complete.json':
                        value = dict(report)
                        if wrong_report:
                            value['valid'] = not value['valid']
                    else:
                        value = {'status': 'INVALID',
                                 'error': 'reference retest already stopped; no retry'}
                    kwargs['stdout'].write((json.dumps(value) + '\n').encode())
                    return SimpleNamespace(returncode=code)
                return real_run(argv, **kwargs)
            with mock.patch.object(retain, 'HERE', here), \
                    mock.patch.object(retain, 'BASE', base), \
                    mock.patch.object(retain, 'CGROUP_BASE', base), \
                    mock.patch.object(retain, 'ROOT', root), \
                    mock.patch.object(retain, 'STAGE', stage), \
                    mock.patch.object(retain, 'SNAPSHOT', snapshot), \
                    mock.patch.object(retain, 'ARCHIVE', archive), \
                    mock.patch.object(retain.subprocess, 'run', side_effect=run), \
                    mock.patch.object(retain.shutil, 'disk_usage',
                        side_effect=(lambda p: SimpleNamespace(free=0))
                        if low_space else retain.shutil.disk_usage):
                if live or wrong_report or low_space:
                    with self.assertRaises(AssertionError):
                        retain.main()
                elif marker:
                    retain.main()
                else:
                    with self.assertRaisesRegex(RuntimeError, 'replay lacks'):
                        retain.main()
            self.assertTrue(root.is_dir())
            self.assertEqual((root / 'rows/slot-000.json').read_text(),
                             '{"status":"saved"}\n')
            if live or low_space:
                self.assertFalse(archive.exists())
                return None
            self.assertTrue(archive.is_file())
            if wrong_report:
                self.assertFalse((here / 'retained-final-receipt.json').exists())
                return None
            receipt = json.loads((here / 'retained-final-receipt.json').read_text())
            self.assertEqual(receipt['run_exit'], code)
            self.assertEqual(receipt['monitor_exit'], 2)
            self.assertEqual(receipt['wrapper_error'], 'MONITOR_FAILED')
            snapshot_log = stage / snapshot.name / 'monitor.log'
            self.assertEqual(snapshot_log.read_text(), 'monitor output\n')
            return receipt

    def test_complete_statuses_are_replayed(self):
        for status in ('PASS', 'FAIL', 'INVALID'):
            with self.subTest(status=status):
                receipt = self.exercise(status, 'complete.json')
                self.assertEqual(receipt['status'], 'RETAINED_TERMINAL_EPOCH')
                self.assertEqual(receipt['new_native_or_validator'], 0)

    def test_stopped_invalid_is_replayed(self):
        receipt = self.exercise('INVALID', 'reference-stop.json')
        self.assertEqual(receipt['restored_restart_exit'], 2)

    def test_unsafe_invalid_is_retained_without_replay(self):
        receipt = self.exercise('INVALID', None)
        self.assertEqual(receipt['status'], 'RETAINED_REPLAY_NOT_SAFE')
        self.assertIsNone(receipt['restored_restart_exit'])

    def test_live_scope_prevents_archival_and_removal(self):
        self.exercise('INVALID', 'complete.json', live=True)

    def test_low_space_prevents_archival_and_removal(self):
        self.exercise('FAIL', 'complete.json', low_space=True)

    def test_mismatched_replay_report_fails_closed(self):
        self.exercise('INVALID', 'complete.json', wrong_report=True)


if __name__ == '__main__':
    unittest.main()
