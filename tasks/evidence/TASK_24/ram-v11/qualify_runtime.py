#!/usr/bin/env python3
"""Fixed semantic/consumed-filesystem qualification; never a timing epoch.

Public, native-free audit APIs: parse_trace(lines), audit_trace(text/lines or
reopenable line factory), audit_maps(text, ram_device), audit_fd(...).
run() uses only controller.run_slot and controller.archive_row. All journals
are qualification-specific; a start without complete, reproducible evidence is
terminal, not a request to repeat an observation. Run this file with no args.
"""
import ast
from collections import Counter
from decimal import Decimal
import fcntl
import io
import json
import os
from pathlib import Path
import re
import stat
import sys
import threading
import time

HERE = Path(__file__).resolve().parent
DRIVER = HERE.parent / 'storage-v2/driver'
sys.path.insert(0, str(DRIVER))
sys.path.insert(0, str(HERE))
import controller as c
import resources
import retained
import admission
import native_root

QUAL = Path('/dev/shm/.agent-files/task24-qualification-ram-v11')
TRACE = ('-f', '-qq', '-ttt', '-T', '-yy', '-s', '192', '-e',
         'trace=%file,%desc,%network,%process,mmap,mprotect,mount,umount2,'
         'unshare,setns,pivot_root,chroot')
NAMESPACE = {'mount', 'umount2', 'unshare', 'setns', 'pivot_root', 'chroot'}
FORK = {'clone', 'clone3', 'fork', 'vfork'}
FILE_CALLS = {
    'open', 'openat', 'openat2', 'creat', 'stat', 'stat64', 'lstat', 'lstat64',
    'newfstatat', 'fstatat64', 'statx', 'access', 'faccessat', 'faccessat2',
    'readlink', 'readlinkat', 'execve', 'execveat', 'chdir', 'fchdir',
    'mkdir', 'mkdirat',
    'rmdir', 'unlink', 'unlinkat', 'rename', 'renameat', 'renameat2', 'link',
    'linkat', 'symlink', 'symlinkat', 'chmod', 'fchmodat', 'fchmodat2',
    'chown', 'lchown', 'fchownat', 'truncate', 'utime', 'utimes', 'futimesat',
    'utimensat', 'statfs', 'statfs64',
    'mknod', 'mknodat', 'getxattr', 'lgetxattr', 'listxattr', 'llistxattr',
    'setxattr', 'lsetxattr', 'removexattr', 'lremovexattr', 'name_to_handle_at',
    'open_by_handle_at', 'inotify_add_watch', 'fanotify_mark',
} | NAMESPACE
LINE = re.compile(r'^(?:\[pid\s+(\d+)\]|(\d+))\s+(\d+\.\d+)\s+(.*)$')
QUOTED = re.compile(r'"(?:[^"\\]|\\.)*"')
PROC_ESCAPE = re.compile(
    r'/proc/(?:self|thread-self|[0-9]+)(?:/task/[0-9]+)?/'
    r'(?:root|cwd|fd|map_files)(?:/|$)')
MAGIC_COMPONENTS = {'root', 'cwd', 'fd', 'map_files'}
AT_PATHS = {name: ((1, 0),) for name in (
    'openat', 'openat2', 'newfstatat', 'fstatat64', 'statx', 'faccessat',
    'faccessat2', 'readlinkat', 'execveat', 'mkdirat', 'unlinkat', 'fchmodat',
    'fchmodat2', 'fchownat', 'futimesat', 'utimensat', 'mknodat',
    'name_to_handle_at')}
AT_PATHS.update({name: ((1, 0), (3, 2)) for name in
                ('renameat', 'renameat2', 'linkat')})
AT_PATHS.update(symlinkat=((0, None), (2, 1)), fanotify_mark=((4, 3),))
NETWORK_IO = {'sendto', 'sendmsg', 'sendmmsg',
              'recvfrom', 'recvmsg', 'recvmmsg'}


def quoted(text):
    # strace uses C escapes, including octal; literal_eval handles these without
    # executing expressions. Keep truncated strings visible in the inventory.
    return [ast.literal_eval(m.group()) for m in QUOTED.finditer(text)]


