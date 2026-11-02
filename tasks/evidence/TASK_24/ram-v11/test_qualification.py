"""Small synthetic qualification tests. No HOL, strace, bwrap or native runs.

Run: PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s <this-dir>
     -p test_qualification.py -v
"""
from contextlib import ExitStack
import io
import os
from pathlib import Path
import stat
import tempfile
import unittest
from unittest import mock

import qualify_runtime as q


def line(pid, timestamp, call):
    return '%d %s %s\n' % (pid, timestamp, call)


def native():
    return line(100, '10.000000', 'execve("/ram/bin/hol", ["hol"], 0) = 0')


def closed_trace():
    return ''.join([
        line(1, '9.000000', 'mount("/host", "/", 0, MS_BIND, NULL) = 0'),
        line(1, '9.100000', 'connect(3, {sa_family=AF_UNIX}, 16) = 0'),
        native(),
        line(100, '10.010000', 'clone(child_stack=NULL, flags=SIGCHLD) = 101'),
        line(101, '10.020000', 'execve("/bin/sh", ["sh", "-c", "job"], 0) = 0'),
        line(101, '10.030000', 'vfork() = 102'),
        line(102, '10.040000',
             'execve("/tmp/payload/src/HolSat/sat_solvers/minisat/minisat", '
             '["minisat"], 0) = 0'),
        line(100, '10.050000', 'openat(AT_FDCWD, "/absent", O_RDONLY) = -1 ENOENT'),
        line(100, '10.060000', 'openat(AT_FDCWD, "/ram/input", O_RDONLY) = 3'),
        line(100, '10.070000', 'socketpair(AF_UNIX, SOCK_STREAM, 0, [4, 5]) = 0'),
    ])


class ObserverFdTests(unittest.TestCase):
    def test_standard_descriptors_are_skipped_before_readlink(self):
        paths = [Path('/proc/123/fd') / str(n) for n in (0, 1, 2, 3)]
        info = os.stat_result((stat.S_IFREG, 42, 7, 1, 0, 0, 0, 0, 0, 0))
        with mock.patch.object(q.os, 'readlink', return_value='/ram/file') as read, \
                mock.patch.object(Path, 'stat', return_value=info):
            result = q.collect_fds(paths, 7, {})
        read.assert_called_once_with(paths[3])
        self.assertEqual([x['fd'] for x in result], [3])

    def test_inaccessible_nonstandard_descriptor_still_fails(self):
        with mock.patch.object(q.os, 'readlink', side_effect=PermissionError):
            with self.assertRaises(PermissionError):
                q.collect_fds([Path('/proc/123/fd/3')], 7, {})


