#!/usr/bin/env python3
"""Run after Holmake from this directory, with a configured HOL runtime."""
import os
from pathlib import Path
import resource
import subprocess
import tempfile
import time

hol = Path('../../../bin/hol').resolve(strict=True)
with tempfile.TemporaryDirectory(prefix='hh-debug-output-') as tmp:
    root = Path(tmp)
    (root / 'writer-1.out').write_text('pre-existing\n')
    children = []
    try:
        for i in range(8):
            env = dict(os.environ, HH_DEBUG_TEST_DIR=tmp, HH_DEBUG_TEST_ID=str(i))
            children.append(subprocess.Popen(
                [str(hol), '--gcthreads=1', '--maxheap=1024', 'run', 'selftest'],
                env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT))
        deadline = time.monotonic() + 60
        while len(list(root.glob('ready-*'))) != len(children):
            if any(p.poll() is not None for p in children):
                raise RuntimeError('writer exited before barrier')
            if time.monotonic() >= deadline:
                raise RuntimeError('writer barrier timeout')
            time.sleep(0.02)
        (root / 'start').touch()
        for p in children:
            output, _ = p.communicate(timeout=60)
            if p.returncode:
                raise RuntimeError(output.decode(errors='replace'))
        files = sorted(root.glob('writer-*.out'))
        assert len(files) == 9, files
        assert (root / 'writer-1.out').read_text() == 'pre-existing\n'
        actual = {p.read_text() for p in files if p.name != 'writer-1.out'}
        assert actual == {f'writer-{i}\n' for i in range(8)}, actual
        print('concurrent debug output allocation passed')
    finally:
        for p in children:
            if p.poll() is None:
                p.kill()
        for p in children:
            p.communicate()

with tempfile.TemporaryDirectory(prefix='hh-debug-failure-') as tmp:
    env = dict(os.environ, HH_DEBUG_TEST_DIR=tmp, HH_DEBUG_TEST_ID='failure',
               HH_DEBUG_FAILURE='1')
    def limit_file_size():
        resource.setrlimit(resource.RLIMIT_FSIZE, (0, 0))
    failed_write = subprocess.run(
        [str(hol), '--gcthreads=1', '--maxheap=1024', 'run', 'selftest'],
        env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        preexec_fn=limit_file_size, timeout=60)
    if failed_write.returncode:
        raise RuntimeError(failed_write.stdout.decode(errors='replace'))
    assert not list(Path(tmp).glob('writer-*.out'))
    print('failed debug output write cleanup passed')
