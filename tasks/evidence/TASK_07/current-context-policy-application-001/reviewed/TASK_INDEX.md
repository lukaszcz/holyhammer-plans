# Task 31 lightweight replacement — implementation task index

Source of truth: [PLAN_31_revised.md](../PLAN_31_revised.md).
This directory decomposes that plan; IDs here are local to this directory,
not the historical Phase 4 task numbers. The sandbox/evidence scope below
amends broader operational wording in that plan and older handoffs; it does
not weaken product correctness or the adopted performance contract.
The user has specified autonomous execution with no owner intervention.
Agents decide and document in-scope policies, execute local TASK_01–27 and
verify evidence gates without waiting for human approvals or resume receipts.
This supersedes owner-sign-off and A1/L1/D1–D5 approval requirements in earlier
plans, handoffs and progress entries. It does not authorize old TASK_32 resume
or effectiveness experiments outside this local series. Task creation alone
claims no completion. Track execution in [PROGRESS.md](PROGRESS.md).

## Historical artifact availability amendment

The user authorizes all local TASK_01–27 work to proceed without recovering
unavailable historical artifacts. Record the loss and preserve extant material;
never claim missing bytes or old epochs were recovered or certified. Where a
current task needs inputs or evidence, use retained verified material or
independently qualified fresh inputs and observations under that task’s
contract, fixed in advance; preserve comparable workloads and full coverage.
This changes no product, correctness, numerical performance or final coverage
criterion, and does not authorize resuming old TASK_32 without its original
state. The [prospective population amendment](POPULATION_AMENDMENT.md) defines
current workload qualification; its adopted revision explicitly relaxes three
historical population-derived count floors while keeping fixed-profile,
representativeness, exact-comparison and performance gates. Timed comparisons
still require all current qualification gates to pass.

## Ultimate goals and scope

Replace the persistent selection platform with direct HOL theorem-data
selection and lightweight incremental learning. Every requested selector
(kNN, MePo, NB/MaSh, MeSh), with empty and representative nonempty learning
state, must meet the adopted matched-develop kNN performance contract. The
proposed current-context reference rule in POPULATION_AMENDMENT.md applies
after independent review when cross-revision bindings are unavailable in the
candidate context.
Preserve theorem/context correctness and independent prover, translation,
scheduling, reconstruction, and evaluation improvements. Add only the
measured minimum persistence boundary and remove the retired platform from
the product dependency path. These are whole-plan goals, not the acceptance
criteria of each individual task.

## Execution gates

- TASK_01 is a sandbox-scoped preservation/documentation audit; no host-side
  ownership receipt or stop/join of pre-existing workers is required. Earlier
  blockers based solely on host visibility no longer apply. User-authorized
  scope excludes recovery of unavailable historical artifacts as a Task31
  prerequisite; document gaps and qualify actual inputs/evidence as required.
  TASK_02 reconciles
  specifications and makes concrete policy decisions autonomously. Missing
  human approval or resume permission does not block any local task.
- TASK_04 has measured the baseline and frozen
  [contract v1](evidence/TASK_04/CONTRACT.md) before replacement implementation:
  <=1.10x matched median AND p95 at cold/warm boundaries; exact arithmetic,
  noise policy, balanced final counts and four bounded normal states are
  normative in its [manifest](evidence/TASK_04/contract-v1.json). No human
  sign-off is required. Never loosen this contract after replacement results.
  No storage-format choice or selector-kernel replacement precedes this gate.
