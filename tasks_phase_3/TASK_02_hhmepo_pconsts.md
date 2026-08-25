# TASK_02 — `hhMePo` part 1: pconsts, matching, extraction, tables

Plan §4.2 (representation + extraction + frequency), §7 (hhMePo
goldens for extraction/matching); first half of work-breakdown T2.
Depends on: nothing.  Unblocks: TASK_03.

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

- `.agent-files/PLAN_phase_3.md` §2, §4.2, §7, §11.
- `.agent-files/research/mepo-deep-read.md` (R1) §§1-2 — the
  authoritative source for every constant and rule ported here.
- `.agent-files/sources/` archived `sledgehammer_mepo.ML` /
  `sledgehammer_fact.ML`.

## Scope

New `src/holyhammer/hhMePo.sml` + `.sig`, this task covering the
goal-independent layer (the scoring loop is TASK_03 — structure the
module so these internals are exported for tests and for TASK_03):

- pconst = `(string, ptype)`, name `Thy ^ "$" ^ Name` for constants,
  variable name for frees; `ptype = int * hol_type list` = order
  (`order_of_type` port) + type-argument instantiation via
  `match_type`/`type_subst` against `prim_mk_const`'s generic type;
  degrade to `[]` on match failure; frees get `[]`.
- `match_patternT` / `match_ptype`: vartype matches anything;
  `Type(s,ps)` vs `Type(t,qs)` needs `s = t` + pointwise match with
  Isabelle's asymmetric list rule (shorter *instance* lists match).
  No TFree clause — recorded delta (§4.2, §11).
- `add_pconsts_in_term`: formula-skeleton walk through `=`(bool),
  `/\`, `\/`, `==>`, `~`, `!`, `?`, `?!`, `COND` (boolean branches
  as formulas), `RES_FORALL`/`RES_EXISTS` (set argument as formula
  applied to a dummy); equality RHS with `ext_arg = true`;
  irrelevant consts (`min$=`, `min$==>`, `bool$T/F/~//\/\//COND/
  LET`) never recorded; `bool$IN` and `pred_set$GSPEC` skipped,
  arguments still traversed; unapplied non-`ext_arg` abstractions
  record `"%abs"` at `(order+1, [])`; every fact and the goal also
  records `"%thy%" ^ thy`.
- Frequency table over the candidate pool via raw `strip_comb`
  recursion (no skeleton stripping), as `count_fact_consts`.
- The `fudge` record with all Isabelle default constants in ONE
  place (values in R1 §2 / plan §2), consumed by TASK_03.

## Tests (extend `src/holyhammer/selftest.sml`, hermetic)

- pconst extraction goldens: type-instantiation lists, skeleton
  stripping, `%abs`/`%thy%` pseudo-consts, set-const skipping.
- `match_ptype` direction table (`I`/`swap` cases).
- Frequency-table arithmetic against hand-computed values.

## Acceptance

1. `hhMePo.sml`/`.sig` compile; the listed internals exported.
2. Every constant lives in the single `fudge` record, values
   matching R1 verbatim.
3. New selftests pass hermetically; existing ones still pass.
4. `bin/build -t --seq=tools/sequences/upto-parallel` green;
   h4pedant clean; no `src/AI/machine_learning` diff.
