# Sealed Phase 4 experiments

`tools/hammer-phase4` prepares the inputs for readiness, paired human-proof
learning and fresh-process restart comparisons. Preparation executes no
measured query. The native `phase4-process.exe` uses the existing chronology,
projection, store and checkpoint interfaces; it never discovers a corpus or
inherits an ambient user journal when consuming sealed inputs.

Run build commands from the configured repository root. Set `HOLDIR` to that
root explicitly when the shell may inherit another checkout. Build the native
commands with Holmake in `src/holyhammer`, then generate the complete current
corpus:

```
HOLDIR="$PWD" bin/build -F hammer-learn-base
```

This produces `src/holyhammer/basedata/inventory.json` and its matching base
manifest. The standalone generator accepts the same explicit inventory:

```
HOLDIR="$PWD" tools/hammer-learn-base --manifest /absolute/base/inventory.json \
  --output-root /absolute/base --resume --coverage full
```

Select the pinned prover executables with `HOL4_EPROVER_EXECUTABLE`,
`HOL4_VAMPIRE_EXECUTABLE` and `HOL4_ZIPPERPOSITION_EXECUTABLE`, then prepare
an absolute ignored run root. The native preparation log reports flushed
stages for certified loading, normal base validation and merge, chronology,
selection and environment capture. Per-source progress distinguishes canonical
validation from merge work; these diagnostics do not change the sealed inputs
or supply readiness measurements:

```
tools/hammer-phase4 prepare /absolute/HOL/.phase4-preflight \
  --inventory /absolute/HOL/src/holyhammer/basedata/inventory.json \
  --base /absolute/HOL/src/holyhammer/basedata \
  --prepare-workers 4 --setup-workers 2 --prepare-maxheap 20480
tools/hammer-phase4 verify /absolute/HOL/.phase4-preflight
tools/hammer-phase4 dry-run /absolute/HOL/.phase4-preflight
```

Preparation reports manifest writing, readiness proof/store commit, common
evidence/index/binding validation, ancestor loading/preparation, and each
independent store recovery/model setup. Exact indexes preserve duplicate
rejection and proof order. Common validation and each exact base-root/ordered-
ancestor load are shared within this invocation; paired and restarted stores,
checkpoints and models are checked independently. The reusable value is
opaque and cannot accept replacement evidence, contexts or profiles.

`--prepare-workers` bounds immutable artifact validation threads (1--12).
Theory loading, fallback extraction and source ordinal rebasing remain serial.
`--setup-workers` bounds independent untimed run layouts (1 or 2). All workers
are joined on success, error or cancellation. The 20480 MiB preparation heap
and two GC threads are separate from the sealed 8192 MiB/one-GC-thread runtime
used for readiness and experiment consumption. Preparation defaults are four
artifact workers and two setup workers; choose smaller bounds on smaller
machines. Budget aggregate memory across concurrent processes. Preparation
finishes before any timed readiness batch starts.

When a fresh runtime reuses generated support outputs from source-identical
directories, pass `--runtime-files /absolute/runtime-files.json`. The JSON
object has schema `hh-phase4-runtime-files-v1` and a `files` list of unique
absolute logical file paths. Preparation validates those files and seals both
the manifest and each load path; later verification rejects changed bytes
even if a symlink points to another already-sealed target. Reuse must preserve
newly built outputs and exclude older HolyHammer implementation modules.

The input seal binds the complete certified corpus, exact base, extractor
and selection environment, source tree, native executables, heaps, Poly/ML,
runtime libraries, provers and applicable configuration files, including
absent-file state. The captured runtime preserves the actual `HOME`; changes
to user or repository configuration require a fresh seal. Configuration
overrides of the pinned executables are rejected. Readiness keeps its separate
isolated worker environment; `HOME` belongs only to the phase4 native
environment. The readiness seal supplies exact machine,
OS/filesystem and all selected theory outputs. No duplicate source inventory
is needed. A changed canonical input or executable requires a fresh seal.

The top seal uses schema `hh-phase4-preflight-v2`. Its SHA256 identity
covers the complete canonical JSON body except `identity`: sorted keys,
compact separators, ASCII escaping and UTF-8 encoding, with nonfinite
numbers rejected. Verification checks this identity before consuming the
file map or execution metadata, then requires the embedded configuration
to equal the hashed `readiness-config.json`. This detects accidental edits;
it is not authentication against an editor who can recompute the identity.
Legacy v1 seals are rejected. Upgrading retained preparation requires a
separate checked migration against its original evidence; no public command
silently accepts or reseals an unbound legacy seal.

