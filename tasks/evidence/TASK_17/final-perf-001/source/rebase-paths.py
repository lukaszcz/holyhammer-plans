#!/usr/bin/env python3
"""Rebase the frozen TASK07 load-path list onto an equivalent runtime."""
import pathlib
import sys

if len(sys.argv) != 5:
    raise SystemExit("usage: rebase-paths.py OLD_ROOT NEW_ROOT INPUT OUTPUT")
old, new, source, output = map(pathlib.Path, sys.argv[1:])
result = []
for text in source.read_text().splitlines():
    path = pathlib.Path(text)
    try:
        relative = path.relative_to(old)
    except ValueError:
        raise SystemExit(f"path outside old runtime: {path}")
    rebased = new / relative
    if not rebased.is_dir():
        raise SystemExit(f"missing runtime directory: {rebased}")
    result.append(str(rebased))
output.write_text("".join(path + "\n" for path in result))
