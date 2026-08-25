# TASK_09 — `hhEval` part 2: pool-restriction fix, paired anchor
derivation mode, smoke

Plan §4.5 (pool-restriction fix, derivation, smoke), §7 (smoke
bullet); rest of work-breakdown T5.
Depends on: TASK_08 (serializes hhEval edits).  Unblocks: TASK_10.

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

- `.agent-files/PLAN_phase_3.md` §2, §4.5, §6 (run A), §11.
- `src/holyhammer/hhEval.sml` (`select_knn`:1330-1338, smoke);
  `.agent-files/reports/PHASE2_EXIT.md` + the Phase 2 TASK13
  derivation technique it describes; `hhCache.key_of`.

## Scope

- **Pool-restriction fix**: `select_knn`'s linear `List.exists`
  pool test replaced by `Redblackset` membership — same rows, same
  order; premise-equivalence asserted by a selftest comparing old
  vs new implementations on a fixture (keep the old one available
  to the test, e.g. locally or behind the test).
- **Paired anchor derivation mode** (P3-4, run A's engine): a
  prover-free mode that, per goal, constructs the 16-slice anchor
  schedule on the gate source state and asserts (a) premise-list
  equality and (b) normalized-argv equality against the recorded
  Phase 2 baseline TSV/journal, plus (c) `hhCache.key_of` request
  equality — zero prover spawns.  Output: a mismatch report
  (empty = pass) in the journal/report conventions.
- **Smoke** (`run_smoke`): one end-to-end goal per new filter
  (mepo/mash/mesh) through export -> prover -> parse-back ->
  reconstruction; the Phase 2 soundness matrix unchanged.

## Tests

- Hermetic: `select_knn` equivalence selftest; derivation-mode
  logic on fixture journals (equality and injected-mismatch
  cases).
- Smoke additions run only under the pinned-prover smoke suite
  (`smoke.sml`), per existing convention — verify they pass if
  pinned provers are available on this machine; otherwise verify
  compile + fixture-level logic and note it.

## Acceptance

1. `select_knn` fix in place with the equivalence selftest green.
2. Derivation mode runs prover-free end-to-end on a small fixture
   corpus and reports mismatches correctly (both directions).
3. Smoke covers mepo/mash/mesh; soundness matrix untouched.
4. All new + existing selftests pass hermetically.
5. `bin/build -t --seq=tools/sequences/upto-parallel` green;
   h4pedant clean; no `src/AI/machine_learning` diff.
