# TASK_08 — `hhEval` condition & journal schema v2

## Context

This task is part of Phase 1 of the HolyHammer–Sledgehammer parity
project (parent plan `.agent-files/PLAN_sledgehammer_parity.md`;
phase plan `.agent-files/PLAN_phase_1.md` — read it first).  The
project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on the standing
whole-stdlib harness.  Phase 1's gate is measured by `hhEval` in
a new schedule mode (owner decision P1-2); this task lands the
data-model half so the worker/report half (TASK_09) can follow.

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

Extend `src/holyhammer/hhEval.sml/.sig` with the v2 condition type
and journal schema, keeping v1 journals (the Phase 0 baselines)
readable.  Implements the data-model portion of plan §3.7.

## Steps

1. Read plan §3.7, the current `hhEval` condition/journal code,
   and the Phase 0 journal schema (Phase 0 plan §3.5,
   `.agent-files/PLAN_phase_0.md`).
2. Condition type v2:

   ```
   datatype engine =
       Prover of string                    (* one-shot, as v1  *)
     | Sched of {provers : string list, slices : int,
                 cores : int, max_proofs : int}
   type condition =
     {cond_id : string, regime : regime, selector : selector,
      engine : engine, timeout : int, reconstruct : bool}
   ```
3. Journal schema v2: header field `schema = 2`.  `Prover` cells
   emit exactly the v1 fields plus `engine: "prover"`.  `Sched`
   cells emit one line per cell with `engine: "sched"`, the
   engine parameters, the winning suggestion fields (as v1), a
   `stop` reason, `t_total`, and a `slices` array (per slice:
   slice descriptor, szs, time, cached flag).
4. Parsing accepts v1 **and** v2 — v1 journals remain readable by
   `report` (Phase 0 baselines must stay reproducible, §9 risk
   7).  Resume key stays `(goal_id, cond)`.
5. Condition validation: `reconstruct = false` is invalid for
   `Sched` (reconstruction inside the scheduler *is* the cell's
   reconstruction) — rejected at validation with a clear error.
6. Keep `report` and the driver compiling and behaviorally
   unchanged for v1/`Prover` input; `Sched` aggregation rows and
   the worker come in TASK_09 (stub/skip `Sched` cells cleanly if
   encountered before TASK_09 lands).
7. Selftests (hermetic): v2 encode/parse round-trip (both engine
   kinds), v1 back-compat parsing against a checked-in v1
   fixture, condition validation (step 5), resume with mixed
   v1/v2 journal fixtures.

## Acceptance criteria

- v2 round-trip and v1 back-compat selftests green; Phase 0
  journals parse unchanged.
- Invalid `Sched` conditions rejected at validation.
- Existing `hhEval` selftests and `report` on v1 data unchanged.
- `bin/build -t --seq=tools/sequences/upto-parallel` green;
  `tools/h4pedant` clean.

## Dependencies

None strictly (self-contained types over existing `hhProver.slice`
and Phase 0 `hhEval`); can run in parallel with TASK_01–06.
