# Plan to finish TASK24 after RAM-V8's valid cold failure

## User decision and current execution direction

The user directs us to assume V8's slow result was intermittent and
disregard it as a reason to require a product fix, and to finish this plan.
The 12-case diagnosis did not reproduce the slow result or identify a remedy.
Preserve V8 as a valid historical failure; this decision does not turn its
failed gates into passes or grant timing credit to diagnostic observations.

Proceed with the unchanged V8 candidate and reference, reusing valid evidence
where its identity and coverage remain applicable. The product-change and
no-unchanged-retry conditions below are superseded for this one fresh cohort.
Qualify any new delivery and resource setup, establish readiness, and run one
complete fresh cohort under the existing workload, thresholds and deadline.
All results, including another failure, remain binding. TASK24 acceptance still
requires a passing fresh comparison and the closure checks in Stage F.


## 1. Objective, current status and scope

**Objective:** obtain genuinely accepted final cold comparisons under TASK04,
then close TASK24 with independent verification, durable evidence and a tested
restart. Completing another collection job is not success.

**Current status: TASK24 cold acceptance PASS; V11 closure completed.**
The authorized V11 cohort passed all 720 cold inequalities and 76 reference
controls. Its independent result review, full archive, restored restart and
RAM-release receipt are in `tasks/evidence/TASK_24/ram-v11/`. V8 remains a
historical valid failure. TASK25 may now use the retained V11 warm observations;
TASK25–27 are not claimed complete.

Historical V8 evidence branch: `task24-lossless-storage-v2`, closure commit
`44fa5edc6`. Main evidence directory:
`.agent-files/tasks/evidence/TASK_24/ram-v8/`.

Read these compact authorities before executing this plan:

- `tasks/evidence/TASK_04/CONTRACT.md` and `contract-v1.json`.
- `tasks/TASK_24_final_cold_comparisons.md` and `tasks/handoffs/TASK_24.md`.
- `tasks/evidence/TASK_23/{PREFLIGHT.md,certification.json}`.
- `tasks/evidence/TASK_24/ram-v8/{OUTCOME.md,COLD_REPORT.md,`
  `CLOSURE_REVIEW.md,final-audit.json,final-archive-receipt.json}`.

Paths above are relative to `.agent-files/`. TASK23's historical32GiB/12h
figures are not current authority: V8's approved effective45GiB resource
amendment and fixed24h final epoch superseded those figures. Other unchanged
numerical/workload rules still apply.

### Facts to preserve, not repeat

- V8 qualification passed15/15 with zero final timing credit.
- Final cohort:360/360 semantic-valid,24 references+336 candidates.
- All76 reference controls passed;718/720 cold and320/320 warm inequalities
  passed. This is a **valid candidate performance failure**, not an unstable
  reference cohort or a semantic failure.
- Both failed cold gates are MeSh/M, first goal `bool/BOOL_CASES_AX`, rotation3,
  nearest-rank p95 of three observations. Both select `slot-175`:

  | Boundary | Candidate | Reference | Ratio | Ceiling |
  | --- | ---: | ---: | ---: | ---: |
  | Parent |20.081082955s|16.12282305s|1.2455066|1.10|
  | Charged postload |6.628490425s|3.317676708s|1.9979314|1.10|

- Pooled24-observation checks passed. They cannot override a first-goal guard.
- Restore seconds for slots063/175/282:1.070753 /4.747962 /1.070373.
  Rank seconds:1.066474 /1.636671 /1.131836. Launch-to-entry stayed~0.093s.
  Whole-native user CPU also increased in175. Root cause remains unproved;
  neither GC nor host interference/ownership nor a bootstrap delay is proved.
- Independent audit reconstructed all360 raw clocks and agreed with all1040
  candidate inequalities and76 controls.119 applicable tests passed.
- Final evidence was fsynced, compared fully three times, extracted and replayed
  through documented `run.py run`: exit1, same FAIL, no new native/validator.
  Both RAM epochs were released; no collection or monitor remains active.

Retained final packet:

`.agent-files/artifacts/task31/task24-ram-v8-cold-failed.tar.gz`

Size7,823,554,736 bytes; SHA256:
`212e9a7f921c28287e0f606ac5380a2315bbc34cf6fcca6c8f16214b8eadb57b`.

Keep V2–V7 failures and V8's separate qualified-runtime archive unchanged too.
Do not replay broad archive audits just for planning: reuse their verified
results unless bytes/dependencies change or required coverage is missing.

