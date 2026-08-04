# TASK_02 — `hhTypeEnc`: encoding grammar, adjust, monotonicity

## Context

This task is part of Phase 2 of the HolyHammer–Sledgehammer parity
project (parent plan `.agent-files/PLAN_sledgehammer_parity.md`;
phase plan `.agent-files/PLAN_phase_2.md` — read it first).  The
project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on the standing
whole-stdlib harness.  Phase 2 builds a unified Isabelle-style
translation core (formats FOF/TF0/TX0/TF1/TH0/TH1, evidence-backed
type encodings, four lambda modes, bounded monomorphization) and
gates it with a full-corpus 16-slice S30-v3 run that must beat a
fresh S30-v2 baseline, improve the HO-goal subset, and show no
soundness regressions.

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

New module `src/holyhammer/hhTypeEnc.sml/.sig`: the `type_enc`
datatype, its string grammar, format adjustment, the linear
naked-variable monotonicity calculus, and the datatype-introspection
infinity oracle.  Implements plan §4.2.  The *application* of
encodings (mangling, guards, declarations) is the generator's job
(TASK_06); this module provides the datatypes and decision
procedures.

## Steps

1. Read plan §4.2 and P2-2; the type-enc sections of
   `.agent-files/research/isabelle-translation-deep-read.md`
   (`atp_problem_generate.ML`, archived in `.agent-files/sources/`);
   the monotonicity-calculus material in
   `.agent-files/research/type-encodings-literature.md`.
2. Datatypes as plan §4.2: `type_level`
   (`AllTypes`/`NonmonoNonUniform`), `type_enc`
   (`Native {higher, fool, poly}` / `Guards {poly, level}` /
   `LegacySP`).
3. String grammar `of_string`/`to_string`, exactly the vocabulary:
   `"mono_native"`, `"mono_native_fool"`, `"mono_native_higher"`,
   `"mono_native_higher_fool"`, `"poly_native"`, `"mono_guards"`,
   `"mono_guards??"`, `""` (legacy — only valid with
   `format = "fof"`).  Anything else is an error.
4. `adjust_type_enc : hhTptpProblem.format -> type_enc -> type_enc`
   mirroring Isabelle: THF clamps `higher`/fool to the format's
   capabilities; TFF forces first-order; mono formats force
   mangling; Native on FOF degrades to `Guards` at the same level;
   incoherent pairs raise (errors surface at slice construction /
   `hh_set` time, never mid-run).
5. Infinity oracle `surely_infinite : hol_type -> bool`:
   hardwired `num/int/rat/real/string`; `a -> b` infinite if
   (card a ≥ 2 and card b ≥ 2) or b infinite (cardinality
   composition à la Isabelle's `tiny_card_of_type`); a `TypeBase`
   datatype is infinite if recursive or if some constructor
   argument type is infinite; otherwise unknown ⇒ report false
   (possibly finite — conservative means more guards, never
   unsound).
6. Monotonicity calculus (used by `mono_guards??`): a single linear
   scan over a formula list (post-lambda-handling terms): collect
   the types of possibly-universal ("naked") variables on either
   side of a positive equality and of `fequal`-style occurrences;
   `maybe_nonmono` starts at `{bool}`.  Export a function computing
   the set of types that need encoding: intersects
   `maybe_nonmono` and not `surely_infinite`.  Design the exact
   term-shape interface together with what the generator will feed
   it (plan §4.5 pass 7 runs it after firstorderization decisions;
   keep the interface term-based and document it in the `.sig`).
7. Selftests (extend `selftest.sml`, hermetic): grammar round-trip
   and rejection table; the adjust matrix (each format × each
   encoding, including the degrade and error cells); oracle unit
   tests (`num`, `bool`, `bool -> bool`, `num list`, `'a list`,
   `unit` (`one`), a fixture enumerated datatype defined in the
   test); calculus decisions on fixture formula sets exercising
   naked vs guarded occurrences.
8. Add to `Holmakefile`.

## Acceptance criteria

- Grammar accepts exactly the eight strings above and rejects all
  else with a clear message; `adjust_type_enc` matches the plan
  matrix on every tested pair.
- Oracle: `num`/`num list`/`bool -> bool -> bool`-style cases
  correct; unknown datatypes conservatively finite; recursive
  datatypes infinite.
- Calculus fixture decisions match hand-computed expectations.
- Hermetic selftests pass;
  `bin/build -t --seq=tools/sequences/upto-parallel` green;
  `tools/h4pedant` clean.

## Dependencies

TASK_01 (`hhTptpProblem.format` consumed by `adjust_type_enc`).
If sequencing demands it, the format dependency may be typed
against `hhTptpProblem`'s published `.sig` from TASK_01.
