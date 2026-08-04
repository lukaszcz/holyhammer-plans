# TASK_06 — `hhProblemGen` back end: firstorderize + encode (passes 6–8)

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
show no soundness regressions.  Encoding soundness is the phase's
top risk: a wrong guard/mangling rule lets provers "prove"
non-theorems, wasting slices and poisoning later learning.

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.  `hhProblemGen` is completed across
TASK_05/06/07; this task delivers passes 6–8.

## Objective

Extend `src/holyhammer/hhProblemGen.sml` with plan §4.5 passes 6–8:
firstorderization, the monotonicity scan, and encoding application
— turning the pass-5 IR into `hhTptpProblem` formulas plus
declaration lines.  Every encoding of P2-2 must be covered:
`mono_native(_fool)`, `mono_native_higher(_fool)`, `poly_native`,
`mono_guards`, `mono_guards??`.  (The legacy `""` encoding never
reaches this module — dispatch guarantee, TASK_08.)

## Steps

1. Read plan §4.5 passes 6–8, §4.2 encoding semantics, and the
   corresponding `atp_problem_generate.ML` sections in
   `.agent-files/research/isabelle-translation-deep-read.md`.
2. **Pass 6 firstorderization** (non-HO formats): build the symbol
   table with occurrence arities; `Sufficient_App_Op`
   minimum-arity policy (partial application only where a
   function-typed variable could consume it); switch to
   `Min_App_Op` for `poly_native` above 45 facts (Isabelle's
   threshold); explicit application operator `app.` and predicator
   `pp.` for boolean terms in term position; FOOL formats: native
   bool, no predicator.  Record `app.`/`pp.` occurrence (helper
   table input, TASK_07).
3. **Pass 7 monotonicity scan**: iff the encoding is
   `mono_guards??`, run `hhTypeEnc`'s calculus over all formulas
   (post-lambda, pre-encoding) to get the needs-encoding type set.
4. **Pass 8 encoding application**, per §4.2 semantics:
   - Mangled monomorphic: each ground instance of a polymorphic
     constant becomes `c.<thy>.<name>.<mangled tyargs>`
     (`add_tyargltag`-style printing); ground types become sorts
     `ty.<mangled>`; leftover type vars mangle as opaque names.
   - `poly_native` (TF1): tyops declared `$tType > ... > $tType`;
     constants declared once at most-general type under `!>`;
     occurrences apply native type args; formula type vars bound by
     `TyQuant`.  No class guards (HOL4 has no classes).
   - `mono_guards(??)` (FOF): guards are unary predicates
     `gd.<mangled ty>(x)` inserted at each quantifier iff
     `should_guard` — `AllTypes`: always; `NonmonoNonUniform`: only
     naked variables of possibly-nonmonotonic types (pass 7's
     set).  Per-symbol result-guard axioms (`gsy.` lines) for
     encoded result types; one witness constant `wit.<ty>` with
     `gd.<ty>(wit.<ty>)` per guarded type (sound: HOL types
     nonempty).
   - Declarations (tyop decls, sym decls, guard axioms, witnesses)
     emitted for typed formats; nothing declared for FOF.
5. Record a short per-encoding soundness argument as comments at
   the encoding-application code (plan risk 1 mitigation:
   "per-encoding soundness argument recorded in the code").
6. Selftests (extend `selftest.sml`, hermetic, pass-level):
   app-operator minimum arities on fixtures with/without
   function-typed variables; the 45-fact `Min_App_Op` switch;
   predicator insertion vs FOOL native bool; mangling of constants,
   sorts, and leftover type vars; TF1 declarations and `TyQuant`
   binding; guard insertion `AllTypes` vs `??` (a naked-equality
   fixture where `??` guards strictly fewer variables); `gsy.` and
   `wit.` line generation.
7. `Holmakefile` untouched unless new files are added.

## Acceptance criteria

- Every P2-2 encoding path produces `hhTptpProblem` structures on
  the fixtures, verified against hand-written expectations.
- `mono_guards??` provably guards fewer quantifiers than
  `mono_guards` on the fixture where monotonicity applies, and the
  same set when the oracle reports possibly-finite.
- Per-encoding soundness comments present at the code.
- Hermetic selftests pass;
  `bin/build -t --seq=tools/sequences/upto-parallel` green;
  `tools/h4pedant` clean.

## Dependencies

TASK_05 (and via it TASK_01–04).
