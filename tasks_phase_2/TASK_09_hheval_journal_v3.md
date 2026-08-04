# TASK_09 — `hhEval`: journal v3, HO classifier, report subsets

## Context

This task is part of Phase 2 of the HolyHammer–Sledgehammer parity
project (parent plan `.agent-files/PLAN_sledgehammer_parity.md`;
phase plan `.agent-files/PLAN_phase_2.md` — read it first).  The
project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on the standing
whole-stdlib harness.  Phase 2's gate includes a *strict*
improvement on the HO-goal subset (S30-v3 vs a fresh S30-v2, both
proved and reconstructed) — this task builds the instrument that
claim is measured with, so its correctness and stability across
conditions is what makes the gate meaningful.

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

Implement plan §4.8 minus `run_smoke` growth (that is TASK_10):
the HO-goal classifier, journal schema v3, and the report's
per-subset and slice-contribution outputs, in
`src/holyhammer/hhEval.sml/.sig` (current journal v2 code:
`hhEval.sml:277-287` and surroundings).

## Steps

1. Read plan §4.8; the journal v2 schema and its v1-compat parsing
   in `hhEval.sml`; the Phase 1 report machinery.
2. **HO classifier** (pure function, exported for tests): a goal
   (its statement term, after beta-eta contraction) is HO iff it
   contains (a) a lambda not immediately consumed by a binder
   representation, (b) a function-typed bound variable applied in
   the body, or (c) a logical connective/quantifier in term
   position.  Goal-only, translation-independent, deterministic.
3. **Journal schema v3**: cell entries gain `"ho" : bool` from the
   classifier; all other fields unchanged.  Parsers accept
   v1/v2/v3 (the Phase 1 gate journals are v2 and must stay
   readable); writing always emits v3.  Resume over a mixed
   v2/v3 journal must work (Phase 1's mixed-journal precedent).
4. **Report**: per-subset (HO vs non-HO) proved/reconstructed
   rows; a slice-contribution table — which slice won, per
   format/encoding — so the gate's HO claim and Phase 8's tuning
   seed come from the same journals.  For v2 journals without the
   flag, subset rows degrade gracefully (report "n/a", do not
   crash).
5. Selftests (extend the existing hhEval suite, hermetic):
   classifier unit tests — positive: goals with residual lambdas,
   applied function-typed bound variables, connectives in term
   position (e.g. an equality between conjunctions used as an
   argument); negative: plain first-order goals, quantifiers in
   binder position only; idempotence under beta-eta.  Journal
   round-trip v3; v1/v2/v3 mixed parsing and resume; report
   subset arithmetic on a fixture journal.

## Acceptance criteria

- Classifier matches the hand-labeled fixture set exactly and is
  exported in the `.sig`.
- v2 journals (including a real Phase 1 gate journal excerpt as a
  fixture) parse unchanged; v3 round-trips; mixed resume works.
- Report shows HO/non-HO rows and the slice-contribution table on
  a fixture journal.
- Hermetic selftests pass;
  `bin/build -t --seq=tools/sequences/upto-parallel` green;
  `tools/h4pedant` clean.

## Dependencies

None (independent of the generator; touches only `hhEval`).
Can run in parallel with TASK_01–08.