`suite.json` retains topological theory ordering, the fixed eight-theory
selection (or an explicitly reduced suite), all local updates, measured
goals, complete stream/subset digests, seven fixed profiles, the control and
ordinary-schedule samples, the 30-second cells, and the declared restart
interval of 32 durable source units across the complete ordered suite.
`suite.json` lists each exact episode/ordinal boundary before outcomes.
Selection uses the chronology module's fixed digest rules before any outcomes exist. The full current corpus is
the declared built inventory, including its explicitly listed test theories;
the readiness loaded-theory profile includes every certified entry.

The readiness batch contains one predetermined measured goal per selected
theory, with MePo, kNN, MaSh and MeSh requests. An anonymous document proved
by its exact captured kernel theorem reference supplies committed human
delta evidence. `hammer-readiness init` prepares its compatible cache without
adding observations. The four conditions are already prepared, with 20
fresh processes declared per condition. Task 31 consumes them directly:

```
tools/hammer-readiness run /absolute/HOL/.phase4-preflight/readiness \
  --batch-size 4
tools/hammer-readiness report /absolute/HOL/.phase4-preflight/readiness
```

Repeat bounded batches until all 80 observations exist. Readiness and the
10-second p95 budgets remain unassessed until Task 31 records the results.
Page-cache conditions are unknown, with no privileged eviction.

Tasks 32 and 33 consume the same complete update streams and measured
subsets, with every unmeasured predecessor applied at its proper cutoff:

```
tools/hammer-phase4 run /absolute/HOL/.phase4-preflight paired
tools/hammer-phase4 run /absolute/HOL/.phase4-preflight restarted
```

The default includes MaSh/MeSh E/128 and Vampire/96 cells, deterministic
MePo/kNN controls and the bounded ordinary schedule sample. `--profiles`
permits explicit subsets of the seven already sealed profiles. Production
checkpoint identity binds the exact selected subset; it cannot change during
resume. Both names have independent stores and caches for every episode and
condition, as recorded in `setup.json`. Static proof stores remain read-only.
The paired execution stays in one native process; an interrupted command can
be invoked again to recover its certified prefix. Restarted execution exits
with status 28 at those fixed absolute source positions and the driver
resumes in a fresh process until completion. An unexpected interruption
resumes toward the next sealed boundary; it never shifts later boundaries.
No checkpoint is taken before its paired outcomes and following transition
are durable.

`evaluation/<name>/<episode>/paired.jsonl` retains paired outcomes and
training provenance. Its `checkpoints/` retain model/count/ranking manifests
and exact prefix generations for the Task 33 comparison. `resume.json`
records terminal per-episode ordinals and digests. Logs remain under `logs/`.
These commands are provided for later tasks; preflight claims no readiness
budget, effectiveness outcome or restart-comparison result.

`dry-run` checks two fresh processes against initially empty paired/restarted
stores and checkpoints, then materializes the four readiness layouts. It
does not rank or invoke a prover. Preparation first validates production
input and ancestor-base/model setup for both independent runs through the
same native runner, executing no source transition or query.
Normal Holmake clean removes native
executables and leaves generated bases and user journals intact. The default
`.phase4-preflight/` artifact root is ignored by Git.

An interrupted post-native preparation can be continued with
`tools/hammer-phase4 resume-preparation RUN_ROOT` only when its durable
`native-success.json` receipt exists. The driver verifies the producing
native/configuration/input/runtime-manifest and initial layout bindings
on every entry. It reuses a fully verified readiness seal whose configuration
matches the original preparation, without repeating cache preparation. It
also reuses a verified v2 top seal. Interrupted finalization can continue
after either publication or during the automatic two-process setup dry-run.
A durable `preparation-complete.json` receipt binds successful setup bytes
to the top seal identity; completed resumes verify it without replaying setup.
If the receipt is absent, resume repeats only the cheap setup dry-run.
Invalid seals or receipts, observations, outcomes, changed inputs and changed
native-stage settings are rejected. `run` requires a valid completion receipt.
Unmeasured readiness cache preparation uses the separately sealed
`preparation_runtime_arguments` and `preparation_timeout_seconds`; measured
readiness workers keep `runtime_arguments` and `timeout_seconds`. Missing
preparation options fall back to the timed settings for older configurations.
