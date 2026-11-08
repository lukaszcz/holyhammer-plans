# Task 31: lightweight learning with baseline-level selection performance

Current status: the user authorizes Task31 to proceed without recovering
unavailable historical artifacts. Current inputs and evidence must still be
independently specified and qualified against applicable task requirements.
TASK01 through TASK17 are accepted. TASK18 is in progress: functional
integration passes for its recorded runtime, while numerical performance
acceptance remains open. Later tasks await accepted predecessor evidence.
See [current progress](tasks/PROGRESS.md) and
the [preservation audit](tasks/evidence/TASK_01/CURRENT_REAUDIT.md). Current
main differs from the earlier replacement lineage; prior source, semantic and
timing results apply only to their recorded identities, not current main.

Historically, source `003065a55` passed benchmark006's 512 latency and 66
reference-validity checks, and TASK23 froze certification003. TASK24 V11 later
passed its recorded cold comparisons; it is historical evidence, not current
checkout certification. Earlier failures and missing raw material remain
unchanged. TASK25's changed-state diagnostic found regressions on its measured
candidate. See [TASK22 reconciliation](tasks/evidence/TASK_22/reconciliation/REPORT.md),
[TASK24 outcome](tasks/evidence/TASK_24/ram-v11/OUTCOME.md) and
[TASK18 acceptance](tasks/evidence/TASK_18/reference-refresh-004/ACCEPTANCE.md).

The adopted [fresh-reference amendment](tasks/REFERENCE_REFRESH.md) permits
progress without the 26 missing historical reference files. It replaces the
requirement to compare against both historical natural3 groups with a new,
predeclared pinned-reference/candidate epoch. It does not reconstruct history,
waive failures or change the
[v1 performance requirements](tasks/evidence/TASK_04/CONTRACT.md). The
[prospective population amendment](tasks/POPULATION_AMENDMENT.md) permits
independently qualified current inputs when old exact material is unavailable.
Its adopted revision explicitly removes three historical population-derived
count floors; fixed profile, substantive representativeness, exact comparison,
and all numerical performance gates remain. All current qualification gates
must pass before timed comparisons.
All retained evidence, inputs and reproducibility archives must live under
`.agent-files/`; `/tmp` is disposable scratch only. Historical component
acceptances remain evidence for their recorded identities, not current
integration or final certification. See [current progress](tasks/PROGRESS.md).
The [common task contract](tasks/TASK_INDEX.md) authorizes autonomous local
TASK_01–27 execution after predecessor evidence passes, without owner approval
or resume receipts. Old TASK_32 and out-of-scope effectiveness runs stay paused.
Operational work is sandbox-scoped: no host ownership, worker-stop or exclusive-
machine receipt is required. Product correctness and evidence gates remain.

## 1. Decision and scope

Restore a small premise-selection path based on the existing HOL theorem
database, feature extraction and kNN implementation. Design incremental
learning around that path from scratch. Remove the current persistent
selection platform from the product rather than adding another fast path
inside it. Preserve independent prover, translation, scheduling,
reconstruction and evaluation improvements.

Performance is a release requirement for **every supported selector**, with
empty and nonempty learning state. A method that is substantially slower than
matched `develop` kNN is not an acceptable implementation. A fast ticket,
background job, partial ranking or silent substitution of kNN for a requested
method does not satisfy this requirement.

The original kNN path is the starting point, not a claim that its unmeasured
cold cost is negligible. Measure it before selecting the replacement design.
The old ten-second batch ceiling is insufficient as the primary requirement:
the reference may be much faster.

This replaces the implementation strategy in the earlier Task 31 plan.
Requirements tied specifically to canonical catalogs, prepared image banks,
layered snapshots and their cache hierarchies are not requirements for the
replacement. Historical task completion and evidence remain historical;
they do not force those components into the new product.

## 2. Established facts and remaining uncertainties

- Main `holyhammer` is at `5652a314a9aa7990eed191f17f77a75bf9ac7ba3`.
  The stopped Task 31 implementation is committed at
  `1757e2270387de6bc6d81767a4797b055bddb155` in its separate worktree.