## 2. Non-negotiable constraints

1. Never change V8's rows, seals, sources, receipt, deadline or classification.
   Its measured candidate remains `003065a55e249324f1242a52619dfbb8cf31ee66`;
   reference remains `cccaa27d7099cbadc886983020cbe745db7793f3`.
2. A product fix creates a NEW explicitly identified candidate, runtime,
   qualification and final cohort. Preserve the old pins as historical truth;
   do not pretend changed source is the originally frozen product.
3. Keep workload279 theories,29,376 raw/27,587 admitted rows,1,567 aliases,
   eight goals,n128,true features, ordinary full context and E/R/G/M prefixes
   0/1024/4096/8192. Preserve exact ranking/snapshot semantics.
4. Keep4096MiB min/max heap,GC1, original charged clocks,600s child/validator
   limits, numerical thresholds and nearest-rank statistics. No hidden work
   before the timer, prewarming, cached-ranking substitute, omitted restore,
   GC subtraction, slow-row deletion or first-goal/state averaging.
5. Fresh process does not mean cold OS caches, locked RAM or exclusive host.
   Keep native ordinary files RAM-backed, with declared live proc/sys/dev and
   outside bootstrap/validator/cache limits. No privileged eviction or census.
6. Serialize builds, natives, validators, compression, bulk audits and archival.
   Freeze consumed inputs/source/outputs while each harness uses them.
7. Admission exit3 alone may resume the same unstarted pending plan and original
   deadline. Started invalid cases and rejected epochs are terminal.
8. One unchanged-candidate fresh cohort is authorized by the user decision
   above. No reference-only rescue, sample transfer or repeated retries.

## 3. Stage A — prepare bounded diagnosis (completed)

Start implementation with scoped MeSh/M cold-path investigation. If diagnosis
shows a problem in MeSh restoration, model reconstruction or ranking, fix the
actual MeSh implementation, then perform affected TASK23/runtime requalification.
Do not assume MeSh is defective before diagnosis, and do not restrict a needed
product fix to harness or infrastructure work. An infrastructure-only alternative needs concrete new evidence
and independent prospective review; moving more files to RAM on speculation
is not a remedy for the observed internal restore/rank cost increase.
Changes to agreed numerical/workload/resource constraints require explicit
approval; ordinary implementation and planned launches do not.

Preparation:

- Create a clean work branch from `origin/develop`. Explicitly reconstruct and
  verify the accepted candidate baseline through reviewed prerequisites; do
  not assume the receiving checkout HEAD equals the measured product. Never
  build or edit inside a retained epoch. Account for any baseline/dependency
  differences before interpreting comparisons.
- Create a separate diagnosis evidence directory and identity manifest. Reuse
  V8's existing phase data and audit receipts first. Extract selected retained
  records only if needed; capacity-check before any full restoration.
- Map the measured `holyHammer.hh_learning_load requests checkpoint` and
  `select_current` paths from the pinned candidate driver into the actual
  frozen product implementation. The driver entry point is
  `tasks/evidence/TASK_23/final-driver/candidate.sml.in`; checkout source paths
  are navigation aids, not evidence of which historical bytes executed.
- Write a causal hypothesis table: restore parsing/validation, context/model
  reconstruction, allocation/GC, first-ranking setup, and observable waiting.
  Distinguish existing evidence, missing measurements and falsifying results.
  Do not label the cause before measuring it.

**Deliverable:** verified baseline map, `DIAGNOSIS_PLAN.md`, fixed case manifest,
source/runtime/input identities and resource/budget record. Proceed to the
planned diagnostic launches; final collection follows Stages C and D.

## 4. Stage B — diagnostic experiments, zero final timing credit (completed)

The following describes the completed historical diagnosis. Its no-remedy stop
was resolved by the user decision at the start of this document.

Predeclare one bounded initial diagnostic set, not a pass-seeking loop:

-12 fresh baseline cases: MeSh/M with each of the eight first-goal rotations;
  two additional MeSh/M rotation3 cases; one NB/M and one MaSh/M rotation3
  control. Thus the affected MeSh/M goal has three planned observations.
- Use the full original workload, state, public restore/rank operations and
  exact-output validator. Freeze case order before launch. Each native and
  validator retains600s; use one prospective2h set deadline, never reset.
- Collect existing wall/component/RSS/user/system/pressure evidence. Add
  diagnostic-only allocation/GC and restore-substage CPU/wall measurements
  where supported. Record unsupported metrics honestly. Separate instrumented
  and ordinary builds; instrumentation results cannot become final samples.