def parse_trace(lines):
    """Yield reconstructed calls with PID and exact epoch timestamp strings.

    Pending calls are paired per PID (not adjacent lines). Incomplete and
    malformed entries remain explicit; the auditor fails closed on them.
    """
    pending = {}
    for number, line in enumerate(lines, 1):
        line = line.rstrip('\n')
        match = LINE.match(line)
        if not match:
            if line.strip():
                yield dict(parse_error='missing PID/ttt', line=number)
            continue
        pid = int(match[1] or match[2])
        timestamp, body = match[3], match[4]
        if body.startswith(('+++', '---')):
            continue
        resumed = re.match(r'^<\.\.\. (\w+) resumed>(.*)$', body)
        if resumed:
            previous = pending.pop(pid, None)
            if previous is None or previous['name'] != resumed[1]:
                yield dict(pid=pid, timestamp=timestamp,
                           parse_error='unmatched resumed call', line=number)
                continue
            body = previous['body'] + resumed[2]
            start = previous['timestamp']
        else:
            start = timestamp
        if body.endswith('<unfinished ...>'):
            name = re.match(r'^(\w+)\(', body)
            if name is None or pid in pending:
                yield dict(pid=pid, timestamp=start,
                           parse_error='invalid unfinished call', line=number)
                continue
            pending[pid] = dict(pid=pid, name=name[1], timestamp=start,
                                body=body[:-len('<unfinished ...>')])
            continue
        call = re.match(r'^(\w+)\((.*)\)\s+=\s+(.*)$', body)
        if call is None:
            yield dict(pid=pid, timestamp=start, parse_error='unparsed call',
                       line=number)
            continue
        value = re.match(r'^(-?0x[0-9a-fA-F]+|-?\d+)(?:\s|<|$)', call[3])
        result = int(value[1], 0) if value and 'x' in value[1] else (
            int(value[1]) if value else None)
        yield dict(pid=pid, timestamp=start, finished=timestamp,
                   name=call[1], args=call[2], result=call[3],
                   success=None if result is None else result >= 0,
                   value=result, incomplete=False)
    for item in pending.values():
        yield dict(pid=item['pid'], timestamp=item['timestamp'],
                   name=item['name'], args=item['body'].split('(', 1)[1],
                   incomplete=True, success=None, result=None, value=None)


def _arguments(args):
    # Split only top-level operands, never commas inside buffers, argv, socket
    # addresses, flags structures or -yy annotations.
    masked = QUOTED.sub(lambda m: ' ' * len(m.group()), args)
    depth, start, parts = 0, 0, []
    for index, char in enumerate(masked):
        if char in '([{<':
            depth += 1
        elif char in ')]}>' and depth:
            depth -= 1
        elif char == ',' and not depth:
            parts.append(args[start:index].strip())
            start = index + 1
    parts.append(args[start:].strip())
    return parts


def _annotations(args):
    return re.findall(r'<(/[^<>]*)>', QUOTED.sub('', args))


def _path_routes(name, args):
    # Never interpret exec argv or read/write/network buffers as path operands.
    # Resolve each *_at pathname against ITS dirfd, not a separate inventory
    # entry (nor an annotation belonging to another operand).
    parts = _arguments(args)
    issue = None
    if name in AT_PATHS:
        operands = []
        for path_index, fd_index in AT_PATHS[name]:
            if path_index < len(parts):
                operands.extend((p, fd_index)
                                for p in quoted(parts[path_index])[:1])
    else:
        paths = quoted(args) if name in FILE_CALLS else []
        if name == 'execve':
            paths = paths[:1]
        operands = [(p, None) for p in paths]
    paths = []
    for path, fd_index in operands:
        paths.append(path)
        if path.startswith('/'):
            continue
        base = []
        if fd_index is not None and fd_index < len(parts):
            base = _annotations(parts[fd_index])
        if base:
            # Do not normalize away a magic link before checking traversal.
            paths.append(os.path.join(base[0], path))
        elif (fd_index is not None and
              (fd_index >= len(parts) or parts[fd_index] != 'AT_FDCWD')):
            issue = 'unresolved relative dirfd'
        elif MAGIC_COMPONENTS.intersection(path.split('/')):
            # Cwd is deliberately unknown, not silently assumed outside proc.
            # Even root/../x traverses root before '..' is interpreted.
            issue = 'ambiguous relative proc route'
    paths.extend(_annotations(args))
    if name in ('chdir', 'fchdir'):
        target = (quoted(parts[0]) if name == 'chdir'
                  else _annotations(parts[0]))
        if (not target or not target[0].startswith('/') or
                os.path.normpath(target[0]).replace('//', '/') == '/proc' or
                os.path.normpath(target[0]).replace('//', '/').startswith(
                    '/proc/')):
            # Reject these cwd changes rather than implement racy per-thread
            # CLONE_FS/fork cwd tracking. Safe absolute cwd changes remain OK.
            issue = 'unsafe or unresolved cwd change'
    return paths, issue


