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
    machine_headers = list(re.finditer(
        r'(?m)^Building directory src/AI/machine_learning(?:\s|$)', output))
    if len(machine_headers) != 1:
        raise ValueError('missing or ambiguous machine-learning build section')
    machine_remainder = output[machine_headers[0].end():]
    machine_next = re.search(r'(?m)^Building directory ', machine_remainder)
    machine = machine_remainder[:machine_next.start()] if machine_next else machine_remainder
    if not re.search(r'(?m)^Starting work on ai-ml-selftest\.log\s*$', machine):
        raise ValueError('no observed machine-learning selftest launch')
    if not re.search(r'(?m)^ai-ml-selftest\.log\s+\([^\n]*\)\s+OK\s*$', machine):
        raise ValueError('no observed machine-learning selftest success')
    return {name: digest(directory / name)
            for name in ('output.log', 'selftest.log', 'ai-ml-selftest.log',
                         'sources-after.json', 'loader-after.json')}


def verify(directory, hashes):
    current = collect(directory)
    if current != hashes:
        raise ValueError('integration evidence differs')
