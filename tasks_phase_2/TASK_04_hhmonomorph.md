# TASK_04 — `hhMonomorph`: bounded monomorphization

## Context

This task is part of Phase 2 of the HolyHammer–Sledgehammer parity
project (parent plan `.agent-files/PLAN_sledgehammer_parity.md`;
phase plan `.agent-files/PLAN_phase_2.md` — read it first).  The
project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on the standing
whole-stdlib harness.  Phase 2 builds a unified Isabelle-style
translation core (formats, encodings, lambda modes,
monomorphization) gated by a full-corpus 16-slice S30-v3 run that
must beat a fresh S30-v2 baseline, improve the HO-goal subset, and
show no soundness regressions.  The literature verdict driving this
task: bounded monomorphization "vastly outperforms complete
encodings of polymorphism", and one must monomorphize *before*
introducing the app operator.

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

New module `src/holyhammer/hhMonomorph.sml/.sig`: a term-level port
of Isabelle's `monomorph.ML` (archived in `.agent-files/sources/`).
Implements plan §4.4.  Premises are terms, so instantiation is
`Term.inst` with a type substitution — no `Thm.instantiate`.
No monomorphization code exists anywhere in the tree today
(grep-verified by the audit); this is greenfield.

## Steps

1. Read plan §4.4; the monomorph section of
   `.agent-files/research/isabelle-translation-deep-read.md`;
   `.agent-files/sources/monomorph.ML`.
2. Classification per fact: **ground** (no type vars), **ignored**
   (some type var occurs outside every polymorphic-constant
   occurrence — dropped from output), **schematic** (record its
   polymorphic constant occurrences).
3. Grounds table: constant name → set of ground type instances.
   Seeding rounds: the goal is round 0; the first 10 facts in
   premise-rank order are round 1; the rest round 2 (Isabelle's
   privileged-facts rule).
4. Round loop: up to `max_mono_iters` rounds; per round, per
   schematic fact, enumerate complete type substitutions matching
   each polymorphic occurrence against the grounds table, requiring
   at least one *new* ground instance; ground constants of new
   instances seed the next round.  Caps (all enforced):
   `max_new_mono_instances` global; 10 instances per fact; 20
   polymorphic occurrences per fact (skip the fact beyond);
   smallest types first for determinism.
5. Interface: take
   `{max_iters : int, max_new_instances : int}` plus the goal term
   and the ranked `(nickname, term) list`; return ground facts
   unchanged plus up to 10 instances per schematic fact (earlier
   rounds and smaller substitutions preferred), each instance
   carrying the *same* premise nickname (ident disambiguation
   `thm<j>.` happens in the generator, TASK_07).  Leftover type
   variables are permitted in output (the encoding mangles them
   opaquely).  Defaults (3 iters / 100 instances) and per-prover
   overrides (E 128, Vampire 256) live in `hhConfig`/registry —
   TASK_08's wiring, not here; this module just takes numbers.
6. Selftests (extend `selftest.sml`, hermetic): fixture premise
   sets with known instantiation closures (list/num/pair chains);
   each cap enforced in isolation; privileged-fact round behavior
   (an instance reachable only via a privileged fact's grounds
   appears one round earlier); ignored-fact dropping; determinism
   (two runs, identical output order).
7. Add to `Holmakefile`.

## Acceptance criteria

- Fixture closures match hand-computed expectations; every cap has
  a dedicated passing test; output is deterministic.
- Facts with type variables outside constant occurrences are
  dropped; ground facts pass through unchanged and unduplicated.
- Hermetic selftests pass;
  `bin/build -t --seq=tools/sequences/upto-parallel` green;
  `tools/h4pedant` clean.

## Dependencies

None.