def _proc_escape(path):
    if not path.startswith('/'):
        return False
    components = []
    for component in path.split('/'):
        if component in ('', '.'):
            continue
        if component == '..':
            if components:
                components.pop()
        else:
            components.append(component)
        # Check every traversed prefix: root/../x is still a magic-link route,
        # even though normpath of the whole string would erase that evidence.
        if PROC_ESCAPE.search('/' + '/'.join(components)):
            return True
    return False


def _service_operation(name, args):
    # Payload strings can contain AF_INET, sockaddr or msg_name spellings.
    # Only decoded address operands/metadata outside quoted buffers count.
    clean = QUOTED.sub('""', args)
    parts = _arguments(clean)
    if name in ('connect', 'bind', 'listen', 'accept', 'accept4'):
        return True
    if name in ('socket', 'socketpair'):
        return parts[0] not in ('AF_UNIX', 'AF_LOCAL')
    if name not in NETWORK_IO:
        return False
    if re.search(r'\bAF_INET6?\b|<(?:TCP|UDP|SCTP)[^>]*>', clean):
        return True
    if name in ('sendto', 'recvfrom'):
        return len(parts) <= 4 or parts[4] != 'NULL'
    names = re.findall(r'\bmsg_name\s*=\s*([^,\s}]+)', clean)
    # Undecoded message headers cannot establish anonymous socketpair IPC.
    return not names or any(value != 'NULL' for value in names)


def _newns(args):
    if 'CLONE_NEWNS' in args:
        return True
    return any(int(x, 0) & 0x20000 for x in
               re.findall(r'flags=(0x[0-9a-fA-F]+|\d+)', args))


def audit_trace(source):
    """Pure two-pass audit. A factory permits streaming very large traces.

    Closure begins at successful native /bin/hol exec, not the bash/bwrap
    bootstrap. No syscall latency is interpreted as a filesystem cost cause.
    Inventories include failures, without treating -1 or '?' as success.
    """
    if isinstance(source, str):
        reopen = lambda: io.StringIO(source)
    elif callable(source):
        reopen = source
    else:
        lines = tuple(source)
        reopen = lambda: iter(lines)

    def events():
        stream = reopen()
        try:
            yield from parse_trace(stream)
        finally:
            if hasattr(stream, 'close'):
                stream.close()

    natives, edges, errors = [], [], []
    for event in events():
        if 'parse_error' in event:
            errors.append(event)
            continue
        if event['success'] and event['name'] in ('execve', 'execveat'):
            paths = quoted(event['args'])
            if paths and paths[0].endswith('/bin/hol'):
                natives.append((event['timestamp'], event['pid']))
        if event['success'] and event['name'] in FORK and event['value'] > 0:
            edges.append((event['pid'], event['value'], event['timestamp']))
    if not natives:
        return dict(pass_all=False, errors=errors + ['missing native exec'],
                    native_pids=[], descendants=[], calls={}, execve=[],
                    files=[], first_native_timestamp=None, edges=[])
    first = min(Decimal(t) for t, _ in natives)
    descendants = {pid for _, pid in natives}
    changed = True
    while changed:
        changed = False
        for parent, child, timestamp in edges:
            if Decimal(timestamp) >= first and parent in descendants:
                if child not in descendants:
                    descendants.add(child)
                    changed = True
    calls, inventory, executions = Counter(), Counter(), []
    for event in events():
        if 'parse_error' in event:
            continue  # Already retained by the graph pass, including bootstrap.
        if (event['pid'] not in descendants or
                Decimal(event['timestamp']) < first):
            continue
        name, args = event['name'], event['args']
        calls[name] += 1
        paths, path_issue = _path_routes(name, args)
        proc_escape = any(_proc_escape(p) for p in paths)
        service = _service_operation(name, args)
        critical = (name in NAMESPACE | FORK or path_issue or
                    proc_escape or service)
        if critical and (event['incomplete'] or event['success'] is None):
            errors.append(dict(error='unresolved critical call', **event))
        if name in NAMESPACE and event['success']:
            errors.append(dict(error='post-root namespace mutation', **event))
        if name in FORK and _newns(args):
            errors.append(dict(error='CLONE_NEWNS', **event))
        if service and event['success']:
            errors.append(dict(error='external service operation', **event))
        if path_issue and event['success']:
            errors.append(dict(error=path_issue, **event))
        if event['success'] and proc_escape:
            errors.append(dict(error='proc magic-link escape', **event))
        if name in ('execve', 'execveat') and event['success']:
            executions.append(dict(
                pid=event['pid'], timestamp=event['timestamp'],
                path=quoted(args)[0]))
        # Retain path operands, resolved *_at routes and descriptor annotations;
        # exec argv and payload buffers are not inferred opens.
        if name in FILE_CALLS or any(p.startswith('/') for p in paths):
            for path in paths:
                inventory[(event['pid'], name, path, event['success'])] += 1
    files = [dict(pid=pid, syscall=name, path=path, success=ok, count=count)
             for (pid, name, path, ok), count in sorted(
                 inventory.items(), key=lambda item: repr(item[0]))]
    return dict(pass_all=not errors, errors=errors,
                native_pids=sorted({p for _, p in natives}),
                descendants=sorted(descendants),
                calls=dict(sorted(calls.items())),
                execve=executions, files=files,
                first_native_timestamp=str(first),
                edges=[dict(parent=p, child=q, timestamp=t) for p, q, t in edges
                       if p in descendants and Decimal(t) >= first])


