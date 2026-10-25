# Controller integration handoff

## Status and boundaries

Implementation complete; **no native HOL, build, sample, or matrix launched**
by this task. `checker.py` is unchanged. Runtime/semantics work remains owned
by the serialized native agent.

Real read-only preflight reached the missing qualified fixture gate:
`screen-real-preflight-pending.log`. Runtime `engineering-002/handoff.json`
passed inventory/source readback first. Neither `controller-materials-002/`
nor `benchmark-002/` was created. Do not substitute a partial fixture. The
final config/preflight receipt is intentionally not published before semantic
qualification succeeds.

Candidate revision: `aa88cdfe87b14ef4dd166fa2e37172c5f9c0a5dd`.
Controller version: `task18-controller-v2`; raw validator:
`task18-raw-validator-v1`. These are new-epoch tools, not historical edits.

## Public commands (run from receiving repository root)

```sh
T=.agent-files/tasks/evidence/TASK_18/reference-refresh
B=.agent-files/artifacts/task31/reference-refresh
python3 -B "$T/screen.py" materialize \
  --runtime "$B/engineering-002" \
  --runtime-seal "$B/engineering-002/handoff.json" \
  --qualification "$B/semantics-native-010" \
  --fixture "$B/engineering-002/work/semantics-n010/qualified-fixture.json" \
  --out "$B/controller-materials-002" --epoch "$B/benchmark-002"
python3 -B "$T/screen.py" verify --materials "$B/controller-materials-002"
python3 -B "$T/controller.py" prepare \
  "$B/controller-materials-002/config.json" "$B/benchmark-002"
```

Use the semantic agent's actual qualified fixture/preparation paths if a new
qualification revision is required. All outputs must be new `.agent-files`
paths. No relocation after materialization. A failed partially materialized
output is retained and requires a new output name; it is never overwritten.
`prepare` copies/freezes assets and launches nothing. Only AFTER separate
native launch authority, the full serial workflow is:

```sh
python3 -B "$T/controller.py" run "$B/benchmark-002"
python3 -B "$T/controller.py" verify "$B/benchmark-002"
python3 -B "$T/controller.py" normalize "$B/benchmark-002" \
  --output normalized.json
python3 -B "$T/checker.py" "$B/benchmark-002/checker-manifest.json" \
  "$B/benchmark-002/normalized.json"
```

Repeated completed `run` is read-only and launches zero children (including
validators). `normalize --output` is exclusive. Failed/interrupted rows retain
the first attempt and are never retried, filtered, or replaced.

## Consumed/published schemas

* Runtime seal: `qualified:true`, `timed_matrix_launched:false`, `files` maps
  safe epoch-relative paths to `{sha256,bytes}` or `{link}` inventory entries.
  `preparation.json.candidate_commit` must be the revision above;
  `inverse_checked:true`; original context source is also compared with git.
  `runtime/closure.json`, `runtime/candidate-clock.state`, original context
  source, and qualification completion must be sealed. Real engineering-002
  inventory was read back successfully without launching native work.
* Semantic fixture: exact `semantics.py check` output, not a prepared/partial
  fixture. Require all qualification flags, 128 comparisons, 16 arms x eight
  goals, four exact snapshots, pinned checker/preparation, native evidence
  hashes and controls for the same runtime. Revalidate native receipts,
  checked proofs/checkpoints, all rankings and independent projections with
  the read-only semantic API before publishing config. Preserve preparation,
  native stdout/start/exit/time receipts, and all JSONL exports in materials.
* `MATERIALS/config.json`: controller's unchanged four-field config API
  (`manifest`, `files`, `policy`, `launch`), exactly `slot-00`..`slot-56`.
  `preflight.json` (`TASK18-launch-preflight-v1`) seals config, all material
  hashes, runtime seal and fixture identities, intended epoch and commands.
  `controls/screen.json` (`TASK18-screen-v1`) records no-sharing, 196 default
  bool aliases, resources, policy and the qualified native corpus path.
