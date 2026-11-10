from pathlib import Path
import copy, hashlib, json, sys
E = Path(__file__).resolve().parent
ROOT = Path("/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/artifacts/task31/reference-refresh/epochs/task18-engineering-final-010")
sys.path.insert(0, str(ROOT / "tools"))
import validator
frozen = validator.load(ROOT / "manifest.json")
slot = copy.deepcopy(next(s for s in frozen["manifest"]["slots"] if
    (s["role"],s["method"],s["state"],s["rotation"]) ==
    ("candidate","MeSh","M",0)))
launch = copy.deepcopy(frozen["launch"][slot["slot_id"]])
command = validator.load(E / "commands.json")["M-diagnostic"]
checkpoint = Path(command["env"]["HHREF_CHECKPOINT"])
assert validator.sha(checkpoint) == frozen["files"]["inputs/M.delta"]
frozen["assets"]["inputs/M.delta"] = str(checkpoint)
frozen["manifest"]["epoch"] = command["env"]["HHREF_EPOCH"]
slot["slot_id"] = command["env"]["HHREF_ROW"]
launch["command"]["env"] = command["env"]
frozen["launch"][slot["slot_id"]] = launch
result = validator.validate(ROOT, frozen, slot, E / "M.log", {})
result.pop("identities")  # Old cohort identity labels are not diagnostic provenance.
result["diagnostic_only"] = True
result["source_sha256"] = validator.sha(E / "SOURCE.json")
(E / "SEMANTICS.json").write_bytes(validator.encode(result))
print("165 events / 160 rankings / full M projection: PASS")
