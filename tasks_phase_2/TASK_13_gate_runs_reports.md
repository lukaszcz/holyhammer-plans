# TASK_13 — Gate run S30-v3, cache witness K, exit reports

## Context

This task is part of Phase 2 of the HolyHammer–Sledgehammer parity
project (parent plan `.agent-files/PLAN_sledgehammer_parity.md`;
phase plan `.agent-files/PLAN_phase_2.md` — read it first).  The
project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on the standing
whole-stdlib harness.  This task runs the Phase 2 gate itself and
assembles the exit evidence against plan §9's seven exit criteria.

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.  In particular: if the gate FAILS
(S30-v3 below S30-v2-fresh, or HO subset not strictly better),
this task's deliverable is the honest report and diagnosis — a
translation/scheduler regression to investigate, never tuning, and
never a silently weakened threshold.

## Objective

Run S30-v3 (gate) and K (cache witness) from plan §6; complete
`.agent-files/reports/PHASE2_SCHEDULE.md`; write
`.agent-files/reports/PHASE2_EXIT.md`; update README/release
notes.

## Steps

1. Read plan §6, §9; TASK_12's results in `PHASE2_SCHEDULE.md`.
2. **S30-v3**: full corpus,
   `Sched {16 slices, 16 cores, max_proofs 4}`, 30 s, same
   protocol/envelope as TASK_12 (fresh isolated cache, resumable
   journal, verified run header; ≈ 103 h worst case with two
   16-core cells — plan for resumption).
3. **K (cache witness)**: re-run a completed S30-v3 subset against
   its cache; assert cache hit = zero prover spawns, including on
   the new-format slices.
4. Gate evaluation (record all, with the §6 interpretation —
   equal-wall-time, deliberately unequal-CPU, valid because
   slices 1–8 are exact copies at full timeout):
   - S30-v3 ≥ S30-v2-fresh on proved AND reconstructed counts;
   - HO subset (journal v3): S30-v3 strictly > S30-v2-fresh on
     both counts;
   - historical thresholds reported separately: S30-v2
     12,531 / 10,797 and B30 9,507 / 8,050;
   - anchor argv/premise equivalence for slices 1–8 (mechanical
     check, method recorded);
   - slice-contribution table: which formats/encodings won what.
5. **`PHASE2_EXIT.md`**: verdict against each of plan §9's seven
   exit criteria with evidence pointers (gate numbers, soundness
   selftest/smoke status, parse-back coverage, legacy
   byte-identity via path-restricted diff, build/h4pedant status).
   Follow `PHASE1_EXIT.md`'s structure.
6. README / release notes: update `src/holyhammer/README` (and the
   repo release notes if the Phase 1 precedent did) describing the
   new per-slice format/encoding/lambda selection and the new
   `hhConfig` keys.  Keep to the documented user surface; no
   `.agent-files` references in committed docs.
7. Final checks: `bin/build -t --seq=tools/sequences/upto-parallel`
   green; `tools/h4pedant` clean; reports checked into
   `.agent-files/reports/`.

## Acceptance criteria

- S30-v3 journal complete; K shows zero spawns on cached cells
  including new-format slices.
- `PHASE2_SCHEDULE.md` finalized (all four runs) and
  `PHASE2_EXIT.md` gives an explicit pass/fail verdict per §9
  criterion with evidence — a failed gate honestly reported with
  diagnosis satisfies this task (fixing it is follow-up work
  scoped by the owner).
- README/release notes updated; build + h4pedant green.

## Dependencies

TASK_12.