- The local `origin/develop` reference is
  `cccaa27d7099cbadc886983020cbe745db7793f3`. Pin the actual reference used
  by the benchmark; do not silently move it during a comparison.
- `src/AI/machine_learning/mlNearestNeighbor.sml` is unchanged between that
  reference, main and the stopped implementation. `mlThmData.sml` matches
  develop/main but differs in the stopped implementation (namespace indexing,
  capture/snapshot and delta/currentness helpers). See the exact blob IDs in
  [TASK_01's inventory](tasks/evidence/TASK_01/INVENTORY.md).
  TASK_03 must pin the develop sources and audit relevant dependencies;
  stopped capture helpers are not a source-identical reference.
- Original `holyHammer` calls `create_thmdata`, extracts goal features and
  calls `thmknn_wdep`. Ancestor theorem features are cached; current-theory
  and namespace facts are incorporated, and frequency weights are computed.
  It performs no iterative model training.
- The current public path creates/captures a learning service before ranking.
  The new experimental path added additional source, artifact and lifetime
  machinery around the selectors.
- Latest experimental image production succeeded. Its diagnostic completed
  only 3 of 32 rankings before a workspace failure in MeSh. Capture took
  about 6.286 seconds. This is neither acceptance nor a matched comparison
  with `develop`. Final acceptance observations remain 0/80 under the old
  protocol; its warm/reference stages were not completed.
- A read-only histogram found only 18.44% unit counts in the NB baseline.
  The proposed unit-count optimization was not implemented and is not a
  justification for another format or production pass.

TASK_04 resolves baseline scale, candidate/order parity and adapter overhead:
see its [report](tasks/evidence/TASK_04/REPORT.md). Natural public kNN takes
~18.7s process-to-first, ~2.3s post-load first, ~53–113ms warm on the full fixed
profile. Identical-input TSV results agree exactly, but repeated frequency
reconstruction inflates adapter warm cost and is not the acceptance denominator.
Additional selector costs remain to be measured in their bounded tasks; do not
infer them from the combined four-selector benchmark.

## 3. Performance contract and comparison protocol

### Matched reference

Use the verified fixed corpus and goals when available. If historical bytes are
unavailable, predeclare and independently qualify fresh inputs meeting the
applicable representativeness and comparison rules. Retain their identities,
preserving comparison workload and contract coverage.
No prover invocation is needed for
the selection benchmark. Record the exact theory closure, current theory,
namespace, candidate names/order/duplicates, feature schema, premise limit,
dependency expansion, kernel/runtime, executable and machine configuration.

Produce two clearly labelled views when necessary:

1. **Natural `develop` kNN:** its actual `create_thmdata` and
   `thmknn_wdep` path, including its normal duplicate policy and setup.
2. **Matched-candidate kNN reference:** the source-identical scoring and
   dependency code with the replacement's exact candidate input. This
   isolates integration overhead. If run in an expanded runtime, explicitly
   say so; it is not a measurement of a stock `develop` executable.

If the natural and replacement populations differ, explain the difference
and compare outputs only after matching the relevant semantics. The adopted
current-context reference rule in tasks/POPULATION_AMENDMENT.md applies when
cross-revision theorem bindings are unavailable in the candidate context. Do
not quietly remove aliases or change candidate order to obtain agreement.

For each method compare the same goals and requested premise counts against
kNN. Compare one method's workload with the corresponding kNN workload;
do not compare four selectors' total with one kNN run.

### Boundaries and adopted numerical gate

TASK_04 [contract v1](tasks/evidence/TASK_04/CONTRACT.md) and its
[numerical manifest](tasks/evidence/TASK_04/contract-v1.json) are normative
for exact boundaries, final counts, arithmetic, state/growth cases and noise
controls. The [fresh-reference amendment](tasks/REFERENCE_REFRESH.md) specifies
new engineering reference sampling/validity. The prospective population
amendment governs fresh inputs when exact historical material is unavailable.
The v1 performance thresholds, sample counts, state/growth cases and workload
boundaries remain; apply the amendment's adopted population-floor and
current-context reference exceptions alongside the remaining correctness and
coverage gates. Preserve v1 files and historical checkers unchanged; implement
the new epoch separately. The general requirements below
are retained; v1 supersedes provisional wording, not the <=1.10 ceiling.

Measure cold process-to-result and post-theory-load first-result latency,
including feature/model setup and any learning-state restore. Separately
measure warm public calls on an unchanged library. Also record batch latency,
peak RSS, bytes read/written, and update/restart cost. Report preprocessing
and data attachment during loading; moving work before a timer is not a gain.

The target is parity with `develop` kNN. The adopted operational ceiling is
**1.10 times the matched baseline median and p95**, for each method and normal
state, on both cold and warm boundaries. TASK_04 froze measured contract v1
autonomously before replacement implementation; never raise its ceiling or add
an absolute allowance in response to a failing result. Calibrate
timer noise using repeated baseline observations rather than adding a
large arbitrary absolute allowance. Report per-goal regressions as well as
aggregate distributions; a cheap-goal majority must not hide slow cases.

Start with three fresh observations per comparison arm plus actual repeated
warm calls to establish scale and correctness. This is an engineering screen,
not a p95 certificate. Advance only if it supports the architecture choice.
Use at least twenty fresh observations per final comparison arm and twenty
warm observations per selected goal/method. Reuse observations when their
runtime, inputs and timing conditions genuinely match the final protocol.

Contract v1's final matrix covers all four methods with empty, 1,024, 4,096
and 8,192-observation normal states. Each arm has 24 balanced fresh processes
and 480 actual warm calls per goal, before justified equivalent-arm sharing.
Recovery/corruption/changed-state cases have targeted checks and explicit costs.
The old artifact-specific four-condition/80-run matrix is retired, not
satisfied. TASK_23 freezes final identities/remaining counts/cost without
changing v1's protocol. A method following another selector is not cold.

## 4. Replacement architecture

### Selection core

Keep one compact, immutable view of candidate theorem features and their
ordinary dependencies, using the existing ML representations where possible.
Reuse the existing kNN scoring and dependency expansion. TASK_03's pinned
source audit and independent fixture establish input-order-sensitive score-heap
ties, not lexical tie-breaking; preserve that actual behavior.
Provide MePo, NB/MaSh and MeSh adapters only for the data each actually needs.
Construct only requested methods. Reuse common goal features and completed
legs within a real multi-method request through a general API.

The public entry point must choose the requested selection work before
initializing learning facilities. A kNN or MePo request must not create an
NB model, restore learned counts or start a learning worker. Preserve current
prover scheduling and reconstruction around that entry point.

Use a small, explicit invalidation rule for theorem/context changes. Reuse
unchanged ancestor data; update newly loaded theories and current/namespace
facts through the actual HOL interfaces. An ancestry-name-only cache is not
proof of freshness after redefinition or context restoration. Validate
selected theorem bindings before handing them to the prover. Do not replace
these local correctness checks with another global identity framework.

Build-time feature caching is an option only if the matched benchmark shows
it is needed and its total build/load/selection cost is worthwhile. It is not
a reason to retain the existing catalog/image pipeline.

### Learning core

Supported methods are kNN, MePo, NB/MaSh and MeSh. Retained distinct-proof,
verified-evidence and revision-compatibility semantics and state/growth
requirements are recorded in
[TASK_02 decisions](tasks/evidence/TASK_02/DECISIONS.md). The agent adopts
explicit human acquisition and explicit save, in-memory acceptance distinct
from durable save, single-writer caller-serialized access, volatile reset
until save, and retained inactive incompatible evidence. These explicitly
replace historical automatic-save, multiwriter and durable-reset guarantees;
no owner receipt is needed. Formats wait for TASK_16 and M3 success.

Learning consumes verified proof observations and updates sparse counts for
affected features and premises. It does not rebuild the unchanged library.
Keep the learning representation and update algorithm independent of files,
worker management and proof-production scheduling. Define duplicate handling,
reset and incompatible-theory behavior in a small API with observable results.

Additional proof observations affect the learned selector. They do not create
anonymous kNN neighbors or silently change ordinary kNN dependency semantics.
First demonstrate useful, bounded incremental updates in memory on realistic
state sizes. State size and maximum supported growth must be declared;
performance may not depend on silently dropping observations.

For cross-session learning, add the smallest sufficient persistence boundary:
one versioned representation of the learned delta, with schema/revision
compatibility and an atomic save/load operation. Use existing filesystem
helpers. Persist learned information that cannot be recovered from theories;
do not serialize the whole theorem library into a second database. Keep
storage calls out of ranking. The saved delta must restore within the same
normal startup budget, with integrity/compatibility checks at load.

Choose bounded atomic replacement or a simple append format based on measured
delta size and save cost. Do not add both, journal-tail indexes, compaction
services or background workers speculatively. Specify the chosen durability
point explicitly: an accepted in-memory update and a successful durable save
are distinct results. Saving is explicit and caller-serialized under TASK_02;
no automatic durability or concurrent-writer support is required. Legacy stores
are unsupported; optional offline migration is outside this local series.
Normal startup must not discover and reconstruct old stores automatically.

### Components to remove from the product path

Retire the existing whole-library canonical evidence runtime, prepared
selector/prediction/image banks, layered integer/model caches, source-admission
framework, snapshot-plus-tail restoration platform, per-access allocation
permission ledgers and learning-service worker/lifecycle orchestration.
Audit actual dependencies before deleting files. Retain small general-purpose
helpers only when another live feature needs them; retaining a helper is not
permission to keep its surrounding platform reachable.

Preserve prover support, encodings, translations, scheduling, proof checking,
reconstruction/minimization and unrelated evaluation improvements. Use focused
changes at call sites and build dependencies; do not revert mixed commits
wholesale or reset the branch to `develop`.

## 5. Ordered implementation milestones

| Milestone | Work | Exit evidence |
|---|---|---|
| M0: preservation | Audit extant material and record losses; supersede old commands. No worker-stop gate. | Preservation inventory and reconciled policies. |
| M1: establish reference | Audit the natural call path and relevant source dependencies. Implement the smallest selftest-based benchmark adapter; measure matched cold/warm kNN. | Reproducible baseline, exact population/output comparison, overhead breakdown, frozen performance contract. |
| M2: restore direct selection | Remove mandatory learning-service capture from ordinary selection; wire original kNN into the current public/prover path. Keep development isolated from preserved work. | Original kNN output parity, targeted freshness/context/namespace tests, matched latency within budget. |
| M3: prototype lightweight methods and learning | Implement the in-memory delta API and only required per-method data. Measure each method early on the full fixed profile. | Exact intended ranking/update semantics and passing engineering performance for every supported method and nonempty state. |
| M4: add minimal persistence and remove obsolete code | Add the chosen single persistence boundary; test save/load/reset/incompatibility; delete the retired platform and build/public dependencies. | Restart parity, bounded update/restore cost, no hidden old-platform dependency, preserved prover workflow. |
| M5: integrate and certify | Review one coherent replacement, resolve valid findings, reuse earlier evidence, freeze inputs/runtime, run final comparison matrix and user workflow. | Independent report meets all semantic, performance and integration requirements. |

M1 must precede choosing new storage formats or replacing selector kernels.
M2 must be usable and measurable before M3 grows. M3 must demonstrate speed
before persistence is added. If a method fails, reject that implementation
and reconsider its data/algorithm requirements; do not surround it with more
infrastructure or silently disable its requested behavior. If it cannot meet
the requirement, report that honestly and keep Task 31 incomplete.

Expected edit seams include `holyHammer.sml`, `hhLearn.sml`, selector adapters,
the learning integration hooks and HolyHammer build/selftest dependencies.
The legacy `mlNearestNeighbor`/`mlThmData` interfaces are the reference. Avoid
modifying shared TacticToe behavior just to make HolyHammer faster.

New implementation work branches from pinned `origin/develop` and incorporates
the independent completed improvements needed by HolyHammer. Preserve the
stopped experimental branches rather than using their machinery as the new
architecture's foundation. Land small coherent commits with explicit scope.

## 6. Validation and work discipline

- During development, test changed contracts through `selftest.sml`. Batch
  edits before builds. Use a small independent scoring/update oracle and
  actual public-entry integration tests; avoid tests that merely mirror code.
- Cover duplicate and aliased names, ordering/ties, dependency expansion,
  empty/nonempty delta, update/reset, new and changed theories, namespace and
  context restoration, save/restart, malformed/incompatible data, read-only
  state, interruption and exceptions. Put concurrency tests at boundaries
  that actually support concurrent use.
- Reuse applicable kernel, platform and prover evidence. Run broader checks
  only for affected dependencies or missing integration coverage. Document
  the concrete invalidation reason before repeating an expensive check.
- After every implementation agent finishes, use an independent reviewer to
  check correctness, completeness, maintainability and applicable task and
  agent instructions. Validate every finding and fix every valid issue; do not
  defer valid findings. Review the resulting fixes independently as required.
  Do not rerun production merely to discover identical output.
- Serialize agent-controlled timed trials, builds and bulk work; use observed
  sandbox/cgroup limits and conservative heap headroom. The historical 32 GiB
  observation is not a current guarantee; 24 GiB is a ceiling, not a presumed-
  safe allocation. No host-wide process census, resource reconfiguration,
  cache flush or exclusivity receipt is required. Record observed interference/
  noise and reject unreliable timings under the frozen protocol. Record
  unsupported optional resource metrics rather than adding privileged tooling.
- Await task-launched processes only. Retain all non-temporary plans, raw
  outputs, logs, checkpoints, fixed inputs and consumed source/runtime archives
  under `.agent-files/`, including large artifacts. `/tmp` is periodically
  cleaned and may hold only disposable scratch intended for deletion. Preserve
  and verify necessary predecessor evidence found only there before reuse;
  lost material requires explicit replacement coverage, not a false reuse
  claim. Record relative paths and hashes. Emit compact conclusions and keep
  one current progress entry rather than contradictory priority sections.
- Remove exact owned scratch after joins. Preserve source commits, useful
  inputs and necessary raw evidence; obsolete exported binaries are
  expendable once their source/hash/results and replacement are retained.

## 7. Completion and scope reconciliation

Task 31 completes only when ordinary public selection and lightweight learned
selection satisfy the adopted relative performance contract, all requested
methods behave correctly, restart/update behavior passes, and the retired
platform is absent from the product dependency path. Report both improvements
and remaining overhead against the actual reference.

The [TASK_02 reconciliation](tasks/evidence/TASK_02/DECISIONS.md) aligns active
TASK_31, Phase 4 architecture/performance and later dependencies. It explicitly
supersedes artifact constraints and adopts minimum durability/concurrency and
learning policies. L1/D1–D5 are agent-made decisions, not approval requests;
A1 resume receipts are not required for local TASK_03–27. Accepted predecessor
evidence unblocks each successor. TASK_04 previously froze the measured v1
contract; its evidence must be qualified for the consumed runtime before
replacement implementation or acceptance. TASK_15 all-method success still
precedes TASK_16 persistence design. Actual missing evidence or inconsistent decisions
block work, not missing human sign-off. This does not resume old experiments.

Keep the fixed theorem/goal corpus and completed experiment outcomes where
available; qualify any fresh inputs required for new work. Task 32's original
epoch identity is recorded, but its runtime, checkpoint and journal are
unlocated. Do not claim those bytes are preserved or resume that same epoch
without the original state. Any new experiment requires its own declared
epoch. Task 34 audits the resulting product
and documentation. Do not mark historical checkpoints as Task 31 acceptance.

## 8. Preservation record

The stopped implementation, its reviews and its produced data are useful
reference material, not the preferred design. See
`tasks_phase_4/REASSESSMENT_CHECKPOINT.json` for durable Git refs and retained
locations. Historically recorded identities include prediction root
`4ac3a952…`,
image root `b72961b5…`, registry `9dcad1f1…` and consumer `aae52bde…`.
The last query-reuse proposal was not implemented. No benchmark or new
implementation was run while writing this plan.
