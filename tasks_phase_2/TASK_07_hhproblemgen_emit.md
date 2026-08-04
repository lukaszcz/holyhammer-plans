# TASK_07 — `hhProblemGen` emit: helpers, naming, print, goldens (passes 9–11)

## Context

This task is part of Phase 2 of the HolyHammer–Sledgehammer parity
project (parent plan `.agent-files/PLAN_sledgehammer_parity.md`;
phase plan `.agent-files/PLAN_phase_2.md` — read it first).  The
project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on the standing
whole-stdlib harness.  Phase 2 builds a unified Isabelle-style
translation core gated by a full-corpus 16-slice S30-v3 run that
must beat a fresh S30-v2 baseline, improve the HO-goal subset, and
show no soundness regressions.  Used-axiom parse-back across all
ident schemes is exit criterion 5 — reconstruction replays from the
original HOL theorems, so the nickname round-trip is load-bearing.

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.  `hhProblemGen` is completed across
TASK_05/06/07; this task finishes the module.

## Objective

Complete `src/holyhammer/hhProblemGen.sml`: plan §4.5 passes 9–11
(helpers, sections/naming, printing), a working `export_pb`, the
per-`export_problems`-call memoization, the golden problem corpus,
and the parse-back round-trip corpus.

## Steps

1. Read plan §4.5 passes 9–11, §11 ident scheme, and the helper
   table sections of
   `.agent-files/research/isabelle-translation-deep-read.md`.
2. **Pass 9 helpers**, driven by the final symbol table:
   combinator equations iff combs mode and the combinator occurs
   (the five defining theorems fetched at runtime via
   `DB.fetch "combin"` — never a compile-time open); proxy
   characterizations (`pxy.eq` both directions; `pxy.all`/`pxy.ex`
   deliberately one-directional, as Isabelle); `pp.`/
   `pxy.true/false` laws; `COND` helpers (`if_True`/`if_False` +
   bool-cases route) when the format lacks `$ite`; extensionality
   `EQ_EXT` iff `app.` occurs.  Helper facts run through the same
   passes: lambda mode forced to the slice's, monomorphized
   against the problem's grounds, specialized per used type
   instance in mono encodings.
3. **Pass 10 sections and naming** (fixed order): `Declarations`,
   `Helpers`, `Facts`, `Conjecture`.  Idents: premises
   `escape ("thm." ^ nickname)`; monomorphic copies beyond the
   first `escape ("thm" ^ j ^ "." ^ nickname)` (`thm2.`, `thm3.`,
   …); lambda defs `lam.<j>`; helpers `help.<name>`; decl lines
   `ty./sy./gsy./wit.` prefixes.  Conjecture: the single
   implication `asl ⟹ w` as one line named `conjecture` (as the
   live path today).  The live parse-back contract
   (`hhProver.axioms_from_tstp`, `hhProver.sml:97-110,203-211`)
   must be preservable: `thm.`-prefixed idents resolve via
   `mlThmData.dbfetch_of_thmid`.
4. **Pass 11 print** via `hhTptpProblem`, header comment naming
   generator + slice parameters.
5. **`export_pb`** wired end-to-end per the §4.5 interface;
   calling-thread only (Phase 1 invariant).  Memoize
   per-`lam_trans` intermediate results within one
   `hhSchedule.export_problems` call (design the memo handle so
   TASK_08 can thread it; no cross-call global cache —
   monomorphization is goal-dependent).
6. **Golden corpus**: golden problem files under
   `src/holyhammer/test-data/problems/` for a fixture
   goal+premise set (polymorphic premises, lambdas, `COND`,
   boolean terms in term position, naked equalities) × each
   `(format, type_enc, lam_trans)` the §4.7 slice table uses, plus
   `fof/mono_guards??/lifting`.
7. **Parse-back round-trip corpus** (hermetic): export → recorded
   fake TSTP outputs referencing `thm.`/`thm<j>.`/`lam.`/`help.`
   names → `axioms_from_tstp` → exactly the original nicknames,
   helpers and `lam.` dropped, `thm<j>.` copies deduped.  NOTE:
   `axioms_from_tstp`/`unescape_axiom` are extended in TASK_08; if
   the current parse-back rejects `thm<j>.`, write the corpus and
   the expected-failure test now, flip to expected-pass in
   TASK_08 — or coordinate by landing a minimal `unescape_axiom`
   extension here and noting it for TASK_08.  Choose one; record
   the choice in the code and in PROGRESS.md's completion line.
8. Selftests: the goldens and round-trips above plus pass-level
   helper-injection tests (each helper appears iff its trigger
   symbol occurs).

## Acceptance criteria

- `export_pb` writes byte-stable problem files matching the golden
  corpus for every table combination.
- Helper-injection matrix verified (present iff triggered);
  helpers themselves translated through the pass pipeline.
- Round-trip corpus: every ident scheme covered; nicknames
  recovered exactly; helpers/`lam.` dropped; copies deduped.
- Memoization: a test showing lambda handling runs once for two
  same-`lam_trans` exports within one memo scope.
- Hermetic selftests pass;
  `bin/build -t --seq=tools/sequences/upto-parallel` green;
  `tools/h4pedant` clean.

## Dependencies

TASK_06.
