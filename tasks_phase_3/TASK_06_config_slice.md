# TASK_06 — Wiring part 1: `hhConfig` vocabulary + `hhSlice` filter,
tables, rotation

Plan §4.4 (hhConfig, hhSlice bullets), §4.7, §7 (plumbing bullet);
part of work-breakdown T4.
Depends on: nothing (names/values frozen by the plan).
Unblocks: TASK_07.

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

- `.agent-files/PLAN_phase_3.md` §2, §4.4, §4.7, §11.
- `src/holyhammer/hhConfig.sml` (filter validation, :279-281),
  `hhSlice.sml` (the `adjust_slice:76` stomp, tables),
  `hhProver.sig` (slice record already carries `filter`).

## Scope

- **`hhConfig`**: `filter` option
  `valid = one_of ["", "knn", "mepo", "mash", "mesh", "none"]`,
  default `""` = per-slice table value (the `format`/`type_enc`/
  `lam_trans` convention).  Non-empty = schedule-wide override.
  `HOL4_HAMMER_FILTER` spelling unchanged.
- **`hhSlice`**: `adjust_slice` gets `overridden`-style semantics
  for `filter` — global `""` keeps the table value (this removes
  the unconditional stomp at `hhSlice.sml:76`).  `validate_slice`
  checks the vocabulary; `""` is invalid on a slice.
- **Slice tables + rotation** (§4.7, frozen — copy exactly): the
  16 Phase 2 slices unchanged (all `filter = "knn"`), then the 8
  ensemble slices #17-24 from the §4.7 table as new per-prover
  entries, consumption order = rotation order; rotation extension
  `vampire e zipperposition vampire e vampire e vampire`.
  Interactive `hh` uses the same 24-slice tables.

Note: until TASK_07 lands, non-`knn` filters are validated but not
yet routed to rankings; keep the schedule path compiling and the 16
anchor slices behaviorally identical to Phase 2 throughout.

## Tests (hermetic)

- `adjust_slice` overridden semantics (global `""` vs set value).
- Filter vocabulary validation at config and slice level
  (including `""` rejected on a slice).
- Golden 24-slice schedule + rotation (exact §4.7 identities;
  16-prefix equality with the Phase 2 golden).

## Acceptance

1. Config default `""` + vocabulary as above; slice table = exact
   §4.7 contents; anchor 16-prefix golden unchanged.
2. `adjust_slice` no longer stomps per-slice filters; selftested.
3. All new + existing selftests pass hermetically.
4. `bin/build -t --seq=tools/sequences/upto-parallel` green;
   h4pedant clean; no `src/AI/machine_learning` diff.