* `validator.py ROOT`: independent, read-only Python command. Controller
  supplies `HHREF_*` identity/path/hash/output environment. Success stdout is
  exactly `{valid:true,epoch,slot_id,log_sha256,oracle_sha256,identities,outputs}`.
  Failure exits 2, diagnoses on stderr, and never emits a valid receipt.

## Frozen behavior

Both global drivers explicitly `open boolTheory;` inside charged setup and
BEFORE theory imports. This recreates all 196 default bool theorem aliases
missing from `hol run`; no namespace sorting/admission substitution is made.
Candidate retains zero preimport hook/capture counters, actual import hook
counts/seconds, and unchanged final hook counters. Learned arms call the
actual public file restore once, including the empty E checkpoint. Ordinary
arms call the public API and require skipped acquisition, zero captures and
no learned-state diagnostics.

The validator checks every cold/warm ranking, exact 20x8 rotated order,
1 cold/160 warm calls, state, capture and hook diagnostics. Learned snapshots
come from the independent fixture projection. Every reference exports its
FULL actual corpus after timing. `semantics.compare_export` compares it
directly to the qualified native corpus: all context/features/raw/admitted
order/dependencies/eight-goal exports exact, except the existing bounded
rejected-namespace-alias order exception and TFIDF printer tolerance. Fixed
corpus/checkpoint hashes remain independently bound. No timed selector replay
is used as an oracle; candidate outputs do not replace independent fixtures.

Each of 57 physical processes has a unique new writable namespace, private
home/cache/state/tmp/scratch and separate reference export. Frozen sources,
heaps, ordinary attachments, qualified relocated theories and graph are
read-only in bubblewrap. `screen.sh.in` is expanded once into the actual
frozen command wrapper. Saved-state historical paths map to retained copies;
no predecessor installation is writable. Host executables, Python source/
stdlib/loaded ELF libraries and wrapper libraries are retained and their
ACTUAL original-path hashes checked at preparation/restart/validation.

Resources: minheap=maxheap=4096MiB, gcthreads=1, per-child timeout<=600s,
4200s hard serial budget, free disk>=8GiB, MemAvailable>=8GiB, max RSS 8GiB.
No new applicable benchmark duration was observed. The controller now caps
child AND validator timeouts to the remaining hard deadline instead of
requiring a spurious 1200s reserve before every slot (which could stop an
otherwise valid 57x53s schedule). Deadline overrun still invalidates the epoch.
Input copies preserve executable mode. Frozen material implementation copies
must agree with controller tools; all new tool/template versions are sealed.

## Synthetic acceptance evidence

* `screen-tests-v2.log`: seven tests pass, including exact57 materialize ->
  prepare -> readback, all arms/rotations in the independent validator, full
  export mutations, alias order exception, capture/hook/restore/call/state
  mutations, and no material creation on partial semantic qualification.
* `controller-integration-tests-v2.log`: 22 tests pass, including completed
  zero-launch restart/first-receipt preservation, interruption/failure/no retry,
  clocks, exact call order, timeout/deadline, CLI and resource checks.
  Earlier v1 recorded the now-obsolete 1200s reserve test expectation; v2
  updates that test to use an actually expired deadline. No evidence deleted.
* Retained 57-slot synthetic epoch:
  `controller-synthetic-002/epoch/` plus `verification.json` and
  `controller-synthetic-002.log`. All 57 fake children/validators complete;
  completed restart is run with `Popen` forbidden and changes zero first
  receipt bytes. Its checker latency status is NOT a native benchmark result.
* `validator-cli-smoke.log`: frozen-command Python import/path policy works;
  missing arguments fail closed with expected exit 2.
* `bash -n screen.sh.in` passes. This is template syntax checking, not native
  runtime or benchmark qualification.

Test commands:

```sh
TMPDIR="$PWD/$T/synthetic-tmp" python3 -B -m unittest discover \
  -s "$T" -p test_screen.py -v
TMPDIR="$PWD/$T/synthetic-tmp" python3 -B -m unittest discover \
  -s "$T" -p test_controller.py -v
# Exclusive new output required; the retained acceptance run already exists:
python3 -B "$T/synthetic-integration.py" "$B/NEW-synthetic-only-output"
```
