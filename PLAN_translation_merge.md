# Plan: one problem translator for every proving slice

Status: draft for owner review, 2026-11-25.  Branch `holyhammer`.
Paths relative to the repo root; sources in `src/holyhammer/`.

Goal: `hhProblemGen` writes every proving problem.  The scheduler loses
the legacy/generated split.  `hhTranslate`/`hhExportLib`/`hhExportFof`
stay only for their non-proving users (§6).

Preconditions, landed on `holyhammer` at 49ed55e567 (2026-11-26):
(a) pipelined export removed from `hhSchedule.run_in`; (b) `hhEval`
moved to `src/holyhammer/evaluation/` (not built by default) and
`smoke.sml` rewritten without it; (c) `hhConfig` executable discovery
simplified; (d) the `hhProblemGen.gsy_line` arity fix.  Line numbers
below are pre-(a)–(d).  What landed with them that this plan must take
into account:
- Tests moved to the test-only directory `src/holyhammer/tests/`
  (`selftest.sml`, `smoke.sml`, `hhTestLib.sml`, `test-data/`); read
  `selftest.sml`/`test-data/` below as `tests/...`.
- Guard encodings (`Guards {poly = false}`) now use per-type app
  symbols like mono Native, with a guard axiom per app signature.
  `poly_tags` (§3) needs neither: its app stays one untyped symbol.
- The dead `help.pxy.true`/`help.pxy.false` tautology helpers are gone.
- The selftest checks its generated problems for one arity per symbol,
  FOF predicate/function roles, and THF over-application
  (`problem_errors`); new `poly_tags` problems go through it too.
- The `hhProver.sml` Zipperposition note (step 3) was corrected: the
  guard goldens now parse in Zipperposition, E and Vampire.

## 1. Current state (verified 2026-11-25)

- Dispatch: `hhSlice.encoding_of` maps `type_enc = ""` (=
  `hhTypeEnc.LegacySP`, FOF only) to `Legacy`, everything else to
  `Generated`.  `hhSchedule.ordered_work_for` (~283) turns that into
  `ExportLegacy | CopyLegacy path | ExportGenerated options`; the first
  legacy item of a selection key `(filter, count)` is exported with
  `hhExportFof.fof_export_pbfile`, later ones byte-copied (`copy_file`),
  and the cache shares the copy's digest (`share_digests`, ~807).
- Portfolio (`hhProver.sml` 346–394): 14 of 24 slices use
  `legacy_fof = ("fof", "", "")`.  In the default schedule they form 10
  selection keys, so 4 copies (E/Zip knn128; V/E/Zip knn512 = 2; V/Zip
  knn32) are saved per goal.
- P2-1's "byte-identical legacy" no longer holds: 3f53b90711
  (2026-11-15) changed legacy axioms from `!F. defs ==> P` to
  `?F. defs /\ P`.  The Phase 1/2 anchors are already not
  byte-comparable, so byte identity is not a constraint to preserve.
- `hhTypeEnc.Guards` has a `poly` field, but nothing implements it:
  `adjust_type_enc` rejects `poly = true` on FOF, and the only other
  use is `encoding_name` printing `poly_guards`.  No tags encoding
  exists.
- Provers on this host (aarch64), all arm64 builds, probed with
  `--version`: E 3.2.5-ho (`~/.local/bin/eprover` ->
  `~/.hol4/hammer/provers/e-3.2/arm64-linux`), Vampire 5.0.1
  (`provers/vampire-5.0.1/vampire`, ELF aarch64 from
  `vampire-Linux-ARM64.zip`), Zipperposition 2.1
  (`provers/zipperposition-2.1-2/arm64-linux`).  Vampire runs here.
