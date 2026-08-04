# TASK_11 — Preflight run P (+ `PHASE2_SCHEDULE.md` scaffold)

## Context

This task is part of Phase 2 of the HolyHammer–Sledgehammer parity
project (parent plan `.agent-files/PLAN_sledgehammer_parity.md`;
phase plan `.agent-files/PLAN_phase_2.md` — read it first).  The
project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on the standing
whole-stdlib harness.  The Phase 2 gate costs ~155 h of compute in
the worst case; the preflight exists to catch protocol errors
before the expensive runs (the Phase 1 lesson — its preflight
caught a duplicated-options bug).

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

Run P from plan §6: `--sample 500` of both S30-v2-fresh and S30-v3
conditions on the harness, verifying the protocol end-to-end, and
scaffold `.agent-files/reports/PHASE2_SCHEDULE.md` with the run
headers and preflight evidence.

## Steps

1. Read plan §6 (protocol, budgets, operating envelope) and the
   Phase 1 preflight report under `.agent-files/reports/` for the
   evidence format.
2. Verify run-header preconditions: pinned binaries (absolute
   path/version/SHA-256 triples), isolated initially-empty caches,
   resumable journal paths, 32-core cap, `MemoryHigh=124G`,
   10-minute worker recycling, tmpfs scratch.
3. Run P: `--sample 500`, both conditions
   (S30-v2-fresh: `Sched {8 slices, 8 cores, max_proofs 4}`, 30 s;
   S30-v3: `Sched {16 slices, 16 cores, max_proofs 4}`, 30 s).
4. Check, and record evidence for:
   - schedule order and one-wave budgets (every slice at full
     30 s in the 16-core wave);
   - anchor equivalence: slices 1–8 of S30-v3 command- and
     premise-equivalent to S30-v2-fresh's (effective argv and
     premise prefixes equal — the Phase 1 anchor rule);
   - new-format smoke at scale: each new-format slice exports,
     spawns, and parses back on real sampled goals; no systematic
     export errors or prover parse failures;
   - journal v3 cells carry the `ho` flag; report subset rows
     render;
   - load/cleanup: no leaked processes, worker recycling, cache
     writes land.
5. Write `.agent-files/reports/PHASE2_SCHEDULE.md`: protocol
   restated, run headers, preflight findings, and any deviations.
   If the preflight exposes a defect, fix it (or file it back into
   the responsible module with a failing test), re-run P, and
   record both runs.

## Acceptance criteria

- P completed for both conditions with all §6 header preconditions
  verified and recorded.
- Anchor argv/premise equivalence checked mechanically (not by
  eye) and the check's method recorded.
- No unexplained export failures, prover parse errors, or journal
  anomalies in the sample; `ho` flags present.
- `PHASE2_SCHEDULE.md` scaffold committed under
  `.agent-files/reports/` with the preflight evidence.

## Dependencies

TASK_10.
