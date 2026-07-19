# TASK_09 — `hhEval` Sched worker, report rows, smoke suite

## Context

This task is part of Phase 1 of the HolyHammer–Sledgehammer parity
project (parent plan `.agent-files/PLAN_sledgehammer_parity.md`;
phase plan `.agent-files/PLAN_phase_1.md` — read it first).  The
project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on the standing
whole-stdlib harness.  This task completes schedule mode (owner
decision P1-2) so the Phase 1 gate runs (TASK_10–12) can execute.

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

Execution/reporting half of plan §3.7: the `Sched` worker path,
report aggregation, and the extended smoke suite.

## Steps

1. Read plan §3.7 (and §5's run definitions, for what the report
   must support) plus the TASK_08 data model as landed.
2. Worker: a `Sched` cell snapshots options overridden by the
   engine record (`cores` per cell, cache **on**, `debug_dir`
   off) and calls `hhSchedule.run`; premises per the cell's
   regime/selector exactly as v1 (chainy pool + kNN ranking at
   max-nfacts).  Reconstruction inside the scheduler is the
   cell's reconstruction.  Journal the v2 `Sched` line (winning
   suggestion, stop reason, t_total, per-slice array with cached
   flags).
3. Driver: `run_eval` gains nothing; document (module comment +
   report header) that the caller sizes `ncore` to
   `machine_cores div cores_per_cell`; load = `ncore ×
   cores_per_cell` prover processes, predictable as in Phase 0.
4. Report: `Sched` condition rows beside prover rows and union
   rows (same proved/reconstructed/quantile columns, plus
   slices-run and stop-reason distributions); emit a
   schedule-vs-union comparison table when both exist in an
   experiment set.
5. Smoke suite (`run_smoke`): one `Sched` goal exercising
   export → schedule → group kill → reconstruction end-to-end,
   plus a repeat-with-cache assertion (second run: all slices
   cached, zero spawns — via the TASK_02 spawn counter).  The
   Phase 0 `hammer-smoke.yml` CI picks this up automatically; do
   not change its cadence/gating.
6. Selftests (hermetic): report aggregation over checked-in
   `Sched` journal fixtures (rows, distributions, comparison
   table).

## Acceptance criteria

- A `Sched` cell runs end-to-end through `hhSchedule` with the
  forced overrides (cache on, debug_dir off, per-cell cores).
- Report renders `Sched` rows + distributions + comparison table
  from fixtures; v1 reports unchanged.
- Extended smoke suite green locally (with provers installed) and
  its hermetic parts green without them; cache-repeat assertion
  passes.
- `bin/build -t --seq=tools/sequences/upto-parallel` green;
  `tools/h4pedant` clean.

## Dependencies

TASK_05 (scheduler), TASK_08 (schema v2).  TASK_06 recommended
first.