def audit_maps(text, ram_device):
    """Return ordinary mapped files; reject non-RAM backing (not residency)."""
    files = []
    for line in text.splitlines():
        fields = line.split(None, 5)
        c.require(len(fields) >= 5, 'malformed maps entry')
        inode = int(fields[4])
        if len(fields) < 6 or inode == 0:
            continue
        path = fields[5]
        if (not path.startswith('/') or path.startswith('/memfd:') or
                path == '/dev/zero' or path.startswith('/dev/zero ')):
            continue
        major, minor = (int(x, 16) for x in fields[3].split(':'))
        c.require((major, minor) == (os.major(ram_device), os.minor(ram_device)),
                  'non-RAM mapped file: ' + path)
        files.append(dict(path=path, device=fields[3], inode=inode,
                          address=fields[0], permissions=fields[1]))
    return files


def audit_fd(number, mode, device, target, ram_device, pseudo_devices):
    """Check FD>=3 regular/directory backing; allow IPC and actual pseudofs."""
    if number < 3 or not (stat.S_ISREG(mode) or stat.S_ISDIR(mode)):
        return
    if device == ram_device:
        return
    allowed = any((target == prefix or target.startswith(prefix + '/')) and
                  device == dev for prefix, dev in pseudo_devices.items())
    c.require(allowed, 'non-RAM descriptor backing: ' + target)


def collect_fds(paths, ram_device, pseudo_devices):
    """Audit descriptors covered by the declared FD policy."""
    fds = []
    for fdpath in paths:
        number = int(fdpath.name)
        if number < 3:
            continue
        try:
            target = os.readlink(fdpath)
            info = fdpath.stat()
        except (FileNotFoundError, ProcessLookupError):
            continue
        audit_fd(number, info.st_mode, info.st_dev, target,
                 ram_device, pseudo_devices)
        fds.append(dict(fd=number, target=target, mode=info.st_mode,
                        device=info.st_dev, inode=info.st_ino))
    return fds


def publish(path, value):
    """Immutable/reproducible receipt, never erase a previous error."""
    if path.exists():
        c.require(c.load(path) == value, 'receipt drift: ' + str(path))
    else:
        c.put(path, value)
    return value


