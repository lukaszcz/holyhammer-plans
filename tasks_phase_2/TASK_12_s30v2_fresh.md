# TASK_12 — Full-corpus baseline run S30-v2-fresh

## Context

This task is part of Phase 2 of the HolyHammer–Sledgehammer parity
project (parent plan `.agent-files/PLAN_sledgehammer_parity.md`;
phase plan `.agent-files/PLAN_phase_2.md` — read it first).  The
project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on the standing
whole-stdlib harness.  The Phase 2 gate compares S30-v3 against a
*freshly reproduced same-commit* S30-v2 — this run — so that any
loss is attributable to the translation/scheduler changes, not to
environment drift.  It also validates that the rewiring left the
legacy path byte-identical in behavior.

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

Run S30-v2-fresh from plan §6 on the full frozen corpus (24,721
goals, 253 theories): `Sched {8 slices, 8 cores, max_proofs 4}`,
30 s, chainy regime, kNN selector, reconstruction enabled, gate
source state.  Record results in `PHASE2_SCHEDULE.md`.

## Steps

1. Read plan §6 and the TASK_11 preflight findings in
   `.agent-files/reports/PHASE2_SCHEDULE.md`.
2. Preconditions per run header: pinned binary triples verified,
   isolated initially-empty cache for this experiment, resumable
   journal, operating envelope (32-core cap, `MemoryHigh=124G`,
   worker recycling, tmpfs scratch, durable copy-back).
   Budget expectation: with four 8-core cells ≈ 52 h worst case —
   plan for resumption across interruptions; the journal is the
   source of truth.
3. Run to completion over the full corpus.  Monitor per the
   Phase 1 envelope; on crashes/wedges, resume from the journal
   and record the incident.
4. Validate the legacy-path guarantee: this run's cells must be
   command- and premise-equivalent to Phase 1's S30-v2 (same
   anchor rule and mechanical check as the preflight; spot-check
   across theories, method recorded).
5. Record in `PHASE2_SCHEDULE.md`: run header, wall/CPU time,
   proved and reconstructed counts (total and journal-v3 HO
   subset), comparison against the historical S30-v2
   (12,531 / 10,797) as a separate fixed threshold, incidents.

## Acceptance criteria

- Full-corpus S30-v2-fresh journal complete (all 24,721 goals
  attempted) with verified run header and durable copy-back.
- Command/premise equivalence to Phase 1's S30-v2 checked and
  recorded; any inequivalence is a stop-the-line finding to fix
  before proceeding (do not proceed to S30-v3 on a broken anchor).
- Counts (total + HO subset) recorded in `PHASE2_SCHEDULE.md`.

## Dependencies

TASK_11.