- Other users of the legacy modules (`git grep`): `hhEval`
  (`prover_cell_entry` exports the Prover engine's problems with
  `hhExportFof.fof_export_pb`, ~1847; `chainy_for` uses
  `hhExportLib.sorted_ancestry`/`before_elem`, ~1549);
  `examples/AI/RL/combinator/mleCombinLib.sml` (opens `hhExportFof`,
  calls `fof_export_goal` with all three flags off, which prints
  without translating); the dataset exporters `hhExportTf0/Tf1/Th0/Th1/
  Sexpr` (open `hhTranslate`, `hhExportLib`; `hhExportSexpr` also opens
  `holyHammer`); `selftest.sml` (`test_hhTranslate_lifted_axioms`,
  `test_schedule_knn_anchor_export`, `test_schedule_legacy_sharing`,
  a `fof_export_pbfile` failure check ~5750, 8 fixture slices with
  `type_enc = ""`, and the `local open` compile check ~9541).
  TacticToe (`tacticToe.sml:96`, `tttEval.sml:52`) uses only
  `holyHammer.set_timeout`, `main_hh`, `main_hh_lemmas`: no API
  change, but `main_hh` runs the default schedule, so its proving
  behaviour changes with the portfolio.

## 2. Semantic gap: legacy vs `hhProblemGen`

| legacy feature | `hhProblemGen` today | needed |
|---|---|---|
| `s(ty, t)` tag on every term incl. variables; types as FO terms over `tyop.*` and type variables `A*` bound by a top `![A..]` (this is Isabelle's `poly_tags`, All_Types) | FOF only `mono_guards`/`mono_guards??`: monomorphise, drop un-instantiable polymorphic facts, mangle types into names | new `poly_tags` encoding (§3) |
| `p(·)` predicate; `reserved.logic.*` defs of connectives in term position; `FORALL_THM`/`EXISTS_THM`; TRUTH, `~F`, `BOOL_CASES_AX`, boolext | `pp_2E` predicate; proxies `pxy.*` with `help.pxy.*`, `help.bool_cases`, `help.if_*` | none (same role); check the tagged forms in golden tests |
| lambdas **and** Boolean subterms in term position lifted to `F<i>`, kept hypothesis-local (`!F. defs ==> P` conjecture, `?F. defs /\ P` axiom), so a lifted term cannot capture type variables across formulas (269a28b84, the k-14 fix) | `hhLamTrans` `lifting`: global `lam.<n>` facts; hidden type variables passed as `itself` arguments (`lift_abs`), so a definition is closed over its type variables; formulas in term position go through proxies | none for soundness; `poly_tags` must type-tag `lam.<n>` like any symbol and give it its own type vars (`poly_type_args` already does this for TF1) |
| per-arity symbols `c.thy.name.<n>` + `arityeq` axioms `c.n+1(..) = app(c.n(..), x)`; `app` for bound-variable heads and over-applied constants (`APP_CONV_MAX`) | one symbol per constant at its minimum arity (`app_arities`, Sufficient_App_Op), `app_2E` beyond; `poly_arities` makes the arity per symbol name, not per type instance | reuse `poly_arities` for `poly_tags` (one untyped symbol serves all instances; mixed arities are what broke Zipperposition in `gsy_line`) |
| `EQ_EXT` (`reserved.ho.eq_ext`) | `help.eq_ext` | none |
| pre-pass: `FUN_EQ_THM` on equations with a lambda side, then beta | `presimp`: beta-eta, `LET` unfolded | none up front; add only if the loss analysis (§5) traces a loss to it (it would change all generated bytes) |
| names `thm.<nick>`, `conjecture` | `hhTptpProblem.fact_name` (`thm.`/`thm<j>.`), parsed by `hhProver.unescape_axiom` | none |

Target: **equal or better proving strength per slice, not byte
identity.**  Byte identity would mean re-implementing `hhTranslate`'s
conversions inside the generator (duplication), and P2-1's reason for
it (anchor comparability) is already void (§1).  `poly_tags` is chosen
as the like-for-like replacement because it is the same encoding family
as legacy (complete for polymorphism, nothing dropped by
monomorphisation); `mono_guards??` exists already but drops
un-instantiable polymorphic facts, a known loss shape.

## 3. Design of `poly_tags` (FOF)

- `hhTypeEnc`: add `Tags of {level : type_level}`; vocabulary gains
  `"poly_tags"` (`Tags {level = AllTypes}`), the only tags entry.
  `adjust_type_enc FOF (Tags _)` keeps it; every other format rejects
  it.  Drop the unused `poly` field of `Guards` (no `poly_guards`
  unless D3 says so).  `is_monomorphic` stays false for Tags, so
  `pass_monomorph` keeps the premise list unchanged.
- `hhProblemGen`:
  - type terms: `ty_term : hol_type -> tptp_term`, `ty.<thy>.<op>`
    applied to argument types, type variables as FOF variables
    `A<name>` (the naming `encode_formula` already uses for TF1);
  - `encode_term`: under Tags wrap every `FOHead`, `FOValue`, `FOApp`
    result and bound variable in `ti(ty_term T, t)`; `FOPred`
    becomes `pp(ti(bool, t))`;
  - `encode_formula`: bind `type_vars_of_formula` with an untyped
    `Quant (true, ...)` at the top (FOF has no `TyQuant`);
  - arities: route Tags through `poly_arities` in `app_arities` (and
    the `uses_variable_types` rule: Sufficient_App_Op, as for mono);
  - no declarations, no `gsy`/`wit` lines (tags need no guard or
    inhabitation axioms at All_Types); helpers go through the same
    route as premises, so they are tagged uniformly;
  - `encoding_name`: `poly_tags`.
  Soundness note for the code comment ("Pass 8 soundness argument"):
  each tag denotes the identity on its HOL carrier; HOL constants'
  generic types contain all their type variables, and `lam.<n>` hide
  none (`itself` witnesses), so no symbol needs explicit type
  arguments.
- Estimated +150 lines in `hhProblemGen`/`hhTypeEnc`.

## 4. Steps (each a separate commit, each with green tests)

Every step: `bin/build -t --seq=tools/sequences/upto-parallel`, the
`src/holyhammer` selftest, `tools/h4pedant` clean.  Builds and
measurements in a clone/worktree of their own, never in $MAIN.

1. **Encoding.**  §3 in `hhTypeEnc`/`hhProblemGen`; `README` lists
   `poly_tags`.  Hermetic selftests in `test_hhTypeEnc`
   (grammar round trip, adjust matrix rows for Tags) and
   `test_hhProblemGen`: one symbol arity per name across instances;
   every term tagged; type variables bound; `lam.<n>` with a hidden
   type variable (the k-14 shape) keeps it in its tag; adversarial
   cardinality non-theorems (the Phase 2 §7 fixtures) export without
   dropping type information.
2. **Golden problems.**  Add `test-data/problems/` goldens for
   `("fof","poly_tags","lifting")` on the existing fixture goals and
   one polymorphic premise set; compare printed text.
3. **Parse checks (live, recorded).**  For each prover with a
   formerly-legacy slice (E, Vampire, Zipperposition), run the binary
   on the golden problems plus the 16 smoke goals' exported problems,
   and record outputs as `test-data/<prover>-<ver>-fof-poly-tags.out`
   (replayed hermetically).  Pass: no SZS `Error`/`InputError`/
   `SyntaxError`, used-axiom parse-back resolves.  Same run re-validates
   Zipperposition 2.1 on generated `mono_guards??` FOF after (d),
   replacing the "prop/individual type clash" note at
   `hhProver.sml` ~381 by what is observed.  Commands through
   `limit.sh` (§5.4).
4. **Harness readiness** (in `src/holyhammer/evaluation/`, not a
   library change): the Prover engine exports through
   `hhProblemGen.export_pb` with the condition's slice triple instead
   of `hhExportFof.fof_export_pb`; the journal records per slice SZS,
   time **and whether that slice's list reconstructed** (add if the
   post-(b) harness lacks it).  `chainy_for` may keep
   `hhExportLib.sorted_ancestry` (`hhExportLib` stays, §6).
