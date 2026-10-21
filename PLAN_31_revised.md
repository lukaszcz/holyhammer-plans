# Task 31: lightweight learning with baseline-level selection performance

Status: revised implementation plan; implementation is stopped. This document
records the owner's decision to replace the existing learning machinery and
sets the sequence for doing so. It does not authorize resuming the paused run.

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
- `src/AI/machine_learning/mlNearestNeighbor.sml` and `mlThmData.sml`
  are unchanged between that reference, main and the stopped implementation.
  Audit their relevant dependencies when constructing the reference harness.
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

Unknowns to resolve first: actual `develop` cold/warm kNN cost; differences
in candidate populations and ordering; integration overhead on identical
inputs; and the cost of each additional selector without the learning
platform. Do not infer these from the combined four-selector benchmark.

## 3. Performance contract and comparison protocol

### Matched reference

Use the existing fixed corpus and goals. No prover invocation is needed for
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
and compare outputs only after matching the relevant semantics. Do not
quietly remove aliases or change candidate order to obtain agreement.

For each method compare the same goals and requested premise counts against
kNN. Compare one method's workload with the corresponding kNN workload;
do not compare four selectors' total with one kNN run.

### Boundaries and proposed numerical gate

Measure cold process-to-result and post-theory-load first-result latency,
including feature/model setup and any learning-state restore. Separately
measure warm public calls on an unchanged library. Also record batch latency,
peak RSS, bytes read/written, and update/restart cost. Report preprocessing
and data attachment during loading; moving work before a timer is not a gain.

The target is parity with `develop` kNN. The proposed operational ceiling is
**1.10 times the matched baseline median and p95**, for each method and normal
state, on both cold and warm boundaries. This ten-percent allowance is a
planning proposal to make “not substantially more” testable, not an owner-
approved measured result. Freeze the numerical contract before replacement
implementation; never raise it in response to a failing result. Calibrate
timer noise using repeated baseline observations rather than adding a
large arbitrary absolute allowance. Report per-goal regressions as well as
aggregate distributions; a cheap-goal majority must not hide slow cases.

Start with three fresh observations per comparison arm plus actual repeated
warm calls to establish scale and correctness. This is an engineering screen,
not a p95 certificate. Advance only if it supports the architecture choice.
Use at least twenty fresh observations per final comparison arm and twenty
warm observations per selected goal/method. Reuse observations when their
runtime, inputs and timing conditions genuinely match the final protocol.

The proposed final matrix covers every method with empty learning state and
with the declared representative nonempty state. Recovery/corruption and
changed-state behavior get targeted integration cases and explicit timings.
This replaces the old artifact-specific four-condition/80-run matrix when
the revised plan is adopted; do not silently call the old matrix satisfied.
Write down the final sample count and expected elapsed cost before running
it. A cache-warmed method following another selector is not a fresh cold
observation of that method.

## 4. Replacement architecture

### Selection core

Keep one compact, immutable view of candidate theorem features and their
ordinary dependencies, using the existing ML representations where possible.
Reuse the existing kNN scoring, lexical ties and dependency expansion.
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
are distinct results. If automatic durability or concurrent writers remain
required, design that small boundary explicitly before claiming support.
Legacy store migration is an explicit offline import, if retained at all;
normal startup must not discover and reconstruct old stores automatically.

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
| M0: preserve and freeze | Checkpoint all existing source branches, preserve diagnostic inputs/results, stop workers, mark earlier commands superseded. | Clean source worktrees, durable refs, preservation inventory; no active implementation. |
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
- Use one independent review for a coherent implementation. Validate and
  batch its findings; avoid repeated review/fix/handoff rounds for small
  corrections. Do not rerun production merely to discover identical output.
- Keep timed trials isolated from builds and bulk work. The observed cgroup
  limit is 32 GiB despite the earlier 50 GiB request: one heavy process with
  at most a 24 GiB heap until actual limits are rechecked. Use available cores
  for genuinely independent light work, not overlapping timed trials.
- Wait for completion notifications. Retain raw outputs and emit compact
  conclusions. Keep one current progress entry rather than accumulating
  contradictory “CURRENT PRIORITY” sections.
- Remove exact owned scratch after joins. Preserve source commits, useful
  inputs and necessary raw evidence; obsolete exported binaries are
  expendable once their source/hash/results and replacement are retained.

## 7. Completion and scope reconciliation

Task 31 completes only when ordinary public selection and lightweight learned
selection satisfy the adopted relative performance contract, all requested
methods behave correctly, restart/update behavior passes, and the retired
platform is absent from the product dependency path. Report both improvements
and remaining overhead against the actual reference.

Before execution resumes, align `TASK_31`, the Phase 4 architecture/performance
sections and later-task dependencies with this plan. In particular, explicitly
replace obsolete artifact-specific acceptance conditions and decide the
minimum durability/concurrency behavior of the lightweight persistence API.
These are visible specification changes, not exceptions buried in code.

Keep the fixed theorem/goal corpus and completed experiment outcomes. Task 32's
stopped experiment retains its exact source/runtime epoch; do not resume it
with the replacement silently substituted. Any new experiment on the new
learner requires its own declared epoch. Task 34 audits the resulting product
and documentation. Do not mark historical checkpoints as Task 31 acceptance.

## 8. Preservation record

The stopped implementation, its reviews and its produced data are useful
reference material, not the preferred design. See
`tasks_phase_4/REASSESSMENT_CHECKPOINT.json` for durable Git refs and retained
locations. Current experimental identities are prediction root `4ac3a952…`,
image root `b72961b5…`, registry `9dcad1f1…` and consumer `aae52bde…`.
The last query-reuse proposal was not implemented. No benchmark or new
implementation was run while writing this plan.
