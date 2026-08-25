# TASK_12 — Runs S30-v5 (schedule gate) + K (cache witness)

Plan §6 (rows S30-v5 and K, gate interpretation guard), decision
P3-4; part of work-breakdown T6.
Depends on: TASK_11.  Unblocks: TASK_13.

## Context

This task is one step of Phase 3 of the HolyHammer sledgehammer-parity
project.  Plan: `.agent-files/PLAN_phase_3.md` (read it; section
numbers below refer to it).  Parent plan:
`.agent-files/PLAN_sledgehammer_parity.md` §7.  Ultimate goals of the
whole Phase 3 plan:

- Port Isabelle's premise-selection ensemble into `src/holyhammer/`:
  stature flags (`hhStature`), the MePo relevance filter (`hhMePo`),
  and a learner leg — sparse naive Bayes + the existing kNN, meshed —
  plus the MeSh combination and filter dispatch (`hhLearn`), with
  every Isabelle constant ported verbatim (re-tuning is Phase 8).
- Make `filter` a live per-slice parameter
  (`knn`/`mepo`/`mash`/`mesh`/`none`) wired through
  `hhConfig`/`hhSlice`/`hhSchedule`/`holyHammer`/`hhEval`, with a
  24-slice schedule = the 16 frozen Phase 2 anchor slices + 8 new
  ensemble slices (§4.7).
- Pass the measurement gates (§6): F30 — mesh ≥ each single filter on
  proved and reconstructed counts for both Vampire/96 and E/128 — and
  S30-v5 ≥ Phase 2 S30-v3 (13,198 proved / 11,155 reconstructed),
  with the 16-anchor prefix proved premise- and command-equivalent to
  Phase 2 by a prover-free paired derivation.
- Invariants: zero edits under `src/AI/machine_learning/`; the `knn`
  filter and all 16 anchor slices byte-/premise-equivalent to
  Phase 2; TacticToe's `main_hh_lemmas` contract unchanged; hermetic
  selftests (no prover binaries); `bin/build -t
  --seq=tools/sequences/upto-parallel` green; `tools/h4pedant` clean
  (no tabs, no trailing whitespace, < 80 columns).

Any work done in this task must be a step toward these goals — but
the ultimate plan goals are NOT this task's acceptance criteria.
This task is done when its own Acceptance section holds.

## Read first

- `.agent-files/PLAN_phase_3.md` §1 (P3-4), §4.7, §6, §10
  (risks 5-6).
- `.agent-files/reports/PHASE3_SCHEDULE.md` so far;
  `PHASE2_EXIT.md` (S30-v3 baseline numbers + journal digest).

## Scope

Under the TASK_10 envelope (resumable; worst case ~206 h wall —
expect many sessions; record resume state):

- **S30-v5**: one cell, `Sched {24 slices, 24 cores,
  max_proofs 4, PerSlice}`, 30 s, full corpus, one wave, every
  slice at the full 30 s.  Baseline = the Phase 2 S30-v3 gate
  journal (validated by run A) — no fresh 16-slice rerun.
  Gate: S30-v5 ≥ S30-v3 = 13,198 proved / 11,155 reconstructed,
  both counts.  Historical thresholds (also S30-v2
  12,531 / 10,797) reported as fixed thresholds, never weakened.
- Also record the 8 new slices' unique contributions (which slice
  won, per filter) as Phase 8 seed data.
- **K (cache witness)**: re-run a completed S30-v5 subset on the
  same cache; assert cache hit = zero prover spawns for
  filter-keyed problems too.
- Record all of it in `PHASE3_SCHEDULE.md`.

## Acceptance

1. S30-v5 complete, journal digest recorded, gate verdict on both
   counts against the unweakened thresholds.
2. Unique-contribution table recorded.
3. K shows zero spawns on the re-run subset.
4. On gate failure: fully documented + escalated, no tuning (same
   rule as TASK_11).
