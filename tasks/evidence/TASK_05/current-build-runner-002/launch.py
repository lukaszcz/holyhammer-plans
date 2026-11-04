#!/usr/bin/env python3
"""Load the exact independently reviewed runner bytes, ignoring Python caches."""
import argparse
import hashlib
from pathlib import Path


def main():
    ap = argparse.ArgumentParser(add_help=False)
    ap.add_argument('--runner-sha256', required=True)
    known, _ = ap.parse_known_args()
    path = Path(__file__).resolve().with_name('runner.py')
    raw = path.read_bytes()
    if hashlib.sha256(raw).hexdigest() != known.runner_sha256:
        raise ValueError('runner differs from reviewed bytes')
    namespace = {'__file__': str(path), '__name__': '__main__',
                 'VERIFIED_RUNNER_SHA256': known.runner_sha256}
    exec(compile(raw, str(path), 'exec'), namespace)

if __name__ == '__main__':
    main()
