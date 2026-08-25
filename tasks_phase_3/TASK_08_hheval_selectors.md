# TASK_08 — `hhEval` part 1: selectors, `PerSlice`, journal v4,
report subsets

Plan §4.5 (selector grammar, journal v4, report), §7 (hhEval
bullet); first part of work-breakdown T5.
Depends on: TASK_07.  Unblocks: TASK_09.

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

- `.agent-files/PLAN_phase_3.md` §2, §4.5, §6 (subset
  definitions), §11.
- `src/holyhammer/hhEval.sml` (`selector` grammar :85-90, journal
  writer/parsers, report code).

## Scope

- **Selectors**: `Mepo of int`, `Mash of int`, `Mesh of int`
  (spellings `"mepo" ^ n` etc.) for one-shot `Prover` cells;
  `PerSlice` (spelling `"perslice"`), valid ONLY for `Sched`
  engines: each slice's filter governs, one ranking per distinct
  filter at that filter's schedule-max nfacts (the live-path
  rule).  `Deps`/`Knn` unchanged.
- **Journal schema v4**: cell entries gain `"fresh" : bool` from a
  pure, exported classifier: a goal is fresh-symbol iff its
  statement (after stripping) contains a constant whose `Thy` is
  the goal's own theory.  Parsers accept v1-v4; Phase 2 v3 gate
  journals remain readable.  No other schema change (per-slice
  filter strings are journalled already).
- **Report**: per-filter condition rows; seen-vs-fresh subset
  table (proved / reconstructed per filter per subset);
  slice-contribution rows keyed by (slice, filter).

## Tests (hermetic)

- Selector round-trip incl. new spellings; `PerSlice` validation
  (rejected for non-Sched).
- Journal v4 round-trip + v3 back-compat (parse a fixture v3
  journal, ideally a Phase 2 excerpt).
- Fresh-classifier unit tests (fresh and seen fixture goals).
- Report subset aggregation on fixture journals.

## Acceptance

1. All §Scope items implemented; `PerSlice` Sched cells construct
   per-filter rankings via the TASK_07 path.
2. v1-v4 journals all parse; v4 written by default.
3. All new + existing selftests pass hermetically.
4. `bin/build -t --seq=tools/sequences/upto-parallel` green;
   h4pedant clean; no `src/AI/machine_learning` diff.