5. **Evaluation** (§5).  Evidence only, no source change.
6. **Switch the portfolio** (only on a pass, or an owner decision):
   `legacy_fof` becomes `("fof", "poly_tags", "lifting")`; the
   Zipperposition FOF/32 substitution comment reworded.  Same commit as
   the measured candidate (G arm, §5.1).
7. **Remove the dispatch.**  `hhSlice.encoding` and `encoding_of`
   (callers get problem options directly); `hhTypeEnc.LegacySP` and the
   `""` vocabulary entry (`hhConfig.valid_type_enc` then accepts `""`
   explicitly as "no override", as `valid_format` does);
   `hhLamTrans` comment on `""`; `hhProblemGen` legacy mentions;
   `hhSchedule`: `ExportLegacy`, `CopyLegacy`, `Written`, the
   `hhExportFof` import, the legacy branch of `prepare_work`, and the
   legacy-only cases in `hoisted_named`/digest sharing.  Sharing
   itself: see D4 (recommended: keep it, keyed by `(filter, count,
   normalised problem options)`, where `mono_instances` is dropped
   from the key for non-mono encodings, so E/Zip knn128, V/E/Zip knn512
   and V/Zip knn32 still export once).  Tests: replace
   `test_schedule_legacy_sharing` by a sharing test over generated
   slices (or delete it under D4 = remove); rewrite
   `test_schedule_knn_anchor_export` against `hhProblemGen.export_pb`;
   fixture slices with `type_enc = ""` become `poly_tags`/`lifting`
   (Z3 fixtures too: Z3 supports `fof` only); drop the ~5750
   `fof_export_pbfile` check; keep `test_hhTranslate_lifted_axioms`
   and the `local open` compile check (modules still exist).
