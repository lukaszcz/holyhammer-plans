#!/usr/bin/env python3
"""Check the frozen fixture inputs and assemble source only; run no SML."""
from pathlib import Path
from hashlib import sha256
import json
import re

here = Path(__file__).resolve().parent
seam = here / "seam"


def digest(path):
    return sha256(path.read_bytes()).hexdigest()


expected = "5edcdeb40b4a9596c90df8d6f187fd5bbc14acad74227bc43878cc5c69b3e731"
assert digest(seam / "SEAM.json") == expected
manifest = json.loads((seam / "SEAM.json").read_text())
for name, value in manifest["files"].items():
    assert digest(seam / name) == value, name
baseline = json.loads((seam / "BASE.json").read_text())
assert digest(seam / "selftest.sml") == baseline["files"][
    "src/holyhammer/delta-codec-test/selftest.sml"
]


def delimiters(source):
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
                pairs = {")": "(", "]": "[", "}": "{"}
                assert stack and stack.pop() == pairs[c], i
            i += 1
    assert not stack, stack


fragments = ["fixture.sml", "fixture-hooks.sml"]
for name in fragments:
    source = (here / name).read_text()
    assert "\t" not in source, name
    assert all(s == s.rstrip() for s in source.splitlines()), name
    assert all(len(s) < 80 for s in source.splitlines()), name
    delimiters(source)

fixture = (here / "fixture.sml").read_text()
direct = len(re.findall(r"^val _ = check ", fixture, re.M))
malformed = len(re.findall(r"^val _ = v2c_bad ", fixture, re.M))
assert direct == 27, direct
assert malformed == 28, malformed
# Three eight-tag loops and one four-tag namespace loop, all mandatory.
assert fixture.count("val _ = List.app (fn tag => check (") == 4
added = direct + malformed + 3 * 8 + 4
assert added == 83
prefix = (seam / "selftest.sml").read_text()
assert prefix.rstrip().endswith("end")
end = prefix.rfind("\nend")
assert end > 0 and not prefix[end + 4:].strip()
assembled = prefix[:end] + "\n" + fixture + "\nend\n"
assert assembled[:end] == prefix[:end]
delimiters(assembled)
(here / "assembled-selftest.sml").write_text(assembled)

names = fragments + ["check-source.py", "assembled-selftest.sml"]
receipt = {
    "status": "FROZEN_SOURCE_ONLY_UNCOMPILED",
    "branch": "task18-v2-compat",
    "branch_base": "origin/develop",
    "base_revision": "4412c61b66",
    "seam_sha256": expected,
    "files": {name: digest(here / name) for name in names},
    "A92_fixture_sha256": digest(seam / "selftest.sml"),
    "legacy_fixture_prefix_unchanged": True,
    "legacy_assertions": 195,
    "added_assertions": added,
    "expected_assertions_without_encoder_fragment": 195 + added,
    "expected_assertions_with_encoder_seven": 195 + added + 7,
    "static_checks": [
        "all frozen seam SHA256 identities",
        "A92 legacy fixture source identity and unchanged prefix",
        "no tabs or trailing whitespace; every added SML line <80 columns",
        "nested-comment/string-aware delimiter balance",
        "fixed assertion and mandatory probe-loop counts",
    ],
    "native_execution": False,
    "runtime_copies": False,
    "requires_parent_feature_complete_pipeline": True,
    "requires_root_review_and_native_lane_grant": True,
}
(here / "RECEIPT.json").write_text(json.dumps(receipt, indent=2) + "\n")
print(json.dumps(receipt, indent=2))
