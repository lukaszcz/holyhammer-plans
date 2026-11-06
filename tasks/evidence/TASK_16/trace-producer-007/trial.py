#!/usr/bin/env python3
"""One fixed reviewed trial with bounded output, cleanup and receipts."""
import json
import hashlib
import os
from pathlib import Path
import signal
import subprocess
import sys
import threading
import time

MAX_LOG = 16 * 1024 * 1024
MAX_LINE = 65536
FIXED_ENV = {'PATH': '/usr/bin:/bin', 'LANG': 'C', 'LC_ALL': 'C', 'TZ': 'UTC'}

class Markers:
    def __init__(self):
        self.preexec = None
        self.preexec_receipt = None
        self.preexec_pid = None
        self.preexec_namespace = None
        self.preexec_clock = None
        self.post = None
        self.first = None
        self.oracle = None
        self.counts = {'preexec': 0, 'post': 0, 'first': 0, 'oracle': 0}
        self.resources = {}
        self.cpu_ticks = {}

    def feed(self, line, now):
        if line.startswith('PUBLIC_BEFORE_HOL_EXEC_NS'):
            fields = line.rstrip('\n').split('\t')
            if not line.endswith('\n') or len(fields) != 5 or fields[0] != 'PUBLIC_BEFORE_HOL_EXEC_NS':
                raise ValueError('malformed pre-exec marker')
            stamp, pid = int(fields[1]), int(fields[2])
            if stamp <= 0 or pid <= 0 or str(stamp) != fields[1] or str(pid) != fields[2]:
                raise ValueError('noncanonical pre-exec marker')
            self.preexec = stamp
            self.preexec_receipt = now
            self.preexec_pid = pid
            self.preexec_namespace = fields[3]
            self.preexec_clock = fields[4]
            self.counts['preexec'] += 1
        elif line == 'PUBLIC_POSTTHEORY\n':
            self.post = now
            self.counts['post'] += 1
        elif line == "PUBLIC_FIRST_RESOLVED\tintegral/gauge'\n":
            self.first = now
            self.counts['first'] += 1
        elif line == 'PUBLIC_POST_ORACLE_OK\n':
            self.oracle = now
            self.counts['oracle'] += 1
        elif line.startswith('PUBLIC_CPU\t'):
            fields = line.rstrip('\n').split('\t')
            if len(fields) != 3 or fields[1] not in {'user_ticks', 'system_ticks'}:
                raise ValueError('invalid CPU marker')
            if fields[1] in self.cpu_ticks:
                raise ValueError('duplicate CPU marker')
            value = int(fields[2])
            if value < 0:
                raise ValueError('negative CPU marker')
            self.cpu_ticks[fields[1]] = value
        elif line.startswith('PUBLIC_RESOURCE\t'):
            fields = line.split('\t', 1)[1].split()
            if len(fields) >= 2 and fields[0] in {
                'VmHWM:', 'VmRSS:', 'rchar:', 'wchar:', 'read_bytes:',
                'write_bytes:'}:
                key = fields[0]
                if key in self.resources:
                    raise ValueError('duplicate resource marker: ' + key)
                value = int(fields[1])
                if value < 0:
                    raise ValueError('negative resource marker: ' + key)
                self.resources[key] = value

    def valid(self, started, finished, namespace, implementation):
        required = {'VmHWM:', 'VmRSS:', 'rchar:', 'wchar:', 'read_bytes:',
                    'write_bytes:'}
        return (self.counts == {'preexec': 1, 'post': 1, 'first': 1, 'oracle': 1} and
                self.preexec is not None and self.preexec_receipt is not None and
                self.post is not None and self.first is not None and
                self.oracle is not None and self.preexec_namespace == namespace and
                self.preexec_clock == implementation and
                started <= self.preexec <= self.preexec_receipt <= self.post and
                self.post < self.first < self.oracle <= finished and
                set(self.resources) == required and
                set(self.cpu_ticks) == {'user_ticks', 'system_ticks'})

def group_exists(pid):
    try:
        os.killpg(pid, 0)
        return True
    except ProcessLookupError:
        return False

def terminate_group(pid, sig):
    try:
        os.killpg(pid, sig)
    except ProcessLookupError:
        pass

