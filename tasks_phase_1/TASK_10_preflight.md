# TASK_10 — Preflight sample run and table sanity check

## Context

This task is part of Phase 1 of the HolyHammer–Sledgehammer parity
project (parent plan `.agent-files/PLAN_sledgehammer_parity.md`;
phase plan `.agent-files/PLAN_phase_1.md` — read it first).  The
project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on the standing
whole-stdlib harness.  Phase 1's gate (S30 beating the Phase 0
B 30 s union, 9,507 / 8,050 of 24,721) costs ~30–50 h of wall
time; this preflight de-risks it before the recorded runs.

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

Plan §5's preflight: a `--sample 500` run (≈ 48 goals × both
engine kinds) validating the slice tables' sanity and the load
model before the recorded S30, with any table adjustments
recorded.  Measurement only — code changes limited to table/
rotation tweaks the preflight justifies.

## Steps

1. Read plan §5 (protocol, compute budget, gate interpretation
   guard) and §3.3 (tables are *starting points*; systematic
   tuning is Phase 8).  Check prover binaries are installed and
   probed (`tools/download-provers`, registry probe).
2. Confirm the build is green
   (`bin/build -t --seq=tools/sequences/upto-parallel`) and the
   smoke suite passes before spending compute.
3. Run the preflight: full-corpus `--sample 500`, chainy regime,
   kNN selector, cache enabled, both condition kinds:
   - `Sched {provers = e vampire zipperposition, slices =
     default, cores = 8, max_proofs = 4}` at 30 s;
   - the per-slice `Prover` cells (for load-model comparison).
   Size the driver per §3.7: `ncore = machine_cores div
   cores_per_cell` (32 cores ⇒ 4 workers for Sched cells).
4. Validate: machine load stays ≈ `ncore × cores_per_cell`; no
   orphan processes after the run (spot-check, exit criterion 3);
   per-slice szs/time distributions look sane (no slice that
   never terminates or always instantly fails for structural
   reasons); cache behaves (re-run of a few goals: zero spawns).
5. If the preflight shows a broken/pathological table entry or
   rotation problem, adjust `hhSlice`/registry tables minimally
   and record the change + evidence.  Do not tune systematically
   (Phase 8).
6. Record findings in a draft
   `.agent-files/reports/PHASE1_SCHEDULE.md` (preflight section:
   setup, sample results, load observations, any table
   adjustments with rationale).  TASK_12 completes this report.

## Acceptance criteria

- Preflight completed on both engine kinds; journal parseable;
  report draft section written.
- Load model validated (observed load ≈ plan); no orphan
  processes observed after the run.
- Any table adjustment is committed with its evidence recorded in
  the draft report; build + selftests still green afterwards.

## Dependencies

TASK_06, TASK_07, TASK_09 (full Phase 1 code complete).  Needs
prover binaries on this machine.