- The user-adopted [fresh-reference amendment](REFERENCE_REFRESH.md) removes
  exact recovery of the 26 missing receipts and BOTH historical natural3
  comparisons as launch/acceptance prerequisites. TASK18 and shared TASK11 were
  historically reaccepted with source `003065a55` and benchmark006: 512/512
  latency and 66/66 validity checks passed, with then-recorded semantic,
  lifecycle and retention coverage. Historical failures
  and sealed v1 artifacts remain unchanged. The amendment governs engineering
  sampling/validity and preserves numerical/product/final requirements. TASK22
  historically reconciled R1–R6, shared repair and then-checked retention.
  The current TASK01 audit identifies missing retained material; that historical
  finding is not a current complete-retention claim. TASK23 completed its final
  freeze gates in its recorded epoch;
  the engineering screen earns no final sample credit. TASK23 freezes
  certification003 (360 physical processes with justified ordinary-state
  sharing, plus standalone MaSh), with exact24/480 logical counts and zero
  final starts at TASK23 closure. TASK24's user-authorized storage successor
  preserves product/numerical rules, archives rows losslessly and removes old
  staging. Its single replacement collected360/360 validated processes, but
  22/28 cold reference controls failed despite720/720 passing candidate cold
  inequalities. That INVALID dataset stays immutable. V3 expired at74 rows.
  V4 retired25/360 after~8h I/O/load admission starvation, disk109GB->28GB.
  RAM-V5 stopped8 refs (parent range1.16065>1.10), all archived/verified,
  no candidates. RAM-V6's22 native RAM bindings passed initial guard, but
  midpoint failed (parent median1.07506>1.05, same-goal1.10545>1.10).
  184 semantic-valid/176 unstarted; all archive/restoration/rejection audit
  closed, RAM released. Same source/gates/deadline, zero replacements/old credit.
  TASK24 historical V8 failure: approved full-RAM/45GiB qualification15/15
  PASS, then360 semantic-valid final yields VALID FAIL:76/76 references,
  718/720 cold,320/320 warm. Two MeSh/M same-goal p95 cold failures (slot-175).
  119 tests; independent1040+76/raw/hash audit, full archive/restored exit1
  SAME FAIL, no new native/validator. RAM released, no active coordinator.
  Authorized 12-case diagnosis did not reproduce the outlier or establish a
  remedy; see `evidence/TASK_24/diagnosis-initial/DIAGNOSIS.md`. The user
  authorized one fresh unchanged-candidate cohort. V11 passed 720/720 cold
  decisions and 76/76 reference controls; independent review, archival and
  restored replay completed. See `evidence/TASK_24/ram-v11/OUTCOME.md`.
  TASK25 historically proceeded using retained warm observations; all current
  successors remain dependent on accepted predecessors. V2–V10 remain retained.
- TASK_09 establishes a usable, measured direct public kNN path before M3.
- TASK_15 requires every method to pass the full-profile engineering screen
  before persistence. Failures block successors: reconsider the failing
  algorithm, never relax the gate, substitute another requested method,
  hide setup outside timers, or add infrastructure around a failed design.
- TASK_16 settles one persistence strategy from measured size/save costs.
- Each implementation agent's work receives independent review. TASK_21
  additionally reviews the coherent implementation; TASK_22 validates every
  finding and ensures every valid issue is fixed without deferral.
- TASK_23 freezes final inputs/runtime/protocol and expected cost. Final
  cold and warm runs are serial, not overlapping timed trials. Historical
  0/80 observations and old artifact conditions are not revised acceptance.
- The old Phase 4 TASK_32 experiment remains paused. Its exact original
  source/runtime epoch identity is recorded; its runtime, checkpoint and
  journal remain unlocated and are not TASK01 or new Task31 prerequisites.
  The same old epoch cannot resume without its original runtime and state.
  A new-learner experiment requires a separate
  declared epoch and authorization, not silent substitution. Phase closure
  and old TASK_34 obligations are not automatically satisfied by local task
  closure.

## Tasks and dependencies

All dependency edges below require accepted predecessor evidence, not merely
an existing file. These are evidence gates, not requests for human approval.
"Adopted" contracts/policies in task text mean recorded agent-made decisions
and frozen numerical rules, not an external sign-off or intervention.