def clean_group(pid):
    # Allow bounded group exit, then reject and terminate any remaining group.
    grace_deadline = time.monotonic() + 0.2
    while group_exists(pid) and time.monotonic() < grace_deadline:
        time.sleep(0.01)
    had_members = group_exists(pid)
    if had_members:
        terminate_group(pid, signal.SIGTERM)
        deadline = time.monotonic() + 2
        while group_exists(pid) and time.monotonic() < deadline:
            time.sleep(0.02)
        if group_exists(pid):
            terminate_group(pid, signal.SIGKILL)
            deadline = time.monotonic() + 2
            while group_exists(pid) and time.monotonic() < deadline:
                time.sleep(0.02)
    return had_members, not group_exists(pid)

# Pinned independently of the manifest, after its final generation.
MANIFEST_SHA256 = "ceb7eb74dc1541b4e60f2f5d52c4b2439ff1abaed274d1a6aae484d5d906922b"

def verify_inputs(inputs, log_path):
    digest = hashlib.sha256(inputs.read_bytes()).hexdigest()
    if digest != MANIFEST_SHA256:
        raise RuntimeError('timing input manifest changed')
    with log_path.open('w') as log:
        subprocess.run(['sha256sum', '-c', str(inputs)], stdout=log,
                       stderr=subprocess.STDOUT, check=True, env=FIXED_ENV)

