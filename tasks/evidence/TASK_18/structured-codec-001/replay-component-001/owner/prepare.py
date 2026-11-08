#!/usr/bin/env python3
"""Extract the checked replay and prove its permitted inverse, source only."""
from pathlib import Path
from hashlib import sha256
import difflib
import json
import shutil
import subprocess
import sys

here = Path(__file__).resolve().parent
seam = here / "seam"
expected = "dc5b4bcf4d3a1285913ad85da850f4d5359640c8b88005c0b978fd0e80d0c237"


def digest(path):
    return sha256(path.read_bytes()).hexdigest()


assert digest(seam / "SEAM.json") == expected
manifest = json.loads((seam / "SEAM.json").read_text())
for name, value in manifest["files"].items():
    assert digest(seam / name) == value, name
original = (seam / "replay.original.sml").read_text()
assert digest(seam / "replay.original.sml") == manifest[
    "original_body_sha256"
]
baseline = (seam / "source/hhLearnDelta.sml").read_text()
assert baseline.count(original) == 1
substitutions = [
    ("Vector.length strings", "source_id_count"),
    ("!rebound_next", "rebound_id_count"),
    ("!rebound_intern", "rebound_intern"),
]
body = original
for old, new in substitutions:
    assert body.count(old) == 1, old
    body = body.replace(old, new)
call = "    val _ = current ()\n"
assert "current ()" not in body
assert body.count("  in loaded end\n") == 1
body = call + body.replace("  in loaded end\n", call + "  in loaded end\n")
header = """  (* Effective count IDs and all-premise IDs are distinct domains.
     Only checked frontends can construct this private owner table. *)
  type checked_row = observation list *
    (observation list * (int * string) list * (int * string) list) option
  datatype checked_table = CheckedTable of
    {rows:checked_row list,
     descriptors:(string * string * string option) vector,
     source_id_count:int,rebound_id_count:int,
     rebound_intern:(string,int) Redblackmap.dict}
  fun restore_checked current ctx
      (CheckedTable {rows,descriptors,source_id_count,rebound_id_count,
                     rebound_intern}) : loaded = let
"""
fragment = header + body
assert "\t" not in fragment
assert all(s == s.rstrip() for s in fragment.splitlines())
(here / "replay.sml").write_text(fragment)

inverse = body
assert inverse.count(call) == 2
inverse = inverse.replace(call, "")
for old, new in reversed(substitutions):
    assert inverse.count(new) == 1, new
    inverse = inverse.replace(new, old)
assert inverse == original
proof = {
    "status": "BYTE_EXACT_INVERSE_PASS",
    "original_body_sha256": sha256(original.encode()).hexdigest(),
    "inverse_body_sha256": sha256(inverse.encode()).hexdigest(),
    "body_bytes": len(original.encode()),
    "substitutions": [{"from": a, "to": b, "count": 1}
                      for a, b in substitutions],
    "current_calls_removed": 2,
    "other_body_changes": 0,
    "source_id_count_domain": "effective count-row source IDs",
    "rebound_id_count_domain": "all-premise canonical membership IDs",
    "rebound_intern": "same exact ordered canonical identity map",
}
(here / "INVERSE-PROOF.json").write_text(json.dumps(proof, indent=2) + "\n")

adapter = """  in restore_checked (fn () => ()) ctx (CheckedTable
    {rows=rows,descriptors=descriptors,
     source_id_count=Vector.length strings,rebound_id_count= !rebound_next,
     rebound_intern= !rebound_intern}) end
"""
wrapped = baseline.replace(original, adapter)
patch = "".join(difflib.unified_diff(
    baseline.splitlines(True), wrapped.splitlines(True),
    fromfile="a/src/holyhammer/hhLearnDelta.sml",
    tofile="b/src/holyhammer/hhLearnDelta.sml"))
(here / "V1-adapter.patch").write_text(patch)
anchor = "  fun decode certify ctx wire = let\n"
assert wrapped.count(anchor) == 1
overlay_source = wrapped.replace(anchor, fragment + anchor)
assert overlay_source.count(fragment) == 1
assert overlay_source.replace(fragment, "", 1).replace(
    adapter, original, 1) == baseline
old_parse = baseline[baseline.index(anchor):baseline.index(original)]
new_parse = overlay_source[overlay_source.index(anchor):
                           overlay_source.index(adapter)]
assert old_parse == new_parse

