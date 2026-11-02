"""Small synthetic native-root tests; never launch HOL or parse its config.

Run: PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s
     .agent-files/tasks/evidence/TASK_24/ram-v8 -p test_native_root.py -v
"""
import copy
import hashlib
import json
import os
from pathlib import Path
import shutil
import stat
import tempfile
import unittest
from unittest import mock

import native_root as n


def digest(data):
    return hashlib.sha256(data).hexdigest()


class Fixture:
    def __init__(self, base):
        self.host = base / 'synthetic-host'
        self.staging = base / 'staging'
        self.epoch = base / 'epoch'
        self.host.mkdir()
        self.staging.mkdir()
        self.epoch.mkdir()
        self.files = {}
        self.external = {}
        self.inodes = {}
        self.regular('/usr/bin/dash', b'old shell', 0o751)
        self.regular('/usr/bin/stat', b'new stat', 0o755)
        self.regular('/usr/bin/env', b'new env', 0o755)
        self.regular('/usr/lib/abi/libreal.so', b'old ABI', 0o644)
        self.regular('/usr/lib/abi/python3/nope', b'python validator')
        self.symlink('/bin', 'usr/bin')
        self.symlink('/lib', '/usr/lib')
        self.symlink('/usr/bin/sh', '/bin/shell-link')
        self.symlink('/usr/bin/shell-link', './dash')
        self.symlink('/usr/lib/abi/libalias.so', 'libsoname.so')
        self.symlink('/usr/lib/abi/libsoname.so', '../abi/libreal.so')
        for path in ('/bin/sh', '/lib/abi/libalias.so',
                     '/usr/lib/abi/libreal.so', '/usr/lib/abi/python3/nope'):
            # Explicitly avoid Path.resolve on fake-host absolute links.
            payload = (b'old shell' if path == '/bin/sh' else
                       b'python validator' if 'python' in path else b'old ABI')
            self.external[path] = digest(payload)
        for ordinal, (path, sha) in enumerate(sorted(self.external.items())):
            payload = (b'old shell' if path == '/bin/sh' else
                       b'python validator' if 'python' in path else b'old ABI')
            mode = 0o751 if path == '/bin/sh' else 0o644
            name = 'host/%04d-%s' % (ordinal, Path(path).name)
            target = self.staging / name
            target.parent.mkdir(exist_ok=True)
            target.write_bytes(payload)
            target.chmod(mode)
            self.files[name] = dict(source=str(target), sha256=sha)
            self.inodes[name] = (target.stat().st_ino, mode, payload)
        # Both the original live source and the old staging donor must stay
        # unmodified. The old snapshot wins despite live content drift.
        self.regular('/usr/lib/abi/libreal.so', b'live ABI has drifted', 0o644)
        self.regular('/etc/passwd', b'complete passwd\n')
        self.regular('/etc/group', b'complete group\n')
        self.regular('/usr/share/zoneinfo/Test', b'zone data')
        self.symlink('/etc/localtime', '/usr/share/zoneinfo/Test')
        self.regular('/usr/lib/locale/C.utf8/LC_CTYPE', b'locale archive\0')
        self.symlink('/usr/lib/locale/locale-alias', 'C.utf8')
        self.regular('/usr/lib/abi/gconv/module.so', b'conversion ABI')
        self.regular('/usr/lib/abi/gconv/modules.d/config', b'configuration')
        self.regular('/usr/lib/abi/libnss_test.so.2', b'NSS ABI')
        self.symlink('/usr/lib/abi/libnss_test.so', 'libnss_test.so.2')
        self.regular('/usr/lib/abi/unrelated.so', b'do not copy')
        self.regular('/etc/shadow', b'NEVER READ THIS')

    def regular(self, path, data, mode=0o644):
        p = self.host / path.lstrip('/')
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_bytes(data)
        p.chmod(mode)
        return p

    def symlink(self, path, target):
        p = self.host / path.lstrip('/')
        p.parent.mkdir(parents=True, exist_ok=True)
        p.symlink_to(target)
        return p

    def capture(self, mount_targets=None, **kwargs):
        options = dict(host_root=self.host,
                       os_data=('/etc/passwd', '/etc/group', '/etc/localtime',
                                '/etc/timezone'),
                       trees=('/usr/lib/locale', '/usr/lib/abi/gconv'),
                       arch='/usr/lib/abi')
        options.update(kwargs)
        mounts = ['/tmp/old-R', '/tmp/old-Q', '/tmp/alias/tmp',
                  str(self.epoch), '/lib/mountpoint']
        return n._capture(self.staging, self.files, self.external,
                          mounts + (mount_targets or []), **options)

    def prepare(self, layout):
        # Mirror controller.prepare's regular-file-only retention, WITHOUT
        # importing its legacy config/validator or hashing any large payload.
        for name in layout['files']:
            target = self.epoch / name
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(self.staging / name, target)
        n.install(self.epoch, layout)
        return self.epoch / n.ROOT

    def assert_donors_unchanged(self, case):
        for name, (inode, mode, payload) in self.inodes.items():
            p = self.staging / name
            case.assertEqual((p.stat().st_ino, stat.S_IMODE(p.stat().st_mode),
                              p.read_bytes()), (inode, mode, payload))


class NativeRootTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix='native-root-test-')
        self.addCleanup(self.temp.cleanup)
        self.f = Fixture(Path(self.temp.name))

    def test_capture_old_aliases_and_new_pins_without_staging_links(self):
        f = self.f
        original_config = copy.deepcopy(f.files)
        layout = f.capture()
        self.assertEqual(json.loads(json.dumps(layout)), layout)
        self.assertEqual(layout['links']['native-root/lib']['target'],
                         '/usr/lib')
        self.assertEqual(layout['links']['native-root/bin']['target'],
                         'usr/bin')
        self.assertEqual(layout['links']['native-root/usr/bin/sh']['target'],
                         '/bin/shell-link')
        shell = layout['files']['native-root/usr/bin/dash']
        self.assertEqual(shell['mode'], 0o751)
        self.assertEqual(shell['sha256'], digest(b'old shell'))
        self.assertEqual({p['pin'] for p in shell['provenance']},
                         {'old', 'new'})
        lib = layout['files']['native-root/usr/lib/abi/libreal.so']
        self.assertEqual(lib['sha256'], digest(b'old ABI'))
        self.assertEqual({p['original'] for p in lib['provenance']},
                         {'/lib/abi/libalias.so', '/usr/lib/abi/libreal.so'})
        self.assertEqual((f.staging / lib['native_root_rel']).stat().st_ino,
                         (f.staging / lib['snapshot']).stat().st_ino)
        for key, item in original_config.items():
            self.assertEqual(f.files[key], item)
        for key, record in layout['files'].items():
            p = f.staging / key
            self.assertEqual(p.resolve(), p)
            self.assertEqual(f.files[key]['source'], str(p))
            self.assertEqual(n._sha(p), record['sha256'])
            self.assertEqual(record['canonical'], '/' + key.split('/', 1)[1])
        self.assertFalse(any(p.is_symlink()
                             for p in (f.staging / n.ROOT).rglob('*')))
        self.assertFalse(any('python' in p for p in layout['files']))
        self.assertNotIn('native-root/usr/lib/abi/unrelated.so',
                         layout['files'])
        self.assertNotIn('native-root/etc/shadow', layout['files'])
        self.assertIn('/etc/timezone', layout['absent'])
        for path in ('usr/bin/stat', 'usr/bin/env', 'etc/passwd', 'etc/group',
                     'usr/share/zoneinfo/Test', 'usr/lib/abi/libnss_test.so.2',
                     'usr/lib/abi/gconv/modules.d/config',
                     'usr/lib/locale/C.utf8/LC_CTYPE'):
            self.assertIn('native-root/' + path, layout['files'])
        stat_file = f.staging / 'native-root/usr/bin/stat'
        self.assertNotEqual(stat_file.stat().st_ino,
                            (f.host / 'usr/bin/stat').stat().st_ino)
        f.assert_donors_unchanged(self)
        self.assertEqual((f.host / 'usr/lib/abi/libreal.so').read_bytes(),
                         b'live ABI has drifted')

    def test_install_virtual_absolute_links_modes_mounts_and_restart(self):
        f = self.f
        layout = f.capture()
        root = f.prepare(layout)
        n.install(f.epoch, layout)
        self.assertTrue(n.verify(f.epoch, layout))
        self.assertEqual(os.readlink(root / 'lib'), '/usr/lib')
        self.assertEqual(os.readlink(root / 'usr/bin/sh'), '/bin/shell-link')
        # Absolute links intentionally do not resolve inside the host's epoch.
        self.assertNotEqual((root / 'lib').resolve(), root / 'usr/lib')
        self.assertTrue((root / 'usr/lib/mountpoint').is_dir())
        self.assertTrue((root / str(f.epoch).lstrip('/')).is_dir())
        for mount in ('tmp/old-R', 'tmp/old-Q', 'tmp/alias/tmp',
                      'home/lukasz/.cache/hol4/scratch', 'proc', 'sys', 'dev'):
            self.assertTrue((root / mount).is_dir())
        self.assertEqual(stat.S_IMODE((root / 'tmp').stat().st_mode), 0o1777)
        f.assert_donors_unchanged(self)

    def test_new_pin_reuses_host_sha_and_mode_but_never_chmods_links(self):
        f = self.f
        f.regular('/usr/bin/stat', b'old ABI', 0o644)
        f.regular('/usr/bin/env', b'old ABI', 0o755)
        layout = f.capture()
        stat_record = layout['files']['native-root/usr/bin/stat']
        env_record = layout['files']['native-root/usr/bin/env']
        self.assertIsNotNone(stat_record['snapshot'])
        self.assertIsNone(env_record['snapshot'])
        self.assertEqual(stat_record['byte_origin'], 'old')
        self.assertEqual(env_record['byte_origin'], 'new')
        stat_path = f.staging / stat_record['native_root_rel']
        donor = f.staging / stat_record['snapshot']
        self.assertEqual(stat_path.stat().st_ino, donor.stat().st_ino)
        f.assert_donors_unchanged(self)

    def test_verify_detects_link_directory_file_and_inventory_drift(self):
        f = self.f
        layout = f.capture()
        root = f.prepare(layout)
        link = root / 'usr/bin/sh'
        link.unlink()
        link.symlink_to('/bin/dash')
        with self.assertRaisesRegex(ValueError, 'symlink drift'):
            n.verify(f.epoch, layout)
        with self.assertRaises(ValueError):
            n.install(f.epoch, layout)
        link.unlink()
        link.symlink_to('/bin/shell-link')
        extra = root / 'surprise'
        extra.write_bytes(b'unhashed')
        with self.assertRaisesRegex(ValueError, 'unexpected native entry'):
            n.verify(f.epoch, layout)
        extra.unlink()
        extra.symlink_to('/etc/shadow')
        with self.assertRaisesRegex(ValueError, 'unexpected native entry'):
            n.verify(f.epoch, layout)
        extra.unlink()
        extra.mkdir()
        with self.assertRaisesRegex(ValueError, 'unexpected native entry'):
            n.verify(f.epoch, layout)
        extra.rmdir()
        directory = root / 'usr/lib'
        mode = directory.stat().st_mode & 0o7777
        directory.chmod(0o700)
        with self.assertRaisesRegex(ValueError, 'directory mode drift'):
            n.verify(f.epoch, layout)
        directory.chmod(mode)
        file = root / 'usr/bin/stat'
        file.chmod(0o644)
        with self.assertRaisesRegex(ValueError, 'file type/mode drift'):
            n.verify(f.epoch, layout)
        file.chmod(0o755)
        file.write_bytes(b'corrupted')
        with self.assertRaisesRegex(ValueError, 'SHA drift'):
            n.verify(f.epoch, layout)
        file.write_bytes(b'new stat')
        file.unlink()
        file.symlink_to('/usr/bin/stat')
        with self.assertRaisesRegex(ValueError, 'file type/mode drift'):
            n.verify(f.epoch, layout)

    def test_verify_missing_directory_and_cross_device(self):
        f = self.f
        layout = f.capture()
        root = f.prepare(layout)
        (root / 'proc').rmdir()
        with self.assertRaisesRegex(ValueError, 'missing native entries'):
            n.verify(f.epoch, layout)
        (root / 'proc').mkdir()
        real_lstat = Path.lstat

        def lstat(path, *args, **kwargs):
            result = real_lstat(path, *args, **kwargs)
            if path == root / 'proc':
                changed = list(result)
                changed[2] += 1  # st_dev
                return os.stat_result(changed)
            return result

        with mock.patch.object(Path, 'lstat', lstat):
            with self.assertRaisesRegex(ValueError, 'root-device'):
                n.verify(f.epoch, layout)

    def test_capture_rejects_private_symlink_target_before_reading(self):
        self.f.symlink('/usr/lib/locale/bad', '/etc/shadow')
        original_sha = n._sha

        def sha(path):
            self.assertNotIn('shadow', path.parts)
            return original_sha(path)

        with mock.patch.object(n, '_sha', sha):
            with self.assertRaisesRegex(ValueError, 'private native target'):
                self.f.capture()

    def test_recursive_budget_fails_not_trims_including_alias_target(self):
        self.f.regular('/usr/share/zoneinfo/Large', b'x' * 1024)
        self.f.symlink('/usr/lib/locale/large-link',
                       '/usr/share/zoneinfo/Large')
        old_files = copy.deepcopy(self.f.files)
        with self.assertRaisesRegex(ValueError, 'exceeds byte limit'):
            self.f.capture(recursive_limit=100)
        self.assertEqual(self.f.files, old_files)
        self.f.assert_donors_unchanged(self)

    def test_recursive_inventory_complete_and_unique_budget(self):
        layout = self.f.capture()
        expected = sum(len(x) for x in (b'locale archive\0', b'conversion ABI',
                                       b'configuration', b'NSS ABI'))
        self.assertEqual(layout['recursive_bytes'], expected)
        self.assertIn('native-root/usr/lib/locale/locale-alias',
                      layout['links'])
        self.assertIn('native-root/usr/lib/abi/libnss_test.so',
                      layout['links'])

    def test_capture_rejects_corrupt_old_snapshot_and_symbolic_staging(self):
        donor = next(iter(self.f.files))
        (self.f.staging / donor).write_bytes(b'changed old donor')
        with self.assertRaisesRegex(ValueError, 'snapshot hash/mode drift'):
            self.f.capture()
        other = Path(self.temp.name) / 'linked-staging'
        other.symlink_to(self.f.staging)
        with self.assertRaisesRegex(ValueError, 'physical parent'):
            n._capture(other, {}, {}, [], host_root=self.f.host)

    def test_symlink_loop_fails_closed(self):
        self.f.symlink('/usr/lib/locale/loop', 'loop')
        with self.assertRaisesRegex(ValueError, 'symlink loop'):
            self.f.capture()

    def test_dangling_tree_alias_fails_closed(self):
        self.f.symlink('/usr/lib/locale/dangling', '/usr/lib/not-present')
        with self.assertRaises(FileNotFoundError):
            self.f.capture()

    def test_recursive_directory_alias_cycle_fails_closed(self):
        self.f.symlink('/usr/lib/locale/back', '.')
        with self.assertRaisesRegex(ValueError, 'recursive native link cycle'):
            self.f.capture()

    def test_recursive_budget_counts_retained_old_bytes_not_live_drift(self):
        self.f.symlink('/usr/lib/locale/old', '/usr/lib/abi/libreal.so')
        expected = sum(len(x) for x in (b'locale archive\0', b'conversion ABI',
                                       b'configuration', b'NSS ABI',
                                       b'old ABI'))
        layout = self.f.capture(recursive_limit=expected)
        self.assertEqual(layout['recursive_bytes'], expected)

    def test_old_mode_conflict_fails_without_chmodding_donor(self):
        (self.f.host / 'usr/lib/abi/libreal.so').chmod(0o755)
        with self.assertRaisesRegex(ValueError, 'snapshot hash/mode drift'):
            self.f.capture()
        self.f.assert_donors_unchanged(self)

    def test_new_live_drift_after_copy_is_rejected(self):
        original_sha = n._sha
        source = self.f.host / 'usr/bin/stat'
        calls = 0

        def sha(path):
            nonlocal calls
            if path == source:
                calls += 1
                if calls == 2:
                    path.write_bytes(b'stat changed after readback')
            return original_sha(path)

        with mock.patch.object(n, '_sha', sha):
            with self.assertRaisesRegex(ValueError, 'new native source drift'):
                self.f.capture()
        self.f.assert_donors_unchanged(self)

    def test_directory_modes_applied_after_links_and_no_payload_rehash(self):
        f = self.f
        (f.host / 'usr/bin').chmod(0o555)
        layout = f.capture()
        f.prepare(layout)
        self.assertEqual((f.epoch / 'native-root/usr/bin').stat().st_mode &
                         0o7777, 0o555)
        outside = f.epoch / 'unrelated-payload'
        outside.write_bytes(b'not part of native-root inventory')
        with mock.patch.object(n, '_sha', wraps=n._sha) as sha:
            self.assertTrue(n.verify(f.epoch, layout))
            self.assertEqual(sha.call_count, len(layout['files']))
            self.assertEqual({str(call.args[0].relative_to(f.epoch))
                              for call in sha.call_args_list},
                             set(layout['files']))
        f.assert_donors_unchanged(self)

    def test_layout_rejects_symbolic_file_parents_before_install(self):
        layout = self.f.capture()
        record = copy.deepcopy(layout['files']['native-root/usr/bin/stat'])
        record.update(canonical='/bin/stat',
                      native_root_rel='native-root/bin/stat')
        layout['files']['native-root/bin/stat'] = record
        with self.assertRaisesRegex(ValueError, 'symbolic native parent'):
            n.install(self.f.epoch, layout)

    def test_public_defaults_cover_abi_without_credentials(self):
        self.assertEqual(n.PINS, ('/bin/sh', '/usr/bin/stat', '/usr/bin/env'))
        self.assertEqual(n.RECURSIVE_LIMIT, 256 * 1024 * 1024)
        self.assertEqual(set(n.OS_DATA), {
            '/etc/' + name for name in (
                'ld.so.cache', 'nsswitch.conf', 'passwd', 'group', 'localtime',
                'timezone', 'hosts', 'host.conf', 'gai.conf', 'resolv.conf',
                'locale.alias')
        } | {'/usr/share/locale/locale.alias'})
        self.assertEqual(n.TREES, ('/usr/lib/locale',
                                  '/usr/lib/aarch64-linux-gnu/gconv'))
        for path in ('/etc/shadow', '/etc/ssl/private/key', '/root/key',
                     '/home/lukasz/.ssh/id_ed25519', '/proc/self/environ',
                     '/usr/local/credentials/token'):
            with self.assertRaises(ValueError):
                n._public(path)

    def test_launcher_changes_only_prefix_and_epoch_no_overlays(self):
        prefix = ('exec /usr/bin/bwrap --die-with-parent '
                  '--ro-bind / / --dev /dev ')
        suffix = ('--ro-bind "$R" "$R" --ro-bind "$Q" "$Q" '
                  '--bind "$S/tmp" /tmp --dir /tmp/original-alias '
                  '--bind "$S/tmp" /tmp/original-alias '
                  '--chdir "$R/work" --clearenv --setenv HOME /tmp '
                  '"$R/bin/native" --unchanged-argv\n')
        old, epoch = Path('/old-epoch'), Path('/dev/shm/new-epoch')
        text = '#!/bin/sh\nE=/old-epoch\n' + prefix + suffix
        result = n.launcher(text, old, epoch)
        self.assertEqual(result, n.launcher(
            text, old, epoch, legacy_theory_alias=None))
        expected = ('exec /usr/bin/bwrap --die-with-parent '
                    '--ro-bind "$E/native-root" / --proc /proc '
                    '--ro-bind /sys /sys --dev /dev --ro-bind "$E" "$E" ')
        self.assertEqual(result, '#!/bin/sh\nE=/dev/shm/new-epoch\n' +
                         expected + suffix)
        self.assertNotIn('--ro-bind / /', result)
        self.assertNotIn('host/', result)
        for invalid in ('exec bwrap ', text + prefix):
            with self.assertRaisesRegex(ValueError, 'unknown sandbox'):
                n.launcher(invalid, old, epoch)

    def test_launcher_alias_adds_one_ram_ro_bind_before_old_suffix(self):
        old, epoch = Path('/old-epoch'), Path('/dev/shm/new-epoch')
        alias = '/legacy/benchmark-006/payload/theories'
        prefix = ('exec /usr/bin/bwrap --die-with-parent '
                  '--ro-bind / / --dev /dev ')
        # Both roles use the same launcher; the timer remains outside it.
        header = ('#!/bin/bash\nE=/old-epoch\n'
                  'case "$1" in\n'
                  'candidate) heap=candidate.state; script=candidate ;;\n'
                  'reference) heap=reference.state; script=reference ;;\n'
                  'esac\n')
        suffix = ('--bind "$S/tmp" /tmp '
                  '--ro-bind "$E/payload/theories" "$Q/theories" '
                  '--bind "$S" "$S" --chdir "$E/drivers" '
                  '"$R/work/candidate/bin/hol" run "--holstate=$heap" '
                  '--minheap=4096 --maxheap=4096 --gcthreads=1 "$script"\n')
        text = header + prefix + suffix
        baseline = n.launcher(text, old, epoch)
        result = n.launcher(text, old, epoch, legacy_theory_alias=alias)
        bind = '--ro-bind "$E/payload/theories" "' + alias + '" '
        self.assertEqual(result.count(bind), 1)
        self.assertEqual(result.replace(bind, '', 1), baseline)
        self.assertIn('--dev /dev --ro-bind "$E" "$E" ' + bind + suffix,
                      result)
        self.assertEqual(result.split(bind, 1)[1], suffix)
        self.assertNotIn('--ro-bind / /', result)
        self.assertNotIn('host/', result)
        # The literal alias is not rewritten when it lies under the OLD epoch.
        nested_alias = str(old / 'payload/theories')
        self.assertIn('"' + nested_alias + '"', n.launcher(
            text, old, epoch, legacy_theory_alias=nested_alias))

    def test_launcher_rejects_unsafe_aliases(self):
        text = ('exec /usr/bin/bwrap --die-with-parent '
                '--ro-bind / / --dev /dev ')
        for alias in ('relative/theories', '', '/', '//legacy/theories',
                      '/legacy/../theories', '/legacy/./theories',
                      '/legacy//theories', '/legacy/theories/',
                      '/legacy/"quote', "/legacy/'quote", '/legacy/\\escape',
                      '/legacy/$(id)', '/legacy/`id`', '/legacy/$HOME',
                      '/legacy/\nline', '/legacy/\rline', '/legacy/\0nul',
                      '/legacy/\ttab', Path('/legacy/theories'), 123):
            with self.subTest(alias=alias), self.assertRaises(ValueError):
                n.launcher(text, '/old', '/ram', legacy_theory_alias=alias)

    def test_caller_alias_installs_empty_mountpoint_and_verifies(self):
        alias = '/legacy/benchmark-006/payload/theories'
        layout = self.f.capture(mount_targets=[alias])
        self.assertIn(alias, layout['mount_targets'])
        root = self.f.prepare(layout)
        target = root / alias.lstrip('/')
        self.assertTrue(target.is_dir())
        self.assertEqual(list(target.iterdir()), [])
        n.install(self.f.epoch, layout)
        self.assertTrue(n.verify(self.f.epoch, layout))


if __name__ == '__main__':
    unittest.main()
