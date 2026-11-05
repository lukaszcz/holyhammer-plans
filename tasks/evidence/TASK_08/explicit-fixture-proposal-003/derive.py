#!/usr/bin/env python3
"""Extract the exact explicit-callback regression and its selftest helpers."""
import hashlib
import sys
from pathlib import Path

SOURCE_SHA = '1c773285365f52d07f26ae8da2e96f62eb4b486f5b174368078b63ea85cfa83d'
RANGES = (
    ('fun expect message truth =\n', 'fun test_remove_tree_symlinks () =\n'),
    ('fun with_hh_options settings action =\n', 'val learning_keys =\n'),
    ('fun read_lines path =\n', 'fun expect_equal message expected actual =\n'),
    ('fun printer_config name slices note parser : hhProver.prover_config =\n',
     'fun sleeper_config name parser : hhProver.prover_config =\n'),
    ('fun test_explicit_callback_rebind () =\n',
     'fun test_public_mixed_filters () =\n'),
)


def extract(raw):
    if hashlib.sha256(raw).hexdigest() != SOURCE_SHA:
        raise ValueError('selftest source differs')
    source = raw.decode('utf-8')
    blocks = []
    for begin, end in RANGES:
        if source.count(begin) != 1 or source.count(end) != 1:
            raise ValueError('selftest extraction boundary differs')
        tail = source.split(begin, 1)[1]
        if end not in tail:
            raise ValueError('selftest extraction boundary order differs')
        blocks.append(begin + tail.split(end, 1)[0])
    header = ('open HolKernel boolLib aiLib testutils;\n'
              'val _ = new_theory "task08_explicit_fixture";\n'
              'val schedule_printer = valOf (OS.Process.getEnv "TASK07_PRINTER");\n')
    return (header + '\n'.join(blocks) +
            '\nval _ = test_explicit_callback_rebind ();\n').encode('utf-8')


def main():
    if len(sys.argv) != 3:
        raise SystemExit('usage: derive.py SELFTEST OUTPUT')
    source, output = map(Path, sys.argv[1:])
    result = extract(source.read_bytes())
    with output.open('xb') as stream:
        stream.write(result)


if __name__ == '__main__':
    main()
