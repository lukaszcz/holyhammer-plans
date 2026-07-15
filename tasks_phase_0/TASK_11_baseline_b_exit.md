# TASK_11 — Baseline run B; `PHASE0_BASELINE.md` + `PHASE0_EXIT.md`

## Context

This task is part of Phase 0 of the HolyHammer–Sledgehammer parity
project (parent plan: `.agent-files/PLAN_sledgehammer_parity.md`).
The project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on a standing
whole-stdlib evaluation harness, decisively beating the 2019
baseline (30.4 % proved / 28.4 % reconstructed).  Run B measures
the Phase 0 modernization delta and its 30 s row seeds the gate
trajectory; the exit report is the phase's evidence record.

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.  Low numbers are a valid, reportable
outcome; the gate target is set later (Phase 8), not here.

## Objective

Execute baseline run B (plan §5 of `PLAN_phase_0.md`) on the
modernized pipeline, then finalize
`.agent-files/reports/PHASE0_BASELINE.md` and write
`.agent-files/reports/PHASE0_EXIT.md`.

## Steps

1. Read `PLAN_phase_0.md` §5 and §8 (exit criteria); read TASK_08's
   draft `PHASE0_BASELINE.md` and its experiment directories.
2. Run B (modernized): chainy, `Knn` 128/96/128, modern
   `e`/`vampire`/`zipperposition` registry entries, at BOTH 10 s
   and 30 s, reconstruct.  Full corpus, no sampling.  Preflight
   with a `--sample` mini-run first.  Budget: ~13 h wall worst
   case at 32 workers (realistically much less); run in the
   background, rely on journal resume if interrupted.
3. Finalize `PHASE0_BASELINE.md`: C/A/B tables side by side,
   modernization delta (B vs A), the 30 s row called out as the
   §1 gate-trajectory seed, run-header provenance for all runs,
   all recorded deviations (modern-binaries-for-legacy-flags; z3
   inclusion/exclusion), interpretation.  Follow the smt
   worktree's report workflow style if accessible; otherwise a
   clear self-contained markdown report.
4. Write `PHASE0_EXIT.md` — evidence per exit criterion (§8):
   1. registry-driven provers, zero shell scripts under
      `src/holyhammer/provers/` (point at TASK_09's state);
   2. `tools/download-provers` verification status: arm64 Linux
      verified locally; x86_64 Linux = CI smoke job (TASK_12 —
      cross-reference its status honestly, including "pending" if
      not yet landed); macOS rows pinned but unverified, recorded
      as such;
   3. baseline reports checked in;
   4. build green + hermetic selftest coverage + h4pedant clean
      (state the exact commands run and their results);
   5. no-prover `hh` hint (how it was verified);
   6. HolSmt contract request filed (cross-reference TASK_13).
   Unmet or partially-met criteria are recorded as such with
   what's missing — never silently claimed.

## Acceptance criteria

- Full-corpus run B journals + run headers complete (10 s and
  30 s conditions) on the post-TASK_09 code.
- `PHASE0_BASELINE.md` finalized and `PHASE0_EXIT.md` created in
  `.agent-files/reports/`, with honest deviation/verification
  records as above.
- Build still green: `bin/build -t
  --seq=tools/sequences/upto-parallel`; h4pedant clean.

## Dependencies

- TASK_08 (runs C/A + draft report), TASK_09 (modernized wiring —
  run B must measure the post-rewiring pipeline).  TASK_12/13
  status is cross-referenced, not blocked on: record their state
  honestly at writing time.

## Non-goals

- No tuning, no slices, no new formats — B measures exactly the
  Phase 0 modernization.
- Exit-criteria *remediation* beyond honest recording (if a
  criterion fails, report it; fixing may be follow-up work).
