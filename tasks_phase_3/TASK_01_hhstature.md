# TASK_01 — `hhStature`: stature flags module

Plan §4.1, §7 (hhStature bullet); work-breakdown T1.
Depends on: nothing.  Unblocks: TASK_03, TASK_04.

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

- `.agent-files/PLAN_phase_3.md` §2 (ground facts), §4.1, §7, §11.
- `.agent-files/research/phase3-hol4-current-state.md` — stature
  sources section.
- `src/BasicProvers.sml:1208-1217` (ThmSetData "simp" deltas),
  `src/DefnBaseCore.sig`, `DB` class API, `TypeBase.elts` /
  `induction_of`, `src/holyhammer/` existing module + selftest style.

## Scope

New `src/holyhammer/hhStature.sml` + `hhStature.sig`:

```
type stature = {simp : bool, local_ : bool, def : bool,
                induction : bool}
type statures
val create_statures : unit -> statures
val stature_of : statures -> string -> stature   (* thmid *)
```

Each source is a one-pass set build exactly as §4.1 specifies:

- `simp`: fold ThmSetData `settype = "simp"` deltas
  (`current_data`): `ADD (kernelname, _)` inserts
  `Thy ^ "Theory." ^ Name`; `REMOVE name` deletes.  The
  `augment_srw_ss`-frag / typebase-simpls gap is a recorded
  limitation — no simpLib edits.
- `local_`: thmid theory prefix = `Theory.current_theory ()`.
- `def`: thmid in `DefnBaseCore.current_userdefs` (via each
  presentation's `thmname`) or `DB` class `Def`.
- `induction`: (a) concl matches a dict of `TypeBase.elts`
  `induction_of` conclusions (by `goal_compare`), OR (b) base name
  contains `"induct"` (case-insensitive) AND the concl with outer
  universals stripped binds a variable of type `_ -> ... -> bool`.
  Export both prongs as pure functions for tests.

Statures are computed for theory-named thmids; namespace thms get
all-false.  Cache-wiring into the `hhLearn` context is a LATER task
(TASK_05) — here `create_statures` just does the one-pass builds.

## Tests (extend `src/holyhammer/selftest.sml`, hermetic)

- Simp-delta fold on fixture ADD/REMOVE sequences.
- Induction shape: a TypeBase-style induction concl; an
  "..._induct"-named non-induction fact; a P-quantified
  non-induction lemma.
- Def detection on a `DefnBase`-registered fixture.

## Acceptance

1. `hhStature.sml`/`.sig` exist, compile, exports as above.
2. All new selftests pass hermetically (no prover binaries);
   existing selftests still pass (`Holmake` in `src/holyhammer`,
   then run the selftest as the directory's convention does).
3. `bin/build -t --seq=tools/sequences/upto-parallel` green.
4. `tools/h4pedant` clean on touched dirs; no tabs, no trailing
   whitespace, < 80 columns.
5. `git diff --stat -- src/AI/machine_learning` is empty.
