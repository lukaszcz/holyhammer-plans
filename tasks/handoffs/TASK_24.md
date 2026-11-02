# TASK24 handoff: V11 cold PASS

The authorized fresh V11 cohort passed all 720 cold decisions and 76 reference
controls with 360 valid processes. See [OUTCOME](../evidence/TASK_24/ram-v11/OUTCOME.md),
[acceptance mapping](../evidence/TASK_24/ram-v11/ACCEPTANCE_MAPPING.md), and
[separate result review](../evidence/TASK_24/ram-v11/RESULT_REVIEW.md). The
full archive was fsynced, compared four times, restored and replayed without
new native/validator work; V11 RAM copies were released after verification.
TASK25 is now the next task and should reuse the retained V11 warm observations.
V8 remains a historical valid failure; it supplied no V11 observations.

The sections below are historical execution records and are superseded by the
V11 outcome above wherever they describe current status or gates.

# Current execution: V11 qualification preparation

V10 final collection became INVALID after a monitoring startup failure and an
interrupted first case; 359 cases were unstarted and no timing credit was
awarded. The failure was archived and replayed. V11 adds a tested monitor
readiness barrier; independent prospective qualification review passed and
fresh preparation is running. See `ram-v11/EXECUTION_STATUS.md`. TASK24 remains
unaccepted and TASK25–27 remain gated. The following sections are history.

# Current direction: fresh unchanged-candidate cohort authorized

The user directed us to assume the V8 slowdown was intermittent and disregard
it as a reason to require a product fix, and authorized implementation of the
updated finish plan. The V8 VALID FAIL remains historical evidence and provides
no passing result or timing credit. The diagnosis remains inconclusive. One new
complete cohort is authorized with unchanged acceptance thresholds; TASK24 is
unaccepted until that cohort passes and closure is verified.

V9 qualification failed at an observer descriptor and was archived. V10
qualification passed all 15 cases and its archive was compared and replayed.
Independent readiness review is pending before a fresh final cohort. See
`ram-v10/READINESS_EVIDENCE.md` and `.agent-files/PLAN_24_finish.md`. The
status sections below describe historical decisions and results.

# TASK24 — BLOCKED: V8 complete VALID FAIL, no accepted cold cohort

The authorized finish-plan diagnosis completed its fixed 12-case set with
zero final timing credit. It did not reproduce the V8 restore outlier and
supports no specific material remedy. See
[DIAGNOSIS.md](../evidence/TASK_24/diagnosis-initial/DIAGNOSIS.md) and the
bounded ledger. The plan's no-remedy stop condition applies: obtain an
independent decision and a new scoped direction; do not rerun unchanged
samples. TASK24 remains unaccepted and TASK25–27 remain gated.
The diagnostic archive was extracted, compared and replayed with no new native
or validator; its two RAM roots were then released. Extracted copies remain.

User-approved full-RAM/45GiB qualification passed15/15. All360 final processes
semantic-valid (24ref+336candidate), original source/input/heap4096/GC1/clocks/
gates/24h deadline unchanged. All76 reference controls pass;718/720 cold and
320/320 warm inequalities pass. Two MeSh/M bool/BOOL_CASES_AX rotation3 p95
failures both select slot-175: parent1.2455066>1.10, postload1.9979314>1.10.
No reference invalidity, row deletion/replacement/resampling or old credit.
119 tests pass; independent audit reconstructs all360 raw clocks and agrees
ALL1040+76 controls/hashes/validator bindings. A separate reviewer recomputes
arithmetic directly from retained archive. This is observed cold-budget FAIL,
not TASK24 PASS, infrastructure-only invalidity or proved GC/host causation.

Full final packet artifacts/task31/task24-ram-v8-cold-failed.tar.gz,
7,823,554,736 bytes; SHA256
212e9a7f921c28287e0f606ac5380a2315bbc34cf6fcca6c8f16214b8eadb57b.
Fsync/3 full comparisons/extraction/frozen/layout checks; restored documented
run.py run exits1 SAME FAIL, unchanged360 rows/receipt/analysis/completion,
NO new native/validator. Deadline6023977995560445ns never reset; execution SHA
6d5500ffc349622b396713f0266ae4f4f5a7ca7ab37ccc105f81d068cc622843.
Final+QUAL RAM released; no active coordinator/monitor.873 monitoring records,
maximum interval30.010s. All V2–V7 failures and V8 qualification packet retained.

See tasks/evidence/TASK_24/ram-v8/{OUTCOME,CLOSURE_REVIEW}.md,
final-audit.json, final-archive-receipt.json and cold-failure-phase-timers.json.
Restore/replay commands and original RAM-path interpretation are in OUTCOME.
The finish plan authorizes an evidence-supported source change and affected
requalification/new freeze; the bounded diagnosis has not yet identified a
defensible change. No unchanged retry, source/heap/gate waiver or reference-only
rescue. TASK25–27 remain gated; do not launch supervisor over old execution.

