# TASK_12 — Runs M and K; Phase 1 reports and exit check

## Context

This task is part of Phase 1 of the HolyHammer–Sledgehammer parity
project (parent plan `.agent-files/PLAN_sledgehammer_parity.md`;
phase plan `.agent-files/PLAN_phase_1.md` — read it first).  The
project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on the standing
whole-stdlib harness.  This task closes Phase 1: the remaining
evidence runs, the reports, and the exit-criteria check.

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

Plan §5's M and K runs, then
`.agent-files/reports/PHASE1_SCHEDULE.md` (final) and
`.agent-files/reports/PHASE1_EXIT.md` with the §8 exit-criteria
checklist.

## Steps

1. Read plan §5 and §8, the TASK_10/11 report sections, and
   `.agent-files/reports/PHASE0_BASELINE.md` /
   `PHASE0_EXIT.md` for format precedent.
2. **M (tuning seed)**: per-slice `Prover` cells for the 8 table
   entries not measured by Phase 0's B (30 s), sampled
   `--sample 4`, 32 workers (≈ 13 h worst case).  Recorded as
   non-gate evidence seeding Phase 8 set-cover tuning.
3. **K (cache witness)**: re-run a completed valid S30-v2 theory subset;
   exit criterion "cache hit = no process spawn": assert zero
   prover spawns and an unchanged journal manifest.
4. Finalize `PHASE1_SCHEDULE.md`: original TASK_10 and invalid
   11-slice diagnostic evidence; corrected preflight,
   B30-current/S30-v2/B10-current/S10-v2 (TASK_11); M and K; the
   equal-wall/unequal-CPU interpretation guard; pinned executable
   provenance; isolated-cache evidence; and the recorded deviations
   (SHA-1 keying P1-5, budget formula §3.3, verified-counting delta
   P1-3).  Never present the original S30/S10 as gate rows.
5. Write `PHASE1_EXIT.md`: walk every §8 exit criterion with
   evidence (numbers, selftest names, grep results for deleted
   identifiers, build/h4pedant status, macOS group-kill
   portability caveat recorded per §9 risk 2).  State plainly
   which criteria hold and which do not — an honest "not met"
   with evidence beats a soft pass.  Criterion 1 is judged from the
   corrected TASK_11 rows: S30-v2 must be at least fresh same-commit
   B30-current on both counts, with the fixed historical B30 threshold
   reported separately.  Confirm that the 10-second rows were run only
   after the S30-v2 pass.
6. Check both reports in (`.agent-files/reports/` is the
   convention from Phase 0).

## Acceptance criteria

- M and K complete; K shows zero spawns on the re-run subset,
  journal manifest unchanged.
- `PHASE1_SCHEDULE.md` and `PHASE1_EXIT.md` checked in, covering
  every §8 criterion with evidence and every recorded deviation.
- Final `bin/build -t --seq=tools/sequences/upto-parallel` green;
  `tools/h4pedant` clean.

## Dependencies

TASK_11 (corrected B30/S30/B10/S10 protocol complete — K re-runs
valid S30-v2 cells; M needs the machine free).
