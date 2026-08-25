# TASK_07 — Wiring part 2: `hhSchedule` rankings/keys + `holyHammer`
per-filter rankings

Plan §4.4 (hhSchedule, holyHammer bullets), §7 (plumbing bullet);
rest of work-breakdown T4.
Depends on: TASK_05, TASK_06.  Unblocks: TASK_08.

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

- `.agent-files/PLAN_phase_3.md` §2, §4.4, §11.
- `src/holyhammer/hhSchedule.sml` (`run`, `export_problems`,
  `named_memo`, `problem_key`:58-71), `holyHammer.sml`
  (`main_hh_result`:146-172, `hh_pb`, `main_hh_lemmas`),
  `hhLearn.sig` (TASK_05), `holyHammer.sig:16` (TacticToe
  contract), `tacticToe.sml:93-100`.

## Scope

- **`hhSchedule`**: `run` takes
  `rankings : (string * string list) list` (filter -> ranked
  thmids), replacing the single `premises`.  `export_problems`
  re-keys `named_memo` by `(filter, nfacts)`; `problem_key` /
  `same_problem_key` / `distinct_problem_slices` gain the filter
  field; problem dirs become
  `problems/<filter>.<format>.<enc>.<lam>.<nfacts>/`.  A slice
  whose filter has no `rankings` entry is a construction-time
  error, never a silent empty problem.  Pool, budgets, kill,
  cache, reconstruction queue untouched.
- **`holyHammer`**: `main_hh_result` builds the `hhLearn` context
  once per invocation (after `create_thmdata`) and computes one
  ranking per distinct filter in the schedule, each at that
  filter's max nfacts over its slices (`premise_order` becomes the
  `knn`/`none` legs of `hhLearn.rank`).  `hh_pb` unchanged.
  `main_hh_lemmas` keeps its signature and semantics.

## Tests (hermetic)

- `problem_key` distinctness for slices differing only in filter.
- `hhSchedule` routing with fixture provers: distinct problem dirs
  and contents per (filter, nfacts); missing-ranking construction
  error raised.
- TacticToe contract: `main_hh_lemmas` type + behavior selftest.
- Anchor guarantee: an all-`knn` schedule produces the same
  premises/problems as the pre-change path on a fixture.

## Acceptance

1. End-to-end schedule construction works with mixed-filter slice
   lists on fixtures; all four §Tests bullets pass.
2. `hh_pb` and `main_hh_lemmas` byte-compatible (signature +
   selftested behavior).
3. All new + existing selftests pass hermetically.
4. `bin/build -t --seq=tools/sequences/upto-parallel` green;
   h4pedant clean; no `src/AI/machine_learning` diff.
