# HOL4 HolyHammer Translation/Export Audit (Phase 2 preparation)

Produced 2026-08-04 on branch `holyhammer`, HEAD `976e2845c`
("Add src/holyhammer/AGENTS.md").  All `file:line` citations refer to
this HEAD.  Companion document:
`.agent-files/research/holyhammer-source-audit.md` (verified for the
pre-project HEAD `af5d4a63f`); a "changed since old audit" flag is
given per section and collected in §10.

Headline fact for Phase 2 planning: **since `af5d4a63f`, the entire
translation/export layer (`hhTranslate`, `hhExportLib`,
`hhExportFof/Tf0/Tf1/Th0/Th1/Sexpr`, `hhTptp`) is byte-identical
except for a one-character typo fix in `hhTptp.sml`** (verified with
`git diff af5d4a63f..HEAD -- src/holyhammer/hhExport* hhTranslate*
hhTptp*`: only `hhTptp.sml` changed, 1 insertion / 1 deletion —
`raise raise` → `raise`, commit `5f9d44774` "Clean up HolyHammer
build hygiene").  Phases 0–1 rewrote everything *around* the
exporters (prover invocation, scheduling, caching, evaluation) but
did not touch translation.  The slice record already carries
`format`/`type_enc`/`lam_trans` fields, but they are write-only
today (§4.2).

---

## 1. `hhTranslate.sml` / `.sig` — the translation pipeline

Header: "HOL to FOL translation", author Thibault Gauthier, 2018
(`hhTranslate.sml:1-6`).  Global translation cache
`translate_cache_glob = ref (dempty Term.compare)`
(`hhTranslate.sml:14`), consulted by `translate`
(`hhTranslate.sml:263-267`).  `translate_thm thm = translate
((concl o GEN_ALL o DISCH_ALL) thm)` (`hhTranslate.sml:269-270`).

### 1.1 Pipeline stages (`translate_nocache`, `hhTranslate.sml:250-261`)

```
fun translate_nocache tm =
  let
    val iref = ref 0
    val tm1  = prepare_tm tm
    val tml1 = map (rand o concl) (RPT_LIFT_CONV iref tm1)
    val tml2 = map (rw_conv APP_CONV_BV_REC) tml1
    val tml3 = map (rw_conv APP_CONV_MAX_REC) tml2
    val tm2 = list_mk_imp (map sym_def (rev (tl tml3)), hd tml3)
    val fvl = filter is_tptp_bv (free_vars_lr tm2)
  in
    list_mk_forall (fvl,tm2)
  end
```

Stage by stage:

1. **Beta/lambda-in-equations pre-pass** — `prepare_tm`
   (`hhTranslate.sml:242-245`) applies `prep_rw` = `PREP_CONV` =
   `REDEPTH_CONV ELIM_LAMBDA_EQ THENC REDEPTH_CONV BETA_CONV`
   (`hhTranslate.sml:37-38`).  `ELIM_LAMBDA_EQ`
   (`hhTranslate.sml:26-35`) rewrites any equation with an
   abstraction on either side through `FUN_EQ_THM` and beta-reduces;
   the outer `REDEPTH_CONV BETA_CONV` removes all remaining beta
   redexes.  **There is no eta handling anywhere** (no `ETA_CONV` in
   the directory; only `BETA_CONV` occurrences at
   `hhTranslate.sml:31,38,144,184`).  `prepare_tm` then universally
   closes the term over its free variables and renames all bound
   variables through `aiLib.escape` (`rename_bvarl escape`,
   `hhTranslate.sml:244`; `rename_bvarl` at `src/AI/aiLib.sml:673`,
   `escape` at `src/AI/aiLib.sml:1166-1174` — alphanumerics kept,
   `_` doubled, everything else `_HH` hex-coded).

2. **Lambda-lifting / proposition-lifting** — `RPT_LIFT_CONV iref`
   (`hhTranslate.sml:153-167`) repeatedly applies `LIFT_CONV`
   (`hhTranslate.sml:129-151`) *at atom positions only*
   (`ATOM_CONV`, `hhTranslate.sml:116-123`, descends through
   quantifiers/connectives/negation/equality).  `LIFT_CONV` finds a
   subterm that `must_pred` (is a ∀/∃/∧/∨/⇒/=/¬ — i.e. a formula in
   term position, `hhTranslate.sml:63-65`) *or* is an abstraction;
   collects its TPTP-bound free variables `fvl`
   (`is_tptp_bv` = variable whose name starts uppercase,
   `hhTranslate.sml:89-90`); makes a **fresh variable**
   `F<i> : type_of (λfvl. subtm)` via `genvar_lifting`
   (`hhTranslate.sml:47-50` — literally `mk_var ("F" ^ its (!iref),
   ty)` with an incrementing counter); forms
   `eq = ∀fvl. subtm = F<i> fvl`; `ASSUME`s it and rewrites the
   input with it.  For abstraction subterms the assumed equation is
   first converted with `FUN_EQ_CONVL`+beta so that the recorded
   hypothesis is the pointwise (first-order-friendly) equation, and
   `PROVE_HYP` keeps the original `eq` as the theorem hypothesis
   (`hhTranslate.sml:141-149`).  `RPT_LIFT_CONV` then *recursively
   lifts inside the accumulated hypotheses* and returns a theorem
   list: head = rewritten main formula, tail = (fully lifted)
   definition equations (`hhTranslate.sml:158-166`).

3. **App-encoding, bound-variable heads** — `APP_CONV_BV_REC`
   (`hhTranslate.sml:199`): every application whose head is a bound
   (uppercase) variable is rewritten to explicit `app` applications.
   `APP_CONV_ONCE` (`hhTranslate.sml:173-188`) works by `ASSUME`ing
   `app = λf v. f v` for a **variable named `app`** of the right
   type (`is_app` = variable literally named "app",
   `hhTranslate.sml:84`), so bound-variable applications become
   arity-0 uses plus `app`.  `APP_CONV_STRIPCOMB`
   (`hhTranslate.sml:190-191`) app-encodes an entire spine.

4. **App-encoding, over-applied constants** — `APP_CONV_MAX_REC`
   (`hhTranslate.sml:236`): a constant applied beyond the maximal
   arity of its *most general type* (`max_arity` via `mgty_of`,
   `hhTranslate.sml:221-226`) gets one `app` wrap
   (`APP_CONV_MAX`, `hhTranslate.sml:228-234`); comment at
   `hhTranslate.sml:201-205` gives the example
   `I_2 I_1 1 => app (I_1 I_0) 1`.  So constants may occur at
   *several* arities up to their max arity; bound variables always
   occur at arity 0.

5. **Recombination as local hypotheses (the k-14 soundness shape)**
   — the lifted definitions are turned into implication antecedents
   of a *single closed formula*:
   `tm2 = list_mk_imp (map sym_def (rev (tl tml3)), hd tml3)`
   (`sym_def` swaps each equation so it reads
   `∀fvl. F<i> fvl = subtm`, `hhTranslate.sml:247-248`), then every
   remaining uppercase free variable — exactly the fresh `F<i>`
   lifting symbols — is universally quantified at the front
   (`hhTranslate.sml:258-260`).  The lowercase `app` variable is
   deliberately *not* quantified (fails `is_tptp_bv`) and stays a
   global TPTP function symbol shared across the problem.  The
   resulting shape per premise/conjecture is:

   `∀F1…Fn. (def_n ⇒ … ⇒ def_1 ⇒ body)`

   and each exporter prints its type-variable quantifier *outside*
   this whole formula (e.g. `fof_forall_tyvarl_tm`,
   `hhExportFof.sml:54-62`), so lifting definitions can never
   capture or orphan type variables.

### 1.2 The k-14 lambda-lifting capture bug and its fix (history)

- **Fixing commit: `269a28b84cf1a1e06d0cbe55b88b17a52158e56e`**,
  2020-07-14, Thibault Gauthier, message: *"holyhammer translation:
  making lifting semi-local to avoid capturing type variables"*
  (touches `hhTranslate.sml`, all five exporters, `hhExportLib.sml`,
  `tttEval.sml`; verified with `git show`).  Before the fix,
  `translate` returned a pair `(statement, defl)` and each exporter
  printed every lifted definition as a **separate global axiom**
  (`fof(def<i>.<thmname>, axiom, …)` via `name_def i fofname` — the
  removed code is visible in the diff of `hhExportFof.sml` in that
  commit).  A globally printed definition could mention type
  variables not bound by any formula-level type quantifier —
  the capture/soundness bug.  After the fix `translate` returns one
  closed term with definitions as antecedents (§1.1 step 5).
  A closely related companion commit is `50fc16d70` ("semi-local
  lambda lifting in holyhammer translation + s-expression export
  ...", same series; `git log -- src/holyhammer/hhTranslate.sml`).
- Release-note record:
  `release-notes/kananaskis-14.release.md:182-187`: *"Fix soundness
  bug in the HolyHammer translations to first-order. Lambda-lifting
  definitions were stated as local hypothesis but were printed in
  the TPTP format as global definitions. In a few cases, the global
  definition captured some type variables causing a soundness issue.
  Now, local hypothesis are printed locally under the quantification
  of type variables in the translated formula."*
- Leftover: `name_def` (`hhExportLib.sml:199`, exported at
  `hhExportLib.sig:38`) is a dead remnant of the pre-fix global-def
  naming; nothing calls it any more (grep confirms only the
  definition site).

### 1.3 Arity equations and "cval"

- `mk_arity_eq (f,n)` (`hhTranslate.sml:276-284`): for an operator
  `f` used at arity `n > 0`, produces
  `∀X0…X(n-1). f X0…X(n-1) = app(…app(f, X0)…, X(n-1))`
  (variables `X<i>` from `genvarl_arity`, `hhTranslate.sml:53-56`;
  equation built by `APP_CONV_STRIPCOMB`).  These let the prover
  connect the different first-order arities of the same symbol.
- **"cval"** = list of `(constant-or-variable term, arity)` pairs —
  "cv" is the codebase's abbreviation for constant-or-variable
  (cf. `name_cv`, `namea_cv`, `hhExportLib.sml:146-159`), and a
  `cval` is the set of `(cv, occurrence-arity)` pairs of a formula
  set.  Collected by `collect_arity_noapp`
  (`hhTranslate.sml:98-110`; ignores `app` itself and bound
  variables; keeps constants and lowercase free variables).
  `formula_info = {cval, tyopl}` (`hhExportLib.sml:290-294`).

### 1.4 Per-format vs shared

`translate`/`translate_thm` (lifting + app-encoding, §1.1) is the
**shared front end for FOF, TF0, TF1 and TH0** — all four call
`translate_thm` in their `*_thmdef`/preamble code
(`hhExportFof.sml:141`, `hhExportTf0.sml:322`,
`hhExportTf1.sml:177`, `hhExportTh0.sml:336`).  **TH1 bypasses it**
with its own `th1_translate_tm/thm` = quantify frees + rename bound
vars, *no* lifting, *no* app-encoding (`hhExportTh1.sml:26-29`).
`hhTptp` assumes input is already essentially first-order and does
no translation at all (`hhTptp.sml:3,19-20`).  Everything downstream
of `translate` — naming, type wrapping, preambles — is per-format.

---

## 2. `hhExportLib.sml` — shared export helpers

### 2.1 Writer helpers and directory

`hh_dir = HOLDIR ^ "/src/holyhammer"` (`hhExportLib.sml:20`; used
only by the dataset side today).  `os`/`osn`/`oiter` output-stream
helpers (`hhExportLib.sml:26-35`).

### 2.2 Type/term helpers

- `type_vars_in_term` collects type variables from the types of all
  constants and all (free+bound) variables (`hhExportLib.sml:41-42`)
  — note it deliberately looks beyond `type_of tm` so that phantom
  type variables in constant instances are quantified.
- `strip_funty`/`strip_funty_n` decompose function types
  (`hhExportLib.sml:44-66`).
- `full_match_type` (`hhExportLib.sml:69-77`) matches a most-general
  type against an instance and pads with identity entries so the
  substitution mentions *every* type variable, in sorted order —
  the basis of deterministic type-argument lists.
- `typearg_of_c` (`hhExportLib.sml:104-111`): type arguments of a
  constant occurrence = residues of `full_match_type mgty Ty`.
  `typearg_of_fv` (`:113-119`) — a free variable "is only used with
  one type" (comment), matched against itself, so its typeargs are
  exactly its own type variables.  `typearg_of_app` (`:121-128`)
  treats the `app` variable like `bool$LET` (same `('a->'b)->'a->'b`
  shape) to extract its two type arguments.  Dispatcher
  `typearg_of_cvapp` (`:130-134`).
- `full_apply_const` (`:79-86`) and `apply_cva` (`:88-95`) saturate
  a constant/cv with fresh `V<i>` variables (used for logic-operator
  and monoeq axioms).

### 2.3 Naming conventions (shared)

All names go through `aiLib.escape` (§1.1).  Key formats
(`hhExportLib.sml:140-202`):

| helper | shape (before escaping) |
|---|---|
| `name_c` / `name_cid` | `c.<thy>.<name>` (`:144-145`) |
| `namea_cv (tm,a)` | `c.<thy>.<name>.<a>` or `<var>.<a>` (`:155-159`, arity suffix via escaped `.`) |
| `name_vartype` | `A<escaped tyvar>` (`:150`) |
| `name_tyop` | `tyop.<thy>.<tyop>` (`:151`) |
| `name_thm` | `thm.<thy>.<name>` (`:152`) |
| `name_tyu_mono` | `mono.<first-order-printed type>` (`:167-176`) |
| `namea_obj_mono` | bound var → `<v>.<a>`; else `mono.<namea_cv>` + type-arg tag (`:187-189`) |
| `namea_obj_poly` | bound var → `<v>.<a>`; else `namea_cv` (`:191-192`) |
| `name_def i thmname` | `def<i>.<thmname>` (`:199`, **dead**, §1.2) |
| `name_arityeq` | `arityeq<a>.<namea_cv>` + type-arg tag (`:201-202`) |

`add_tyargltag` (`:178-183`) appends the monomorphic printing of the
occurrence's type arguments, making monomorphic copies of a
polymorphic symbol distinct.

### 2.4 Bool/logic operator data

`logic_l1` = cids of ∧ ∨ ¬ ⇒ = ; `quant_l2` = cids of ∀ ∃;
`boolop_cval` = the same constants with their standard arities
(`hhExportLib.sml:208-218`).  `p_axioml = [truth TRUTH, notfalse,
bool_cases_ax BOOL_CASES_AX]` (`:246-248`); `app_axioml =
[("eq_ext", EQ_EXT)]` (`:250`).

### 2.5 Disabled combinator axioms — commit `b7fca5c48`

`mk_combin_thm` (builds translated I/K/S theorems with the head
constant replaced by fresh symbols `combin_i/k/s`) plus
`i_thm/k_thm/s_thm` are fully commented out
(`hhExportLib.sml:224-240`), and `combin_axioml = []`
(`hhExportLib.sml:242-244`; the sig still exports it,
`hhExportLib.sig:81`).  Disabling commit:

> commit `b7fca5c48fe2c108526dd7edc99ce56195130b5f`
> Author: Thibault Gauthier, Sun Mar 14 11:38:27 2021 +0100
> "**removing dependency of holyhammer on combin as it breaks the
> parser**"

The diff (verified with `git show b7fca5c48 --
src/holyhammer/hhExportLib.sml`) changes
`open HolKernel boolLib aiLib mlThmData hhTranslate combinTheory` to
`… hhTranslate (* combinTheory *)` and stubs the list; it also
adjusted `src/tactictoe/src/tttEval.sml`.  The problem was the
*load-time* theory dependency: `hhExportLib` is linked into
`holyHammer`, so loading the hammer dragged `combinTheory` (and its
grammar) into every session, breaking parsing for TacticToe/eval
contexts.  The phrase **"parser-safe route"** is not in the code or
this commit — it comes from the Phase 2 plan text
(`.agent-files/PLAN_sledgehammer_parity.md:426-430`: *"combinators
(re-enable the disabled combinator axioms behind the parser-safe
route noted in `b7fca5c48`)"*), i.e. Phase 2 must re-enable I/K/S
axioms *without* reintroducing a load-time `combinTheory`
dependency (e.g. constructing the three equations from primitive
terms, or fetching at runtime without `open`).  Note the plumbing is
all still live-but-empty: every exporter still folds
`combin_axioml`/`combin_cval` through its preamble
(`hhExportFof.sml:154-159,197`; `hhExportTf0.sml:391,402-405`;
`hhExportTf1.sml:240,252-257`; `hhExportTh0.sml:384,394-397`), so
re-enabling is a data change plus the dependency question.

### 2.6 Bushy/chainy dependency machinery

- Theory order: `sorted_ancestry` (`hhExportLib.sml:330-337`) =
  ancestors of the given theories, topologically sorted, with
  `basis_emit` (and its descendants) excluded — comment "avoid
  basis_emit as it contains inconsistent theorems" (`:329`).
- `depo_of_thm` (`:338-345`): the theorem's recorded dependencies
  via `mlThmData.intactdep_of_thm`, as `(thy,name)` pairs, `NONE` if
  any dependency is no longer intact.
- **Bushy** (`bushy_dep`, `:353-360`): per theorem, problem =
  `((thy,name), ([], deps))` — no theory includes, only the exact
  recorded dependencies; theorems with broken deps are skipped.
- **Chainy** (`chainy_dep`, `:370-382`): per theorem, problem =
  `((thy,name), (all-strictly-earlier-theories,
  all-older-theorems-of-this-theory))` — `older_than` compares
  kernel dependency numbers (`:324-325`); the earlier theories are
  emitted as TPTP `include('<thy>.ax')` lines by the `*_write_pb`
  functions and the `.ax` files are written by `*_export_thy`.
- The evaluation harness re-implements pools on top of these
  helpers (`hhEval.sml:1107-1128` uses `sorted_ancestry`,
  `before_elem`, `older_than`, `thmidl_in_thy`).

---

## 3. The exporters

Common structure of every dataset exporter: `X_write_pb dir
(thmid,(depthyl,depl))` writes `dir/<name_thm thmid>.p` containing
`include` lines, a preamble, one axiom per dependency, and the
conjecture; `X_export_bushy dir thyl` writes one problem per theorem
into a single flat directory; `X_export_chainy dir thyl` writes
theory `.ax` files into `dir/theories` and problems into
`dir/problems` (e.g. FOF: `hhExportFof.sml:237-252,267-307`; TF0:
`hhExportTf0.sml:544-613`; TF1: `hhExportTf1.sml:299-368`; TH0:
`hhExportTh0.sml:600-669`; TH1: `hhExportTh1.sml:218-287`).
`README_EXPORT:1-19` documents these ten entry points as the export
recipe.  **No caller of any Tf0/Tf1/Th0/Th1/Sexpr entry point exists
anywhere in the repository** (grep over `src` + `examples`: zero
hits outside the defining modules) — they are reachable only from
an interactive session, i.e. dataset-only.

### 3.1 `hhExportFof` — FOF, and the only live exporter

- **Type encoding** (the `s(·,·)`/`p(·)` scheme, all behind
  default-true flags `type_flag`/`p_flag`/`name_flag`,
  `hhExportFof.sml:15-17`; nothing in the repo ever unsets them):
  - every first-order term `t` prints as
    `s(<fof_type (type_of t)>, <name_arity(head)>(args…))`
    (`fof_term`, `hhExportFof.sml:68-77`); types print as
    first-order terms over `tyop.…` symbols and `A…` type variables
    (`fof_type`, `:32-39`);
  - a formula's type variables are ∀-quantified as ordinary FOF
    variables in front of the formula (`fof_forall_tyvarl_tm`,
    `:54-62`);
  - boolean atoms are guarded: `p(<term>)` (`fof_pred`, `:97-99`);
    equations print natively unless either side `must_pred`, in
    which case `<=>` (`:91-96`).
  In Sledgehammer taxonomy this is a polymorphic tags+guards
  encoding (type argument as an `s`-wrapper on every term, `p`
  guard on every atom).
- **Preamble helper axioms** `fof_thmdef_extra`
  (`hhExportFof.sml:192-200`), all named `reserved.…`:
  `reserved.ho.eq_ext` (translated `EQ_EXT`, the `app` axiom,
  `:180-184,194`); `reserved.ho.boolext`
  (`(p V0 <=> p V1) ==> s(bool,V0) = s(bool,V1)`, `:167-178`);
  `reserved.ho.truth|notfalse|bool_cases_ax` (`:196`);
  `reserved.ho.<combin>` (currently none, `:197`);
  `reserved.logic.<op>` — term-level ⇄ formula-level equivalences
  `p(c args) <=> formula` for ∧∨¬⇒= (`fof_logicdef`,
  `:112-124`); `reserved.quant.!|?` — translated
  `FORALL_THM`/`EXISTS_THM` (`:126-133`).
- **Arity equations**: `fof_arityeq` emits `mk_arity_eq` for every
  `(cv,a)` with `a≠0` in the problem's cval plus `cval_extra`
  (`:206-213,228-235`), named `arityeq<a>.<cv>…` (§2.3).
- **Dataset entry points**: `fof_write_pb` names each premise axiom
  `name_thm (thy,name)` = escaped `thm.<thy>.<name>` and the target
  theorem is the `conjecture` role under its own `thm.…` name
  (`:139-147,237-252`).
- **Live entry point**: `fof_export_pb dir (cj,namethml)` =
  `fof_export_pbfile (dir ^ "/atp_in")` (`:357-358,344-355`) —
  single problem file; premises named
  `escape ("thm." ^ name)` where `name` is the mlThmData nickname
  (e.g. `arithmeticTheory.ADD1`), conjecture named literally
  `conjecture` (`fof_axdef`/`fof_cjdef`, `:326-342`).  **This
  naming difference (`thm.<nick>` with the `Theory.` infix vs the
  dataset's `thm.<thy>.<name>`) is what makes live parse-back work**
  (§3.7).
- Extras: `fof_export_goal` — "work-in-progress", writes an
  untranslated already-first-order goal, intended for all flags off
  (`:377-403`); it has one real consumer outside the hammer:
  `examples/AI/RL/combinator/mleCombinLib.sml:11,343` (opens
  `hhExportFof`, calls `fof_export_goal`).  TacticToe interfaces
  `ttt_fof_extra`/`ttt_fof_goal` (`:409-440`).  A ~130-line
  commented-out dataset-conversion script remains at `:443-574`
  (contains the "todo remove fof logroot and wot" note at `:513`).

### 3.2 `hhExportTf0` — TFF0 (monomorphic TFF with a poly escape hatch)

Input is the shared lifted/app-encoded translation (§1.4).  Encoding
(dataset-only):

- Declares three base sorts `u`, `d`, `du` (`tf0def_name_ttype`,
  `sortl`, `hhExportTf0.sml:21-30`): `u` = universe of (s-wrapped)
  polymorphic individuals, `d` = types-as-terms, `du` = result sort
  of the `s` wrapper — `s : (d * u) > du` (`tf0_cdef_s`,
  `:347-351`), `p : mono.bool > $o` (`tf0_cdef_p`, `:341-345`),
  `app : (du * du) > u` (via `tf0_cdef_app`/`tf0_fun_sort`,
  `:333-339,290-295`).
- Additionally declares **one TFF sort per monomorphic HOL type
  occurring in the problem** (`tf0def_ttype_mono` with
  `name_tyu_mono`, `:24-27`; collection `prepare_tyul_mono`,
  `:509-512`).
- **Dual term encoding**: polymorphic side — every term
  `s(<type>, poly-name(args…))` with all args `du`
  (`tf0_term_poly`, `:98-104`); monomorphic side — native sorts with
  `mono.…`-prefixed symbol copies (`tf0_term_mono`, `:106-109`);
  injections `i_<ty> : <ty> > u` and `j_<ty> : du > <ty>`
  (`tf0def_iname/jname`, `:216-226`) mediate, chosen adaptively by
  `tf0_iterm`/`tf0_jterm` depending on whether the head's type is
  polymorphic (`:110-132`); quantified variables get sort `u` if
  their type is polymorphic, else the mono sort (`tf0_quantv`,
  `:78-86`); formula-level type variables are quantified at sort `d`
  (`tf0_forall_tyvarl_tm`, `:49-55`).
- Bridging axioms in the preamble (`tf0_preambule`, `:518-542`):
  `ij.<ty>` / `ji.<ty>` roundtrip axioms per mono type
  (`:229-263`), `monoeq.<cv>` equating each monomorphic constant
  copy with its s-wrapped polymorphic form (`tf0_monoeq`,
  `:411-420`, only for cvs with type args, `has_tyarg` `:439-440`),
  `arityeq…` for all cvs (`:426-433`), plus the same
  boolext/caster/logicdef/quantdef family as FOF
  (`tf0def_thm_extra`, `:386-394`) under `reserved.…` names.
- Theorem axioms named `name_thm` (`tf0def_thm`, `:320-327`).

### 3.3 `hhExportTf1` — TFF1 (native rank-1 polymorphism)

Input again the shared lifted/app-encoded translation.  Encoding
(dataset-only):

- Type operators declared as `$tType`-constructors:
  `tyop : ($tType * … * $tType) > $tType` (`tf1_tyopdef` /
  `tf1_ttype`, `hhExportTf1.sml:156-166`).
- Each cv declared once at its most-general type with a `!>` type
  binder and its type curried to the *specific arity* used
  (`tf1_cvdef` with `tf1_forall_tyvarl_ty`/`tf1_type`,
  `:168-172,62-68,34-42`; `uniq_cvdef_mgc (add_zeroarity cval)` in
  the preamble, `:294`).
- Term applications pass **explicit type arguments first**
  (`tf1_term`: `cv(tyargs…, args…)` via `typearg_of_cvapp`,
  `:87-96`); bound variables print bare.
- Formula type variables `![A:$tType]` (`tf1_forall_tyvarl_tm`,
  `:54-59`).  `app` declared with `bool$LET`'s type scheme
  (`tf1_cdef_app`, `:188-195`); `p : <bool> > $o` (`:197-201`).
- Preamble (`tf1_preambule`, `:285-297`): tyopdefs, cvdefs,
  boolext + casters + logicdefs + quantdefs, arity equations.
  Naming quirk: the logic/quant helper axioms here are named
  `logicdef.<op>` / `quantdef.<op>` (`:140,148`) and boolext/casters
  use `name_thm ("extra-ho", …)` i.e. `thm.extra-ho.…`
  (`:220,226,231`) — **not** the `reserved.…` scheme of
  FOF/TF0/TH0.  `thm.extra-ho.…` names would *survive* a
  `thm.`-prefix parse-back filter (§3.7) — a Phase 2 naming
  unification point.

### 3.4 `hhExportTh0` — THF0 (monomorphic higher-order)

Same lifted/app-encoded input, but higher-order syntax
(dataset-only):

- Application is `@`; `ho_fun` (`hhExportTh0.sml:58-60`).  The same
  u/d/du + per-mono-type sorts and dual poly/mono encoding as TF0
  (`:55-56,62-69,119-172`), with `s : d > u > du` curried
  (`th0_cdef_s`, `:355-359`).
- `bool` maps to `$o` on the mono side (`name_tyu_mono_and_o`,
  `:33-34`), so there is **no `p` guard** — atoms print directly as
  `th0_jterm` (`th0_pred`, `:187-206`), and `p_axioml`/boolext are
  *absent* from `th0def_thm_extra` (`:381-387` — only `eq_ext`
  caster, combin (empty), logicdefs, quantdefs).
- Mono terms may print genuine lambdas: `th0_term_mono` handles
  `is_abs` with `^[…]:` binders (`:137-139`) — defensive, since the
  shared translation has already lifted lambdas; and monomorphic
  `app` occurrences collapse to native `@`
  (`is_monoapp` `:22`, `:143-147`) with `monoapp.<app-copy>` axioms
  equating `app f x = f @ x` (`th0def_monoapp`, `:438-447`).
- Arity equations only for *polymorphic* cvs (`th0def_arityeq`
  guard, `:425-432`); `monoeq` as in TF0 (`:403-412`).  Preamble
  `th0_preambule` (`:572-598`).  Theorem axioms `name_thm`
  (`th0def_thm`, `:334-341`).

### 3.5 `hhExportTh1` — THF1 (native polymorphic HO)

The only exporter with **no encoding at all** (dataset-only):

- Own translation `th1_translate_tm/thm` — quantify frees, rename
  bound vars, nothing else (`hhExportTh1.sml:26-29`).
- Native types: `bool` → `$o`, `fun` → `>`, other tyops applied with
  `@` (`th1_type`, `:35-47`); tyops declared
  `$tType > … > $tType` (`:161-168`); constants declared once at
  most-general type with `!>` binders (`th1_cvdef`, `:170-174`).
- Terms: constants take explicit type arguments via `@`
  (`th1_term`, `:79-99`), abstractions print as `^[v:ty]:`,
  application is `@`.
- Only helper axioms: `logicdef.<op>`, `quantdef.<!|?>`
  (`th1_thmdef_extra`, `:192-194`); no boolext/p/app/arity
  machinery.  Theorem axioms `name_thm` (`th1_thmdef`, `:176-183`).

### 3.6 `hhTptp` — standalone FOF writer (dead code)

Writer for "essentially first-order HOL formulas" (`hhTptp.sml:3`):
same s()/p() shape as hhExportFof but a *different* naming scheme —
constants `c<arity>.<thy>.<name>` (`tptp_of_const`,
`hhTptp.sml:24-27`), types `ty.<thy>.<tyop>` (`:36-39`), axioms
`thm.<name>` if the name contains `Theory.`, else
`reserved.<name>` (`tptp_of_thm`, `:41-44`).  Entry points
`write_tptp_file`/`write_tptp` (`:110-124`), the latter writing
`<dir>/atp_in` and clearing legacy `status/out/error/out1` files —
a fossil of the pre-Phase-0 prover wrappers.  **No callers anywhere
in the repository** (grep: only the defining file).  Changed since
old audit: the `raise raise` typo at `:32` is fixed (commit
`5f9d44774`).

### 3.7 Axiom names and parse-back per format (critical)

The single used-axiom parser is `hhProver.axioms_from_tstp`
(`hhProver.sml:203-211`) with `unescape_axiom`
(`hhProver.sml:97-110`): strip quotes → `aiLib.unescape` → **keep
only names starting `thm.` and strip that prefix**.  For TSTP
proofs it prefers `file(_, <name>)` source annotations and falls
back to scanning `fof/tff/…(name, axiom, …)` headers
(`file_names`/`axiom_name`, `:156-199`); Z3 unsat cores are handled
separately (`core_axioms`/`parse_z3`, `:231-266`, accepting both the
legacy `core(…)` line and `% SZS core …`).

- **Live FOF path: yes, round-trips.**  Premise axioms are
  `escape("thm." ^ nickname)` with nickname
  `<thy>Theory.<name>` (or a namespace-tagged name)
  (`hhExportFof.sml:335-342`; nicknames from
  `mlThmData.thml_of_namel`).  Parse-back yields exactly the
  nickname, which `mlThmData.dbfetch_of_thmid` resolves by
  splitting on `"Theory."` (`src/AI/machine_learning/mlThmData.sml:52-62`)
  for the metis call, and which `hhSchedule`/`hhEval` store as
  `lemmas`/`axioms_used`.  Helper axioms (`reserved.…`,
  `arityeq…`, `monoeq…`, `ij./ji.…`) have no `thm.` prefix and are
  silently dropped — by design.
- **Dataset FOF/TF0/TF1/TH0/TH1: identity is recoverable from the
  name but the live machinery cannot resolve it.**  Theorem axioms
  are `thm.<thy>.<name>` (`name_thm`, `hhExportLib.sml:152`), so
  `unescape_axiom` would return `<thy>.<name>` — which
  `dbfetch_of_thmid` *cannot* resolve (it needs the `Theory.`
  infix).  Nothing currently parses dataset-problem prover output
  anyway (no callers, §3).  Two additional wrinkles for Phase 2's
  "uniform axiom naming" goal: TF1's `thm.extra-ho.…` helper names
  would leak through a `thm.` filter as pseudo-premises
  (`hhExportTf1.sml:220-232`), and TF1/TH1 use
  `logicdef.`/`quantdef.` instead of `reserved.…`
  (`hhExportTf1.sml:140,148`; `hhExportTh1.sml:144,153`).

### 3.8 What is "dataset-only" about Tf0/Tf1/Th0/Th1

- Entry points: only `*_write_pb`, `*_export_bushy`,
  `*_export_chainy` (sigs: `hhExportTf0.sig:16-18`,
  `hhExportTf1.sig:7-9`, `hhExportTh0.sig:16-18`,
  `hhExportTh1.sig:7-9`) — all take a `thmid` and write per-theorem
  `.p` files (plus per-theory `.ax` for chainy) into a directory
  tree; **none accepts a `(conjecture, named-premise-list)` pair**,
  which is the live path's interface (`fof_export_pb`,
  `hhExportFof.sig:17-18`).  Only FOF has the live-problem writer.
- No callers in-tree (§3); documented for interactive use in
  `README_EXPORT` (which also needs `tttUnfold.load_sigobj ()`).
- `hhExportSexpr` (s-expression theory dump, `hhExportSexpr.sig:6`)
  is likewise dataset-only.
- k13 release note context: "exports HOL4 formulas to TFF0, TFF1,
  THF0, THF1" (`release-notes/kananaskis-13.release.md:222`,
  as recorded in the old audit).

---

## 4. The live proving path today (post Phase 0/1 rewrite)

### 4.1 End-to-end wiring

`holyHammer.hh` / `holyhammer` / `hh_goal`
(`holyHammer.sml:207-217`) → `create_thmdata` → `main_hh` →
`main_hh_result` (`holyHammer.sml:185-196`):

1. `hhConfig.snapshot ()` gives `hh_options` (record fields:
   timeout, max_proofs, provers, slices, cores, filter, max_facts,
   minimize, preplay_timeout, minimize_timeout, cache, cache_dir,
   cache_max_entries, debug_dir — `hhConfig.sig:3-17`; defaults at
   `hhConfig.sml:184-197`, e.g. provers `"e vampire zipperposition"`,
   filter `"knn"`).  **There is no format/encoding-related option
   key** (full key list `hhConfig.sml:184-197`).
2. Prover availability via the registry (`available_configs`,
   `holyHammer.sml:40-50`; discovery order: config file → env var →
   PATH → `src/holyhammer/provers` versioned install → state-dir →
   `~/.hol4/hammer/provers`, `hhConfig.sml:691-717`).
3. `hhSlice.mk_schedule options` (`holyHammer.sml:191`), premise
   ranking `thmknn_wdep … (max nfacts over schedule)` or raw order
   when `filter = "none"` (`premise_order`,
   `holyHammer.sml:170-173,192-193`).
4. `run_schedule` → `hhSchedule.run` (`holyHammer.sml:155-165`),
   first verified suggestion's `#tac` is the result; unverified
   ATP successes are reported and raised as reconstruction failures
   (`failed`, `holyHammer.sml:140-153`).
   `hh_pb` is now `hh_pb _ prover-names premises goal`
   (`holyHammer.sml:181-183`); `main_hh_lemmas` feeds TacticToe
   (`holyHammer.sml:200-202`; consumed via runtime `load` in
   `src/tactictoe/src/tacticToe.sml:94-96` and
   `src/tactictoe/src/tttEval.sml:52-54`).

### 4.2 Where FOF export happens; slice record contents

- **The one live export site**: `hhSchedule.export_problems`
  (`hhSchedule.sml:89-106`) — called once, on the calling thread,
  before any worker starts (comment `:89-90`).  It computes the
  *distinct `nfacts` values* of the schedule, and for each writes
  `state_dir()/problems/<nfacts>/atp_in` via
  `hhExportFof.fof_export_pb` with conjecture `list_mk_imp goal`
  and the first `nfacts` premises resolved by
  `mlThmData.thml_of_namel` (`:91-106`; paths `problem_dir/
  problem_path` `:84-87`; `state_dir` defaults to
  `$HOL4_HAMMER_DIR` or `~/.hol4/hammer`, `hhConfig.sml:69-78`).
  Problems are keyed **only by `nfacts`** — the slice's `format`
  field plays no role.
- **Slice record** (`hhProver.sig:14-17` = `hhProver.sml:22-25`):

  ```
  type slice =
    {prover : string, format : string, type_enc : string,
     lam_trans : string, nfacts : int, filter : string,
     extra_opts : string list, slice_size : int}
  ```

  So **yes, `format`/`type_enc`/`lam_trans` fields already exist**
  — but every constructed slice hard-codes
  `format = "fof", type_enc = "", lam_trans = ""` (`mk_slice`,
  `hhProver.sml:313-316`), `hhSlice.adjust_slice` copies them
  through unchanged (`hhSlice.sml:54-60`), `same_slice` compares
  them for dedup (`hhSlice.sml:62-68`), selftest asserts them
  (`selftest.sml:463-464`), and hhEval serializes them into the
  journal (`hhEval.sml:277-287,347-355`).  **No code reads `format`
  to choose an exporter or a prover flag** — they are
  Phase-2-ready placeholders.
- Slice tables (all `(nfacts, extra_opts)` with the fof `mk_slice`):
  E `[(128,[]),(512,[]),(32,["--auto"]),(1024,[])]`, Vampire
  `[(96,[]),(512,[]),(32,[]),(1024,[])]`, Zipperposition
  `[(128,[]),(512,[]),(32,[])]`, Z3 none (legacy, callable but not
  scheduled) (`hhProver.sml:349-384`).  Rotation
  `vampire,e,zipperposition,vampire,e,vampire,zipperposition,…`
  (`hhSlice.sml:9-11`); `mk_schedule` consumes each prover's table
  head-first along the rotation, applying `max_facts`/`filter`
  overrides and dropping duplicate slices (`hhSlice.sml:70-105`);
  per-slice budget = `slice_size * timeout / ceil(schedule_len /
  cores)` (`hhSlice.sml:107-119`).

### 4.3 hhProver: formats and command lines

`prover_config` bundles discovery, version probing, command
construction and output parsing (`hhProver.sig:31-42`).  Command
lines are **fixed TPTP-FOF invocations**; `mk_command` receives only
the executable and the `run_request {timeout, problem, extra,
debug_dir}` — *not* the slice — so per-format flags currently have
no channel:

- E: `--auto-schedule --tstp-in --tstp-out -s --cpu-limit=<t>
  --proof-object=1 <extra> <problem>` (`hhProver.sml:321-325`);
  exec names `["eprover-ho","eprover"]`, env
  `HOL4_EPROVER_EXECUTABLE`, tested `3.2.5` (`:349-357`).
- Vampire: `--mode portfolio --schedule casc --input_syntax tptp
  --proof tptp --output_axiom_names on -t <t> --input_file`
  (`:327-331`), tested `5.0.1` (`:359-367`).
- Zipperposition: `--input tptp --output tptp --timeout <t>`
  (`:333-336`), tested `2.1` (`:369-376`).
- Z3 (legacy): `z3_tptp -c -smt.pull_nested_quantifiers:true -t:<t>
  -file:<problem>` or classic `z3 -tptp DISPLAY_UNSAT_CORE=true …`
  (`:338-347`), tested `4.11.2`, `legacy = true`, empty slice table
  (`:378-384`).

Output parsing: `parse_tstp` (SZS status word table `:60-90`,
timeout heuristic "Time limit reached!" `:215-229`) + used axioms as
in §3.7; `parse_z3` via unsat core (`:256-266`).  Execution is a
raw fork/exec with process-group kill, stdout reader and watchdog
(`start_process`, `:460-603`), memoized version probe (`probe`,
`:617-661`), and `run_async`/`run` (`:701-771`).

### 4.4 Caching and reconstruction

- `hhCache` keys = SHA1 over prover name, version, argv (with the
  problem path replaced by the **problem file's content hash**) and
  the content hash itself (`hhCache.sml:33-57`) — so a future format
  change automatically misses the cache.  Wired in
  `hhSchedule.run_slice`/`cache_parts`
  (`hhSchedule.sml:225-235,267-295`).
- Reconstruction: successes are queued (`note_result`,
  `hhSchedule.sml:237-255`) and consumed by a single
  reconstruction thread (`reconstruct`, `:334-365`) calling
  `hhReconstruct.hh_reconstruct lemmas goal` — which builds
  `metisTools.METIS_TAC [...]` from the parsed premise nicknames
  via `mk_metis_call`/`dbfetch_of_thmid`, minimizes with
  `psMinimize.minimize_stac`, and replays under a timeout
  (`hhReconstruct.sml:39-54`; timeouts pushed from options at
  `hhSchedule.sml:419-422` and via the `hhConfig`
  registration hook `hhReconstruct.sml:25-28`).  **Premise names
  reach reconstruction exclusively through the prover-output
  parse-back of §3.7** — there is no side channel; hence "uniform
  axiom naming so used-axiom parse-back works across formats" is a
  hard Phase 2 requirement (already stated in
  `PLAN_sledgehammer_parity.md:410-413`).

---

## 5. `hhEval` — evaluation harness and Phase 1 journal schema

- Conditions: `{cond_id, regime = Bushy|Chainy, selector = Deps|Knn
  n, engine = Prover name | Sched {provers,slices,cores,max_proofs},
  timeout, reconstruct}` (`hhEval.sml:16-25`).
- **Format selection: none.**  Prover cells export exactly one FOF
  problem per (theorem, condition) via `hhExportFof.fof_export_pb`
  into `<expdir>/pb/<thy>/<thm>-<cond>/atp_in`
  (`hhEval.sml:1282-1286`) and run one prover on it
  (`:1288-1313`); Sched cells go through `hhSchedule.run`
  (`:1222-1224`) and therefore the state-dir FOF export of §4.2.
- **Journal schema v2** (commit `b86c3af65`, subject "Add hhEval
  journal schema v2", no body): JSONL per theory
  (`journal_path`, `hhEval.sml:262-263`).  Format-related content:
  each Sched entry carries a `slices` array whose elements embed the
  full slice record **including `"format"`, `"type_enc"`,
  `"lam_trans"`** (`json_slice`, `hhEval.sml:277-287`; parser
  `parse_slice`, `:347-355`) — so per-slice format experiments in
  Phase 2 already have journal columns.  The run header
  (`run.json`) is `"schema": 2` with prover identities
  (path/version/sha256), corpus dep-stamps, conditions and sample
  (`header_json`, `:551-562`).  The winning-slice summary fields of
  an entry (`prover`, `nfacts`, `szs`, `axioms_used`, `recon_*`,
  `stac`, `stop`, `t_total`) are format-agnostic
  (`journal_entry`, `:30-39`).  Reports aggregate to a
  `hhEval-summary-v1` JSON (`:989`).
- Driver: `run_eval` writes per-theory worker scripts and runs them
  through `smlParallel`/`smlExecScripts` largest-theory-first
  (`:1440-1544`); resumable via `journal_complete`
  (`:461` area).  `run_smoke` runs 12 fixed prover goals + 1 sched
  goal (three provers × four goals; `smoke_goals`, `:1550-1563`),
  asserts full success including reconstruction, and re-runs the
  sched cell to prove cache-hits spawn zero processes
  (`:1577-1659`); `smoke.exe` wraps it (`smoke.sml:21-30`).

---

## 6. Selftests and test data (export/translation coverage)

`selftest.sml` (1927 lines) sections and calls:
`selftest.sml:1443-1450,1788,1864,1911-1918`.  What exists:

- **Prover output parse-back is well covered, hermetically**: SZS
  word table (`test_szs_status_words`, `:349`), recorded prover
  stdout replayed from `test-data/` (`test_recording`, `:341-347`;
  files: `e-*.out`, `vampire-*.out`, `zipperposition-*.out`,
  `z3-tptp-theorem.out`, `schedule-*.out`, plus versions — `ls
  test-data`), version parsers (`:406-415`), command-line
  construction including the z3/z3_tptp split (`:422-438`).
- **Slice scheduling**: golden slice tables asserting
  `("fof","","")` placeholders (`test_hhSlice`, `:460-591`),
  rotation, dedup, budget arithmetic, phase-1 gate freezing
  (`:511-528`).
- **Scheduler**: fixture provers (shell-script "printers"/sleepers)
  drive `hhSchedule.run` on real goals (`([],T)` and
  `arithmeticTheory.ADD1`) — so `fof_export_pb` and the whole
  translation *executes* in these tests (and the zero-fact problem
  file's existence is asserted, `:1606-1609`), **but the emitted
  TPTP text is never inspected**.
- **Real-prover integration** (self-skipping when absent):
  `test_installed_provers` uses a *hand-written* two-line FOF file,
  not the exporter (`write_tiny_problem`, `:950-957`);
  `test_holyHammer_e` runs `hh_pb` end-to-end on ADD1 with E
  (`:1413-1442`); `test_hhEval_integration` gated by
  `HHEVAL_INTEGRATION_TEST` (`:1866-1911`).
- **Not covered anywhere**: no unit test of `hhTranslate`
  (lifting/app/arity conversions), none of `hhExportLib` naming, no
  golden-file test of any exporter's output, nothing at all for
  Tf0/Tf1/Th0/Th1/hhTptp/Sexpr (grep for those module names in
  `selftest.sml`: zero hits).  The k-14 capture-bug scenario has no
  regression test.  Phase 2 will need golden problem files and/or
  round-trip (export → parse-back) tests; the `test-data/`
  recorded-output convention (`src/holyhammer/CLAUDE.md`
  "Prover-parsing tests are hermetic") is the established pattern
  to extend.

---

## 7. Type-system and higher-order gap analysis

- **Polymorphism today**: FOF encodes it as ∀-quantified `A…` type
  variables + `s(type, term)` tags + monomorphic-instance name
  suffixes where needed (§3.1); TF0/TH0 keep a polymorphic `u/d/du`
  core with per-mono-type sorts and i/j bridges (§3.2, §3.4);
  TF1/TH1 use native `$tType`/`!>` polymorphism (§3.3, §3.5).
- **Monomorphization: none exists.**  Case-insensitive grep for
  `monomorph` over all `*.sml`/`*.sig` under `src/holyhammer` and
  `src/AI` returns only comments about the TF0/TH0 "monomorphism
  equations" (`hhExportTf0.sml:228,252,408`;
  `hhExportTh0.sml:400,435`; `hhExportLib.sml:161`) — those are the
  mono↔poly *bridging* axioms of §3.2/§3.4, not
  instantiation-based monomorphization.  There is no code anywhere
  that instantiates polymorphic premises at goal-derived type
  instances.  The planned pass (`PLAN_sledgehammer_parity.md:
  414-419`) is greenfield.
- **Higher-order features per exporter**:
  - lambdas: eliminated pre-export for FOF/TF0/TF1/TH0 by
    `ELIM_LAMBDA_EQ`+beta then lifting to `F<i>` hypotheses (§1.1);
    TH0 can print residual `^` lambdas (`hhExportTh0.sml:137-139`)
    but its input is post-lifting; TH1 keeps lambdas natively
    (`hhExportTh1.sml:93-98`).  There is no combinator translation
    (disabled, §2.5) and no `keep_lams` option.
  - higher-order variables / partial application: `app` encoding +
    arity equations (§1.1 steps 3–4, §1.3) in FOF/TF0/TF1/TH0;
    TH0 additionally folds monomorphic `app` back into `@`
    (`monoapp`, §3.4); TH1 needs none.
  - formulas in term position: lifted like lambdas (`must_pred`
    branch of `LIFT_CONV`), plus `p()` guards and the
    `reserved.logic/quant` first-order copies of the connectives
    (FOF/TF0/TF1); TH0/TH1 use `$o` directly.
  - `ho_match`-style HO unification is entirely delegated to the
    ATPs; nothing on the HOL side depends on it.
- **Per-slice encoding knobs** (`type_enc`, `lam_trans`) exist as
  strings but are uninterpreted (§4.2) — Phase 2 defines their
  vocabulary and dispatch.

---

## 8. Branch history since `af5d4a63f` for hhExport*/hhTranslate

Full commit list `af5d4a63f..HEAD` (33 commits) is Phase 0/1 work:
config/discovery (`b741abf56`), prover registry/runner/parsers
(`81a3732f3`, `7cd437d00`, `0335830ac`), eval journal/driver
(`0e65de539`, `058547e35`, `b3fea79f3`, `6792756b6`, `4426256ce`),
prover download pinning (`c9fc6a04d`…`0c83c19fd`), smoke CI
(`81791c560`), hygiene (`5f9d44774`, `7fa1495bf`, `d3a5e8dc2`,
`b2d644b31`), options/runner/slices/cache/schedule
(`ab7fe22b9`, `74df461e0`, `0e7587718`, `7ba8e60b3`, `efda17ddc`,
`6c1e30481`, `3e01df6ec`), rewiring (`c8c7588a3`, `9451229c5`),
journal v2 + schedule worker + gate fixes (`b86c3af65`,
`2dc17f1dc`, `8b467991b`, `65b773d39`), docs (`976e2845c`).

Commits touching the audited translation/export files
(`git log af5d4a63f..HEAD -- src/holyhammer/hhExport*
hhTranslate* hhTptp*`): **exactly one** — `5f9d44774` "Clean up
HolyHammer build hygiene", whose entire effect on these files is
`hhTptp.sml:32` `raise raise` → `raise` (plus deleting the stale
OCaml-era lines from `tools-poly/rebuild-excludes.txt`).  Verified
by full diff (§ headline).  So Phase 0–1 changed *nothing
semantic* in translation/export; all Phase 2 work starts from the
2018–2021 Gauthier code.

---

## 9. Build & dependency constraints

- `src/holyhammer/Holmakefile` (39 lines): no `INCLUDES`; explicit
  `.uo` dependency lines for the new Phase 0/1 modules
  (`Holmakefile:4-17`; note `hhTranslate`/`hhExport*` need no
  explicit lines — plain Holmake dependency analysis covers them);
  targets `selftest.exe`, `smoke.exe`; under `HOLSELFTESTLEVEL` the
  whole-tree build also runs `selftest.log` (`Holmakefile:32-39`).
- Build sequence: `tools/sequences/core-theories:10` —
  `[poly]src/holyhammer`, after `#include sequences/base-hol`
  (which ends at `src/boss`, `tools/sequences/base-hol:55-57`) and
  after `src/AI/*` and `src/tactictoe/*` (`core-theories:3-9`).  So
  holyhammer is in the **post-boss band: plain `Holmake` works**
  (no `--holstate`/`--poly_not_hol` needed), matching the top-level
  CLAUDE.md band description.
- In-tree dependents *outside* `src/holyhammer`:
  - compile-time: only
    `examples/AI/RL/combinator/mleCombinLib.sml:11` (opens
    `hhExportFof`; uses `fof_export_goal` at `:343`).  Note
    `examples/` is not in the core build sequences, so exporter
    signature changes won't break `bin/build
    --seq=tools/sequences/upto-parallel`, but `fof_export_goal`'s
    signature is a de-facto API.
  - runtime (string `load`): `src/tactictoe/src/tacticToe.sml:94-96`
    and `src/tactictoe/src/tttEval.sml:52-54` load `holyHammer` and
    use `set_timeout`/`main_hh_lemmas`/`main_hh` — keep these names
    stable (also demanded by `src/holyhammer/CLAUDE.md`).
  - Upstream inputs: `aiLib` (escape/unescape, rename_bvarl),
    `mlThmData` (nicknames, deps, metis call), `mlFeature`/
    `mlNearestNeighbor` (premise selection), `psMinimize`,
    `smlTimeout`/`smlRedirect`/`smlExecute`, kernel `Dep` — all in
    `src/AI/*`, built earlier in the sequence.

---

## 10. Changes vs the old audit (`holyhammer-source-audit.md`)

Flagging every statement of the old audit that is stale at this
HEAD:

1. **Prover invocation**: `provers/*.sh` wrappers, `launch_atp`,
   `parallel_call`, `datatype prover = Eprover | Z3 | Vampire`,
   `npremises_of`, `all_atps`, `timeout_glob` are all **gone**;
   replaced by the `hhProver` registry + `hhSchedule` scheduler
   (§4).  `src/holyhammer/provers/` now holds only `README` and
   versioned install dirs (e.g. `e_files/`); binaries come from
   `tools/download-provers` or PATH/env.
2. **"No env var"** is no longer true: `HOL4_HAMMER_DIR`
   (`hhConfig.sml:69-78`), `HOL4_<PROVER>_EXECUTABLE`
   (`hhConfig.sml:681-689`), plus a config file and
   `prover.<name>.executable` keys (`hhConfig.sml:691-717`).
3. **Problem/output locations**: no longer
   `<bindir>/<atp>_files/atp_in`; live problems are
   `~/.hol4/hammer/problems/<nfacts>/atp_in` (§4.2); prover stdout
   goes to `debug_dir` as `<prover>-<n>.out`
   (`hhProver.sml:666-692`).
4. **hhReconstruct**: `get_lemmas`/`read_lemmas` file parsing is
   gone (moved into `hhProver.parse_output`); the module is now just
   metis-call + minimize + replay (§4.4).  Provers list: Eprover
   2.0/Z3 4.0/Vampire 4.2.2 README guidance superseded by pinned
   E 3.2.5 / Vampire 5.0.1 / Zipperposition 2.1 / Z3 4.11.2 (§4.3).
5. **Selftest "is trivial"** is stale: it is now a ~1900-line
   suite (§6) — though still with zero direct translation/export
   coverage, so the old audit's *substantive* point stands.
6. **`hhTptp.sml:32` `raise raise` typo**: fixed (`5f9d44774`).
   `tools-poly/rebuild-excludes.txt` stale OCaml lines: removed
   (same commit).
7. **`hh_eval` commented-out function** in `holyHammer.sml`: the
   old commented block is gone; evaluation is the new `hhEval`
   module (its commented mention survives in
   `holyHammer.sig:16-19`).
8. Old audit §4/§7 statements about `hhTranslate`, `hhExportLib`,
   `hhExportFof`, combinator disablement, k-14 fix, `README_EXPORT`
   and the dataset-only status of Tf0/Tf1/Th0/Th1/Sexpr remain
   accurate (re-verified above, §§1-3).  Line numbers cited there
   for `hhExportFof.sml:357-358` etc. still match.

---

## 11. Open uncertainties

1. **Exact failure mode of the 2021 "breaks the parser" bug**: the
   commit message and diff show only that the compile/load-time
   `combinTheory` dependency was removed; my explanation (grammar
   pollution of sessions loading the hammer, affecting
   TacticToe/eval) is an inference from the co-change in
   `tttEval.sml` and from HOL theory-loading semantics, not from a
   recorded bug report.  Phase 2 should re-derive the constraint
   empirically before choosing the re-enable route.
2. **Whether `th0_term_mono`'s lambda branch is reachable** on the
   live translation output (post-lifting there should be no
   abstractions in FO positions); I did not construct a
   counterexample.  Similarly, I did not run the Tf0/Tf1/Th0/Th1
   exporters to validate that current provers still parse their
   output — the plan's own smoke-verification caveat
   (`PLAN_sledgehammer_parity.md:431-433`) applies.
3. **Soundness of the TF0/TH0 helper-axiom sets** (ij/ji, monoeq,
   monoapp interplay with `p`/`$o`) has not been re-proved here;
   the plan calls for a per-encoding soundness review and this
   audit only documents the mechanism.
4. `typearg_of_fv`'s premise that "a free var is only used with one
   type" (`hhExportLib.sml:115`) holds for HOL free variables
   within one problem by construction (a `Term.term` variable *is*
   name×type), but two distinct free variables of the same name and
   different types would collide in `nameplain_cv`/`namea_v`-style
   printed names; I found no guard against this.  Likely benign for
   theorem statements (closed after `GEN_ALL`), noted for the
   `fof_export_goal`/TacticToe paths where frees survive.
5. The unused-but-serialized `type_enc`/`lam_trans` strings have no
   defined vocabulary anywhere yet; the journal schema will accept
   whatever Phase 2 chooses (they are free-form strings both in SML
   and JSON).