| ID | Milestone | Task | Depends on |
|---|---|---|---|
| 01 | M0 | [Verify preservation](TASK_01_preservation_audit.md) | — |
| 02 | M0 | [Reconcile specifications and policies](TASK_02_specification_reconciliation.md) | 01 |
| 03 | M1 | [Build the matched reference harness](TASK_03_reference_harness.md) | 02 |
| 04 | M1 | [Measure baseline and freeze contract](TASK_04_baseline_and_contract.md) | 03; protocol frozen at exit |
| 05 | M2 | [Port independent prover/translation support](TASK_05_prover_translation_base.md) | 04 |
| 06 | M2 | [Port scheduling/reconstruction support](TASK_06_scheduling_reconstruction_base.md) | 05 |
| 07 | M2 | [Wire direct public kNN selection](TASK_07_direct_knn.md) | 06 |
| 08 | M2 | [Enforce local freshness and context correctness](TASK_08_freshness_context.md) | 07 |
| 09 | M2 | [Accept direct-selection integration/performance](TASK_09_direct_selection_gate.md) | 08 |
| 10 | M3 | [Implement pure sparse learning delta](TASK_10_in_memory_delta.md) | 09 |
| 11 | M3 | [Implement lightweight MePo adapter](TASK_11_mepo_adapter.md) | 09 |
| 12 | M3 | [Implement lightweight NB/MaSh adapter](TASK_12_nb_adapter.md) | 10 |
| 13 | M3 | [Implement MeSh and multi-method reuse](TASK_13_mesh_multi_method.md) | 11, 12 |
| 14 | M3 | [Connect verified proof observations](TASK_14_verified_observation_hooks.md) | 13 |
| 15 | M3 | [Gate every method on the full profile](TASK_15_all_method_engineering_gate.md) | 14 |
| 16 | M4 | [Choose minimal persistence boundary](TASK_16_persistence_design.md) | 15 |
| 17 | M4 | [Implement atomic learned-delta persistence](TASK_17_persistence_io.md) | 16 |
| 18 | M4 | [Integrate restore, controls, and restart](TASK_18_learning_lifecycle.md) | 17 |
| 19 | M4 | [Remove retired product platform](TASK_19_remove_product_platform.md) | 18 |
| 20 | M4 | [Adapt evaluation/tooling and close dependencies](TASK_20_evaluation_build_cleanup.md) | 19 |
| 21 | M5 | [Review the coherent replacement independently](TASK_21_independent_review.md) | 20 |
| 22 | M5 | [Resolve findings and integrate](TASK_22_review_findings.md) | 21 |
| 23 | M5 | [Freeze certification inputs and protocol](TASK_23_certification_preflight.md) | 22 |
| 24 | M5 | [Run final isolated cold comparisons](TASK_24_final_cold_comparisons.md) | 23 |
| 25 | M5 | [Run final warm/changed-state comparisons](TASK_25_final_warm_changed_state.md) | 24 |
| 26 | M5 | [Independently certify results](TASK_26_independent_certification.md) | 25 |
| 27 | M5 | [Document and exercise final user workflow](TASK_27_user_workflow_closure.md) | 26 |

TASK_10 and TASK_11 can use separate agents/worktrees after TASK_09. They may
share accepted immutable inputs, not mutable source or timed trials. Shared
file edits and final integration are serialized. Other tasks follow the
listed dependency order; do not optimize away milestone gates.

## Common agent contract (applies to every task)

Each task covers one bounded source subsystem, review, or measurement stage;
no particular model or context-window size is required. Read this index,
the revised plan, the task, predecessor handoffs and relevant source regions.
Do not load all historical plans, logs, corpus data or predecessor code into
context.
Keep resumable run state and raw logs on disk; use compact summaries. If a
failed gate requires architectural work beyond this scope, record a blocker
and reopen the responsible bounded implementation task rather than absorbing
later milestones or entering unbounded optimization.

- New implementation branches from the actual pinned `origin/develop`, not
  main or a stopped experiment. Preserve old refs/worktrees and incorporate
  independent completed improvements selectively, never by wholesale reset
  or reverting mixed commits. PRs target `develop`.
- Use directory `selftest.sml` regression harnesses, small independent
  scoring/update oracles, and actual public-entry integration tests. Do not
  validate by piping SML into `bin/hol`. Choose the declared working directory
  and correct heap band; record exact commands, results, source/dependency/
  runtime identities, and covered behavior.
- Batch related edits; freeze the source/dependencies, tests, inputs and
  runtime actually consumed by a harness, not unrelated worktrees or jobs.
  Reuse applicable earlier evidence. Run
  `bin/build -t --seq=tools/sequences/upto-parallel` at an affected compiled
  dependency/integration milestone when no applicable passing result exists.
  Record concrete invalidation or missing-coverage reasons before expensive
  repeats. Documentation-only work needs no build. Follow repo style checks.
