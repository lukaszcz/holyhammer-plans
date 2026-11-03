# TASK_24 — Run final isolated cold comparisons

**Current status:** completion, unblocking and measurements quoted below are
historical for their recorded source/runtime, not current-task acceptance.
Unavailable historical artifacts need not be recovered; qualify any new inputs
and evidence under the unchanged task and performance gates.

Milestone: M5 certification, cold stage. Depends on: TASK_23.

Current status: **DONE / cold PASS**. The authorized V11 fresh cohort passed
720/720 cold inequalities and 76/76 reference controls, with 360/360 valid
physical processes. Independent result review, durable archive, restored
restart and release receipt are recorded in [V11 outcome](evidence/TASK_24/ram-v11/OUTCOME.md).
TASK25 may proceed using V11's retained warm observations; TASK25 itself is not
yet complete.

Historical V8 result:
Approved full-RAM/45GiB qualification passed15/15, then360/360 final processes
semantic-valid (24ref+336candidate). All76 reference controls pass;718/720 cold
and320/320 warm inequalities pass. MeSh/M bool/BOOL_CASES_AX same-first-goal
p95 fails parent1.2455066>1.10 and postload1.9979314>1.10 (slot-175).
No reference invalidity, resampling, replacements, old credit or changed gate.
Independent raw/hash/arithmetic audit agrees ALL1040+76 decisions;119 tests
pass across infrastructure/delivery/audit. Complete archive fsync/3 comparisons,
restored documented restart exit1 SAME FAIL, no new native/validator; RAM released.
No coordinator/monitor active. See ram-v8/OUTCOME.md/CLOSURE_REVIEW.md,
final-audit.json and final-archive-receipt.json. All V2–V7 failures retained.
An evidence-supported source change and requalification are authorized, but
this diagnosis does not establish a particular change or material remedy.
The authorized fresh unchanged-candidate cohort subsequently passed in V11.
V6 history follows.

V6 reference controls failed.
V4 retired cleanly at25/360 after~8h admission starvation; disk109GB->28GB.
RAM-V5 retained8 rejected references. RAM-V6's22 native RAM bindings passed
preflight/initial guard, but midpoint failed: parent median1.07506>1.05 and
same-goal1.10545>1.10.184/360 semantic-valid (16ref+168candidate),176 unstarted.
All archived/restored/byte-compared, restart refuses new children; RAM released.
Independent raw audit agrees34/36 available controls,2fail; no acceptance.
Source/clocks/gates/deadline unchanged, no replacements or old timing transfer.
User subsequently approved prospective runtime-closure requalification;
this does not repair V6. See `ram-v6/OUTCOME.md`/`NEXT_REMEDY_REVIEW.md`
and current handoff. V7 failed qualification; V8 qualified, then cold FAIL
as reported above. Neither predecessor is reopened.

## Context

The whole plan replaces the persistent selection platform with lightweight
HOL theorem-data selection, useful incremental learning, and minimal durable
state. Every supported method must match the adopted kNN performance budget
while independent prover/evaluation improvements remain intact. All work here
must advance those goals; they are not this task's acceptance criteria.

## Read first

Index/common contract, current TASK24 handoff/report and storage-v2 workflow,
TASK_23 frozen product/inputs and applicable reused observations, TASK_04
numerical contract. No broad historical-log reread.

## Work

1. Confirm unchanged consumed source/tests/runtime/inputs before the declared
   cold schedule. Use one heavy process within observable resource limits;
   serialize agent-controlled builds, bulk work and warm trials. Record
   observable interference; no host-wide process census, exclusive-machine
   receipt or privileged cache control is required.
2. Collect the remaining fresh-process observations to reach at least twenty
   per final comparison arm for each method/state and corresponding reference,
   counting shared equivalent-arm observations declared in TASK_23. A method
   following another selector in one process is not a cold arm. Reused samples
   must meet final consumed-identity and observable boundary conditions; label
   filesystem caches honestly, including unknown state.
3. Record process-to-result and post-theory-load first-result latencies,
   preprocessing/attachment during loading, batch/components, per-goal output,
   available RSS/I/O metrics, cache labels, raw logs and exit status. Disclose
   unavailable optional metrics rather than requiring privileged monitoring.
   Include learned-delta restore in relevant normal cold costs.
4. Follow fixed restart/failure/outlier policy; preserve failed/interrupted
   attempts. Do not patch the runtime, alter inputs or tune the gate mid-run.
   A source-changing fix returns through affected tests/preflight and explicit
   evidence invalidation, not mixing epochs into one distribution.
5. Produce a compact cold report with empirical median/p95 ratios, per-goal
   regressions, natural versus matched populations and exact outputs.
   Distinguish a failed method from a completed collection job; never call
   attempted runs a pass.

## Acceptance

- Every required cold arm has the predeclared valid observations and raw
  metrics/outputs, plus all failed attempts and reuse explanations.
- Cold results meet the adopted median/p95 contract per method/normal state
  at required boundaries, with per-goal regressions treated as specified.
- If any condition fails, publish the failure and block certification; do not
  spend on an unchanged successor matrix without a reasoned next action.
- Warm p95 and complete final acceptance are not claimed by this task.

## Handoff

Use `handoffs/TASK_24.md` for immutable observation locations, counts,
conditions and pass/block decisions. TASK_25 runs only after cold acceptance.
