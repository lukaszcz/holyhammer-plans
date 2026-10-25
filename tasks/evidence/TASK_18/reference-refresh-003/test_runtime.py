"""Small runtime preparation tests. No HOL/build/prover process is launched."""
import importlib.util
import json
from pathlib import Path
from types import SimpleNamespace
import tempfile
import unittest
from unittest.mock import patch as mock

HERE = Path(__file__).resolve().parent
SPEC = importlib.util.spec_from_file_location('refresh_runtime',
                                              HERE / 'runtime.py')
R = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(R)


class RuntimeTests(unittest.TestCase):
    def original(self):
        return ('structure hhDeltaContext = struct\n' +
                '\n'.join(old for old, _ in R.PATCHES) + '\nend\n').encode()

    def test_inverse_preserves_every_original_byte(self):
        original = self.original()
        self.assertEqual(R.inverse(R.patch(original)), original)

    def test_duplicate_or_missing_patch_site_fails_closed(self):
        original = self.original()
        with self.assertRaises(ValueError):
            R.patch(original + R.PATCHES[0][0].encode())
        with self.assertRaises(ValueError):
            R.patch(original.replace(R.PATCHES[1][0].encode(), b'changed'))

    def test_inverse_detects_instrumentation_change(self):
        changed = R.patch(self.original()).replace(
            b'val refresh_hook_clock = Timer.startRealTimer ()', b'changed')
        with self.assertRaises(ValueError):
            R.inverse(changed)

    def test_snapshot_exposes_only_read_only_projection(self):
        self.assertIn('structure HHRefreshClock : sig', R.PREFIX)
        api = R.PREFIX.split('end =', 1)[0].split('sig', 1)[1]
        self.assertEqual(api.count('val '), 1)
        for forbidden in ['TextIO', 'capture', 'GC', 'load ', ':=']:
            self.assertNotIn(forbidden, R.PREFIX)

    def test_completed_native_step_is_never_relaunched(self):
        with tempfile.TemporaryDirectory() as root:
            epoch = Path(root)
            success = SimpleNamespace(returncode=0)
            with mock.object(R.subprocess, 'run',
                             return_value=success) as proc:
                R.run(epoch, 'step', ['native', 'arg'], epoch)
                receipt = epoch / 'qualification/step/started.json'
                first = receipt.read_bytes()
                with self.assertRaises(FileExistsError):
                    R.run(epoch, 'step', ['native', 'arg'], epoch)
                self.assertEqual(proc.call_count, 1)
                self.assertEqual(receipt.read_bytes(), first)

    def test_failed_native_step_retains_first_receipts(self):
        with tempfile.TemporaryDirectory() as root:
            epoch = Path(root)
            failure = SimpleNamespace(returncode=19)
            with mock.object(R.subprocess, 'run',
                             return_value=failure) as proc:
                with self.assertRaises(RuntimeError):
                    R.run(epoch, 'step', ['native'], epoch)
                receipt = epoch / 'qualification/step/exit.json'
                first = receipt.read_bytes()
                self.assertEqual(json.loads(first)['returncode'], 19)
                with self.assertRaises(FileExistsError):
                    R.run(epoch, 'step', ['native'], epoch)
                self.assertEqual(proc.call_count, 1)
                self.assertEqual(receipt.read_bytes(), first)

    def test_wrapper_tmp_and_alias_writes_resolve_only_to_epoch(self):
        wrapper = (HERE / 'runtime.sh.in').read_text()
        self.assertIn('--ro-bind / /', wrapper)
        self.assertIn('--bind "$E/work/tmp" /tmp', wrapper)
        self.assertNotIn('--bind /tmp /tmp', wrapper)
        self.assertNotIn('--tmpfs', wrapper)
        self.assertIn('--bind "$E/work/cache" /home/lukasz/.cache', wrapper)
        self.assertIn('--bind "$W" "/tmp/holyhammer-$alias"', wrapper)
        self.assertIn('--ro-bind "$E/work/ordinary"', wrapper)


if __name__ == '__main__':
    unittest.main()
