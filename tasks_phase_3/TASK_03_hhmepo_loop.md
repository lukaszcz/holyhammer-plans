# TASK_03 — `hhMePo` part 2: scoring loop, specials, statures, rank

Plan §4.2 (scoring/loop/stature wiring/interface), §7; second half
of work-breakdown T2.
Depends on: TASK_01, TASK_02.  Unblocks: TASK_05.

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
- `.agent-files/research/mepo-deep-read.md` (R1) — fact_weight,
  take_most_relevant, iter, insert_special_facts, statures.
- TASK_02's exported layer; `hhStature.sig` from TASK_01.

## Scope

Complete `hhMePo` with verbatim ports (constants from the TASK_02
`fudge` record):

- `fact_weight`: partition with `I`/`swap` hyper-membership,
  odd-const zeroing, own-rel instance drop, `rel/(rel+irrel)` with
  non-finite -> 0; rarity bonus `1 + 2/ln(freq+1)`; irrel penalty
  curve x `1.05^(order-1)`; frees x1.5; `%abs` 0.5/2.0; `%thy%`
  0.5/0.25; chained-const discount 0.25.
- `take_most_relevant`: perfect > 0.99999 all accepted, imperfect
  cap `ceil(11.5^(remaining/max))`.
- `iter`: dirty-const re-scoring, hopeless purge (< 0.001) at
  iteration 5, first-iteration threshold halving down to 0.1,
  thresholds (0.45, 0.85), decay
  `thres := 1 - (1-thres)*decay^accepts`,
  `decay = (0.15/0.55)^(1/(max_facts+1))`.
- `insert_special_facts`: `pred_setTheory.SPECIFICATION`,
  `pred_setTheory.GSPECIFICATION`, `boolTheory.IN_DEF` at index 45
  when a set const was used; `boolTheory.EQ_EXT` iff some accepted
  fact uses a constant at two arities; each only when present in
  the candidate pool, silently dropped otherwise.
- Stature wiring: bonuses `simp` 0.15 and `local_` 0.55 subtracted
  from irrel weight; Intro/Elim/Assum/Chained bonuses never fire
  (recorded exclusions).  Goal `asl` terms feed both
  `goal_const_tab` (with `concl`) and the chained-const table
  (0.25 discount).  Goal-const fallback chain: asl+concl pconsts,
  else current-theory facts' pconsts.
- Interface: `mepo_rank` over a context record of pool facts
  (`(thmid, concl)` via `mlThmData.thm_of_name`, fetched once) with
  per-fact pconst lists cached goal-independently, plus statures.
  Design the context type so TASK_05's `hhLearn.context` can embed
  it.  Facts with no pconsts dropped up front.  Returns up to n
  thmids in selection order.

## Tests (hermetic)

- Weight arithmetic against hand-computed values.
- Full-loop golden rankings on a fixture fact set covering:
  threshold-halving, hopeless purge, perfect facts, special-fact
  insertion at 45, the EQ_EXT arity trigger.

## Acceptance

1. `mepo_rank` works end-to-end on fixtures; all internals above
   exported enough to be unit-tested.
2. All constants verbatim from R1, centralized in `fudge`.
3. New + existing selftests pass hermetically.
4. `bin/build -t --seq=tools/sequences/upto-parallel` green;
   h4pedant clean; no `src/AI/machine_learning` diff.