class Observer:
    """Only this runner's process subtree, never a host process census."""
    def __init__(self, directory, interval=0.05):
        self.directory = directory
        self.interval = interval
        self.main_pid = os.getpid()
        self.ram_device = os.stat('/dev/shm').st_dev
        self.stop = threading.Event()
        self.thread = threading.Thread(target=self._watch, daemon=True)
        self.native = set()
        self.hol = set()
        self.samples = []
        self.previous = {}
        self.error = None

    def subtree(self):
        parents = {}
        queue = [self.main_pid]
        while queue:
            pid = queue.pop()
            if pid == self.main_pid:
                tasks = [Path('/proc/self/task') / str(self.main_pid)]
            else:
                try:
                    tasks = list((Path('/proc') / str(pid) / 'task').iterdir())
                except (FileNotFoundError, ProcessLookupError):
                    continue
            for task in tasks:
                try:
                    children = (task / 'children').read_text().split()
                except (FileNotFoundError, ProcessLookupError):
                    continue
                for child in map(int, children):
                    if child not in parents and child != self.main_pid:
                        parents[child] = pid
                        queue.append(child)
        return parents

    def sample(self, pid, parent):
        proc = Path('/proc') / str(pid)
        # PID start ticks disambiguate reuse. Read again before publication.
        identity = (proc / 'stat').read_text().rsplit(')', 1)[1].split()[19]
        key = (pid, identity)
        exe = os.readlink(proc / 'exe')
        is_hol = Path(exe).name == 'hol'
        if not is_hol and parent not in self.native and key not in self.native:
            return
        root = (proc / 'root').stat()
        c.require(root.st_dev == self.ram_device, 'native root is not RAM')
        exestat = (proc / 'exe').stat()
        c.require(exestat.st_dev == self.ram_device, 'native ELF is not RAM')
        if is_hol:
            with (proc / 'exe').open('rb') as stream:
                c.require(stream.read(4) == b'\x7fELF', 'hol is not native ELF')
        maps = (proc / 'maps').read_text()
        mapped = audit_maps(maps, self.ram_device)
        pseudo = {p: (proc / 'root' / p[1:]).stat().st_dev
                  for p in ('/proc', '/sys', '/dev')}
        fds = collect_fds((proc / 'fd').iterdir(), self.ram_device, pseudo)
        record = dict(pid=pid, start_ticks=identity, exe=exe,
                      exe_device=exestat.st_dev, exe_inode=exestat.st_ino,
                      root_link=os.readlink(proc / 'root'),
                      root_device=root.st_dev, root_inode=root.st_ino,
                      namespaces={n: os.readlink(proc / 'ns' / n)
                                  for n in ('mnt', 'pid', 'user')},
                      mountinfo=(proc / 'mountinfo').read_text(), maps=maps,
                      mapped_files=mapped,
                      fds=sorted(fds, key=lambda x: x['fd']),
                      pseudo_devices=pseudo, hol=is_hol)
        c.require(identity == (proc / 'stat').read_text().rsplit(
            ')', 1)[1].split()[19], 'PID reused while sampling')
        self.native.add(key)
        if is_hol:
            self.hol.add(key)
        # Save early + later even if the map is unchanged, then any backing
        # inventory change (including dlopen). Do not write every heap change.
        # FD backing is checked on EVERY poll. Transient pipes/FD numbers must
        # not cause megabytes of unchanged heap maps to be archived each poll.
        fingerprint = c.digest(c.encode(sorted({
            (x['path'], x['device'], x['inode']) for x in mapped})))
        previous = self.previous.get(key)
        count = previous[1] if previous else 0
        if previous and previous[0] == fingerprint and count >= 2:
            return
        record['sample'] = 'early' if count == 0 else 'later'
        record['monotonic_ns'] = time.monotonic_ns()
        name = 'snapshot-%06d.json' % len(self.samples)
        c.put(self.directory / name, record)
        self.samples.append(dict(path=name, sha256=c.sha(self.directory / name),
                                 pid=pid, start_ticks=identity, hol=is_hol,
                                 sample=record['sample']))
        self.previous[key] = (fingerprint, count + 1)

    def _watch(self):
        try:
            while not self.stop.is_set():
                parents = self.subtree()
                # Walk parents before children; proc task ordering is arbitrary.
                pending = list(parents)
                visited = set()
                def visit(pid):
                    if pid in visited:
                        return
                    visited.add(pid)
                    parent = parents[pid]
                    if parent in parents:
                        visit(parent)
                    parent_key = next((k for k in self.native if k[0] == parent),
                                      None)
                    try:
                        self.sample(pid, parent_key)
                    except (FileNotFoundError, ProcessLookupError):
                        pass  # Benign race: process/FD already gone.
                for pid in pending:
                    visit(pid)
                self.stop.wait(self.interval)
        except BaseException as error:
            self.error = type(error).__name__ + ': ' + str(error)
            c.put(self.directory / 'observer-failure.json',
                  dict(error=self.error))

    def start(self):
        self.thread.start()

    def join(self):
        self.stop.set()
        self.thread.join()
        receipt = dict(joined=True, error=self.error, samples=self.samples,
                       hol_pids=sorted({pid for pid, _ in self.hol}))
        c.put(self.directory / 'observer.json', receipt)
        # Validation is deferred until after trace audit, retaining diagnostics
        # even when this observer failed or missed a too-short native process.
        return receipt


def verify_seal():
    seal = c.load(HERE / 'prequalification-seal.json')
    c.require(isinstance(seal, dict) and seal, 'empty prequalification seal')
    for name, identity in seal.items():
        c.require(Path(name).name == name and name not in ('.', '..'),
                  'seal must have flat filenames')
        c.require(c.sha(HERE / name) == identity,
                  'prequalification drift: ' + name)
    for module in (native_root, admission):
        path = Path(module.__file__).resolve()
        c.require(path.parent == HERE and path.name in seal,
                  'qualification must import sealed current HERE: ' + path.name)
    c.require(seal.get('qualify_runtime.py') == c.sha(Path(__file__)),
              'qualification runner not sealed')
    return seal