driver_path = "source/delta-codec-test/run.sh"
driver = (seam / driver_path).read_text()
adapted_driver = driver
driver_edits = [
    ("val staged_by_source = Array.array (Vector.length strings,NONE)",
     "val staged_by_source = Array.array (source_id_count,NONE)"),
    ("val seen_premises = Array.array (!rebound_next,false)",
     "val seen_premises = Array.array (rebound_id_count,false)"),
]
for old, new in driver_edits:
    assert adapted_driver.count(old) == 2, old
    adapted_driver = adapted_driver.replace(old, new)
assert "rebound_intern" not in driver
driver_inverse = adapted_driver
for old, new in reversed(driver_edits):
    assert driver_inverse.count(new) == 2, new
    driver_inverse = driver_inverse.replace(new, old)
assert driver_inverse == driver
(here / "driver-adapter.patch").write_text("".join(difflib.unified_diff(
    driver.splitlines(True), adapted_driver.splitlines(True),
    fromfile="a/src/holyhammer/delta-codec-test/run.sh",
    tofile="b/src/holyhammer/delta-codec-test/run.sh")))

overlay = here / "overlay"
for name in manifest["files"]:
    if name.startswith("source/"):
        target = overlay / name.removeprefix("source/")
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(seam / name, target)
(overlay / "hhLearnDelta.sml").write_text(overlay_source)
(overlay / "delta-codec-test/run.sh").write_text(adapted_driver)
assert digest(overlay / "delta-codec-test/selftest.sml") == manifest[
    "files"]["source/delta-codec-test/selftest.sml"]
assert digest(overlay / "hhLearnDelta.sig") == manifest[
    "files"]["source/hhLearnDelta.sig"]
# Exercise only the existing driver's source transformation; no SML, HOL,
# Holmake, process runtime or heap is consumed by this finite preprocessing.
preprocessed = here / "preprocessed"
preprocessed.mkdir(exist_ok=True)
for name in ["hhLearnDelta.sml", "hhLearnDelta.sig"]:
    shutil.copyfile(overlay / name, preprocessed / name)
shutil.copyfile(overlay / "delta-codec-test/legacy-goal.sml",
                preprocessed / "legacy-goal.sml")
start = adapted_driver.index("<<'PYCODE'\n") + len("<<'PYCODE'\n")
stop = adapted_driver.index("\nPYCODE\n", start)
subprocess.run([sys.executable, "-c", adapted_driver[start:stop],
                str(preprocessed / "hhLearnDelta.sml")], check=True)
for extension in ["sig", "sml"]:
    tag = 'cat >> "$stage/scan.' + extension + '" <<\'SML\'\n'
    start = adapted_driver.index(tag) + len(tag)
    stop = adapted_driver.index("\nSML\n", start)
    path = preprocessed / ("hhLearnDelta." + extension)
    lines = path.read_text().splitlines(True)
    assert lines[-1].strip() == "end"
    path.write_text("".join(lines[:-1]) + adapted_driver[start:stop] + "\n")
files = ["replay.sml", "V1-adapter.patch", "driver-adapter.patch",
         "INVERSE-PROOF.json", "prepare.py"]
receipt = {
    "status": "FROZEN_SOURCE_ONLY_UNCOMPILED",
    "branch": "task18-v2-replay",
    "branch_base": "origin/develop",
    "base_revision": "4412c61b66",
    "seam_sha256": expected,
    "files": {name: digest(here / name) for name in files},
    "overlay": {str(p.relative_to(overlay)): digest(p)
                for p in sorted(overlay.rglob("*")) if p.is_file()},
    "inverse_body_equal": True,
    "complete_source_inverse_equal": True,
    "driver_inverse_equal": True,
    "V1_parse_prefix_sha256": sha256(old_parse.encode()).hexdigest(),
    "V1_parse_prefix_equal": True,
    "V1_preparse_end_checks_stay_before_adapter": True,
    "driver_source_preprocessing_passed": True,
    "preprocessed": {p.name: digest(p)
                     for p in sorted(preprocessed.iterdir())},
    "legacy_assertions": 195,
    "legacy_fixture_source_unchanged": True,
    "production_signature_unchanged": True,
    "native_execution": False,
    "runtime_copies": False,
}
(here / "RECEIPT.json").write_text(json.dumps(receipt, indent=2) + "\n")
print(json.dumps(receipt, indent=2))
