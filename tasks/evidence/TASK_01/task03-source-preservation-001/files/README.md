# Pinned develop selection reference

**Preparation only:** this copy is being requalified in an independent
checkout based on `origin/develop` `4412c61b667836afeb6402f6be20b03a771a4692`.
TASK01 and TASK02 are blocked, so no new measurement or TASK03 acceptance is
authorized. The new develop pin is the full `4412c61b...` commit above; a
runtime checkout must descend from it. The source audit compares each listed
reference file against both this pin and historical `cccaa27d...`, failing if
either differs. The historical pin remains explicit in the plan.
`freeze` records the distinct runtime HEAD rather than assuming the mutable
`origin/develop` ref still points to the historical commit. This checkout and
its runtime are not the lost original TASK03 runtime; all consumed runtime
dependencies and fixed inputs need fresh qualification.

This is a selection-only `selftest.sml` adapter, not a new selector or a
performance certificate. Develop pin: `4412c61b667836afeb6402f6be20b03a771a4692`.
No `holyHammer`, prover, training, old store or learning-service initialization
is loaded. The public selection boundary copies the **call sequence**, not
the implementation: `create_thmdata ()`, `fea_of_goal true`, `thmknn_wdep`.
The linked implementations and relevant signatures are verified byte-identical
to the pin when freezing a plan.

Both views are labelled **expanded selftest runtime, NOT stock develop
executable timing**. The normal HOL heap and ML dependencies already contain
ancestors; inspect the exported closure rather than assuming only the requested
`bool` theory is present. The natural arm retains develop's goal-based admission,
namespace inspection and ancestry cache. The matched arm consumes the caller's
explicit candidate sequence and uses the same TFIDF, scorer and actual HOL
ordinary-dependency resolution, without sorting/deduplicating candidates.
It prepares TFIDF on every public call. Input attachment is charged to loading.
There is no learned-state restore in either arm.

## Build and fixture acceptance

From a checkout of this branch (PR target: develop):

```sh
poly < tools/smart-configure.sml
bin/build -t --seq=tools/sequences/upto-parallel
cd src/AI/machine_learning/reference
../../../../bin/Holmake
./selftest.exe --gcthreads=1 --maxheap=1024
python3 -m unittest -v test_driver
```

The one-line `rawtheory/mktool.ML` bootstrap fix loads `theoryfiles` before
`theorystats`; otherwise fresh pinned-develop Poly builds fail there. It does
not change the kernel, theorem data, features or ranking implementation.

Freeze before running; never edit files consumed by an active plan. Choose a
new empty plan directory when identities change; retain the old trials.
Example, with `ROOT` the absolute checkout and `R` the retained fixed-input root:

```sh
R=/tmp/holyhammer-task30-streaming-preparation-20261014/.phase4-preflight/final-serial
python3 driver.py validate-fixed --fixed-root "$R" --output /tmp/fixed.json
python3 driver.py freeze --runtime "$ROOT" --fixed-root "$R" \
  --samples 2 --warm 2 --output /tmp/ref-fixture-plan
python3 driver.py run --plan /tmp/ref-fixture-plan/plan.json \
  --output /tmp/ref-fixture-runs --max-rows 1
# Resume the identical planned rows; do not repeat the completed first row.
python3 driver.py run --plan /tmp/ref-fixture-plan/plan.json \
  --output /tmp/ref-fixture-runs
python3 test_driver.py --live /tmp/ref-fixture-plan/plan.json \
  /tmp/ref-fixture-runs
```

The fixture tests weighted scores, input-sensitive heap ties (develop does
**not** break these ties lexically), duplicate names, saved and namespace
aliases, checked-proof dependencies, insertion/deduplication/truncation, actual
warm public calls, exact capture and fresh-process determinism. Expected results
are independently specified, not learned from the first timing run.

## Fixed-profile dispatch (TASK_04 observations)

`validate-fixed` checks the retained 279-theory ordered corpus and the eight
readiness goals (32 method rows). It requires complete method groups and
membership in the suite's measured goals. It projects each goal/limit once:
reference kNN is compared with each method's **same workload**, never with the
sum of four selectors. It reads no experiment outcomes or model/base files.
The fixed corpus/goals are not regenerated or outcome-selected.

`--profile fixed` loads the exported theory list, creates a fresh empty current
theory (`--current-theory ReferenceContext` by default), and fetches the exact
goal bindings. Context creation is charged to loading; both arms use the same
context. A full compatible theory build/load path is needed for that workload;
the small fixture is not full-profile runtime qualification. `--paths FILE`
prepends ordinary HOL object directories (one absolute directory per line);
freeze also records their source/object/data identities. Use compatible ordinary
HOL objects, not an old service executable or its initialization scripts.
Theory module dependency manifests must resolve in the declared `HOLDIR`.
Do not just point at a historical worktree whose `$(HOLDIR)` paths refer to a
different runtime. Record any full-runtime expansion in its own plan.

