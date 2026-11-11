"""Inert paired-reference controls for root's existing M017 preparation.

reference_controls(E) returns data/text only. Root writes it and freezes the
actual shared prefix004 runtime after its closure; this module runs no trial.
"""
from pathlib import Path
import copy
import hashlib
import json

MAIN = Path('/home/lukasz/work/HOL/worktrees/holyhammer')
A = MAIN / '.agent-files/task18-lifecycle'
OLD = MAIN / ('.agent-files/artifacts/task31/reference-refresh/epochs/'
              'task18-engineering-final-011')
R009 = A / '.agent-files/task18-final-reference-009'
ROW = 'R-cache-use-017'

VERIFY = '''from pathlib import Path
import copy, json, sys
E = Path(__file__).resolve().parent
ROOT = Path("{old}")
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "tools"))
import validator
frozen = copy.deepcopy(validator.load(ROOT / "manifest.json"))
slot = copy.deepcopy(next(s for s in frozen["manifest"]["slots"] if
    (s["role"],s["method"],s["state"],s["rotation"]) ==
    ("reference","kNN","E",0)))
launch = copy.deepcopy(frozen["launch"][slot["slot_id"]])
command = validator.load(E / "commands.json")["R-diagnostic"]
controls_name = "controls/screen.json"
old_assets = frozen.get("assets", {{}})
def old_path(name):
    return Path(old_assets.get(name, str(ROOT / name))).resolve(strict=True)
controls = validator.load(old_path(controls_name))
checkpoint_name = "inputs/E.delta"
checkpoint = Path(command["env"]["HHREF_CHECKPOINT"]).resolve(strict=True)
assert validator.sha(checkpoint) == frozen["files"][checkpoint_name]
names = ["qualification/fixture.json", controls_name, launch["oracle"],
         checkpoint_name, controls["qualified_projection"]]
# Bind only the five actual validator inputs as direct retained assets.
frozen["assets"] = {{name: str(old_path(name)) for name in names}}
frozen["assets"][checkpoint_name] = str(checkpoint)
for name in names:
    validator.bound(E, frozen, name)
frozen["manifest"]["epoch"] = command["env"]["HHREF_EPOCH"]
slot["slot_id"] = command["env"]["HHREF_ROW"]
launch["command"] = command
output = "work/" + slot["slot_id"] + "/corpus.jsonl"
assert command["env"]["HHREF_AUDIT"] == str(E / output)
launch["outputs"] = [output]
frozen["launch"][slot["slot_id"]] = launch
outputs = {{output: validator.sha(E / output)}}
result = validator.validate(E, frozen, slot, E / "R.log", outputs)
result.pop("identities")  # Old cohort labels are not runtime provenance.
result["diagnostic_only"] = True
result["source_sha256"] = validator.sha(E / "SOURCE.json")
(E / "SEMANTICS-R.json").write_bytes(validator.encode(result))
print("164 events / 160 rankings / full reference corpus projection: PASS")
'''


def reference_controls(epoch):
    epoch = Path(epoch).resolve()
    assert epoch == MAIN / '.agent-files/task18-restore-cache-use-017'
    frozen = json.loads((OLD / 'manifest.json').read_text())
    slot = frozen['manifest']['slots'][0]
    assert (slot['role'], slot['method'], slot['state'], slot['rotation']) == (
        'reference', 'kNN', 'E', 0)
    launch = frozen['launch'][slot['slot_id']]
    command = copy.deepcopy(json.loads((R009 / 'commands.json').read_text())
                            ['R-diagnostic'])
    fields = dict(root=str(epoch), epoch=epoch.name, slot_id=ROW,
                  method='knn', state='E', rotation='0')
    command['env'] = {key: value.format(**fields) for key, value in
                      launch['command']['env'].items()}
    command['env'].update(HHREF_EPOCH=epoch.name, HHREF_ROW=ROW,
        HHREF_AUDIT=str(epoch / 'work' / ROW / 'corpus.jsonl'))
    command['cwd'] = str(epoch)
    command['timeout_seconds'] = 600
    command.pop('executable_sha256', None)
    controls_path = Path(frozen.get('assets', {}).get(
        'controls/screen.json', str(OLD / 'controls/screen.json')))
    controls = json.loads(controls_path.read_text())
    names = ['qualification/fixture.json', 'controls/screen.json',
             launch['oracle'], 'inputs/E.delta',
             controls['qualified_projection']]
    assets = {name: Path(frozen.get('assets', {}).get(
        name, str(OLD / name))).resolve(strict=True) for name in names}
    assert command['env']['HHREF_CHECKPOINT'] == str(assets['inputs/E.delta'])
    assert command['env']['HHREF_AUDIT'] == str(
        epoch / 'work' / ROW / 'corpus.jsonl')
    sha = lambda p: hashlib.sha256(p.read_bytes()).hexdigest()
    for name, path in assets.items():
        assert sha(path) == frozen['files'][name], name
    files = [OLD / 'manifest.json', R009 / 'commands.json',
             R009 / 'reference.sml'] + list(assets.values())
    files += [OLD / 'tools' / (name + '.py') for name in
              ['validator', 'checker', 'semantics', 'export_projection',
               'accounting', 'grouped_snapshot', 'legacy_semantics']]
    return dict(commands={
        'R-diagnostic': command,
        'R-verify': dict(argv=['python3', '-B',
                               str(epoch / 'verify_reference.py')],
                         cwd=str(epoch), env={}, timeout_seconds=120)},
        verify_source=VERIFY.format(old=OLD),
        input_files={str(path): sha(path) for path in files},
        output_directory=str(epoch / 'work' / ROW),
        runtime_paths=command['argv'][:1] + [value.split('=', 1)[1]
            for value in command['argv'] if value.startswith('--holstate=')])
