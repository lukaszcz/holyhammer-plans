# TASK_05 — `hhSchedule` executor core

## Context

This task is part of Phase 1 of the HolyHammer–Sledgehammer parity
project (parent plan `.agent-files/PLAN_sledgehammer_parity.md`;
phase plan `.agent-files/PLAN_phase_1.md` — read it first).  The
project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on the standing
whole-stdlib harness.  Phase 1 builds the scheduler core; its gate
is a full-corpus 30 s schedule run beating the Phase 0 portfolio
union (9,507 / 8,050 of 24,721).  `hhSchedule` is the centerpiece:
the generalization of `holyHammer.parallel_call` (which TASK_07
deletes).

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

New module `src/holyhammer/hhSchedule.sml/.sig` implementing plan
§3.5: types (`event`, `stop_reason`, `suggestion`, `result`),
`run`, worker pool, dedicated reconstruction thread, early stop
with group kill, cache integration, progress events.  The full
hermetic selftest suite is TASK_06 — this task ships the module
plus basic compile/behavior sanity tests only.

## Steps

1. Read plan §3.5 in full, plus §2 (thread-safety ground facts)
   and the current `holyHammer.sml` (`parallel_call`,
   `hh_reconstruct` call path via `hhReconstruct`, `hidef`) and
   `hhExportFof`.
2. Declare the types exactly as in §3.5: `event` (SliceStarted,
   SliceDone, ProofFound, Verified, ScheduleDone), `stop_reason`
   (MaxProofs | Timeout | Exhausted | Interrupted), `suggestion`,
   `result`, and
   `run : {options, goal, premises, progress} -> result`.
3. Problem export **up front on the calling thread**
   (`hhExportFof`/`thml_of_namel` touch global state — no export
   on pool threads): one FOF problem per *distinct nfacts prefix*
   of the ranked premise list, shared across provers, written
   under `<state_dir>/problems/<nfacts>/atp_in`.  The caller
   supplies premises ranked at `n = max nfacts` over the
   schedule.
4. Worker pool: `min(cores, length schedule)` Poly/ML threads
   (Mutex/ConditionVar as used in `src/AI`); a protected queue of
   slices in schedule order; global `deadline = now + timeout`; a
   stop flag.  Each worker: dequeue; if stop set or past
   deadline, exit; `budget = min(slice_budget, deadline − now +
   slack)`; cache lookup (when enabled) else `run_async` with
   `timeout = ceil budget`; on completion emit `SliceDone`, store
   to cache; on `SzsTheorem` with axioms enqueue to the
   reconstruction queue and emit `ProofFound`.
5. **Reconstruction: one dedicated consumer thread** — HOL4
   tactic machinery is single-tactic-at-a-time (§2); this is the
   only sound placement.  Pull ATP successes in arrival order,
   run the existing `hh_reconstruct` (metis + `psMinimize` under
   the options timeouts) via `hidef`; on success append the
   suggestion, bump the verified counter, emit `Verified`; on
   failure log and continue (P1-3: reconstruction failure never
   stops the search).  Skip duplicate premise sets (same sorted
   lemma list as an already verified suggestion).
6. Early stop: when the verified counter reaches `max_proofs`,
   set the stop flag and `kill` every running slice's process
   group.  Hard stop at `deadline + 2 s`: same kill path, drain
   the reconstruction queue head (at most the in-flight item),
   return.  An SML interrupt in the caller (`Interrupted`) also
   kills all groups — no orphans on ^C.
7. `progress` defaults to a printer reproducing today's
   `log_eval` lines; the event stream is Phase 7's UX contract —
   declared now, consumed later.
8. Basic sanity tests in `selftest.sml`: module compiles; a
   trivial fixture run (instant recorded-output script) produces
   a sane event sequence and result record.  (Full suite —
   early-stop kill, cache zero-spawn, etc. — is TASK_06.)

## Acceptance criteria

- `hhSchedule` compiles with the §3.5 types verbatim; basic
  fixture run returns a well-formed `result` with correct
  `stopped` reason.
- Export happens only on the calling thread; reconstruction only
  on the single consumer thread (assert by construction/review;
  TASK_06 tests behavior).
- No regression in existing `src/holyhammer` selftests.
- `bin/build -t --seq=tools/sequences/upto-parallel` green;
  `tools/h4pedant` clean.

## Dependencies

TASK_02 (`run_async`/kill), TASK_03 (`mk_schedule`,
`slice_budget`), TASK_04 (`hhCache`).
