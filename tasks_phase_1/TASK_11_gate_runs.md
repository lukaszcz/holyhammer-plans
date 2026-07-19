# TASK_11 — Gate runs S30 and S10

## Context

This task is part of Phase 1 of the HolyHammer–Sledgehammer parity
project (parent plan `.agent-files/PLAN_sledgehammer_parity.md`;
phase plan `.agent-files/PLAN_phase_1.md` — read it first).  The
project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on the standing
whole-stdlib harness.  S30 *is* the Phase 1 gate measurement:
full-corpus schedule at 30 s vs the Phase 0 B 30 s portfolio
union (9,507 proved / 8,050 reconstructed of 24,721 goals).

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
note in particular that *beating* the baseline is judged at
TASK_12/phase exit; this task's job is to execute and record the
runs faithfully.

## Objective

Execute plan §5's S30 and S10 runs on the full corpus (24,721
goals, 253 theories), chainy regime, kNN selector, cache enabled.

## Steps

1. Read plan §5 (run definitions, compute budget, interpretation
   guard) and the TASK_10 preflight findings.
2. **S30 (gate)**: `Sched {provers = e vampire zipperposition,
   slices = default, cores = 8, max_proofs = 4}`, timeout 30 s,
   4 drivers × 8 cores.  Worst case ≈ 51 h wall, realistic
   ≈ 30 h.  Run in the background; rely on the resumable journal
   across interruptions (resume key `(goal_id, cond)`); monitor
   periodically (load, journal growth, no orphan processes —
   spot-check for exit criterion 3).
3. **S10**: same engine, timeout 10 s (comparison row vs B 10 s
   union 8,886 / 7,575).  ≈ 17 h worst case.  Run after S30 (do
   not overlap; the load model assumes exclusive use).
4. Generate the report for both runs; record proved /
   reconstructed counts, quantiles, stop-reason and slices-run
   distributions, and the schedule-vs-union comparison table.
5. Append the S30/S10 results section to
   `.agent-files/reports/PHASE1_SCHEDULE.md`, including the gate
   interpretation guard verbatim in substance: S30 runs 8
   concurrent slices per goal where the B union ran 3 concurrent
   provers — the comparison is the "portfolio effect realized"
   claim, not an equal-CPU comparison.

## Acceptance criteria

- S30 and S10 complete over the full corpus with parseable
  journals; results reproduced by `report` from the journals.
- Numbers (proved/reconstructed vs the B unions) recorded in
  `PHASE1_SCHEDULE.md` — whatever they are; if S30 does not beat
  the union, record that and flag it for the owner (do not tune
  and re-run inside this task).
- No orphan prover processes observed in spot checks.

## Dependencies

TASK_10 (preflight passed; tables frozen for the recorded run).
Long-running compute task — plan for interruption/resume.
