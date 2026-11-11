# TASK_02 — adopted lightweight policies and specification reconciliation

**Current status:** these policies remain adopted; their prior acceptance and
the implementation statements below concern their recorded historical epoch.
TASK01 preservation and TASK02 reconciliation are accepted; TASK03 is
unblocked and in progress. The user waives recovery of unavailable historical
artifacts as a local Task31 prerequisite; missing bytes are not
claimed recovered. New inputs and evidence must still meet the applicable
representativeness and comparison rules; see the
[current preservation audit](../TASK_01/CURRENT_REAUDIT.md).
TASK04 later froze contract v1, so the <=1.10x median/p95 limit is no longer a
provisional policy choice; its evidence must be requalified for current source
without weakening it. Old TASK32 remains paused and its original runtime,
checkpoint and journal are not presently located.

Status: **Decided autonomously under TASK_02 and the common contract.**
The earlier L1/D1–D5 approval requests and A1 resume gate are superseded by
[TASK_02](../../TASK_02_specification_reconciliation.md) and the
[common contract](../../TASK_INDEX.md). No owner receipt is required. Local
TASK_03–27 proceed on accepted predecessor evidence, not human intervention.
Old TASK_32 and out-of-scope effectiveness experiments remain paused.
No build, selftest, benchmark, artifact production or experiment was run.

## Authority and retained learning intent

The [revised plan](../../../PLAN_31_revised.md) records the replacement
direction: direct HOL theorem-data selection, lightweight sparse learning,
every method competitive with matched develop kNN, independent prover and
evaluation improvements preserved, old platform removed. TASK_02 and the
current common contract delegate local policy decisions and execution to the
agent. These are agent-made decisions, not invented historical owner approvals.

[Historical Phase 4 §2](../../../PLAN_phase_4.md) records P4-1–P4-5.
Retained learning semantics are:

- P4-1: activate evidence only with exact compatible theory revisions/closure;
  changes can invalidate otherwise unchanged facts.
- P4-3: exact structural assumption/conclusion identity for local/anonymous
  goals, not display names; retain feature variants where extraction differs.
  No new global identity platform is required.
- P4-4: every distinct eligible proof once. Equal evidence merges provenance
  without increasing counts; different premise sets remain distinct.
- P4-5: only reconstruction-verified minimized hammer proofs train. ATP-only
  results, unchecked booleans and failed/incomplete reconstruction do not.
  Preserve human-proof eligibility, broken-versus-empty dependency distinctions
  and complete premise resolution. Live producer work remains Phase 5.
- P4-2's canonical whole-library strings/derived-cache architecture is retired.
  Integrity and explicit extractor/schema compatibility remain required; no
  new learned-delta representation is chosen before TASK_16 and M3 success.

Supported methods remain **kNN, MePo, NB/MaSh and MeSh**. No silent substitution,
retuning or shared TacticToe changes. Construct only requested method data;
kNN/MePo neither load learned counts nor initialize NB/learning facilities.
Verified observations update sparse affected feature/premise counts, not the
unchanged library. Anonymous examples train NB and the learned leg of MeSh,
not kNN neighbors or ordinary human-Dep expansion. Keep score constants,
IDF population distinctions, candidates/order/aliases, deterministic ties
and eligibility. Separate candidate facts, unique feature documents and
distinct observations: another proof of the same goal/feature variant adds
an observation, not an IDF document or candidate self-prior. Independent
oracles and incremental-versus-rebuild tests establish these semantics.

## Supersession map

Numbered sections below historical boundaries in Phase 4 and old TASK_31 are
records, not a second active implementation contract. Their results retain
original coverage/identities; old failures and incomplete work are not passes.
The revised plan and local TASK_01–27 govern the replacement.

| Historical constraint | Replacement obligation |
| --- | --- |
| Phase 4 §§1, 4–5, 7, 10.4: generated bases, canonical catalogs, prepared banks, cache hierarchy, mandatory base tool | Direct HOL theorem-data selection and local freshness/context checks; remove retired product dependencies. No artifact recreation duty. |
| §§6.3, 7.4–7.5: prepared arrays, metadata-only attachment, zero-rebuild/access ledgers | Correct requested-method ranking within the adopted end-to-end relative performance budget. Preserve score/update semantics, not segment machinery. |
| §§9–10: journal/tail/indexed snapshots, compaction, workers, asynchronous tickets and heap lifecycle | Explicit accepted-in-memory and saved outcomes with the single-writer policy below. No queue, 30-second interval, heap-save flush or service orchestration. |
| §12.2 / old TASK_31: <=10-second p95, four artifact conditions, 80 runs | TASK_04-adopted matched-develop contract for every method, empty/nonempty normal state, cold/warm. Old final 0/80 remains historical 0/80. |
| Missing/stale base, old-store replay and automatic migration/reconstruction | Legacy stores unsupported; no automatic discovery/import/restoration. Optional offline migration is outside this task series. |
| Host ownership, worker-stop/join, exclusive-machine and cache-flush gates | Sandbox-observable limits/noise; manage only task-launched processes and owned scratch. No host all-clear, privileged probe or pre-existing-worker cleanup required. |
| §§13–14 / old TASK_34: artifact workflow/audit | Audit actual replacement controls, durable restart and final user workflow; retain independent evaluation and whole-phase closure duties. |