8. **Docs.**  `README` (encoding list; "empty selects the untyped FOF
   translation" goes), `README_EXPORT` (the hammer no longer uses
   `hhExportFof`), `CLAUDE.md`/`AGENTS.md` module map, `hhProver`
   portfolio comment.  Check `help/Docfiles/holyHammer.*.smd` for
   encoding mentions (none found today).  Concise, only verified
   claims.

## 5. Evaluation protocol (pre-registered)

Written to `.agent-files/evidence/translation-merge/BRIEF.md` (commits,
binary path/version/SHA-256, sample goal-id list digest, this rule)
before the first measured run; harness frozen from then on (a needed
fix reruns the affected arm).  Results in `RESULTS.md` there.

### 5.1 Arms and conditions

- L = commit after step 5's prerequisites (steps 1–4), default
  portfolio; G = L + step 6 only.  Each arm in its own clone, built
  once.  Same binaries, cache off, private state dirs, fresh process
  per theory batch, `</dev/null`.
- Condition: Chainy regime, PerSlice selector (product rankings), Sched
  engine {E, Vampire, Zipperposition; 24 slices; cores 8;
  max_proofs 24; timeout 30}, reconstruct on.  24 slices on 8 cores
  give each slice 10 s; max_proofs 24 means no early stop, so every
  slice reports and the 10 unchanged slices (identical bytes in both
  arms) measure run-to-run noise.
- L and G run at the same time, `taskset` 0–7 and 8–15, one stream
  each, goals in the same order.  Each through
  `limit.sh --slot <idle> --mem <cap> --time <cap>`.

### 5.2 Corpus and rounds

- `hhEval.stdlib_theories` with `HOL4_HAMMER_EVAL_SAMPLE` set so the
  sample has about 1,500 goals (the value and digest go in the brief).
  One round: a second round would only re-measure prover noise, which
  the unchanged slices already give.
- Interim look after the first ~540 goals (the drop-one practice's
  sample size): stop for futility if G's reconstructed union is below
  L's by more than the largest unchanged-slice difference observed so
  far; otherwise continue.  No other look.

### 5.3 Metrics and acceptance

Per arm: union proved (any slice SZS Theorem) and union reconstructed;
per switched slice s: proved_s, reconstructed_s; EvalError and
input-error counts; per-goal win/loss lists.  Pass iff **all**:

1. Union: reconstructed(G) ≥ reconstructed(L) and proved(G) ≥
   proved(L).
2. Per switched slice: the paired 95 % CI (normal, sample variance,
   the Phase 3 convention) of the per-goal difference in
   reconstructed_s is not wholly below zero, and reconstructed_s(G) ≥
   reconstructed_s(L) − m, m = the largest |difference| among the 10
   unchanged slices.
3. Zero input/syntax errors and zero EvalError attributable to G's
   FOF slices.
4. Latency: the speedup latency harness (`.agent-files/speedup`,
   31 frozen goals, real provers, max_proofs 1, cores 16, timeout 30,
   ≥ 3 rounds with arm order alternated, per-goal median V): every goal
   verified by L is verified by G, and Σ med V_G / Σ med V_L ≤ 1.03
   overall and in each round (0.97–1.03 is the established noise band).
   Per-goal slowdowns > 3 % are listed.