class ObserverPidTests(unittest.TestCase):
    def test_forked_hol_before_helper_exec_is_not_an_extra_hol_exec(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            directory = root/'qualification/slot-000'
            directory.mkdir(parents=True)
            ram = os.stat('/dev/shm').st_dev
            samples = []
            for pid in (100, 101):
                name = 'snapshot-%d.json' % pid
                q.c.put(directory/name, dict(pid=pid, root_device=ram,
                    exe_device=ram, maps='', fds=[], hol=True))
                samples.append(dict(path=name, sha256='h'))
            q.c.put(directory/'observer.json', dict(joined=True, error=None,
                hol_pids=[100, 101], samples=samples))
            with mock.patch.object(q, 'QUAL', root), \
                    mock.patch.object(q.c, 'read_row',
                                      return_value={'status': 'complete'}), \
                    mock.patch.object(q.c, 'normalized', return_value={}), \
                    mock.patch.object(q.c, 'sha', return_value='h'):
                audit = {'audit': {'native_pids': [100],
                                   'descendants': [100, 101]}}
                result, _ = q.completed_case(directory,
                    {'slot_id': 'slot-000'}, {}, audit)
                self.assertTrue(result['filesystem_verified'])
                audit['audit']['descendants'] = [100]
                with self.assertRaisesRegex(ValueError, 'PID mismatch'):
                    q.completed_case(directory, {'slot_id': 'slot-000'},
                                     {}, audit)


class TraceTests(unittest.TestCase):
    def test_pid_and_timestamp_and_unfinished_exec(self):
        text = ''.join([
            line(100, '10.000001',
                 'execve("/ram/bin/hol", ["hol"], 0 <unfinished ...>'),
            '[pid 9] 10.000002 openat(AT_FDCWD, "/x", O_RDONLY) = -1 ENOENT\n',
            line(100, '10.000003', '<... execve resumed>) = 0 <0.000002>'),
        ])
        events = list(q.parse_trace(io.StringIO(text)))
        self.assertEqual(events[0]['pid'], 9)
        event = events[1]
        self.assertEqual(event['pid'], 100)
        self.assertEqual(event['timestamp'], '10.000001')
        self.assertEqual(event['finished'], '10.000003')
        self.assertTrue(event['success'])
        self.assertTrue(q.audit_trace(text)['pass_all'])

    def test_closure_clone_before_parent_resume_and_bootstrap_excluded(self):
        text = ''.join([
            line(1, '9.000000', 'mount("host", "/", 0, MS_BIND, NULL) = 0'),
            native(),
            line(100, '10.010000',
                 'clone(child_stack=NULL, flags=SIGCHLD <unfinished ...>'),
            line(101, '10.010001', 'vfork() = 102'),
            line(102, '10.010002', 'execve("/bin/sh", ["sh"], 0) = 0'),
            line(100, '10.010003', '<... clone resumed>) = 101'),
            # Unrelated bootstrap process is not in native descendant closure.
            line(1, '11.000000', 'chroot("/") = 0'),
        ])
        audit = q.audit_trace(text)
        self.assertTrue(audit['pass_all'], audit)
        self.assertEqual(audit['native_pids'], [100])
        self.assertEqual(audit['descendants'], [100, 101, 102])
        self.assertNotIn('mount', audit['calls'])
        self.assertNotIn('chroot', audit['calls'])
        self.assertEqual([e['path'] for e in audit['execve']],
                         ['/ram/bin/hol', '/bin/sh'])

    def test_failed_opens_inventory_and_socketpair_allowed(self):
        audit = q.audit_trace(closed_trace())
        self.assertTrue(audit['pass_all'], audit)
        absent = next(x for x in audit['files'] if x['path'] == '/absent')
        self.assertIs(absent['success'], False)
        self.assertEqual(audit['calls']['socketpair'], 1)
        self.assertEqual(audit, q.audit_trace(lambda: io.StringIO(closed_trace())))

    def rejected(self, call):
        audit = q.audit_trace(native() + line(100, '11.000000', call))
        self.assertFalse(audit['pass_all'], audit)
        return audit

    def test_every_namespace_change_rejected_only_on_success(self):
        for syscall in q.NAMESPACE:
            with self.subTest(syscall=syscall):
                self.rejected(syscall + '("/ram") = 0')
                audit = q.audit_trace(native() + line(100, '11.000000',
                    syscall + '("/ram") = -1 EPERM (denied)'))
                self.assertTrue(audit['pass_all'], audit)

    def test_clone_newns_and_connect_rejected(self):
        self.rejected('clone(child_stack=NULL, flags=CLONE_NEWNS|SIGCHLD) = 200')
        self.rejected('clone3({flags=0x20000}, 88) = 200')
        self.rejected('connect(3, {sa_family=AF_INET, sin_port=htons(53)}, 16) = 0')
        self.rejected('connect(3, {sa_family=AF_UNIX, sun_path="/run/nscd"}, 16) = 0')
        audit = q.audit_trace(native() + line(100, '11.000000',
            'connect(3, {sa_family=AF_INET}, 16) = -1 ECONNREFUSED'))
        self.assertTrue(audit['pass_all'])

    def test_proc_routes_rejected_including_dirfd_and_task(self):
        for owner in ('self', 'thread-self', '123', '123/task/124'):
            for route in ('root', 'cwd', 'fd', 'map_files'):
                with self.subTest(owner=owner, route=route):
                    path = '/proc/%s/%s/host' % (owner, route)
                    self.rejected('openat(AT_FDCWD, "%s", O_RDONLY) = 3' % path)
        self.rejected('openat(3</proc/1/root>, "etc/passwd", O_RDONLY) = 4')
        self.rejected('readlink("/proc/self/root", "/", 4096) = 1')
        allowed = native() + line(100, '11.000000',
            'openat(AT_FDCWD, "/proc/self/fd/3", O_RDONLY) = -1 ENOENT')
        self.assertTrue(q.audit_trace(allowed)['pass_all'])

    def test_relative_proc_operand_uses_first_dirfd_annotation(self):
        # Both operand and returned fd look harmless if audited separately.
        for fd in ('3</proc/123>', 'AT_FDCWD</proc/123>'):
            with self.subTest(fd=fd):
                audit = self.rejected(
                    'openat(%s, "root/etc/passwd", O_RDONLY) '
                    '= 4</etc/passwd>' % fd)
                self.assertIn('proc magic-link escape',
                              [e['error'] for e in audit['errors']])
                self.assertIn('/proc/123/root/etc/passwd',
                              [f['path'] for f in audit['files']])

    def test_at_path_positions_and_both_dirfds(self):
        for syscall in ('openat', 'openat2', 'newfstatat', 'fstatat64',
                        'statx', 'faccessat', 'faccessat2', 'readlinkat',
                        'execveat', 'mkdirat', 'unlinkat', 'fchmodat',
                        'fchmodat2', 'fchownat', 'futimesat', 'utimensat',
                        'mknodat', 'name_to_handle_at'):
            with self.subTest(syscall=syscall):
                self.rejected(syscall +
                    '(3</proc/self>, "root/x", 0, 0) = 0')
        for syscall in ('renameat', 'renameat2', 'linkat'):
            for first, second in (('3</proc/self>', '4</ram>'),
                                  ('3</ram>', '4</proc/self>')):
                with self.subTest(syscall=syscall, first=first):
                    self.rejected('%s(%s, "root/x", %s, "root/y", 0) = 0'
                                  % (syscall, first, second))
        self.rejected('symlinkat("target", 3</proc/self>, "root/x") = 0')
        self.rejected('fanotify_mark(3, 0, 0, 4</proc/self>, "root/x") = 0')

    def test_normalization_cannot_erase_traversed_magic_links(self):
        for path in ('/proc//123/./root/etc/passwd',
                     '/proc/123/sub/../root/etc/passwd',
                     '/proc/123/root/../etc/passwd',
                     '/ram/../proc/123/root/../../etc/passwd',
                     '//proc/self/task/124/./fd/3/../etc/passwd'):
            with self.subTest(path=path):
                self.rejected('open("%s", O_RDONLY) = 4' % path)
        for path in ('../123/root/etc/passwd', './root/../etc/passwd',
                     'task/124/../../cwd/host'):
            with self.subTest(path=path):
                self.rejected('openat(3</proc/123>, "%s", O_RDONLY) = 4'
                              % path)

    def test_safe_annotated_dirfds_and_absolute_operands(self):
        for call in (
                'openat(3</ram/work>, "../root/data", O_RDONLY) = 4',
                'openat(AT_FDCWD</ram>, "root/data", O_RDONLY) = 4',
                'openat(3</proc/123>, "/ram/data", O_RDONLY) = 4',
                'renameat(3</ram>, "x", 4</ram/root>, "y") = 0'):
            with self.subTest(call=call):
                audit = q.audit_trace(native() + line(100, '11.000000', call))
                self.assertTrue(audit['pass_all'], audit)

    def test_unknown_cwd_and_unannotated_dirfds_fail_closed(self):
        for path in ('root/etc/passwd', './cwd/x', '../fd/3',
                     'sub/../../map_files/x', 'root/../x', 'fd'):
            with self.subTest(path=path):
                self.rejected('openat(AT_FDCWD, "%s", O_RDONLY) = 4' % path)
                self.rejected('open("%s", O_RDONLY) = 4' % path)
        audit = self.rejected('openat(3, "etc/passwd", O_RDONLY) = 4</ram/x>')
        self.assertEqual(audit['errors'][0]['error'],
                         'unresolved relative dirfd')
        self.rejected('openat(3<unresolved>, "etc/passwd", O_RDONLY) = 4')
        self.rejected('openat(3, "etc/passwd", O_RDONLY <unfinished ...>')

    def test_proc_and_ambiguous_cwd_changes_rejected(self):
        for call in ('chdir("/proc/123")', 'chdir("/proc/123/../self")',
                     'chdir("../proc/self")', 'chdir("123")',
                     'fchdir(3</proc/123>)', 'fchdir(3)',
                     'fchdir(3<unresolved>)'):
            with self.subTest(call=call):
                self.rejected(call + ' = 0')
                self.rejected(call + ' = ?')
                audit = q.audit_trace(native() + line(100, '11.000000',
                    call + ' = -1 ENOENT'))
                self.assertTrue(audit['pass_all'], audit)
        for call in ('chdir("/ram/work")', 'fchdir(3</ram/work>)'):
            audit = q.audit_trace(native() + line(
                100, '11.000000', call + ' = 0'))
            self.assertTrue(audit['pass_all'], audit)

    def test_cwd_route_in_descendant_cannot_hide_magic_link(self):
        for change in ('chdir("/proc") = 0', 'fchdir(3</proc>) = 0',
                       'chdir("../proc") = 0'):
            text = native() + ''.join([
                line(100, '11.000000', 'clone(flags=CLONE_FS|SIGCHLD) = 101'),
                line(101, '11.100000', change),
                line(100, '11.200000',
                     'openat(AT_FDCWD, "123/root/etc/passwd", O_RDONLY) = 4'),
            ])
            audit = q.audit_trace(text)
            self.assertFalse(audit['pass_all'], audit)
            self.assertIn('unsafe or unresolved cwd change',
                          [e['error'] for e in audit['errors']])

    def test_relative_proc_unresolved_calls_are_critical(self):
        for call in (
                'openat(3</proc/123>, "root/etc/passwd", O_RDONLY)',
                'openat(AT_FDCWD</proc/123>, "root/etc/passwd", O_RDONLY)',
                'openat(AT_FDCWD, "root/etc/passwd", O_RDONLY)'):
            with self.subTest(call=call):
                self.rejected(call + ' = ?')
                self.rejected(call[:-1] + ' <unfinished ...>')

    def test_connectionless_network_addresses_rejected(self):
        calls = (
            'sendto(3, "dns", 3, 0, '
            '{sa_family=AF_INET, sin_port=htons(53)}, 16)',
            'sendmsg(3, {msg_name={sa_family=AF_INET6, '
            'sin6_port=htons(53)}, msg_iov=[{iov_base="dns"}]}, 0)',
            'sendmmsg(3, [{msg_hdr={msg_name={sa_family=AF_UNIX, '
            'sun_path="/run/service"}, msg_iov=[]}}], 1, 0)',
            'recvfrom(3, "reply", 5, 0, {sa_family=AF_INET}, [16])',
            'recvmsg(3, {msg_name={sa_family=AF_INET}, msg_iov=[]}, 0)',
            'recvmmsg(3, [{msg_hdr={msg_name={sa_family=AF_INET6}, '
            'msg_iov=[]}}], 1, 0, NULL)',
        )
        for call in calls:
            with self.subTest(call=call):
                audit = self.rejected(call + ' = 1')
                self.assertEqual(audit['errors'][0]['error'],
                                 'external service operation')
                audit = q.audit_trace(native() + line(100, '11.000000',
                    call + ' = -1 EAGAIN'))
                self.assertTrue(audit['pass_all'], audit)

    def test_inet_sockets_and_service_listeners_rejected(self):
        for call in ('socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)',
                     'socket(AF_INET6, SOCK_STREAM, 0)',
                     'socket(2, SOCK_DGRAM, 0)',
                     'bind(3, {sa_family=AF_INET, sin_port=htons(53)}, 16)',
                     'bind(3, {sa_family=AF_UNIX, sun_path="/run/svc"}, 16)',
                     'listen(3, 5)', 'accept(3, NULL, NULL)',
                     'accept4(3, {sa_family=AF_INET}, [16], SOCK_CLOEXEC)'):
            with self.subTest(call=call):
                self.rejected(call + ' = 4')
                audit = q.audit_trace(native() + line(100, '11.000000',
                    call + ' = -1 EACCES'))
                self.assertTrue(audit['pass_all'], audit)

    def test_anonymous_unix_ipc_and_network_payloads_not_addresses(self):
        payload = 'AF_INET, msg_name={sa_family=AF_INET}, /proc/self/root'
        header = ('{msg_name=NULL, msg_namelen=0, '
                  'msg_iov=[{iov_base="%s", iov_len=60}], msg_iovlen=1}'
                  % payload)
        calls = [
            'socketpair(AF_UNIX, SOCK_STREAM, 0, [3, 4]) = 0',
            'socket(AF_UNIX, SOCK_DGRAM, 0) = 5',
            'sendto(3<UNIX-STREAM:[1->2]>, "%s", 60, 0, NULL, 0) = 60'
            % payload,
            'recvfrom(4, "%s", 60, 0, NULL, NULL) = 60' % payload,
            'sendmsg(3, %s, 0) = 60' % header,
            'recvmsg(4, %s, 0) = 60' % header,
            'sendmmsg(3, [{msg_hdr=%s, msg_len=60}], 1, 0) = 1' % header,
            'recvmmsg(4, [{msg_hdr=%s, msg_len=60}], 1, 0, NULL) = 1' % header,
        ]
        text = native() + ''.join(line(100, '11.%06d' % i, call)
                                  for i, call in enumerate(calls))
        audit = q.audit_trace(text)
        self.assertTrue(audit['pass_all'], audit)
        self.assertNotIn(payload, [f['path'] for f in audit['files']])

    def test_unresolved_service_addresses_and_inet_fds_fail_closed(self):
        for call in (
                'sendto(3, "dns", 3, 0, 0x1234, 16)',
                'sendmsg(3, 0x1234, 0)',
                'sendmmsg(3, 0x1234, 1, 0)',
                'recvmsg(3, {msg_name=0x1234, msg_iov=[]}, 0)',
                'recvmmsg(3, 0x1234, 1, 0, NULL)',
                'sendto(3<UDP:[127.0.0.1:1->127.0.0.1:53]>, '
                '"dns", 3, 0, NULL, 0)'):
            with self.subTest(call=call):
                self.rejected(call + ' = 1')
                self.rejected(call + ' = ?')
                self.rejected(call[:-1] + ' <unfinished ...>')

    def test_buffers_and_exec_argv_are_not_proc_file_operations(self):
        text = native() + line(100, '11.000000',
            'write(1, "/proc/self/root", 15) = 15')
        text += line(100, '11.100000',
            'execve("/bin/sh", ["sh", "echo /proc/self/root"], 0) = 0')
        text += line(100, '11.200000',
            'execveat(3</ram>, "bin/helper", ["helper", "PUB root/x", '
            '"/proc/self/root", "AF_INET"], 0, 0) = 0')
        text += line(100, '11.300000',
            'write(1, "PUB /proc/self/root AF_INET root/../x", 40) = 40')
        audit = q.audit_trace(text)
        self.assertTrue(audit['pass_all'], audit)
        self.assertNotIn('PUB root/x', [f['path'] for f in audit['files']])

    def test_missing_native_and_unresolved_critical_fail_closed(self):
        self.assertFalse(q.audit_trace('')['pass_all'])
        self.assertFalse(q.audit_trace(line(1, '1.000000',
            'execve("/ram/bin/hol", ["hol"], 0) = -1 ENOENT'))['pass_all'])
        self.rejected('mount("/x", "/y", 0, 0, NULL <unfinished ...>')
        self.rejected('openat(AT_FDCWD, "/proc/self/root/x", O_RDONLY <unfinished ...>')
        self.rejected('clone(child_stack=NULL, flags=SIGCHLD <unfinished ...>')
        self.rejected('setns(3, CLONE_NEWNS) = ?')
        self.rejected('<... chroot resumed>) = 0')

    def test_noncritical_incomplete_does_not_invent_success(self):
        audit = q.audit_trace(native() + line(100, '11.000000',
            'openat(AT_FDCWD, "/ram/x", O_RDONLY <unfinished ...>'))
        self.assertTrue(audit['pass_all'])
        item = next(x for x in audit['files'] if x['path'] == '/ram/x')
        self.assertIsNone(item['success'])

    def test_resumed_namespace_and_descendant_service_are_rejected(self):
        text = native() + ''.join([
            line(100, '11.000000', 'fork() = 200'),
            line(200, '11.100000', 'chroot("/escape" <unfinished ...>'),
            line(100, '11.200000', 'getpid() = 100'),
            line(200, '11.300000', '<... chroot resumed>) = 0'),
            line(200, '11.400000', 'connect(4, {sa_family=AF_UNIX}, 16) = 0'),
        ])
        audit = q.audit_trace(text)
        self.assertFalse(audit['pass_all'])
        self.assertEqual(len(audit['errors']), 2)


class BackingTests(unittest.TestCase):
    def setUp(self):
        self.ram = os.makedev(0, 100)
        self.disk = os.makedev(8, 1)

    def test_maps_ordinary_inode_backing_and_pseudo_exclusions(self):
        text = '\n'.join([
            '1000-2000 r-xp 0000 00:64 12 /lib/libc.so.6',
            '2000-3000 rw-p 0000 08:01 0 /anonymous',
            '3000-4000 rw-p 0000 08:01 12 /dev/zero (deleted)',
            '4000-5000 rw-p 0000 08:01 13 /memfd:poly (deleted)',
            '5000-6000 rw-p 0000 08:01 14 [heap]',
        ])
        self.assertEqual(len(q.audit_maps(text, self.ram)), 1)
        with self.assertRaisesRegex(ValueError, 'non-RAM mapped'):
            q.audit_maps('1000-2000 r-xp 0000 08:01 12 /lib/host.so', self.ram)
        with self.assertRaises(ValueError):
            q.audit_maps('bad maps line', self.ram)

    def test_fd_regular_directory_ipc_and_actual_pseudofs(self):
        pseudo = {'/proc': os.makedev(0, 1), '/sys': os.makedev(0, 2),
                  '/dev': os.makedev(0, 3)}
        for mode in (stat.S_IFREG, stat.S_IFDIR):
            q.audit_fd(3, mode, self.ram, '/ram/file', self.ram, pseudo)
            for prefix, device in pseudo.items():
                q.audit_fd(3, mode, device, prefix + '/file', self.ram, pseudo)
            with self.assertRaisesRegex(ValueError, 'non-RAM descriptor'):
                q.audit_fd(3, mode, self.disk, '/host/file', self.ram, pseudo)
            # A /dev spelling does not excuse an ordinary disk backing.
            with self.assertRaises(ValueError):
                q.audit_fd(3, mode, self.disk, '/dev/fake', self.ram, pseudo)
        q.audit_fd(1, stat.S_IFREG, self.disk, '/parent/log', self.ram, pseudo)
        for mode in (stat.S_IFIFO, stat.S_IFSOCK, stat.S_IFCHR):
            q.audit_fd(3, mode, self.disk, 'pipe:[123]', self.ram, pseudo)

    def test_observer_fatal_errors_are_durable_not_silent(self):
        with tempfile.TemporaryDirectory() as tmp:
            observer = q.Observer(Path(tmp))
            with mock.patch.object(observer, 'subtree',
                                   side_effect=PermissionError('denied')):
                observer.start()
                observer.thread.join()
                receipt = observer.join()
            self.assertIn('PermissionError', receipt['error'])
            self.assertTrue((Path(tmp) / 'observer-failure.json').is_file())
            self.assertTrue(receipt['joined'])

    def test_snapshots_keep_early_later_and_new_dlopen_backing(self):
        # A tiny fake proc tree, not a process launch or host proc inspection.
        with tempfile.TemporaryDirectory() as tmp:
            base = Path(tmp)
            proc = base / 'proc' / '100'
            proc.mkdir(parents=True)
            root, output = base / 'root', base / 'snapshots'
            root.mkdir()
            output.mkdir()
            for name in ('proc', 'sys', 'dev', 'bin'):
                (root / name).mkdir()
            executable = root / 'bin/hol'
            executable.write_bytes(b'\x7fELFsynthetic-not-executable')
            (proc / 'exe').symlink_to(executable)
            (proc / 'root').symlink_to(root)
            (proc / 'stat').write_text('100 (hol) S ' + '0 ' * 18 + '123 0\n')
            (proc / 'ns').mkdir()
            for name in ('mnt', 'pid', 'user'):
                (proc / 'ns' / name).symlink_to(name + ':[123]')
            (proc / 'mountinfo').write_text('synthetic actual-root mountinfo\n')
            (proc / 'fd').mkdir()
            (proc / 'fd/3').symlink_to(executable)
            device = root.stat().st_dev
            devtext = '%02x:%02x' % (os.major(device), os.minor(device))
            maps = '1000-2000 r-xp 0000 %s 12 /ram/bin/hol\n' % devtext
            (proc / 'maps').write_text(maps)
            observer = q.Observer(output)
            observer.ram_device = device
            def path(value):
                return base / 'proc' if value == '/proc' else Path(value)
            with mock.patch.object(q, 'Path', side_effect=path):
                observer.sample(100, None)
                observer.sample(100, None)
                observer.sample(100, None)
                self.assertEqual(len(observer.samples), 2)
                (proc / 'maps').write_text(maps +
                    '2000-3000 r-xp 0000 %s 13 /ram/dlopen.so\n' % devtext)
                observer.sample(100, None)
            self.assertEqual(len(observer.samples), 3)
            self.assertEqual([s['sample'] for s in observer.samples],
                             ['early', 'later', 'later'])
            snapshot = q.c.load(output / observer.samples[-1]['path'])
            self.assertEqual(snapshot['root_link'], str(root))
            self.assertEqual(snapshot['namespaces']['mnt'], 'mnt:[123]')
            self.assertEqual(len(snapshot['mapped_files']), 2)
            self.assertEqual(snapshot['fds'][0]['fd'], 3)
            self.assertIn('actual-root', snapshot['mountinfo'])

    def test_subtree_uses_only_own_child_task_children(self):
        with tempfile.TemporaryDirectory() as tmp:
            observer = q.Observer(Path(tmp))
            main = observer.main_pid
            reads = []
            def text(path, *args, **kwargs):
                reads.append(str(path))
                if str(path) == '/proc/self/task/%d/children' % main:
                    return '111'
                if str(path) == '/proc/111/task/111/children':
                    return '222'
                if str(path) == '/proc/222/task/222/children':
                    raise FileNotFoundError()
                self.fail('out-of-subtree read: ' + str(path))
            def listing(path):
                if str(path) == '/proc/111/task':
                    return iter([path / '111'])
                if str(path) == '/proc/222/task':
                    return iter([path / '222'])
                self.fail('host process census: ' + str(path))
            with mock.patch.object(Path, 'read_text', text), \
                 mock.patch.object(Path, 'iterdir', listing):
                self.assertEqual(observer.subtree(), {111: main, 222: 111})
            self.assertEqual(len(reads), 3)


class CoordinatorTests(unittest.TestCase):
    """All controller/resource/observer launches are mocks, on tiny files."""
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.base = Path(self.tmp.name)
        self.here, self.qual = self.base / 'here', self.base / 'qual'
        self.here.mkdir()
        self.qual.mkdir()
        for name in ('rows', 'traces', 'controls'):
            (self.qual / name).mkdir()
        self.stack = ExitStack()
        self.addCleanup(self.stack.close)
        self.stack.enter_context(mock.patch.object(q, 'HERE', self.here))
        self.stack.enter_context(mock.patch.object(q, 'QUAL', self.qual))
        self.seal = {'qualify_runtime.py': 'f' * 64}
        q.c.put(self.here / 'prequalification-seal.json', self.seal)
        q.c.put(self.qual / 'manifest.json', {})
        q.c.put(self.qual / 'controls/native-root-layout.json', {})
        q.c.put(self.qual / 'controls/admission-policy.json', {})
        slots = []
        for index in range(15):
            slots.append(dict(slot_id='slot-%03d' % index,
                              role='reference' if index == 0 else 'candidate',
                              method='ref' if index == 0 else 'arm-%d' % index,
                              state='fixed', identities={'inputs': 'a' * 64}))
        self.slots = slots
        self.frozen = dict(manifest=dict(slots=slots, candidate_revision='c' * 40,
                                        reference_revision='d' * 40),
                           launch={}, files={})
        for slot in slots:
            name = slot['slot_id']
            self.frozen['launch'][name] = dict(command=dict(argv=[
                '/usr/bin/strace', *q.TRACE, '-o',
                str(self.qual / 'traces' / (name + '.trace')), '--',
                '/bin/bash', str(self.qual / 'drivers/run.sh'), slot['role']]))
        plan = dict(epoch=str(self.qual), hard_seconds=14400, timing_credit=0,
                    native_timeout_seconds=600, validator_timeout_seconds=600,
                    slots=[s['slot_id'] for s in slots], trace_options=list(q.TRACE),
                    manifest_sha256=q.c.sha(self.qual / 'manifest.json'))
        q.c.put(self.here / 'qualification-plan.json', plan)
        self.patch(q, 'verify_seal', return_value=self.seal)
        self.environment = self.patch(q, 'verify_environment')
        self.verify_frozen = self.patch(q.c, 'verify_frozen', return_value=self.frozen)
        self.patch(q.c, 'audit_row_inventory')
        self.wait = self.patch(q.admission, 'wait')
        self.patch(q.c, 'read_row', side_effect=lambda root, name, frozen:
                   q.c.load(q.c.row_paths(root, name + '.json')))
        self.patch(q.c, 'normalized', side_effect=lambda root, frozen, raw:
                   dict(slot_id=raw['slot_id'], semantic_verified=True))
        self.archive = self.patch(q.c, 'archive_row', side_effect=self.archive_row)
        self.launch = self.patch(q.c, 'run_slot', side_effect=self.run_slot)
        class FakeObserver:
            def __init__(self, directory):
                self.directory = directory
            def start(self):
                pass
            def join(self):
                ram = os.stat('/dev/shm').st_dev
                record = dict(root_device=ram, exe_device=ram, maps='', fds=[],
                              pseudo_devices={}, hol=True, pid=100)
                q.c.put(self.directory / 'snapshot.json', record)
                receipt = dict(joined=True, error=None, hol_pids=[100], samples=[
                    dict(path='snapshot.json', sha256=q.c.sha(
                        self.directory / 'snapshot.json'))])
                q.c.put(self.directory / 'observer.json', receipt)
                return receipt
        self.patch(q, 'Observer', FakeObserver)

    def patch(self, target, name, *args, **kwargs):
        return self.stack.enter_context(
            mock.patch.object(target, name, *args, **kwargs))

    def run_slot(self, root, frozen, slot, deadline):
        self.assertEqual(root, self.qual)
        self.assertEqual(deadline, q.c.load(
            self.here / 'qualification-execution.json')['deadline_ns'])
        name = slot['slot_id']
        q.c.put(q.c.row_paths(root, name + '.started'), {})
        raw = dict(slot_id=name, status='complete',
                   validator_process=dict(finished_ns=q.time.monotonic_ns()))
        q.c.put(q.c.row_paths(root, name + '.json'), raw)
        q.c.put(q.c.row_paths(root, name + '.done'), dict(
            sha256=q.c.sha(q.c.row_paths(root, name + '.json'))))
        (root / 'traces' / (name + '.trace')).write_text(closed_trace())
        return raw

    def archive_row(self, root, raw):
        directory = root / 'qualification' / raw['slot_id']
        self.assertTrue(q.c.load(directory / 'observer.json')['joined'])
        # Invalid diagnostics are archived too, but only AFTER a durable audit.
        self.assertIn('pass_all', q.c.load(
            directory / 'trace-audit.json')['audit'])
        self.assertTrue(q.c.row_paths(root, raw['slot_id'] + '.json').is_file())

    def test_fixed_15_pass_and_resume_never_launches_again(self):
        code, result = q.run()
        self.assertEqual((code, result['status']), (0, 'PASS'), result)
        self.assertEqual(result['cases'], 15)
        self.assertEqual(result['timing_credit'], 0)
        self.assertEqual(self.launch.call_count, 15)
        self.assertEqual(self.archive.call_count, 15)
        journal = (self.here / 'qualification-execution.json').read_bytes()
        self.launch.reset_mock()
        self.wait.reset_mock()
        code, resumed = q.run()
        self.assertEqual((code, resumed), (0, result))
        self.launch.assert_not_called()
        self.wait.assert_not_called()
        self.assertEqual(journal, (
            self.here / 'qualification-execution.json').read_bytes())
        self.assertEqual(self.verify_frozen.call_count, 2)  # once per invocation
        self.assertFalse((self.qual / 'execution.json').exists())
        self.assertFalse((self.qual / 'complete.json').exists())
        self.assertFalse((self.base / 'final').exists())

    def test_pause_preserves_pending_plan_and_original_deadline(self):
        self.wait.side_effect = q.admission.Paused('synthetic pressure')
        code, result = q.run()
        self.assertEqual(code, 3, result)
        self.launch.assert_not_called()
        self.assertFalse((self.qual / 'qualification').exists())
        self.assertFalse((self.here / 'qualification-stop.json').exists())
        journal = (self.here / 'qualification-execution.json').read_bytes()
        self.wait.side_effect = None
        code, result = q.run()
        self.assertEqual(code, 0, result)
        self.assertEqual(journal, (
            self.here / 'qualification-execution.json').read_bytes())

    def test_interrupted_start_never_retried(self):
        # An original deadline exists but the first native attempt was interrupted.
        self.wait.side_effect = q.admission.Paused('pause to make journal')
        self.assertEqual(q.run()[0], 3)
        self.wait.side_effect = None
        q.c.put(self.qual / 'rows/slot-000.started', {})
        code, result = q.run()
        self.assertEqual(code, 2, result)
        self.launch.assert_not_called()
        self.assertTrue((self.here / 'qualification-stop.json').exists())
        self.assertTrue((self.qual / 'qualification/slot-000/failure.json').exists())
        self.assertEqual(q.run()[0], 2)
        self.launch.assert_not_called()

    def test_semantic_failure_stops_not_performance_and_retains_diagnostics(self):
        original = self.run_slot
        def invalid(*args):
            raw = original(*args)
            raw['status'] = 'invalid'
            q.c.put(self.qual / 'rows/slot-000.json', raw, replace=True)
            return raw
        self.launch.side_effect = invalid
        code, result = q.run()
        self.assertEqual(code, 2, result)
        self.assertEqual(result['kind'], 'qualification-not-performance')
        self.assertEqual(self.launch.call_count, 1)
        self.archive.assert_called_once()
        self.assertTrue((self.qual /
                         'qualification/slot-000/trace-audit.json').exists())
        self.assertTrue((self.qual / 'rows/slot-000.json').exists())
        self.assertEqual(q.run()[0], 2)
        self.assertEqual(self.launch.call_count, 1)

    def test_failed_closure_stops_and_archives_only_after_audit_and_join(self):
        original = self.run_slot
        def escape(*args):
            raw = original(*args)
            trace = self.qual / 'traces/slot-000.trace'
            with trace.open('a') as stream:
                stream.write(line(100, '12.000000', 'chroot("/host") = 0'))
            return raw
        self.launch.side_effect = escape
        code, result = q.run()
        self.assertEqual(code, 2, result)
        self.assertEqual(self.launch.call_count, 1)
        self.archive.assert_called_once()
        audit = q.c.load(self.qual /
                        'qualification/slot-000/trace-audit.json')
        self.assertFalse(audit['audit']['pass_all'])
        self.assertTrue((self.qual / 'rows/slot-000.json').is_file())
        self.assertTrue((self.here / 'qualification-stop.json').is_file())

    def test_hole_is_found_before_any_new_native(self):
        q.c.put(self.qual / 'rows/slot-001.started', {})
        code, result = q.run()
        self.assertEqual(code, 2, result)
        self.launch.assert_not_called()
        self.assertTrue((self.here / 'qualification-stop.json').exists())

    def test_busy_coordinator_does_not_poison_current_owner(self):
        with mock.patch.object(q.fcntl, 'flock', side_effect=BlockingIOError()):
            code, result = q.run()
        self.assertEqual((code, result['status']), (2, 'QUALIFICATION_BUSY'))
        self.launch.assert_not_called()
        self.assertFalse((self.here / 'qualification-stop.json').exists())
        self.assertFalse((self.here / 'qualification-execution.json').exists())

    def test_trace_tamper_on_resume_is_terminal_no_new_native(self):
        self.assertEqual(q.run()[0], 0)
        trace = self.qual / 'traces/slot-000.trace'
        trace.write_text(trace.read_text() + line(100, '12.000000',
                                                'chroot("/host") = 0'))
        self.launch.reset_mock()
        self.assertEqual(q.run()[0], 2)
        self.launch.assert_not_called()
        self.assertTrue((self.here / 'qualification-stop.json').exists())


class SealTests(unittest.TestCase):
    def test_flat_current_here_seal_and_drift(self):
        with tempfile.TemporaryDirectory() as tmp:
            here = Path(tmp)
            runner = Path(q.__file__)
            (here / 'qualify_runtime.py').write_bytes(runner.read_bytes())
            for name in ('native_root.py', 'admission.py'):
                (here / name).write_text('# synthetic sealed source\n')
            seal = {p.name: q.c.sha(p) for p in here.iterdir()}
            q.c.put(here / 'prequalification-seal.json', seal)
            with ExitStack() as stack:
                stack.enter_context(mock.patch.object(q, 'HERE', here))
                stack.enter_context(mock.patch.object(
                    q.native_root, '__file__', str(here / 'native_root.py')))
                stack.enter_context(mock.patch.object(
                    q.admission, '__file__', str(here / 'admission.py')))
                self.assertEqual(q.verify_seal(), seal)
                (here / 'native_root.py').write_text('# drift\n')
                with self.assertRaisesRegex(ValueError, 'prequalification drift'):
                    q.verify_seal()

    def test_nonflat_seal_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            here = Path(tmp)
            q.c.put(here / 'prequalification-seal.json', {'../source': 'a' * 64})
            with mock.patch.object(q, 'HERE', here):
                with self.assertRaisesRegex(ValueError, 'flat filenames'):
                    q.verify_seal()


if __name__ == '__main__':
    unittest.main()
