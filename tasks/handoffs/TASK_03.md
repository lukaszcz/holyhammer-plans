# TASK_03 — reference harness handoff

**Resource correction:** the generated selftest wrapper did not forward the
`--maxheap=1024` argument in semantic run 012 or fixture-execution-002. Their
recorded semantic outputs do not establish a 1 GiB HOL heap cap. See the
[source audit](../evidence/TASK_03/HEAP_BOUND_FINDING.md).

**Current accepted status:** TASK03 landed on main as `1be65e985`. TASK04 is
unblocked and not started. Acceptance is for the small reference harness and
its recorded identities, not full-profile timing or a performance contract.

The pinned-develop provider checkout at HEAD `4412c61b667836afeb6402f6be20b03a771a4692`
compiled the local harness and passed 14 selftest assertions; see the
[build/selftest receipts](../evidence/TASK_03/reference-provider-build-run-001/).
The [direct provider fixture](../evidence/TASK_03/direct-provider-fixture-run-001/)
used harness source `89fd3e5ff3ed8de8ebb156cdf2743d53732284e1`: freeze,
one-row stop, resume and live verification passed, covering two fresh
processes per arm, two warm rounds and unchanged first-row receipts. It used
an expanded selftest runtime, not stock-develop executable timing. The
[direct provider Python run](../evidence/TASK_03/provider-python-direct-001/)
recorded 24 tests `OK`, zero exit and an unchanged source inventory.

Main `1be65e985` differs from the tested `89fd3e5ff` harness only in README and
RECOVERY documentation. README bytes are part of the frozen runtime identity:
the recorded plan cannot resume against changed documentation bytes. A new
execution needs a new freeze and applicable runtime/source qualification. The
fixture result does not qualify another checkout, full-profile inputs or a
fresh installation. The declared object graph and `ldd` inputs are not proof
of every dynamically opened file; filesystem caches were not controlled.

The earlier [strict-owner test attempt](../evidence/TASK_03/reference-rebuild-run-002/)
recorded 24 Python tests `OK` and zero test-process exit, but failed its own
strict policy: the owner marked a surviving group after the leader and reaped
three SIGKILLed adopted children. No live/unknown descendants were observed
at its final check; individual PIDs were not attributed to particular tests.
This failure is retained, not recast as a strict-owner pass. See the
[scoped evidence note](../evidence/TASK_03/reference-compile-continuation-003/TEST_EVIDENCE.md).
The separate successful provider Python receipt is described above.

The original historical runtime and fixed suite/input bytes remain missing;
no reconstruction or historical observation recovery is claimed. TASK04 must
follow the population amendment and audit existing contract and observations
against the current reference before reuse. Old TASK32 remains paused.

## Historical handoff (prior source and runtime)

**Historical result:** the earlier TASK03 harness was reported complete. Its
receipts and claims below apply only to that recorded runtime and do not
supersede the current acceptance evidence above.

## Commits / scope

- `e1047fab7`: one-line Poly theorytool bootstrap prerequisite, loading
  `theoryfiles` before `theorystats`; fresh pinned builds otherwise fail.
- Harness landing commit containing this handoff on `task03-reference-harness`.
  Branch base is actual local `origin/develop`
  `cccaa27d7099cbadc886983020cbe745db7793f3`, plus accepted documentation
  predecessor cherry-picks (`0a77a1f65`, `20fc4bae0`, `59cb82934`).
  PR target: develop. Main/stopped source refs are unchanged.

Implementation: `src/AI/machine_learning/reference/`:
`Reference.sml`, directory `selftest.sml`, `Holmakefile`, `driver.py`,
`test_driver.py`, [README](/tmp/holyhammer-task03-reference/src/AI/machine_learning/reference/README.md).
This ignored continuity copy points to the retained implementation worktree;
the committed handoff uses its checkout-relative README link.
No shared selector, feature extractor, kernel or TacticToe semantics changed.
The plan/TASK_07 now correctly describe develop's actual input-sensitive,
score-only-heap ties, not lexical tie-breaking.

## Interfaces and boundaries

- Natural selection: actual `create_thmdata ()` -> `fea_of_goal true` ->
  `thmknn_wdep`. Every warm call includes the public setup sequence.
- Matched selection: explicit ordered `(name, sorted feature vector)` rows,
  duplicates/aliases unchanged, pinned TFIDF plus the same public scorer and
  ordinary HOL dependency resolver. Caller supplies later replacement inputs;
  none are chosen here. Matched-natural parity is tested independently of
  the intentionally different small matched fixture population.
- `driver.py validate-fixed` validates the original 279-theory order and eight
  readiness goals/32 method rows, exporting each goal/limit once. It reads no
  experiment results or old model/base/service initialization.
- `freeze` creates an immutable plan with source/runtime/input SHA256s,
  declared current theory, explicit memory/GC limits, machine/cgroup ancestor
  observations, cache labels and finite planned rows. `--profile fixed` uses
  that full dispatch; `--arm` permits independent natural/matched plans;
  `--candidates` accepts later exact inputs and `--paths` ordinary compatible
  theory object directories. Full theory-runtime qualification is TASK_04's
  observation work, not claimed from the small fixture.
- `run` executes serial fresh processes, preserves start/failed/interrupted
  receipts, logs, resources and pending rows. Same-plan restart never replaces
  a failed row. Exit is nonzero for encountered failures/interruption.
