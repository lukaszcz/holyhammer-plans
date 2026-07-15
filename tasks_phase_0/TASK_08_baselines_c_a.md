# TASK_08 — Baseline runs C and A; draft report

## Context

This task is part of Phase 0 of the HolyHammer–Sledgehammer parity
project (parent plan: `.agent-files/PLAN_sledgehammer_parity.md`).
The project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on a standing
whole-stdlib evaluation harness, decisively beating the 2019
baseline (30.4 % proved / 28.4 % reconstructed).  Phase 0 needs
honest "before" numbers: what the shipped pipeline achieves today,
anchored against Gauthier's 2019 measurement, *before* the legacy
code path is deleted.

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.  In particular the baselines are
measurements, not targets: low numbers are a valid, reportable
outcome.

## Objective

Execute baseline runs C and A of plan §5 (`PLAN_phase_0.md`) on the
harness and draft the report.  This task runs BEFORE the legacy
code removal (TASK_09) so the legacy invocations remain measurable
via the `*-legacy` registry entries.

## Steps

1. Read `PLAN_phase_0.md` §5 in full (protocol, recorded deviation,
   compute budget) and §3.5's run-header requirements.
2. Preflight: verify pinned provers probe correctly; run a
   `--sample`d mini-run of each condition first to shake out
   config; only then start recorded full-corpus runs (no sampling
   for the record).
3. Run C (2019 anchor): bushy, `Deps`, `e-legacy`, 5 s,
   reconstruct.  Comparison point: Gauthier 27/05/19 — 30.4 %
   proved / 28.4 % reconstructed on 12 069 theorems.
4. Run A (as-is): chainy, `Knn` per legacy counts (e 128 /
   vampire 96 / z3 32), legacy registry entries, 10 s,
   reconstruct.  Z3-TPTP condition included only if a
   `-tptp`-capable z3 binary is found on this machine; otherwise
   record the exclusion explicitly.
5. Record the standing deviation up front in the draft report: the
   historic binary pins (E 2.0, Z3 4.0, Vampire 4.2.2) are
   unobtainable for arm64 Linux, so runs C/A execute the *legacy
   invocations and pipeline parameters* on the pinned modern
   binaries — the number measures the shipped pipeline, not 2019
   binaries.
6. Compute expectations (32 cores, 32 workers): run C ≈ 0.5 h
   wall worst case, run A ≈ 3 h.  Use journal resume if
   interrupted; use `run_in_background` and check periodically
   rather than blocking.
7. Generate reports (`hhEval.report`) for both experiments; draft
   `.agent-files/reports/PHASE0_BASELINE.md` with the C and A
   tables, run-header provenance (prover versions/sha256s, corpus
   size, Dep-stamps), deviations, and brief interpretation
   (run B's rows are added by TASK_11 — structure the document to
   receive them).
8. Preserve the experiment directories (journals + run headers)
   under `src/holyhammer/eval/` (gitignored) — TASK_11 needs the
   raw data for cross-run comparison.

## Acceptance criteria

- Full-corpus (no `--sample`) journals + run headers for runs C
  and A exist and are resume-complete (re-invocation is a no-op).
- `report.md`/`summary.json` generated for both.
- Draft `.agent-files/reports/PHASE0_BASELINE.md` checked in with
  C/A tables, the modern-binaries deviation, the z3 inclusion or
  exclusion note, and the 2019 comparison row.
- Any harness bugs found are fixed (with selftests where
  applicable) and the affected run re-done or resumed — numbers
  in the report must come from the fixed code.

## Dependencies

- TASK_06 (driver), TASK_07 (reports).  Must complete before
  TASK_09 deletes the legacy path.

## Non-goals

- Run B (TASK_11 — it needs TASK_09's modernized wiring).
- No `PHASE0_EXIT.md` (TASK_11).
- No performance tuning: the point is the honest as-is number.