- Preserve all planned repetitions and slow successes. Stop on semantic,
  identity, resource or started-case failure; do not substitute a case.
- This set may not reproduce slot175. Non-reproduction is inconclusive, not
  proof that V8 was invalid or that an unchanged final retry is justified.

Use the result to select ONE evidence-supported remedy. Prefer a genuine
reduction of restore/first-ranking work, allocation or repeated reconstruction
while preserving compatibility checks, exact state and public semantics. Do not
force GC/prewarm outside the timed region or defer mandatory work beyond the
first complete result. Increasing heap/relaxingGC/gates is not authorized.

For one proposed fix, predeclare the same12-case diagnostic set and2h cap
before running it. Compare all cases and component/work evidence, not merely
the best or median sample. An instrumentation-only improvement or a few quick
runs is not final acceptance. If no defensible remedy emerges, stop blocked
with findings and a new explicit decision request; do not expand repetitions
or launch the full matrix automatically.

**Deliverable:** `DIAGNOSIS.md`, all raw/validator records, a bounded experiment
ledger, proposed remedy/diff and an independent decision to proceed or stop.

## 5. Stage C — implement, test and requalify a changed product (not needed)

The user decision above removes the requirement for a product change for this
cohort. The following requirements apply if a product change is made later.

- If Stage B shows MeSh needs fixing, implement the smallest general fix in
  MeSh's actual restore/model/ranking path. A needed product fix is part of
  finishing TASK24, not out of scope because V8 measured an older frozen
  version. If evidence instead identifies another cause, remedy that cause
  without changing MeSh unnecessarily. No special casing of the benchmark
  goal, process slot, first-goal rotation or expected output.
- Add regressions in the relevant directory's `selftest.sml`: exact restore
  state/snapshots, all affected selector/state paths, malformed/incompatible
  checkpoints, ownership/freshness/isolation, and cancellation/failure behavior
  where the changed path can affect them. Preserve ordinary kNN/MePo skipped
  restore and the source of their state-sharing proof.
- Run narrow tests through the declared Holmake/selftest working directory and
  heap, not `.sml` piped into `bin/hol`. Batch related edits, then perform the
  applicable integration milestone:

      bin/build -t --seq=tools/sequences/upto-parallel

  Reuse unaffected passing evidence; run additional changed-component/prover/
  lifecycle checks only where the dependency and coverage audit requires them.
- Run the applicable fixed full-profile engineering screen before a final
  cohort. Treat it as a screen, not tail-confidence or final timing credit.
  Failure stops progression; a lucky short screen alone does not prove a fix.
- Renew TASK23's product/source/module/heap/alias graph, provenance, oracle
  independence, exact-output qualification, coverage and cost ledger. Explicitly
  invalidate prior evidence affected by the change. Do not regenerate expected
  outputs from the changed implementation and call that an independent oracle.
- Preserve reference bytes and workload pins where unchanged. Any unavoidable
  format/runtime/identity amendment needs explicit justification/review before
  freezing; no undocumented control-population change. Reprove14-physical/
  20-logical sharing if affected; otherwise cite still-applicable proof.

**Exit gate:** independently reviewed product fix and refreshed TASK23 freeze,
all affected tests/semantics/engineering screen pass, no unresolved identity or
coverage gaps. New candidate commit and full executable identities recorded.

## 6. Stage D — qualify delivery/runtime before another final cohort

Use NEW unique roots/receipts; never reuse V8's execution. Retain approved V8
full-root/legacy-alias mechanism unless the remedy requires a reviewed change.

- Recalculate actual45GiB cgroup-ancestry identity, physical memory including
  both roots/residue/retention/existing charges/reserves, and persistent storage
  headroom for the complete run plus archive/readback. Tmpfs size is not the
  resource allowance. Renew cost estimates; do not infer safety from V8 alone.
- Reuse unchanged infrastructure tests with dependency identities; run tests
  for changed preparation, delivery, validator or auditor paths.
- Qualify exactly15 fixed zero-credit cases: one reference+14 physical arms,
  all goals/rounds and distinct restore branches. Own4h fixed deadline; original
  semantic validator/normalizer and actual descendant trace/root/mount/map/FD
  closure. Smoke tests alone are insufficient.
- Audit exact consumed code/runtime/input/argv/env and preserve honest scope
  boundaries. Verify shell/minisat and read-only legacy aliases still work.