Natural full-profile command (no replacement population chosen):

```sh
python3 driver.py freeze --runtime "$ROOT" --fixed-root "$R" \
  --profile fixed --arm natural-develop --paths /absolute/theory-paths.txt \
  --samples 3 --warm 2 --output /tmp/ref-natural-plan
python3 driver.py run --plan /tmp/ref-natural-plan/plan.json \
  --output /tmp/ref-natural-runs
```

For the separate matched arm, use `--arm matched-candidate --candidates FILE`
with the same context, goals and limits. TSV candidate format is
`qualified-name<TAB>comma-separated-sorted-unique-integer-features`, with an
empty field for an empty vector. Preserve row order, repeated names and aliases.
The theorem bindings must resolve in that context for source-identical ordinary
dependency expansion. Caller-supplied features and their schema must agree with
the pinned extractor; the harness cannot infer a replacement's future policy.
Natural audit `candidate` records can also be exported verbatim to this TSV to
check matched-natural equivalence. That is a diagnostic, not a choice of the
replacement population or a product persistence format.

## Boundaries, outputs and limitations

Each arm/sample is a fresh serial process, one method only, `--maxheap=1024`
MiB by default and one GC thread. `freeze --maxheap-mib N` records an explicit
larger bound (at most 24576); choose it only after auditing observable limits
and non-heap headroom. The default is not a full-profile memory qualification.
No privileged cache flush or exclusive-host claim.
Cache labels: fresh process; OS/filesystem caches unknown; warm calls follow
first and batch in that process. No artificial cache clearing between calls.

- Parent `process_to_first_result_seconds`: immediately before spawning GNU
  time/executable to receipt of the flushed first-result line. Includes native
  startup, heap restore, ML dependency load, preprocessing/attachments, explicit
  theory load, setup, feature extraction, scoring/dependencies and emission.
- `process_to_entry_seconds`: parent receipt of the entered event, after runtime
  restore/ML dependency loading. Inherited heap load/attachment is **not** hidden
  inside the smaller explicit-theory timer. Build-time work is not startup work;
  identify the heap and source/build logs separately.
- `theory_load_attach_seconds`: explicit loads, current/namespace setup, supplied
  candidate parsing/attachment and goal fetch. May be cheap for already-restored
  theories; not the cost of all inherited heap theories.
- First `post_load_seconds`: from completion of the above to the first result,
  including TFIDF/theorem-data setup. Per-call `public_seconds` includes the
  complete selection boundary; component clocks cover setup, features and
  combined scoring/dependencies. There is no unsupported split of scoring from
  dependency expansion. Later `post_load_seconds` are cumulative, not cold calls.
- Batch: all goals including the first again, plus JSON/proc-I/O emission.
  Warm events are actual repeated public calls, not precomputed rankings.
- `/proc/self/io` per-result cumulative snapshots report Linux `read_bytes` /
  `write_bytes` and `rchar` / `wchar` (the latter include cached I/O). Optional
  failure is `null`. GNU time reports whole-process peak RSS in KiB and I/O
  filesystem blocks, **not bytes**. Those totals include post-timing audit output
  and therefore are not selector-only RSS/I/O. No per-component RSS guarantee.
- `*.audit.jsonl`: exact admitted candidate order/duplicates/features/weights and
  dependencies; current theory/ancestry, namespace tag and feature/hash schema;
  raw DB/namespace traversal with goal-equivalence groups, aliases, string
  features and freshness; per-goal pre-dependency and expanded rankings.
  Auditing occurs **after all timed calls**, never to prewarm the first call.
  Final output capture and audit are still included in total process wall/RSS.

Plans pin source/runtime/inputs and record observable machine/cgroup limits.
Plans cannot be relocated: execute the frozen original or freeze a new plan.
This prevents a copied plan from consuming unverified relative input files.
Only immutable inputs are hashed; unrelated worktrees/jobs are not policed.
`*.started.json`, raw logs, resource files and `*.json` receipts retain every
attempt. Before any child launch, restart validates the entire artifact set:
only a contiguous, fully verified success prefix may be skipped. A failed or
incomplete row, or artifacts after an unstarted row, reject the restart without
changing the old artifacts or launching a child. Symbolic links in run
artifacts are rejected, including broken links. A newly failed row is recorded
and stops the run before any later row is launched.
Fixes/new attempts require a new declared plan/output directory. There is no new
checkpoint service. Timeouts kill only that trial's private process group.
`run` exits nonzero if any encountered row failed or was interrupted; an
intentional `--max-rows` stop leaves the remaining observations pending.

TASK_03 validates harness semantics/dispatch/restart on the fixture only.
TASK_04 owns full-profile observations, numerical/noise/aggregation rules and
contract adoption; none of these samples certifies baseline performance.