## Historical V5/V6 terminal evidence (not reopened)

User authorized
/dev/shm. All prior failures/checkpoints retained. V4 retired25/360 without
interruption; V5 stopped8 references at range1.16065>1.10, no candidates.
V5 full packet `artifacts/task31/task24-ram-v5-rejected.tar.gz`, manifest
`5565e8cab6c8fb4da1dd68a25fbee08a80be3e9d55a407435d3085e7a376dca2`.
V5 restored rejection/byte comparison verified; original archive-test wrong
expected message and corrected recovery retained. Uncredited slot900 trace
and outputs `artifacts/task31/task24-v5-path-diagnostic`, zero sample credit.

## V6 terminal result and durable evidence

22 existing identical native host files rebound read-only from RAM for both
roles. Same source/input/timers/gates/360 schedule/24h cap, no generic warmup.
29 tests,36 unchanged-tool tests/compiled qualification reused; full memory
envelope33.573GB <=34.360GB. Initial8-reference parent range1.02263 passed.
Midpoint failed: parent median17.3408665935/16.1301924365=1.075056>1.05;
same-goal rotation1 ratio1.105453>1.10.34/36 available controls pass,2fail.

184/360 semantic-valid (16ref+168candidate;12/physical arm),176 unstarted,
no interrupted measured process/replacement/old timing transfer. Candidate
cold acceptance NOT established; reference failure is not a proved selector
regression. Source/deadline unchanged, no reference-only rescue or gate waiver.
No active coordinator/monitor; all RAM duplicates released after readback.

Full V6 packet `artifacts/task31/task24-ram-v6-rejected.tar.gz`, manifest
`265c55e9faf53621e1b156aeb408628f86a5dd4c77e29e57c0d284449d1ab27c`,
execution SHA `ffb5825b531879a8b449f30d9bf308ed126834b9dd1f540ebb361d0586ec4a2e`.
`tasks/evidence/TASK_24/ram-v6/OUTCOME.md`, archive receipt/restore command,
three full tar byte comparisons, actual restored `run.py run` exit2 with
`reference retest already stopped; no retry`, unchanged184 rows/no new native.
Independent raw audit (no checker/controller imports) recomputes ALL36
controls from32 archived receipt/log records, agrees34pass/2fail. Independent
CLOSURE_REVIEW.md closes rejected CHECKPOINT, never TASK24 acceptance.

## Historical required input (resolved by subsequent V7 approval)

Do NOT resume V6 or launch an unchanged matrix. Whole delay cause unproven:
imports grew~1.16s, whole-native userCPU only~0.29s; off-CPU and scope I/O
increased, but counters do not explain/attribute everything. Cold=fresh
process; pinned native files/payload/output RAM, other OS caches UNKNOWN.

Arrange materially more stable execution resources for a fresh qualified
cohort, OR approve upstream runtime-closure requalification/identity-scope
amendment before a fully RAM native-root remedy. NEXT_REMEDY_REVIEW.md notes
actual /bin/sh/dash executions absent from657-file external pins; historical
identity not established. Native-root isolation/ABI/symlinks/OS data/actual
consumption/semantics/memory need fixed qualification before any new run.
At V6 closure no successor existed; V7 failed qualification, V8 now prepared
with the concrete alias-only remedy. Both are zero-credit qualification only.
No privileged cache controls,
whole-host census or ownership proof required. TASK25–27 remain gated.

## Preserved V3 checkpoint history (not current status)

**Current override:** user-authorized retest collected74/360 validated rows
(slots000–073 once each:8 references,66 candidates),286 unstarted. Initial
reference readiness is stable; full temporal reference controls are missing.
See `tasks/evidence/TASK_24/reference-retest/CHECKPOINT.md` and `checkpoint.json`.
Epoch `artifacts/task31/task24-certification-admitted-v3/`, manifest SHA256
`55901af65f62eace79f81f4863e45576e9fa1c90725bbe8d188285da027a780a`.

Uniform admission legitimately paused for observable contention. The outside
resume watcher then mishandled temporary MemAvailable<8GiB and terminated;
monitoring missed that for~5h. This own orchestration failure is preserved,
fixed and3-test covered. No frozen measured code/input/policy/deadline changed.
15 preflight tests and36 unchanged-tool tests still apply. No child rerun.

Last checkpoint:~2.55h original epoch budget left versus~5.37h proportional
remaining collection, and10.10GB free versus15.50GB new-cohort requirement.
Resources otherwise recovered: do not blame the entire lost interval on host
contention. No active controller/watcher, automatic replacement or completion.
Need adequate capacity/window; continuing requires an explicitly amended
spending preflight, not silent deadline extension or numerical gate changes.
All74 new raw archived rows and earlier invalid datasets remain retained.
Earlier closure below remains preserved history, not new acceptance.