- Durably retain qualification, perform full readback/restored replay without
  new native/validator, then renew post-producer memory/capacity accounting.
- Independent readiness review: product/preflight, qualification, consumed
  closure, unchanged clocks/gates, schedule, resource identity, archive path,
  terminal/error handling, restart and supervisor/monitor lifetime.
- Freeze complete source/plan/workflow seals and run the documented verify
  command successfully. New delivery must be generic, not a MeSh-only rescue.

**Exit gate:** all qualification/delivery checks pass with immutable receipts;
record the readiness decision, then launch ONE fresh final cohort using the
unchanged candidate authorized above. No additional blanket permission request is needed. If this gate
fails, retain the failure and resolve it before final collection.

## 7. Stage E — one fresh complete temporal cohort

Freeze the complete schedule and stopping policy before launch:

-360 processes:14 physical candidate arms×24+24 independent references,
  corresponding to20 logical arms under verified sharing.
- References000–007,176–183,352–359: before, midway and after candidates.
  Preserve eight cyclic first-goal rotations, three per arm/goal, exact arm
  ordering and20 warm rounds/goal/process. No old V8 timing credit.
- Original24h epoch cap and600s native/validator limits. One immutable boot/
  deadline receipt. One supervisor; exit3-only same-plan admission resumption.
- Run qualified root/resource checks and reference guards exactly as frozen.
  Independent owned-work monitor with durable error/terminal markers and
  coverage beyond24h. Inspect liveness/errors, not just progress counts.
- No concurrent agent-controlled bulk work, builds, tests, archive operations
  or independent audits during native/validator collection. Archive ended row
  outputs only through the qualified serial storage path.
- Keep every outcome. Stop on declared semantic/resource/identity/reference
  invalidity. A complete stable-reference candidate failure stays VALID FAIL.

**Exit gate:** all required observations semantic-valid and controller,
coordinator, admission seal and supervisor agree on the terminal outcome.
A candidate failure is not permission for a replacement or reference rerun.

## 8. Stage F — independent acceptance and durable closure

After all collection/validator activity is terminal, serialize these steps:

1. Run the documented cold report. Require all720 cold inequalities, pooled
   AND every first-goal group, at BOTH boundaries; thresholds/Decimal50/
   nearest-rank rules remain unchanged. Require all76 frozen reference controls.
2. Independently reconstruct raw clocks and recompute all1040 candidate and76
   reference decisions. Bind outputs, exact state, validator receipts, identity,
   hashes, workflow/admission seals, all guards and terminal exits. Audit exit0
   means agreement only: inspect the actual cold/full status and acceptance.
3. Preserve the complete warm report and its decisions without claiming TASK25
   completion. Do not weaken the frozen terminal/full-status binding to turn
   a failed workflow into a cold acceptance claim.
4. Obtain independent acceptance/rejection review against every TASK24 item,
   including sample counts/sharing, no hidden restore, per-goal failures,
   source preservation, natural/matched population and failure history.
5. Create a NEW durable full-cohort archive, never overwrite V8 or qualification
   packets. Fsync file+directory; full decompressed byte/metadata comparisons,
   extraction, frozen/root checks and documented restored restart. Prove zero
   new native/validator, identical rows/manifest/execution/deadline/decisions.
   Release RAM only after successful readback/replay; retain monitors/errors.
6. Update report, OUTCOME, handoff, PROGRESS, TASK_INDEX and acceptance mapping.
   Commit evidence/provenance on the evidence branch; keep large packets at
   their declared durable paths with size/SHA receipts.

**TASK24 completion requires real accepted cold results AND verified closure.**
Only then mark the goal complete and ungate TASK25. TASK25 should reuse the
unchanged warm observations from that accepted final runtime/cohort, not launch
another normal warm matrix; later targeted coverage remains its own task.

## 9. Stop conditions and next executable decision

- The no-remedy stop after bounded diagnosis is resolved by the user decision
  above, which authorizes one unchanged-candidate fresh cohort.
- Failed tests/screen/qualification: retain exact failure and stop progression.
- New final INVALID or VALID FAIL: publish/review/retain/replay the actual
  outcome, keep TASK24 unaccepted and successors gated. No automatic successor
  matrix. Further work needs a reasoned new material remedy and fresh review.
- Unavailable resources: defer before start within the same allowed deadline;
  never silently expand allowance, reset clocks or reduce workload.

**Next implementation step:** TASK24 is complete. Proceed to TASK25 using the
retained V11 warm observations, subject to TASK25's own acceptance checks.