def verify_environment(plan, layout):
    verify_seal()
    c.require(c.sha(HERE / 'qualification-plan.json') == plan['_sha256'],
              'qualification plan drift')
    c.require(c.sha(QUAL / 'manifest.json') == plan['manifest_sha256'],
              'qualification manifest drift')
    c.require(c.sha(Path('/usr/bin/strace')) == plan['strace_sha256'],
              'strace drift')
    c.require(c.sha(QUAL / 'controls/native-root-layout.json') ==
              plan['native_root_layout_sha256'], 'native layout drift')
    c.require(QUAL.stat().st_dev == os.stat('/dev/shm').st_dev,
              'qualification epoch is not on RAM device')
    observation = resources.observe(QUAL)
    c.require(resources.identity(observation) ==
              c.load(QUAL / 'controls/resource-identity.json'),
              'effective resource identity drift')
    native_root.verify(QUAL, layout)


def fixed_slots(plan, frozen):
    c.require(plan['epoch'] == str(QUAL) and plan['hard_seconds'] == 14400 and
              plan['timing_credit'] == 0 and plan['native_timeout_seconds'] == 600
              and plan['validator_timeout_seconds'] == 600 and
              plan['trace_options'] == list(TRACE), 'wrong fixed qualification')
    chosen, seen = [], set()
    for slot in frozen['manifest']['slots']:
        arm = (slot['role'], slot['method'], slot['state'])
        if arm not in seen:
            chosen.append(slot)
            seen.add(arm)
    c.require(len(chosen) == 15 and
              sum(s['role'] == 'reference' for s in chosen) == 1 and
              [s['slot_id'] for s in chosen] == plan['slots'],
              'fixed first-physical-arm schedule drift')
    for slot in chosen:
        name = slot['slot_id']
        expected = ['/usr/bin/strace', *TRACE, '-o',
                    str(QUAL / 'traces' / (name + '.trace')), '--',
                    '/bin/bash', str(QUAL / 'drivers/run.sh'), slot['role']]
        c.require(frozen['launch'][name]['command']['argv'] == expected,
                  'qualification command drift: ' + name)
    return chosen


def trace_receipt(directory, name):
    trace = QUAL / 'traces' / (name + '.trace')
    audit = audit_trace(lambda: trace.open(encoding='utf-8'))
    value = dict(trace_sha256=c.sha(trace), audit=audit)
    publish(directory / 'trace-audit.json', value)
    c.require(audit['pass_all'], 'filesystem trace closure failed: ' + name)
    return value


def completed_case(directory, slot, frozen, audited_trace=None):
    """Also used on resume: no native or validator is launched here."""
    name = slot['slot_id']
    raw = c.read_row(QUAL, name, frozen)
    c.require(raw['status'] == 'complete', 'invalid semantic row; never retry')
    semantic = c.normalized(QUAL, frozen, raw)
    publish(directory / 'semantic.json', semantic)
    observer = c.load(directory / 'observer.json')
    c.require(observer['joined'] and not observer['error'] and
              observer['hol_pids'],
              'missing/failed observer; never retry')
    hol_pids = set()
    for sample in observer['samples']:
        path = directory / sample['path']
        c.require(path.parent == directory and c.sha(path) == sample['sha256'],
                  'observer snapshot drift')
        record = c.load(path)
        ram = os.stat('/dev/shm').st_dev
        c.require(record['root_device'] == record['exe_device'] == ram,
                  'non-RAM snapshot root/ELF')
        audit_maps(record['maps'], ram)
        for fd in record['fds']:
            audit_fd(fd['fd'], fd['mode'], fd['device'], fd['target'],
                     ram, record['pseudo_devices'])
        if record['hol']:
            hol_pids.add(record['pid'])
    receipt = (trace_receipt(directory, name) if audited_trace is None
               else audited_trace)
    # A forked helper can still expose the parent's hol ELF briefly before
    # execve(sh/minisat). It is a valid observed descendant, not a second hol
    # exec. Require a sampled actual hol exec and account for every observed PID.
    c.require(hol_pids & set(receipt['audit']['native_pids']) and
              hol_pids <= set(receipt['audit']['descendants']),
              'observer/trace native PID mismatch')
    result = dict(slot_id=name, semantic_verified=True, filesystem_verified=True,
                  raw_sha256=c.sha(c.row_paths(QUAL, name + '.json')),
                  done_sha256=c.sha(c.row_paths(QUAL, name + '.done')),
                  semantic_sha256=c.sha(directory / 'semantic.json'),
                  observer_sha256=c.sha(directory / 'observer.json'),
                  trace_audit_sha256=c.sha(directory / 'trace-audit.json'))
    publish(directory / 'case.json', result)
    return result, receipt['audit']


