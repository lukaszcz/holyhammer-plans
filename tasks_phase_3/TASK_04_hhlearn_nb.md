# TASK_04 — `hhLearn` part 1: IDF table + sparse naive Bayes

Plan §4.3 (IDF, NB model bullets), §7; first half of
work-breakdown T3.
Depends on: TASK_01.  Unblocks: TASK_05.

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

- `.agent-files/PLAN_phase_3.md` §2, §4.3, §7, §11.
- `.agent-files/research/mash-deep-read.md` (R2) §§2.1-2.2 and
  `.agent-files/research/mash2-paper-notes.md` (R3) §3 — NB
  algorithm, every constant, training filters.
- `src/AI/machine_learning/mlThmData.sml` (`thmdata`,
  `validdep_of_thmid`) and `mlFeature.sml` — consumed READ-ONLY.

## Scope

New `src/holyhammer/hhLearn.sml` + `.sig`, this task covering the
learner core only (curves/mesh/dispatch/context-cache are TASK_05;
structure the module so this layer is exported for tests):

- **IDF**: `idf f = ln nfacts - ln (dffreq f)`, `dffreq` by one
  fold over the shared `(thmid * fea)` list.  Plain IDF — NOT the
  ^6 `symweight` (that stays kNN-internal, P3-2).
- **Dep table**: thmid -> `validdep_of_thmid` result, built once.
- **NB model**: vectors/dicts over fact indices.  Training from the
  facts: each fact self-trains with prior weight 1000 on its own
  features; each fact with intact deps adds weight 1 to each dep on
  the fact's features (`tfreq`/`sfreq` exactly as R2 §2.1).
  Isabelle learning filters: facts with > 20 deps train self-only;
  `def`-stature facts (hhStature) train empty deps; deps whose
  concl mentions only `min`/`bool` constants are dropped.
- **Query**: the exact log-posterior of R2 §2.2 —
  `30·ln T` + known-feature term `w·idf·ln(5·S/T)` +
  unknown-feature term `w·idf·(-18)` + `0.2·Σ idf·ln(1-(S-1)/T)`
  over the fact's non-goal features; goal features unknown to the
  model dropped pre-query; weighted-goal-feature interface (all
  weights 1.0 in Phase 3, P3-2); scores computed for pool
  candidates only (visibility by restriction — no boost constant).

All constants centralized in one record, Isabelle values verbatim.

## Tests (hermetic)

- IDF table golden on a fixture fact/feature list.
- NB scores hand-checked on a small fixture: self-prior, positive,
  absent-feature, and negative terms each exercised.
- Training filters: > 20 deps, def facts, pure-logic deps.

## Acceptance

1. `hhLearn.sml`/`.sig` compile; IDF, dep table, NB train + query
   exported and unit-tested as above.
2. Constants verbatim (30 / 5.0 / -18 / 0.2 / 1000 / 20),
   centralized.
3. New + existing selftests pass hermetically.
4. `bin/build -t --seq=tools/sequences/upto-parallel` green;
   h4pedant clean; no `src/AI/machine_learning` diff.