- Exported audits include raw and admitted candidate order/duplicates/aliases,
  namespace and closure/current theory, features/schema/weights/counts, ordinary
  dependencies and pre-/post-dependency rankings. Timers cover parent process-
  to-first-result (including restore/dependency load), explicit theory/current/
  namespace setup and attachment, post-load first-result, real warm public
  calls and batch. Linux proc I/O snapshots and GNU time RSS/block-I/O are
  labelled with their limitations. Audit overhead is after public timings but
  included in whole-process resource totals.

Both arms are explicitly **expanded selftest runtime, NOT stock-develop
executable timing**. The selector/dependency sources are byte-identical to the
pin; the inherited normal HOL heap makes the actual closure bigger than the
fixture's requested `bool`. Fresh process, unknown OS/filesystem caches; no
cache eviction, host census or exclusivity claim. Actual measured parent cgroup
limit is 32 GiB, fixture maxheap only 1024 MiB (one GC thread), not a full-profile
memory qualification.

## Commands / accepted evidence

Runtime checkout `W=/tmp/holyhammer-task03-reference`.
Raw root `E=/tmp/holyhammer-task03-evidence` (retain both).
Detailed commands, acceptance mapping, source audit, metric limits, failures and
reuse decisions: [AUDIT.md](../evidence/TASK_03/AUDIT.md).
Compact manifests/results: [coverage.json](../evidence/TASK_03/coverage.json),
[fixed-dispatch.json](../evidence/TASK_03/fixed-dispatch.json),
[final plan](../evidence/TASK_03/fixture-plan.json),
[raw inventory](../evidence/TASK_03/raw-inventory.json).

Accepted checks:

1. `poly < tools/smart-configure.sml`, then
   `bin/build -t --seq=tools/sequences/upto-parallel` from `W`: pass after the
   bootstrap prerequisite; failed/interrupted earlier logs retained.
2. From `W/src/AI/machine_learning/reference`: plain `../../../../bin/Holmake`,
   `./selftest.exe --gcthreads=1 --maxheap=1024`: 12 independent assertions pass.
   Weighted scoring, non-lexical ties/order, duplicate names/saved/namespace
   aliases, checked-proof deps, expansion/dedup/limit, actual repeated public
   calls and matched-natural explicit-population parity.
3. `python3 -m unittest -v test_driver`: four tests pass (manifest/vector
   validation, identity mutation rejection and failure/interruption/restart).
4. README fixture freeze/run workflow: final `E/fixture-plan-v3`, two fresh
   processes per labelled arm, each with first, batch and two actual warm
   rounds. `python3 test_driver.py --live ...` passes independently specified
   output/capture expectations and byte-identical audits across fresh processes.
5. Restart after `--max-rows 1`: pending three rows finish and first receipt
   hash is unchanged. Missing-binding fixture fails visibly, then restart
   exits 1 without changing/replacing its failed receipt (`failure-runs-v3`).
6. Original fixed manifests pass, and `check-dispatch-v3.py` exercises both
   actual `--profile fixed` branches on a small independent bool/TRUTH fixture.
   The initial missing-current-theory failure is retained; final dispatch creates
   declared `ReferenceContext` during loading and tests TRUTH -> T_DEF.
7. Directory h4pedant and `git diff --check`: pass.

No full-input run was made, so there are **zero TASK_04 full-profile reference
observations** to count here. Natural fixture has 5,301 admitted candidates;
matched fixture has four explicit rows. They are correctness/dispatch samples,
not a performance ratio. No p95 or numerical contract is adopted here.

## Reuse, next task and scratch

Reuse the unchanged-kernel/library broad passing build and final semantic tests
within their declared identities. New selector/learning runtime work will need
its own integration checks. All attempted runs, including compile/build/dispatch
failures and superseded small smoke source variants, remain under `E`; only v3 driver plans/logs (plus unchanged v2 SML
selftest/build logs) are current-runtime acceptance evidence. Frozen plan
relocation is rejected, so the committed plan identity copy is not itself an
executable relocated plan; run the original retained plan or freeze anew. New plans are required for
changed consumed inputs/runtime; task transitions alone do not invalidate tests.

TASK_04: use the documented full fixed dispatch with a declared compatible
ordinary theory runtime, collect full-profile natural/matched observations,
settle the exact candidate/context comparison and freeze numerical/noise/
aggregation/state-growth protocol before replacement implementation. Preserve
actual ties/aliases and include restore/setup. The provisional <=1.10x median
and p95 ceiling is unchanged. This is the next task's scope, not uncompleted
TASK_03 work.

Retain owned `W` (branch/source plus built runtime) and `E` (about 239 MB raw
attempts/audits) because frozen plans consume them and TASK_04 may reuse them.
Do not delete another task's source/runtime/store or manage historical workers.
Three task-owned `/tmp/task03-*.txt` source-view files are removed
once reading finishes; no other scratch cleanup is required. Original main
worktree receives compact task documents for continuity, not a wholesale source
reset or import of the stopped implementation.

## Preparatory recovery addendum

The historical handoff above describes the earlier runtime and must not be read
as evidence that its now-unlocated runtime or fixed inputs were recovered.
Separately, a new pinned-develop worktree has produced a clean integration
process, a reference compile and a 12-check semantic selftest; their identities,
retained audit failures and limits are in
[RECOVERY_SEMANTIC_012.md](../evidence/TASK_03/RECOVERY_SEMANTIC_012.md).
At that earlier stage this was preparatory semantic evidence only; TASK03
was not yet accepted, and no benchmark or full-profile observation was made.
The graph after selftest was compared in memory but was not saved separately.
