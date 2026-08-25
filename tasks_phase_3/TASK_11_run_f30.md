# TASK_11 — Run F30 (ensemble gate)

Plan §6 (row F30, subset definitions, shape evidence), decision
P3-5; part of work-breakdown T6.
Depends on: TASK_10.  Unblocks: TASK_12.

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

- `.agent-files/PLAN_phase_3.md` §1 (P3-5), §6 (protocol,
  subsets, shape criteria, budget), §10 (risk 3).
- `.agent-files/reports/PHASE3_SCHEDULE.md` (TASK_10 preflight
  numbers).

## Scope

Full-corpus F30 under the TASK_10 envelope (resumable; worst case
~52 h wall on 32 one-shot workers — expect multiple sessions):

- Conditions: `Prover` cells — vampire × {Knn 96, Mepo 96,
  Mash 96, Mesh 96} and e × {Knn 128, Mepo 128, Mash 128,
  Mesh 128}, 30 s, reconstruction enabled, chainy regime,
  isolated caches.
- Evaluate the P3-5 gate: mesh ≥ each single filter on proved AND
  reconstructed counts, for both provers.
- Seen/fresh subset table from journal v4: (a) HARD — on the seen
  subset, mash ≥ mepo on proved count for each prover;
  (b) direction check — mepo's proved-count ratio vs mash higher
  on fresh than on seen.  A violation of (b) is investigated and
  written up, not silently accepted.
- Record everything (headers, per-condition counts, subset table,
  gate verdicts) in `PHASE3_SCHEDULE.md`.
- F30 results are gate evidence ONLY — never slice-table tuning
  input (§4.7 identities are frozen).

## Acceptance

1. All 8 conditions complete over the full 24,721-goal corpus
   with journal digests recorded.
2. Gate verdict computed and recorded for both counts × both
   provers; seen/fresh table present; criterion (a) evaluated;
   (b) evaluated with a written investigation if violated.
3. If the gate FAILS, this task is still "done" when the failure
   is fully documented with per-condition evidence and escalated
   to the owner — do not tune slices or constants to pass.