**Collection job finished; TASK24 cold acceptance did not pass.** The single
permitted replacement collected360/360 independently validated processes.
All720 candidate cold inequalities pass numerically, but22/28 cold reference
validity controls fail. Overall reference controls50/76 pass; frozen status
INVALID. Do not confuse individually validated rows with a valid comparison.
TASK25–27/certification remain blocked. No TASK24 completion entry is added.

## Current report and immutable evidence

All paths below are relative to `.agent-files/`.

- Human report: `tasks/evidence/TASK_24/storage-v2/COLD_REPORT.md`.
- Exact decisions: `storage-v2/replacement-cold-report.json` (under the same
  evidence directory), full checker `replacement-run.log`.
- Native root: `artifacts/task31/task24-certification-storage-v2-replacement/`.
- Manifest uncompressed SHA256:
  `5dea7e1d2583d690ee966b96f0ace437df8efe767f24ac585bb549e724ddb614`.
- Root `complete.json`, `analysis.json`, `execution.json`, `finishing.json`;
  sealed `rows/*.json/.done`, gzip receipts/logs and reference corpus exports.
- `replacement-freeze*.json`, `replacement-workflow-seal.json` bind the epoch.
- Product `003065a55`, reference `cccaa27d7`; measured SML/inputs/contract and
  schedule unchanged. Zero engineering or prior-invalid-epoch timing credit.

14 physical candidate arms x24 +24 reference;20 logical candidate arms via
original justified ordinary kNN/MePo sharing. All8 first-goal groups x3 per
arm/reference.480 actual warm calls/goal/arm,57,600 physical warm calls total.
No replacement child failed/interrupted; slow successes/outliers remain.
Natural/matched reference use the same exactly audited ordinary population.
All raw rankings, learned-state snapshots, restore/import/bootstrap clocks,
resources and exit status are preserved byte-exactly, not replaced by hashes.

Reference block0 is much slower/noisier than blocks1/2.22 cold failures comprise
8 block-pair and14 first-goal guards. All720 cold ratios (and320 warm ratios)
are diagnostic only, not acceptance against that unstable denominator.
The4 additional warm validity failures do not change the cold-block decision.
No warm p95 or whole-plan acceptance is claimed.

## Commands, validation and cleanup

`replacement-run.time/.exit`:6:45:16,exit2, within12h. One serial measured
process, unchanged resource identity; filesystem caches/host interference
remain unknown. Raw wait4 RSS/user/system and cgroup I/O/pressure/load remain;
optional component RSS/physical per-child I/O are unsupported, not zero.
No compiled-source change or redundant build/prover experiment occurred.

`tests.log`:36/36 archive/controller tests pass. Full completion inventory was
verified by `report_replacement.py`; independent closure review reproduced
checker arithmetic, audited all row metadata/seals and confirmed the blocker.
Documented completed restart returned the exact same INVALID report with
360 rows and zero new children/validators (`replacement-restart*`).
Both workflow seals still match after final cleanup. Existing applicable
product/semantic/build evidence is reused, not promoted to final samples.

Storage change is complete: whole-run requirement40.61GB ->15.50GB. Gzip runs
only after measured child and validator exit; raw is unlinked immediately
AFTER fsync and full SHA256/length readback. No raw duplicate row logs remain.
`cleanup-complete.json`: obsolete staging/donors/superseded payload and13 clean
Git worktrees removed (~5.18GB estimated file-block reclaim). `final-cleanup.json`:
3,370 ended-run scratch dirs removed. Retained runtime/inputs/evidence and old
experiments are untouched; landing worktree is removed after final commit.

Original epoch `artifacts/task31/task24-certification-storage-v2/` remains
sealed INVALID:314 validated processes, a pre-launch disk failure at slot314,
45 unstarted slots. All attempts/results are preserved, no observations reused.
`INVALID_EPOCH.md` explains shared-capacity loss/ENOSPC and subsequent recovery.
The ONE allowed replacement was justified by sustained recovered capacity;
it is now exhausted, not a license for another unchanged matrix.

## Decision and next action

Publish failure and block certification, as TASK24 requires. Do NOT mark it
done merely because all observations exist or candidate inequalities pass.
Do not run TASK25, launch a third unchanged matrix, discard the slow reference
block, relax numerical/noise gates or reopen product code without evidence.
Further collection needs a separately reasoned execution-validity improvement
for first-block instability and a new predeclared freeze/budget. No repeated
capacity-audit/status-commit or automatic implementation loop is appropriate.

Read-only completed workflow from repository root (not another collection):

```sh
python3 -B .agent-files/tasks/evidence/TASK_24/storage-v2/replacement_launch.py run
```

The frozen completion branch revalidates and returns the same INVALID result;
it launches zero processes. New experiments require the separate next action
above, not renaming/resealing this dataset or mixing epochs.

Branch `task24-lossless-storage-v2` starts at actual `origin/develop`.
Storage implementation `1f45b69b8`; preserved invalid run/replacement freeze
`e7abfd45c`; final commit records completed collection and BLOCKED acceptance.