def execute(command, out, verify, timeout_seconds=600, environment=None):
    """Always attempt after-check and result; re-raise external interrupts."""
    out.mkdir(parents=False, exist_ok=False)
    marked = Markers()
    result = {'command': command, 'environment': dict(environment or FIXED_ENV),
              'exit': None, 'timed_out': False, 'error': None,
              'cleanup_verified': False, 'group_remains_after_grace': None,
              'input_before': False, 'input_after': False, 'resources': None,
              'stream_error': None, 'log_truncated': False}
    process = None
    timer = None
    reader = None
    interrupted = None
    started = None
    finished = None
    read_errors = []
    rusage = None
    clock_ticks = None
    time_namespace = None
    clock_implementation = None
    try:
        verify('before', out / 'input-before.log')
        result['input_before'] = True
        clock = time.get_clock_info('monotonic')
        if not clock.monotonic or clock.adjustable:
            raise RuntimeError('monotonic clock unavailable')
        if clock.implementation != 'clock_gettime(CLOCK_MONOTONIC)':
            raise RuntimeError('unexpected monotonic clock')
        clock_implementation = clock.implementation
        time_namespace = os.readlink('/proc/self/ns/time')
        result['clock'] = {'implementation': clock.implementation,
                           'resolution': clock.resolution,
                           'time_namespace': time_namespace}
        clock_ticks = os.sysconf('SC_CLK_TCK')
        if clock_ticks <= 0:
            raise RuntimeError('invalid clock tick rate')
        started = time.monotonic_ns()
        process = subprocess.Popen(command, stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT, start_new_session=True,
            env=environment or FIXED_ENV)
        def read_output():
            written = 0
            try:
                with (out / 'output.log').open('wb') as log:
                    while True:
                        raw = process.stdout.readline(MAX_LINE + 1)
                        if not raw:
                            break
                        if len(raw) > MAX_LINE:
                            raise ValueError('output line exceeds bound')
                        if written + len(raw) <= MAX_LOG:
                            log.write(raw)
                            written += len(raw)
                        else:
                            result['log_truncated'] = True
                        marked.feed(raw.decode('utf-8', 'replace'), time.monotonic_ns())
            except BaseException as exc:
                read_errors.append(type(exc).__name__ + ': ' + str(exc))
                terminate_group(process.pid, signal.SIGKILL)
        reader = threading.Thread(target=read_output, daemon=True)
        reader.start()
        def timeout():
            result['timed_out'] = True
            terminate_group(process.pid, signal.SIGKILL)
        timer = threading.Timer(timeout_seconds, timeout)
        timer.start()
        _, status, rusage = os.wait4(process.pid, 0)
        process.returncode = os.waitstatus_to_exitcode(status)
        result['exit'] = process.returncode
    except BaseException as exc:
        result['error'] = type(exc).__name__ + ': ' + str(exc)
        if isinstance(exc, (KeyboardInterrupt, SystemExit)):
            interrupted = exc
    finally:
        def cleanup_error(exc):
            nonlocal interrupted
            result['error'] = result['error'] or (type(exc).__name__ + ': ' + str(exc))
            if isinstance(exc, (KeyboardInterrupt, SystemExit)) and interrupted is None:
                interrupted = exc
        if timer is not None:
            try:
                timer.cancel()
                timer.join()
            except BaseException as exc:
                cleanup_error(exc)
        if process is not None:
            if process.returncode is None:
                try:
                    terminate_group(process.pid, signal.SIGKILL)
                    _, status, rusage = os.wait4(process.pid, 0)
                    process.returncode = os.waitstatus_to_exitcode(status)
                    result['exit'] = process.returncode
                except BaseException as exc:
                    cleanup_error(exc)
            try:
                had, clean = clean_group(process.pid)
                result['group_remains_after_grace'] = had
                result['cleanup_verified'] = clean
            except BaseException as exc:
                cleanup_error(exc)
            if reader is not None:
                try:
                    reader.join(timeout=5)
                    if reader.is_alive():
                        read_errors.append('output reader did not exit')
                except BaseException as exc:
                    cleanup_error(exc)
        else:
            result['cleanup_verified'] = True
        finished = time.monotonic_ns()
        if read_errors:
            result['stream_error'] = '; '.join(read_errors)
        if rusage is not None:
            result['resources'] = {'user_seconds': rusage.ru_utime,
                'system_seconds': rusage.ru_stime, 'maxrss_kib': rusage.ru_maxrss,
                'input_blocks': rusage.ru_inblock, 'output_blocks': rusage.ru_oublock,
                'scope': 'direct launcher child; not HOL CPU/RSS; blocks are operations'}
        result.update({'started_ns': started, 'preexec_ns': marked.preexec,
            'preexec_receipt_ns': marked.preexec_receipt,
            'preexec_pid': marked.preexec_pid,
            'preexec_namespace': marked.preexec_namespace,
            'preexec_clock': marked.preexec_clock,
            'post_theory_ns': marked.post,
            'first_resolved_ns': marked.first, 'post_oracle_ns': marked.oracle,
            'finished_ns': finished,
            'markers': marked.counts, 'hol_proc_resources': marked.resources,
            'hol_cpu_ticks': marked.cpu_ticks,
            'clock_ticks_per_second': clock_ticks,
            'process_to_result_ns': None if first_missing(started,marked.first)
                else marked.first-started,
            'post_theory_to_result_ns': None if marked.post is None or marked.first is None
                else marked.first-marked.post,
            'charged_postload_upper_ns': None if first_missing(marked.preexec,marked.first)
                else marked.first-marked.preexec})
        try:
            verify('after', out / 'input-after.log')
            result['input_after'] = True
        except BaseException as exc:
            result['input_after_error'] = type(exc).__name__ + ': ' + str(exc)
            if isinstance(exc, (KeyboardInterrupt, SystemExit)) and interrupted is None:
                interrupted = exc
        result['ok'] = bool(result['exit'] == 0 and not result['timed_out'] and
            result['error'] is None and result['stream_error'] is None and
            not result['log_truncated'] and result['cleanup_verified'] and
            not result['group_remains_after_grace'] and result['input_before'] and
            result['input_after'] and started is not None and
            marked.valid(started, finished, time_namespace, clock_implementation))
        (out / 'result.json').write_text(json.dumps(result, indent=2) + '\n')
    if interrupted is not None:
        raise interrupted
    return result

def first_missing(started, first):
    return started is None or first is None

def main():
    here = Path(__file__).resolve().parent
    if len(sys.argv) != 2:
        raise SystemExit('usage: trial.py NEW_OUTPUT_DIRECTORY')
    inputs = here / 'timing-inputs.sha256'
    def verify(_, log_path):
        links = json.loads((here / 'symlinks.json').read_text())
        for path, expected in links.items():
            if not os.path.islink(path) or os.readlink(path) != expected:
                raise RuntimeError('runtime symlink changed: ' + path)
        verify_inputs(inputs, log_path)
    result = execute([str(here / 'launch.sh')], Path(sys.argv[1]).resolve(), verify)
    raise SystemExit(0 if result['ok'] else 1)

if __name__ == '__main__':
    main()