- Use observable sandbox/cgroup resource limits and a conservative heap with
  headroom for non-heap memory. The historical 32 GiB limit is not a current
  guarantee; 24 GiB is a ceiling, not a required or presumed-safe allocation.
  If limits are unavailable, record that and use a smaller bounded workload
  before heavy runs. No privileged host probe or resource reconfiguration is
  required. Genuine inability to run the required workload remains a blocker.
- Serialize agent-controlled timed trials, builds and bulk work. No host-wide
  process census, exclusive-machine proof, cache flush, or stop/join receipt
  for pre-existing workers is required. Record observable interference and
  measurement noise; reject unreliable timings under the frozen protocol,
  not merely because unrelated host activity cannot be ruled out.
  Cold means a fresh process, not guaranteed cold OS/filesystem caches; label
  those caches as observed or unknown. Await only task-launched processes.
- Use existing measurement facilities. Record unsupported RSS/I/O/component
  metrics and their limitations rather than requiring privileged tooling or
  a new monitoring platform. Required latency/output measurements and any
  explicitly adopted resource thresholds must still be validated.
- Use a compact coverage ledger to reuse tests and observations across tasks.
  A task transition alone does not invalidate evidence or require a rerun.
  Distinguish semantic coverage, reference timings, engineering screens and
  final samples; changed replacement runtimes may require new final timings.
  Restartable trials need only preserve completed/pending rows and failures,
  not a new checkpoint service. Final p95 is an empirical sample statistic
  under the adopted protocol, not a population-tail or confidence guarantee.
- Test only declared supported guarantees. Filesystem fault injection and
  process interruption do not prove host power-loss durability; state the
  OS/filesystem assumptions. Unsupported concurrency may be documented as a
  caller obligation; automatic detection/rejection is required only if part
  of the chosen API contract. Independent review/analysis may use a separate
  agent context; it does not require another human, host or model provider.
- No canonical catalogs, prepared banks, layered caches, source-admission
  platform, snapshot/tail service, allocation ledgers, or learning workers
  are to be reintroduced as the new design. Reuse small helpers only for
  demonstrated live needs. Do not alter shared TacticToe semantics for speed.
- Land small coherent commits with scope. Write a compact handoff at
  `handoffs/TASK_NN.md`: commit(s), interfaces, commands/results and raw-output
  paths, reusable/invalidated evidence, unresolved blockers, next steps, and
  task-owned scratch disposition. Remove only scratch created by this task,
  after its own users finish, or record why it is retained. No cleanup of
  pre-existing workers/worktrees is an acceptance gate. Preserve source,
  fixed inputs and necessary evidence; never clean another task's retained
  runtime or old experiment.
- On task landing, update status/dependencies and next task in PROGRESS.md.
  Append exactly ONE completion-log line per task with commit/evidence refs.
  No task is done solely because code exists or a measurement was attempted.

## Evidence layout

All evidence actually reused or newly produced for current acceptance must
be complete and qualified; missing historical-only artifacts need not be
recovered. ALL retained evidence and reproducibility material must live under
`.agent-files/`, including large raw outputs. Use `tasks/handoffs/` for compact
handoffs, `tasks/evidence/TASK_NN/` for reports/manifests/scripts, and
`artifacts/task31/<task-or-epoch>/` under `.agent-files/` for large raw receipts,
audits, checkpoints, fixtures and consumed source/runtime archives. Record
relative locations, hashes and verified lossless archive/readback inventories.
Never rely on `/tmp` as the only copy of a restart or handoff dependency; it is
periodically cleaned and is for disposable scratch intended for deletion only.

Before reuse, audit and preserve necessary extant predecessor material from
`/tmp` under `.agent-files/`; do not move or clean another task's worktree.
Document missing material and renew affected coverage when needed. Historical
reports with external paths remain history, not an exemption to retention.
Local archives do not imply an off-host backup. Further missing-reference
recovery is optional; it does not block the fresh-reference amendment.