5. Export cost: `paired_ab.sh` blocking export time per goal on the
   same 31 goals, ratio ≤ 1.03 by the same rule.
6. Every union-level loss goal is listed and classified (unchanged-slice
   noise / switched-slice translation / reconstruction); no tuning in
   response.

A failed criterion, or any switched-slice loss not explained as noise,
goes to the owner (D1) before step 6.  Rough cost: ~1,500 goals × ~35 s
per arm, in parallel: ~15 h wall; latency and export runs < 2 h.

### 5.4 Hygiene

All prover/HOL commands:
`/home/lukasz/work/HOL/worktrees/smt/.agent-files/tools/limit.sh --slot N --mem SIZE --time SECONDS -- cmd </dev/null`;
scratch in `.agent-files/scratch/translation-merge/` (or `/dev/shm`
within the 20 GB limit), evidence on disk, never in the repo.  No
Holmake in $MAIN; no build in a tree while its selftest runs.

## 6. Legacy modules after the merge (scope)

In scope: the proving path stops using them.  They stay in
`src/holyhammer`, built as now (DEFAULT_TARGETS), for:
`mleCombinLib` (`fof_export_goal`, a printer), the dataset exporters
(`README_EXPORT`), and `hhEval.chainy_for`.  Out of scope unless D5:
porting the dataset exporters onto `hhProblemGen` and `mleCombinLib`
onto a plain TPTP printer (`hhTptpProblem`), then deleting all eight
legacy modules (~3,750 lines incl. signatures) — that needs an
`examples/` change (outside `src/holyhammer`, last resort).

## 7. Owner decision points

- **D1 — loss on some slice.**  If `poly_tags` loses on a slice (§5.3),
  options: (a) accept the measured loss; (b) keep that one slice on
  `mono_guards??` if a pre-registered second arm shows it passes (costs
  one more arm run); (c) investigate (e.g. the FUN_EQ pre-pass) and
  re-measure.  The dispatch is removed only when no slice stays legacy.
- **D2 — third arm.**  Run `mono_guards??` for the 14 slices alongside
  (+50 % compute) to know whether the cheaper-for-provers mono encoding
  would be better?  Recommended: no; like-for-like first, portfolio
  tuning is separate work.
- **D3 — `poly_guards`.**  Not needed for the merge (needs explicit
  type arguments and polymorphic `gsy` lines).  Recommended: drop the
  `Guards.poly` field instead.
- **D4 — problem sharing.**  Remove copy/sharing entirely (simpler,
  4 more generated exports per default goal, likely an export-time
  regression under §5.3.5) or generalise it to generated problems
  (recommended; measured by §5.3.5 either way).
- **D5 — retire the dataset exporters** (§6).
- Caches: `hhCache` keys hash problem bytes, so every formerly-legacy
  cache entry misses once after step 6; no action, stated in the
  commit message.
- TacticToe: `main_hh` behaviour follows the default schedule; covered
  by §5 (same schedule), not evaluated separately unless asked.

## 8. Expected size change

- Added: `poly_tags` ~150 lines (`hhProblemGen`, `hhTypeEnc`); tests
  and goldens ~150.
- Removed from live code: `hhSlice` encoding split ~25; `hhTypeEnc`
  LegacySP ~10; `hhSchedule` legacy kinds/branches ~60 (D4 =
  generalise) or ~130 (D4 = remove); selftest ~200 (legacy sharing and
  anchor tests, fixture churn net of rewrites).
- Net library change about −0 to +100 lines; the gain is one
  translator on the proving path (the 1,454 lines of `hhTranslate` +
  `hhExportLib` + `hhExportFof` no longer reached by `hh`).  D5 would
  remove ~3,750 more.

## 9. Constraints

No kernel changes.  Changes outside `src/holyhammer` only as a last
resort (none planned; `examples/` only under D5).  New commits only,
no amend/squash.  Never commit or hand off with failing tests.  No
code duplication: `poly_tags` reuses the generator's passes, arity and
helper machinery; no copy of `hhTranslate` logic.  Closed datatypes for
encodings; strings only at the slice/option boundary.  Docs concise,
Docfiles follow `help/template`, only verified claims.  A measured loss
or slowdown is not accepted without an explicit owner decision.
