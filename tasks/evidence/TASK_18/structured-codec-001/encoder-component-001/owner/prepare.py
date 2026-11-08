#!/usr/bin/env python3
"""Source-only assembly/check; deliberately invokes no SML or HOL runtime."""
import hashlib
import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
SEAM = HERE / "seam"


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


assert digest(SEAM / "SEAM.json") == (
    "07580a57d5d6950c24304eb47a5b137f00ca1444fd9922cb030ac72e4ddf1f05"
)
manifest = json.loads((SEAM / "SEAM.json").read_text())
for name, expected in manifest["files"].items():
    assert digest(SEAM / name) == expected, name
base = json.loads((SEAM / "BASE.json").read_text())
assert digest(SEAM / "selftest.sml") == base["files"][
    "src/holyhammer/delta-codec-test/selftest.sml"
]


def lexical_check(source):
    """Balance delimiters, excluding nested comments and string literals."""
    i = 0
    stack = []
    while i < len(source):
        if source.startswith("(*", i):
            depth = 1
            i += 2
            while depth:
                assert i < len(source), "unterminated comment"
                if source.startswith("(*", i):
                    depth += 1
                    i += 2
                elif source.startswith("*)", i):
                    depth -= 1
                    i += 2
                else:
                    i += 1
        elif source[i] == '"':
            i += 1
            while True:
                assert i < len(source), "unterminated string"
                if source[i] == "\\":
                    i += 2
                elif source[i] == '"':
                    i += 1
                    break
                else:
                    i += 1
        else:
            c = source[i]
            if c in "([{":
                stack.append(c)
            elif c in ")]}":
                assert stack and stack.pop() == {")": "(", "]": "[", "}": "{"}[c]
            i += 1
    assert not stack, stack


names = ["encode_v2.sml", "fixture-hooks.sml", "fixture.sml"]
for name in names:
    source = (HERE / name).read_text()
    assert "\t" not in source, name
    assert all(line == line.rstrip() for line in source.splitlines()), name
    assert all(len(line) <= 80 for line in source.splitlines()), name
    lexical_check(source)

source = (SEAM / "hhLearnDelta.sml").read_text()
anchor = "  fun decode certify ctx wire = let"
assert source.count(anchor) == 1
source = source.replace(anchor, (HERE / "encode_v2.sml").read_text() + anchor)
anchor = "fun codec_guard wire_bound action argument ="
assert source.count(anchor) == 1
source = source.replace(anchor, (HERE / "fixture-hooks.sml").read_text() + anchor)
lexical_check(source)

signature = (SEAM / "hhLearnDelta.sig").read_text()
hook = (HERE / "fixture-hooks.sml").read_text().split(
    "(* Fixture signature addition:\n", 1
)[1].split("*)", 1)[0]
assert signature.rstrip().endswith("end")
signature = signature.rstrip()[:-3] + hook + "\nend\n"
fixture = (SEAM / "selftest.sml").read_text()
assert fixture.rstrip().endswith("end")
fixture = fixture.rstrip()[:-3] + (HERE / "fixture.sml").read_text() + "\nend\n"
lexical_check(fixture)

overlay = HERE / "overlay"
overlay.mkdir(exist_ok=True)
for name, contents in [
    ("hhLearnDelta.sml", source),
    ("hhLearnDelta.sig", signature),
    ("selftest.sml", fixture),
]:
    (overlay / name).write_text(contents)

receipt = {
    "status": "SOURCE_ONLY_UNCOMPILED",
    "branch_base": "origin/develop",
    "worktree_revision": "4412c61b66",
    "seam": digest(SEAM / "SEAM.json"),
    "files": {name: digest(HERE / name) for name in names + ["prepare.py"]},
    "overlay": {p.name: digest(p) for p in sorted(overlay.glob("*.sml"))},
    "static_checks": [
        "frozen seam SHA256 identities",
        "A92 fixture prefix SHA256 identity",
        "fragment whitespace and 80-column limit",
        "nested-comment/string-aware delimiter balance",
        "unique encoder/hook insertion anchors",
    ],
    "native_execution": False,
    "runtime_copies": False,
}
(HERE / "RECEIPT.json").write_text(json.dumps(receipt, indent=2) + "\n")
print(json.dumps(receipt, indent=2))
