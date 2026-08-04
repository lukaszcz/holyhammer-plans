# TASK_01 — `hhTptpProblem`: TPTP AST + printers + goldens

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
fresh S30-v2 baseline on proved and reconstructed counts, with a
strict improvement on the HO-goal subset and no soundness
regressions.

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

New module `src/holyhammer/hhTptpProblem.sml/.sig`: the shared TPTP
problem AST and per-format printers that every new
format/encoding combination prints through.  Implements plan §4.1
exactly (datatypes are given verbatim there).  Pure, hermetically
selftestable, no dependency on other new Phase 2 modules.

## Steps

1. Read plan §4.1 and the printer-behavior citations in
   `.agent-files/research/isabelle-translation-deep-read.md`
   (`atp_problem.ML` sections).  Archived source:
   `.agent-files/sources/atp_problem.ML`.
2. Define the datatypes exactly as plan §4.1: `tptp_type`
   (`TyCon`/`TyVar`/`TyFun`/`TyPi`), `tptp_term` (`Tm`/`TmAbs`),
   `tptp_formula` (`Quant`/`TyQuant`/`Conn`/`Atom`), `syntax`
   (`{with_ite, with_let}`), `fool` (`NoFool`/`Fool`), `format`
   (`FOF`/`TFF`/`THF`), `role`, `line`
   (`TypeDecl`/`SymDecl`/`FormLine`), `problem` (section heading ×
   lines).  Pick a `conn` type covering the connectives the
   generator will need (¬ ∧ ∨ ⟹ ⟺ =; check the deep-read).
3. Printers, one entry point parameterized by `format`:
   - TFF types uncurried (`(a * b) > c`), THF curried; `TyPi`
     prints `!>[A : $tType, ...]:`.
   - FO application `f(x,y)`; HO application `(f @ x @ y)`; type
     arguments printed before term arguments.
   - `$ite(c,t,e)`/`$let` only when the format's syntax flags allow
     them; assert (raise) otherwise — generator invariant.  No `@+`
     choice output: `THF.choice` exists in the type but the printer
     rejects it.
   - Bound variables typed (`X : ty`) in typed formats; `$o`,
     `$tType`, `$i` builtins as needed; never emit `!!`/`??`.
   - Sections print as `% <heading> (<n>)` + lines in given order;
     a header comment line names generator + slice parameters
     (take a `string` header argument).
   - No readable-names pool: idents are printed as given (callers
     pass full `aiLib.escape`d names).
4. Selftests in `selftest.sml` (extend the existing file, follow
   its `testutils` conventions): golden-printed problems for a
   fixture AST in each of FOF, TF0, TX0, TF1, TH0, TH1; unit tests
   for uncurrying, type-arg placement, `$ite` gating (both the
   allowed print and the rejection), section order and counts.
   Golden files under `src/holyhammer/test-data/` per the
   established recorded-corpus convention.
5. Add the module to `src/holyhammer/Holmakefile` as its
   neighbours are.

## Acceptance criteria

- `.sig` file present; datatypes match plan §4.1 verbatim.
- Golden printer tests pass for all six formats; `$ite`/`$let`
  gating and choice rejection tested; all selftests hermetic (no
  prover binaries).
- `bin/build -t --seq=tools/sequences/upto-parallel` green;
  `tools/h4pedant` clean; no tabs/trailing whitespace, < 80 cols.

## Dependencies

None.
