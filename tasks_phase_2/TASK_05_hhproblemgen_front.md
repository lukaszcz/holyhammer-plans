# TASK_05 — `hhProblemGen` front end: presimp → proxies (passes 1–5)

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
only the criteria below are.  In particular, `hhProblemGen` is
completed across TASK_05/06/07 (plan §8 T5 split three ways); this
task delivers the module skeleton and passes 1–5 only.

## Objective

New module `src/holyhammer/hhProblemGen.sml/.sig` — the generator —
covering plan §4.5 passes 1–5: presimp, lambda handling,
monomorphization, formula skeleton, proxies/builtins.  Each pass is
a named function unit-testable in isolation (the plan's explicit
requirement); the passes compose over an intermediate
representation the later passes (TASK_06/07) will consume.  The
public `export_pb` entry point is declared (plan §4.5 interface)
but may raise a clear "not yet wired" for now — TASK_07 completes
it.

## Steps

1. Read plan §4.5 (interface + pass order), §4.3/§4.4 signatures,
   and the `generate_atp_problem` sections of
   `.agent-files/research/isabelle-translation-deep-read.md`
   (`atp_problem_generate.ML` archived in `.agent-files/sources/`).
2. Module skeleton: the `export_pb` signature from plan §4.5
   verbatim (`format`, `type_enc`, `lam_trans`, `mono_iters`,
   `mono_instances`; path; `term * (string * thm) list`).  Choose
   and document the inter-pass IR in the `.sig`/comments: it must
   carry named facts (nickname + term) + the conjecture, and after
   pass 4/5 a `hhTptpProblem`-formula-shaped structure whose atoms
   still hold HOL terms (firstorderization in TASK_06 turns terms
   into `tptp_term`).
3. **Pass 1 presimp** (per formula): beta-eta contraction (eta is
   new — nothing in the tree does it today); `LET` unfolded unless
   the format has `$let`; `COND` kept iff the format has `$ite`,
   else left in place for the helper route (the constant stays;
   helpers characterize it — injected in TASK_07); no elim-rule
   normalization (Isabelle-specific, dropped).
4. **Pass 2 lambda handling**: apply `hhLamTrans.translate` with
   the slice's mode over conjecture + premises together;
   definition facts join the premise list under `lam.<j>` names;
   downgrade `keep_lams` to `lifting` when the format is not full
   higher-order (plan §4.3).
5. **Pass 3 monomorphization**: apply `hhMonomorph` iff the
   encoding is `mono_*` (`hhTypeEnc` tells you); `poly_native` and
   legacy skip.  Goal seeded round 0 (the module handles rounds;
   just feed goal + ranked premises + the caps from the record).
6. **Pass 4 formula skeleton**: outer connectives/quantifiers map
   to `Conn`/`Quant`; boolean equality at formula level becomes
   iff.
7. **Pass 5 proxies/builtins** (per occurrence, FOOL-aware):
   logical constants in term position become proxy symbols
   `pxy.not/conj/disj/imp/eq/all/ex/true/false`; full-HO formats
   use native connectives/quantifiers instead (eta-expanding as
   needed); FOOL formats use the native builtin when fully applied
   and the proxy otherwise; `COND` with ≥ 3 args becomes `$ite`
   when the format allows.  This *replaces* legacy formula-lifting
   for formulas in term position (plan §11 rationale).  Record
   which proxies occurred (TASK_07's helper table needs it).
8. Selftests (extend `selftest.sml`, hermetic): pass-level unit
   tests — eta/beta cases, `LET`/`COND` gating per format flags;
   lambda-mode downgrade; mono on/off dispatch by encoding;
   skeleton mapping incl. boolean-equality-to-iff; proxy vs native
   vs `$ite` selection on fixture terms per format
   (FOF/TF0/TX0/TH0 at least).
9. Add to `Holmakefile`.

## Acceptance criteria

- Passes 1–5 exist as individually exported (or test-visible)
  functions with passing unit tests on the fixtures above.
- Presimp performs eta-contraction; `$ite`/`$let`/proxy decisions
  follow the format flags exactly on the tested matrix.
- `export_pb` signature matches plan §4.5 (body may raise
  not-yet-wired).
- Hermetic selftests pass;
  `bin/build -t --seq=tools/sequences/upto-parallel` green;
  `tools/h4pedant` clean.

## Dependencies

TASK_01, TASK_02, TASK_03, TASK_04.
