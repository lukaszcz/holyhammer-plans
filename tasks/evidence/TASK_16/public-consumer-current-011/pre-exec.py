#!/usr/bin/env python3
"""Write one monotonic producer timestamp completely, then exec HOL."""
import os
import sys
import time

if len(sys.argv) < 2:
    raise SystemExit('missing executable')
clock = time.get_clock_info('monotonic')
if not clock.monotonic or clock.adjustable or clock.implementation != 'clock_gettime(CLOCK_MONOTONIC)':
    raise RuntimeError('unexpected monotonic clock')
namespace = os.readlink('/proc/self/ns/time')
stamp = time.monotonic_ns()
record = ('PUBLIC_BEFORE_HOL_EXEC_NS\t%d\t%d\t%s\t%s\n' %
          (stamp, os.getpid(), namespace, clock.implementation)).encode('ascii')
view = memoryview(record)
while view:
    n = os.write(1, view)
    if n <= 0:
        raise OSError('pre-exec marker write failed')
    view = view[n:]
os.execv(sys.argv[1], sys.argv[1:])