The decisions below explicitly replace historical behavioral guarantees as
well as mechanisms. No storage layout, codec, locking primitive, snapshot/
append choice or service architecture is selected here.

## Minimum behavior: adopted agent decisions

Decision authority: TASK_02 work items 3 and 5 and the common contract.
All rows are **adopted**, not proposals or implementation evidence. Temporal
references to TASK_04 below record the original decision date: contract v1
was subsequently frozen and must be qualified for the consumed runtime.
Synchronous in-memory controls, explicit saving and caller-serialized ownership
are the simplest policy without workers or multiwriter machinery. Incompatible
evidence is retained to preserve useful learning without guessed compatibility.

| ID | Adopted policy and change from history | Testable outcomes / responsible tasks |
| --- | --- | --- |
| L1 | Retain learning semantics above. Human acquisition is an explicit learn/scan of a captured context, not automatic theory hooks. Existing checked-proof consumer delivery uses the same pure update API; no new Phase 5 producer. | TASK_10/12/14: distinct proofs update counts once; duplicates merge provenance; invalid proofs do not train; incremental/rebuild counts and rankings agree. NB/MeSh change while ordinary kNN neighbors/Dep do not. |
| D1 | Acceptance means a complete in-memory generation only. Explicit successful save acknowledges that generation as durably published under declared OS/filesystem sync and atomic-publication assumptions. No unconditional hardware power-loss promise. | TASK_17/18: save/load parity, no partial generation on interruption. Pre-publication failure preserves prior durable state; post-publication sync failure may expose a complete new generation with durability uncertain. Both report error and retain unsaved/uncertain status, never durable success; retry is safe. |
| D2 | Explicit save only: no periodic, shutdown, heap-save or acquisition-triggered saving, no ranking-time storage calls. Human acquisition is explicit per L1. This replaces automatic learning/30-second commit/shutdown-flush guarantees. | TASK_14/18: acquisition/update marks unsaved; restart restores only saved evidence. Memory-only changes may be lost at exit. Successful explicit save makes them survive restart. Docs/scripts require save for cross-session reuse. |
| D3 | One owning mutating session per state path. Caller serializes updates/reset/load/save and queries using mutable session state. Cross-session readers/writers on one path must also be externally serialized; no concurrent read during save, multiwriter merge or misuse detector promised. Independent paths are independent sessions. This narrows historical concurrency support. | TASK_17/18: sequential operations publish complete generations, ranking uses one completed view, save/reopen preserves exact counts. Document exclusive ownership. Concurrent sharing is unsupported, not an untested lock guarantee. |
| D4 | Reset clears all in-memory user evidence, including inactive observations, but not HOL theorem data. Completion is volatile until explicit save. Relearn is reset plus explicit captured-context scan, also unsaved. No stale handle/update may resurrect reset evidence. This replaces durably completed reset. | TASK_14/18: reset immediately removes learned contributions; unsaved reset then restart recovers last saved state; reset plus save then restart stays cleared. Stale pre-reset handles cannot republish old counts. |
| D5 | Retain incompatible-theory observations inactive with reason; reactivate only on exact compatible revisions/closure/schema. Inactive records count toward size limits. Reject malformed/unsupported schema without overwriting files or publishing partial state; preserve current valid memory. Pruning/reset is explicit. Legacy stores unsupported. | TASK_08/14/17/18: changed/reverted theories deactivate/reactivate exact evidence; no stale theorem handoff. Corrupt/unsupported load leaves file and memory intact, reports error and is not labelled learned readiness. kNN/MePo work without restore. No silent discard or legacy reconstruction. |
| A1 | TASK_03–27 proceed autonomously after predecessor evidence passes, without resume receipt or owner reply. Old TASK_32 and out-of-scope effectiveness experiments stay paused. | TASK_03 is next after accepted TASK_02. TASK_04 still measures and freezes the numerical protocol before replacement implementation; no evidence gate is waived. |

D1 distinguishes atomic visibility from durable acknowledgment: a sync failure
after publication cannot promise the old generation is still visible.
TASK_16 specifies supported capabilities and retry/error API, not a different
accepted-versus-saved policy. D3 makes ownership a caller precondition, not
speculative locking. D4's durable-reset workflow is explicitly reset+save.
D5 retention is bounded by declared size limits, never silently pruned to pass
a benchmark. These are future regression obligations, not passing test claims.

