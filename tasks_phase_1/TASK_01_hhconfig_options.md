# TASK_01 — `hhConfig` options layer (`hh_set`/`hh_params`/snapshot)

## Context

This task is part of Phase 1 of the HolyHammer–Sledgehammer parity
project (parent plan `.agent-files/PLAN_sledgehammer_parity.md`;
phase plan `.agent-files/PLAN_phase_1.md` — read it first).  The
project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer — every user-visible capability gets a HOL4
counterpart or a recorded exclusion — and (2) a measured
performance gate on the standing whole-stdlib harness.  Phase 1
builds the scheduler core: time-sliced schedules, an async process
runner with group kill, a result cache, a parallel executor with
early stop, a string-keyed options surface, and harness schedule
mode; its gate is a full-corpus 30 s schedule run beating the
Phase 0 portfolio union (9,507 proved / 8,050 reconstructed of
24,721 goals).

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

Extend `src/holyhammer/hhConfig.sml/.sig` with the typed options
record and the string-keyed runtime options surface (owner decision
P1-4).  Implements plan §3.1 (`PLAN_phase_1.md`) exactly.

## Steps

1. Read plan §3.1 and the current `hhConfig.sml/.sig` (Phase 0:
   config files, env overrides, state dir, discovery).
2. Add the `hh_options` record exactly as specified in §3.1
   (timeout, max_proofs, provers, slices, cores, filter,
   max_facts, minimize, preplay_timeout, minimize_timeout, cache,
   cache_dir, cache_max_entries, debug_dir).
3. Key table with the §3.1 defaults — note `timeout` default is
   **30** (changes the Phase 0 default 10), `slices` 0 means
   `24 × cores` computed at snapshot, `cores` 0 means
   `numPhysicalProcessors` else `numProcessors`, `max_facts` ""
   means NONE, `debug_dir` "" means NONE.  Each key carries a
   parser/validator and a doc line.  Prover names are validated
   against the `hhProver` registry at set *and* snapshot time.
4. API: `hh_set : string * string -> unit` (unknown key or
   unparsable value → HOL_ERR listing valid keys / expected form),
   `hh_unset`, `hh_get`, `hh_params : unit ->
   (string * string * string) list` (key, effective value,
   provenance ∈ set/config/env/default) plus a printer, and
   `snapshot : unit -> hh_options`.
5. Precedence: runtime `hh_set` > config file > env > default.
   This adds a runtime layer on top of Phase 0's
   file > env > default; the Phase 0 `get`/`get_int`/… functions
   and existing keys (`eval.dir`, `prover.<p>.executable`) are
   unchanged and join the same namespace.
6. At `snapshot` time, assign `preplay_timeout` /
   `minimize_timeout` into the existing
   `hhReconstruct.reconstruction_timeout` /
   `minimization_timeout` refs (their `.sig` stays; the refs
   become implementation detail set from options).
7. `holyHammer.set_timeout n`: reimplement as
   `hh_set ("timeout", Int.toString n)` but *also* keep setting
   `timeout_glob` for now so current callers behave until TASK_07
   deletes the ref.  Add a one-line deprecation note to the
   README (full README rework is TASK_07).
8. Selftests in `src/holyhammer/selftest.sml` (testutils idiom,
   hermetic, no prover binaries): precedence including the new
   runtime layer, validation errors, provenance reporting,
   snapshot defaults (`slices`/`cores` computed), round-trip with
   temp HOME/HOLDIR fixtures.

## Acceptance criteria

- `hh_set`/`hh_unset`/`hh_get`/`hh_params`/`snapshot` compile and
  behave per §3.1; selftests above pass.
- Effective `timeout` default is 30; provenance printing works for
  all four layers.
- Phase 0 config/env behavior and existing keys unchanged
  (existing selftests still pass).
- `bin/build -t --seq=tools/sequences/upto-parallel` green;
  `tools/h4pedant` clean (no tabs, no trailing whitespace,
  < 80 columns).

## Dependencies

None (first task; can run in parallel with TASK_02 and TASK_08).
