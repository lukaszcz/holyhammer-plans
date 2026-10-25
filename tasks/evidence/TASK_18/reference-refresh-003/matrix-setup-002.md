# Future matrix command setup — fixed engineering-002

**Setup/handoff only. None of these timed commands was run.**
All 16 untimed public qualification arms pass; their time/resource files are NOT
matrix rows. Do not run controller trials without separate authorization and a
new frozen matrix config/resource preflight. `qualified-fixture.json` establishes
semantics, not controller/budget/latency acceptance.

From the receiving checkout, define absolute paths:

```sh
H="$PWD/.agent-files/tasks/evidence/TASK_18/reference-refresh"
B="$PWD/.agent-files/artifacts/task31/reference-refresh"
E="$B/engineering-002"
W="$E/work/candidate"
P="$B/semantics-native-010"
FIXTURE="$E/qualified-fixture.json"
python3 -B "$H/qualification-002.py" verify
```

Candidate inner launch contract (controller must supply the ENTIRE clean env,
retain process/marker/resource/output identities and independently validate it):

```sh
# Per frozen slot: METHOD=knn|mepo|nb|mesh, STATE=E|R|G|M, ROTATION=0|1|2.
# MATRIX_EPOCH and SLOT identify the NEW matrix controller epoch, not n010.
export HHREF_EPOCH="$MATRIX_EPOCH" HHREF_ROW="$SLOT"
export HHREF_METHOD="$METHOD" HHREF_STATE="$STATE"
export HHREF_ROTATION="$ROTATION"
export HHREF_PATHS="$E/work/semantics-n010/paths.txt"
export HHREF_THEORIES="$E/inputs/theories.txt"
export HHREF_GOALS="$E/inputs/goals.tsv"
export HHREF_CHECKPOINT="$E/inputs/$STATE.delta"
cd "$E/driver"
"$E/run.sh" "$W/bin/hol" run \
  --holstate="$E/runtime/candidate-clock.state" \
  --minheap=4096 --maxheap=4096 --gcthreads=1 candidate
```

This uses the unchanged staged candidate.sml template and `.hol/objs` manifests,
not candidate-selftest or an old child image. E also passes an actual checkpoint
path. Each process selects one method, makes one cold public call and 20 full
rotated eight-goal warm rounds, then emits exact state/isolation diagnostics.
The driver must NOT be used as its own independent semantic validator.

Reference inner launch uses the SAME executable, **ordinary** heap and
independent pinned reference graph (never candidate-clock.state):

```sh
# Same HHREF_EPOCH/ROW/ROTATION/PATHS/THEORIES/GOALS convention.
export HHREF_MODULE_PATH="$E/work/reference-graph"
# HHREF_AUDIT must be an absolute unique per-slot writable retained output.
# For this existing sandbox, place it under E/work/<new-matrix-work>/.
export HHREF_AUDIT="$E/work/$MATRIX_WORK/$SLOT-reference-audit.jsonl"
cd "$E/driver"
"$E/run.sh" "$W/bin/hol" run --holstate="$W/bin/hol.state" \
  --minheap=4096 --maxheap=4096 --gcthreads=1 reference
```

The wrapper keeps the host/predecessors read-only. Reference audit output must
be inside this epoch's writable sandbox (or a separately qualified future
wrapper); a new sibling controller root is NOT implicitly writable inside it.
The controller owns logs/resources outside its measured child and can retain
those in its new matrix root. Unique child-produced output paths must be frozen
and tracked there via the explicit launch output identities.

Future controller entrypoints (CONFIG is not supplied/frozen by this task):

```sh
python3 -B "$H/controller.py" prepare "$CONFIG" "$NEW_MATRIX_ROOT"
# Only after independent preflight/authorization:
python3 -B "$H/controller.py" run "$NEW_MATRIX_ROOT"
python3 -B "$H/controller.py" verify "$NEW_MATRIX_ROOT"
python3 -B "$H/controller.py" normalize "$NEW_MATRIX_ROOT"
```

Config must bind the qualified fixture hash, all source/runtime/ordinary heap
ancestors, wrapper/driver manifests, pinned graph, relocated theory closure,
original inputs/checkpoints, controller/checker/independent validator, per-slot
controls and full expected rankings/snapshots. The qualified fixture contains
all 128 rankings, snapshots for E/R/G/M and explicit original-oracle evidence.
Per-slot oracle rankings must be derived only from that independent evidence,
not observed candidate answers. Ordinary arms require zero NB captures and
LearningSkipped; learned arms require exact counts and snapshots.

Retain the original 57-slot design: 48 candidates (16 arms × rotations 0/1/2)
and nine ordinary references in three blocks, before candidates, after 24 and
after 48. Candidate rounds forward/reverse/forward. Freeze the 600-second child
limit, fixed heap/GC, disk/memory/RSS and whole-epoch budget. Parent clocks must
charge launch-to-entry and launch-to-flushed-first-result plus saved bootstrap
as documented; no GC subtraction, division of batch clocks, hidden prewarming,
retries or filtering. Qualification resource observations do not satisfy any
matrix latency decision. A started incomplete/failed row remains retained and
invalidates the epoch under the controller contract.
