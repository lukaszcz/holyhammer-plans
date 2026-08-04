# TASK_03 — `hhLamTrans`: four lambda modes, parser-safe combs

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
show no soundness regressions.

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

New module `src/holyhammer/hhLamTrans.sml/.sig`: the four P2-4
lambda-translation modes over HOL terms.  Implements plan §4.3.
Interface:

```
val translate :
  string -> term list -> term list * (string * term) list
  (* mode -> formulas -> (rewritten formulas, lambda-def facts) *)
```

Vocabulary: `"lifting"`, `"combs"`, `"combs_and_lifting"`,
`"keep_lams"`, `""` (legacy path only — reject here).

## Steps

1. Read plan §4.3 and P2-4; the lambda sections of
   `.agent-files/research/isabelle-translation-deep-read.md`; the
   history of the combinator breakage in commit `b7fca5c48` (the
   compile-time `combinTheory` open broke session parsing) and the
   k-14 capture fix `269a28b84` in `hhTranslate.sml`.
2. **`lifting`**: close each formula over free variables; descend
   the logical skeleton; replace each maximal lambda (input is
   already beta-eta contracted by the generator's presimp) by a
   fresh symbol `lam.<j>` applied to its captured term *and type*
   variables; return the definition fact `∀vs. lam.<j> vs = body`
   as a separate named fact.  Definitions are top-level facts, each
   closed over its own type variables — no cross-formula capture
   channel (the k-14 lesson; see plan §4.3 for the argument).
   Numbering `j` deterministic per `translate` call.
3. **`combs`**: Schönfinkel–Turner abstraction elimination to
   `S K I C B`.  Obtain the combin constants at **runtime** via
   `prim_mk_const {Thy="combin", Name=...}` — never a compile-time
   `open combinTheory`.  Do not inject helper equations here: the
   generator's helper table does that (TASK_07) via
   `DB.fetch "combin"`.
4. **`combs_and_lifting`**: run `lifting`; for each definition also
   emit the combinator translation of its intentionalized form
   (`c = λvs. body` combinator-eliminated), both facts named from
   the same `lam.<j>` stem.
5. **`keep_lams`**: eta-contract only; lambdas flow through (the
   generator downgrades `keep_lams` to `lifting` on non-HO formats
   — not this module's concern, but document it in the `.sig`).
6. Selftests (extend `selftest.sml`, hermetic): each mode on
   fixture terms — nested lambdas, lambdas under quantifiers,
   polymorphic lambdas (the k-14 shape); well-formedness (no
   residual abstractions except under `keep_lams`);
   combinator-elimination correctness by beta-normalizing the
   result against the input (use conversions/`aconv`, not the
   prover pipeline).  A grammar-pollution test: linking the module
   must not alter parsing of a fixture source (the `b7fca5c48`
   regression class) — write this test FIRST (plan risk 5,
   test-first requirement).
7. Add to `Holmakefile`.

## Acceptance criteria

- All four modes produce well-formed output on the fixtures; combs
  output beta-normalizes back to the input; lifting definitions
  are closed (no free term/type variables beyond their binders).
- No compile-time dependency on `combinTheory` anywhere in
  `src/holyhammer` (grep-verifiable); the grammar-pollution
  selftest passes.
- Hermetic selftests pass;
  `bin/build -t --seq=tools/sequences/upto-parallel` green;
  `tools/h4pedant` clean.

## Dependencies

None.
