# TASK_06 — `hhSchedule` hermetic selftest suite

## Context

This task is part of Phase 1 of the HolyHammer–Sledgehammer parity
project (parent plan `.agent-files/PLAN_sledgehammer_parity.md`;
phase plan `.agent-files/PLAN_phase_1.md` — read it first).  The
project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on the standing
whole-stdlib harness.  Phase 1 builds the scheduler core; several
Phase 1 exit criteria (§8: cache hit = no spawn, early stop leaves
no orphans) are certified by *these* tests.

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

The full hermetic selftest suite for `hhSchedule` (plan §3.5
"Selftests" plus §6): fixture prover configs whose executables are
test-data scripts, exercising the executor with **no prover
binaries and no network**.

## Steps

1. Read plan §3.5 (selftests bullet), §3.2 (fixture conventions),
   §6, and the TASK_05 implementation as landed.
2. Test-data fixture scripts (`sh` used *as fixture material
   only*, never in the production path):
   - forking sleeper (parent spawns a `sleep` child, prints its
     pid, sleeps) — reused/shared with the TASK_02 fixtures;
   - recorded-output printer (prints a captured E/Vampire
     SZS-Theorem output, optionally after a delay);
   - unreconstructable-axiom case (SZS Theorem with fixture
     axioms metis cannot replay on a fixture goal).
3. Build fixture `prover_config` values pointing at these scripts
   and drive `hhSchedule.run`.  Assert:
   - **early stop kills laggards**: one fast success among slow
     sleepers; pool returns in ≪ the slice budget and the
     sleepers' process groups are gone;
   - `max_proofs = 1` vs `2` behavior (number of verified
     suggestions, stop reason MaxProofs);
   - budget truncation near the deadline (a slice dequeued late
     gets a truncated budget);
   - **cache-enabled second run spawns zero processes** — assert
     via the TASK_02 spawn counter (exit criterion 2's hermetic
     half);
   - event sequence sanity (SliceStarted before SliceDone;
     ScheduleDone last; Verified only after ProofFound);
   - reconstruction failure does not stop the schedule
     (unreconstructable fixture first, verifiable one later ⇒
     still get a suggestion);
   - `Exhausted` and `Timeout` stop reasons reachable.
4. Keep everything deterministic enough for CI (generous margins
   on timing asserts; the smoke CI from Phase 0 will run these).

## Acceptance criteria

- All assertions above implemented and green, hermetically
  (verify by running with PATH stripped of real provers).
- Selftest wall time bounded (< ~2 min) so CI stays usable.
- `bin/build -t --seq=tools/sequences/upto-parallel` green;
  `tools/h4pedant` clean.

## Dependencies

TASK_05 (the executor), TASK_02 (spawn counter, fixture
conventions).