## State-size/growth and benchmark declarations

The later provisional-contract passage records the initial decision epoch;
TASK_04 has since frozen contract v1 without changing the <=1.10x ceiling.

TASK_10 declares document/observation/feature/premise counts, count ranges,
bytes/RSS, realistic representative state, maximum supported growth and
explicit overflow/limit outcomes. No silent dropping, aging or outcome-selected
small state may buy a pass. TASK_04 freezes nonempty-state construction and
maximum-growth evaluation requirements before replacement results; TASK_15
screens every method on the full fixed profile. TASK_16 chooses one persistence
strategy only after those measurements and M3 success, including measured
save/load size, cost and compatibility limits.

TASK_03 pins natural develop kNN and, where needed, a separately labelled
source-identical matched-candidate reference. Record theory closure, current
context/namespace, candidates/order/duplicates, features, dependency expansion,
premise limits, source/runtime/kernel, machine and cache conditions. Stopped
mlThmData is not source-identical to develop; see revised plan §2 and TASK_01.

Measure separately: cold process-to-result; post-theory-load first result
including setup/restore; actual repeated warm public calls; batch work; load
preprocessing; RSS/I/O; update/save/reset/restart. Record unsupported optional
metrics honestly with existing facilities; no privileged monitoring required.
Compare each method's same workload to kNN, not four selectors versus one.
No setup hidden before timers, ticket-return/partial readiness, or cold label
after another method warmed the process. Cold is fresh process, not a promise
of cold filesystem/OS caches; report cache state as observed or unknown.

The **<=1.10x matched median AND p95** cold/warm numerical proposal remains
**provisional until TASK_04 adopts its measured versioned contract**. TASK_04
uses this ceiling without human sign-off, settling noise, quantile arithmetic,
boundaries/aggregation, per-goal regressions, matched populations, state sizes,
growth coverage, engineering counts, final matrix and reuse rules from baseline
evidence before replacement implementation. Never loosen it after failures.
Start with three fresh engineering observations per arm and real warm calls;
final arms require at least twenty fresh observations plus twenty warm per
selected goal/method/normal state. Three samples are not a p95 certificate;
final p95 is empirical, not a population-tail guarantee. TASK_23 freezes final
inputs/runtime/protocol/expected cost before serial final runs. No contract
adoption or measurements are claimed by TASK_02.

## Later dependencies and immutable old epoch

The following C7 paths, marker contents and checkpoint state record the old
epoch, not a claim that its runtime or state files are presently available.

- Local TASK_27 completes only replacement/local Task 31 workflow, not Phase 4
  or its separate held-out/restart/loss investigation.
- Old TASK_32 is paused with source `01a60ce51c69` (full checkpoint ref in
  TASK_01 inventory), C7 epoch
  `03eac92d59284b8712759fc1b48029c3ff1d62fc19004dd5f1c0d22cf80107ad`,
  descriptor SHA256
  `3f4bb926d7f49eeb493a4bd906c5380042cbebbee5f6c23e639b2d035b3ec7b1`.
  Runtime: `/tmp/holyhammer-task32-encoding-rollback-runtime-20261018`;
  consumer SHA256
  `0802972788c486437548e98c798e1c3ff64e5a7d2ba922676e50179b4a1a25e4`;
  cohort SHA256
  `c17544d37c51d9e1390b2831d84808db07ade28937d4ff7eda5f4c5c5f89474e`.
  Stopped integral ordinal 89, committed/model generation 90, checkpoint
  `820878a2c7e84f454a0de9e7163006636e84e69a`. HEAD and PENDING both name
  that completed checkpoint; do not delete the marker or replay/reseal stores.
- Full retained paths, C5 controls, checkpoint/source refs and receipts remain
  in [TASK_01 inventory](../TASK_01/INVENTORY.md). Reuse that preservation
  evidence, not a fresh runtime validation. No old input, source, store,
  outcome, hash or next boundary changes here.
- Replacement-learner effectiveness experiments need separate authorization,
  a declared new source/runtime epoch, fixed retained corpus/goal selection,
  compatibility/invalidation accounting and isolated stores. Never substitute
  into C7 or combine epochs. Local engineering/performance trials remain
  in-scope under the common contract, not out-of-scope effectiveness runs.
- Old TASK_33 needs complete same-epoch uninterrupted evidence before restart
  comparisons, independent statistics and every-loss investigation. A new
  learner needs its own matched uninterrupted/restarted evidence, not C7 as
  an interchangeable control. Missing evidence blocks whole-phase closure.
- Old TASK_34 still requires accepted replacement Task 31 and TASK_33 evidence
  (or an explicit owner-approved experiment-scope change), plus its product/
  documentation/evidence audit and actual fresh-process user workflow. No
  experiment-scope change is requested or granted here.
