"""Check actual test execution markers and bind retained output identities."""
import hashlib
import re
from pathlib import Path


def digest(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def collect(directory):
    directory = Path(directory)
    output = (directory / 'output.log').read_text(errors='replace')
    headers = list(re.finditer(r'(?m)^Building directory src/holyhammer(?:\s|$)', output))
    if len(headers) != 1:
        raise ValueError('missing or ambiguous HolyHammer build section')
    remainder = output[headers[0].end():]
    next_directory = re.search(r'(?m)^Building directory ', remainder)
    section = remainder[:next_directory.start()] if next_directory else remainder
    if not re.search(r'(?m)^Starting work on selftest\.log\s*$', section):
        raise ValueError('no observed HolyHammer selftest.log launch')
    if not re.search(r'(?m)^selftest\.log\s+\([^\n]*\)\s+OK\s*$', section):
        raise ValueError('no observed HolyHammer selftest.log success')
    return {name: digest(directory / name)
            for name in ('output.log', 'selftest.log', 'loader-after.json')}


def verify(directory, hashes):
    current = collect(directory)
    if current != hashes:
        raise ValueError('integration evidence differs')