def fail(error, name=None):
    value = dict(status='FAIL', kind='qualification-not-performance',
                 slot_id=name, error=type(error).__name__ + ': ' + str(error),
                 timing_credit=0, retry_allowed=False)
    if name is not None:
        directory = QUAL / 'qualification' / name
        directory.mkdir(parents=True, exist_ok=True)
        path = directory / 'failure.json'
        if not path.exists():
            c.put(path, value)
    stop = HERE / 'qualification-stop.json'
    if not stop.exists():
        c.put(stop, value)
    return value


def run():
    """Serial fixed-15 coordinator with one persistent monotonic 4h deadline."""
    current = None
    try:
        c.require(not (HERE / 'qualification-stop.json').exists(),
                  'qualification terminally stopped; no retry')
        seal = verify_seal()
        plan = c.load(HERE / 'qualification-plan.json')
        plan['_sha256'] = c.sha(HERE / 'qualification-plan.json')
        layout = c.load(QUAL / 'controls/native-root-layout.json')
        verify_environment(plan, layout)
        # Just once in this coordinator; core run_slot performs its own check
        # after every native child, before independent semantic validation.
        frozen = c.verify_frozen(QUAL)
        slots = fixed_slots(plan, frozen)
        policy = c.load(QUAL / 'controls/admission-policy.json')
        with (QUAL / '.qualification.lock').open('a+b') as lock:
            try:
                fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
            except BlockingIOError:
                # A second coordinator must not poison the running owner's
                # immutable evidence with a terminal stop.
                return 2, dict(status='QUALIFICATION_BUSY', timing_credit=0,
                               reason='Another qualification owns the lock.')
            c.require(not (HERE / 'qualification-stop.json').exists(),
                      'qualification stopped while waiting for lock')
            c.require(not (QUAL / 'execution.json').exists() and
                      not (QUAL / 'complete.json').exists(),
                      'qualification cannot use whole-controller execution')
            c.audit_row_inventory(QUAL, frozen)
            names = {s['slot_id'] for s in slots}
            c.require(not any(c.has_start(QUAL, s['slot_id'])
                              for s in frozen['manifest']['slots']
                              if s['slot_id'] not in names),
                      'unplanned qualification start')
            existing = [s['slot_id'] for s in slots
                        if c.has_start(QUAL, s['slot_id'])]
            c.require(existing == plan['slots'][:len(existing)],
                      'hole in fixed qualification starts; no new native')
            for current in existing:
                c.require(c.row_paths(QUAL, current + '.done').exists(),
                          'interrupted start; never retry')
            current = None
            journal = HERE / 'qualification-execution.json'
            binding = dict(plan_sha256=plan['_sha256'],
                manifest_sha256=plan['manifest_sha256'],
                prequalification_seal_sha256=c.sha(
                    HERE / 'prequalification-seal.json'),
                sources=seal, controller_sha256=c.sha(Path(c.__file__)),
                retained_sha256=c.sha(Path(retained.__file__)),
                boot_id=Path('/proc/sys/kernel/random/boot_id').read_text(
                    ).strip(),
                hard_seconds=14400, slots=plan['slots'], timing_credit=0)
            if journal.exists():
                execution = c.load(journal)
                c.require({k: execution[k] for k in binding} == binding,
                          'qualification execution binding drift')
                c.require(execution['deadline_ns'] - execution['started_ns'] ==
                          14400 * 10**9, 'qualification deadline reset/drift')
            else:
                c.require(not any(c.has_start(QUAL, n) for n in names),
                          'started qualification without original deadline')
                start = time.monotonic_ns()
                execution = dict(binding, started_ns=start,
                                 deadline_ns=start + 14400 * 10**9)
                c.put(journal, execution)
            results, audits = [], []
            pending_seen = False
            for slot in slots:
                current = slot['slot_id']
                directory = QUAL / 'qualification' / current
                started = c.has_start(QUAL, current)
                if started:
                    c.require(not pending_seen,
                              'hole in fixed qualification starts')
                    c.require(c.row_paths(QUAL, current + '.done').exists(),
                              'interrupted start; never retry')
                    # Existing complete rows must have exited inside the original
                    # deadline, even if verification is resumed much later.
                    raw = c.read_row(QUAL, current, frozen)
                    c.require(raw.get('validator_process', {}).get(
                        'finished_ns', execution['deadline_ns'] + 1) <=
                        execution['deadline_ns'],
                        'qualification deadline exceeded')
                    verify_environment(plan, layout)
                    result, audit = completed_case(directory, slot, frozen)
                    c.archive_row(QUAL, raw)
                else:
                    pending_seen = True
                    c.require(not directory.exists(),
                              'orphan qualification evidence; never retry')
                    verify_environment(plan, layout)
                    def record(value):
                        path = QUAL / 'qualification-admission.jsonl'
                        with path.open('ab') as stream:
                            c.append(stream, value)
                    # All transient resource checks are inside wait, BEFORE
                    # .started; PAUSED is resumable only on this same plan/clock.
                    admission.wait(QUAL, current, policy,
                                   execution['deadline_ns'], record)
                    verify_environment(plan, layout)
                    c.require(time.monotonic_ns() < execution['deadline_ns'],
                              'qualification hard deadline exhausted')
                    directory.mkdir(parents=True)
                    observer = Observer(directory)
                    observer.start()
                    try:
                        raw = c.run_slot(
                            QUAL, frozen, slot, execution['deadline_ns'])
                    finally:
                        observer.join()
                    # run_slot has waited for both native and validator exits.
                    try:
                        verify_environment(plan, layout)
                        c.require(time.monotonic_ns() <=
                                  execution['deadline_ns'],
                                  'qualification hard deadline exceeded')
                        # Audit invalid rows too, retaining semantic diagnostics.
                        audited_trace = trace_receipt(directory, current)
                        c.require(raw['status'] == 'complete',
                                  'semantic qualification failed: ' +
                                  str(raw.get('error')))
                        result, audit = completed_case(
                            directory, slot, frozen, audited_trace)
                    finally:
                        # A failed audit is still an audit. Archive its sealed
                        # diagnostics too, but never before the observer joined
                        # and a durable trace audit exists. JSON and trace stay
                        # raw; only original archive_row selects gzip members.
                        if (directory / 'trace-audit.json').exists():
                            c.archive_row(QUAL, raw)
                results.append(result)
                audits.append(audit)
            # Required subprocess coverage is actual execution, not a copied
            # dependency graph. A reference may not exercise minisat at all;
            # require it across this fixed plan, never choose a new case.
            executions = [e for audit in audits for e in audit['execve']]
            c.require(any(e['path'] == '/bin/sh' for e in executions),
                      'fixed plan did not execute required /bin/sh')
            c.require(any(e['path'].endswith(
                '/src/HolSat/sat_solvers/minisat/minisat') for e in executions),
                'fixed plan did not execute payload minisat')
            verify_environment(plan, layout)
            result = dict(status='PASS', cases=15, timing_credit=0,
                          semantic_verified=15, filesystem_verified=15,
                          plan_sha256=plan['_sha256'],
                          prequalification_seal_sha256=binding[
                              'prequalification_seal_sha256'],
                          execution_sha256=c.sha(journal),
                          admission_sha256=(c.sha(
                              QUAL / 'qualification-admission.jsonl') if
                              (QUAL / 'qualification-admission.jsonl').exists()
                              else None),
                          manifest_sha256=c.sha(QUAL / 'manifest.json'),
                          controller_sha256=binding['controller_sha256'],
                          retained_sha256=binding['retained_sha256'],
                          archive_api='controller.archive_row(QUAL, raw)',
                          preservation=dict(
                              candidate_revision=frozen['manifest'][
                                  'candidate_revision'],
                              reference_revision=frozen['manifest'][
                                  'reference_revision'],
                              identities={s['slot_id']: s['identities']
                                          for s in slots},
                              frozen_files=frozen['files']),
                          case_receipts=results,
                          execution_coverage=[dict(slot_id=s['slot_id'],
                              role=s['role'], execve=a['execve'])
                              for s, a in zip(slots, audits)],
                          scope='Native HOL and RAM-root descendants only; '
                                'not parent I/O freedom or syscall-latency '
                                'causation. No historical dash identity claim.')
            publish(HERE / 'qualification-result.json', result)
            return 0, result
    except admission.Paused as error:
        return 3, dict(status='PAUSED_BEFORE_PENDING_CASE', slot_id=current,
                       reason=str(error), timing_credit=0,
                       next_step='Resume same plan within original deadline; '
                                 'no retry.')
    except (Exception, KeyboardInterrupt) as error:
        return 2, fail(error, current)


def main():
    code, result = run()
    print(json.dumps(result, sort_keys=True))
    return code


if __name__ == '__main__':
    sys.exit(main())
