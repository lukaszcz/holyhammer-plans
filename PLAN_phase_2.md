# Plan: Phase 2 — translation portfolio (formats, encodings, mono, HO)

Status: owner decisions recorded 2026-08-04.
Owner: Łukasz.  Branch: `holyhammer`.  Parent plan:
`.agent-files/PLAN_sledgehammer_parity.md` (§7 Phase 2); this plan
makes that phase directly implementable.  All paths relative to the
repo root; sources live in `src/holyhammer/`.

Evidence base (all claims below are verified against these):

- Current code on this branch, HEAD `976e2845c` (Phase 1 complete;
  see `.agent-files/reports/PHASE1_EXIT.md`).  Audited for this plan
  in `.agent-files/research/hol4-translation-audit.md` (2026-08-04):
  the entire translation/export layer is byte-identical to the
  pre-project HEAD `af5d4a63f` except a one-char typo fix in dead
  `hhTptp.sml`.
- `.agent-files/research/isabelle-translation-deep-read.md`
  (2026-08-04): full read of `atp_problem.ML`,
  `atp_problem_generate.ML`, `monomorph.ML`, `atp_util.ML`,
  `sledgehammer_prover_atp.ML`, `sledgehammer_atp_systems.ML` at the
  pinned mirror commit `f7e02b7e1f31` (files archived in
  `.agent-files/sources/`; the four ATP-core files were added to the
  archive 2026-08-04, same pinned commit).
- `.agent-files/research/type-encodings-literature.md` (2026-08-04):
  verified literature survey (LMCS 2016 type encodings, Meng–Paulson
  JAR 2008, Blanchette thesis + JAR 2013 lambda evaluations, CADE
  2011 monotonicity, More SPASS ITP 2012, HOL(y)Hammer, Ehoh /
  λ-superposition); papers archived under `.agent-files/papers/`.
- Phase 1 gate numbers (`PHASE1_EXIT.md`): S30-v2 12,531 proved /
  10,797 reconstructed of 24,721; fresh B30-current 9,554 / 8,085.
- Pinned provers (Phase 0/1): E 3.2.5(-ho), Vampire 5.0.1,
  Zipperposition 2.1; legacy Z3 4.11.2 TPTP path schedule-less.

---

## 1. Owner decisions (record, 2026-08-04)

- **P2-1 — Unified translation core.**  A new Isabelle-style
  translation core (shared TPTP AST + one generator parameterized by
  format × type_enc × lam_trans) implements every new
  format/encoding combination.  The legacy FOF `s()/p()` exporter
  (`hhTranslate` + `hhExportFof`) is kept byte-identical and remains
  the code path for `format = "fof", type_enc = ""` slices — the
  Phase 1 gate anchors stay exactly comparable.  The dataset
  exporters (`hhExportTf0/Tf1/Th0/Th1/Sexpr`) are not promoted: they
  stay untouched, marked deprecated-for-proving in `README_EXPORT`,
  and keep serving dataset generation.  **Recorded deviation** from
  the parent plan §7 Phase 2 wording ("promote `hhExportTf0`/
  `hhExportTh0` … to proving quality") and from the §4 module table
  ("(promoted) proving-quality exporters", "(extended)
  hhTranslate"): the *formats* are promoted, the *modules* are not.
  Rationale (audit-verified): the dataset TF0/TH0 encoding is a
  bespoke dual poly/mono `u/d/du`-sorts + `i/j`-bridge scheme that
  appears in no literature and no evaluation, has no
  `(conjecture, premises)` interface, no tests, axiom naming the
  live parse-back cannot resolve, and stacks `s`-wrappers *and*
  sorts *and* bridge axioms — the clutter the LMCS evaluation shows
  is what kills provers.  None of the evidence-backed encodings
  (`mono_native`, `mono_native_higher`, `mono_guards??`) exists in
  those modules, so "promotion" would rebuild the encodings anyway
  on a worse foundation.
- **P2-2 — Encoding set: evidence-backed, with the monotonicity
  calculus.**  Phase 2 implements exactly: `mono_native` (TF0/TX0),
  `mono_native_higher` (TH0, and TH1-syntax for Zipperposition),
  `poly_native` (TF1), and `mono_guards??` (featherweight
  monomorphic guards for FOF) including the linear
  naked-variable monotonicity calculus with a datatype-introspection
  infinity oracle; plus the legacy polymorphic `s()/p()` FOF scheme
  as the anchor encoding.  Not in scope: the tags family,
  `Undercover (@)`, `raw_mono_*`, and all unsound encodings
  (`args`/`erased`) with their dangerous-fact filter.  Evidence:
  LMCS 2016 — `mono_guards??`-class encodings "performed best
  overall" among FOF encodings, near-native; native mono top for
  every prover supporting it; tags-vs-guards "no clear winner";
  the SAT-based improved monotonicity calculus gave "no
  improvement" over the simple one on hammer problems.
- **P2-3 — FOOL in scope.**  The format lattice carries per-format
  feature flags `{with_ite, with_let}` (FOOL) from day one; TX0
  slices are wired for Vampire (full `$ite`+`$let`) and E
  (TX0-minus: native bool terms, no `$ite`/`$let`), gated on smoke
  tests like every new format.  Rationale: Sledgehammer's
  first-choice Vampire slices are TX0 `mono_native_fool`; HOL4 goals
  are dense in `COND` and boolean equations; the
  builtin-vs-proxy dispatch must exist anyway.
- **P2-4 — Lambda modes: lifting, combs, combs_and_lifting,
  keep_lams.**  `lifting` (fresh implementation in the new core;
  the legacy path keeps its own), `combs` (SKIBC abstraction
  elimination; combinator helper equations obtained by the
  parser-safe route — runtime `prim_mk_const`/`DB.fetch` against
  `combinTheory`, never a compile-time `open`, which is what broke
  the parser in `b7fca5c48`), `combs_and_lifting` (per lifted
  definition emit both the lifted equation and the combinator form
  of its intentionalized version — the best E/Vampire mode in
  Blanchette's evaluation), and `keep_lams` (native `^` for full-HO
  formats only; downgraded to `lifting` elsewhere, as Isabelle
  does).  Not in scope: `opaque_*`, `combs_or_lifting` (absent from
  all current E/Vampire/Zipperposition slice tables).
- **P2-5 — Exit gate: full-corpus one-wave 16-slice S30-v3.**
  16 slices on 16 cores (one wave, every slice at the full 30 s),
  with Phase 1's eight frozen slices as an *exact prefix* (anchor
  rule as in Phase 1: effective argv and premise prefixes equal)
  and eight new-format slices appended.  Gate: S30-v3 ≥ a freshly
  reproduced same-commit S30-v2 on both proved and reconstructed
  counts; the historical S30-v2 (12,531 / 10,797) is reported as a
  separate fixed threshold; the HO-goal subset must improve
  (§6); adversarial soundness selftests are mandatory (§7).
  Any S30-v3-vs-fresh-S30-v2 loss is a translation/scheduler
  regression to investigate, not an acceptable outcome.

---

## 2. Verified ground facts this plan builds on

Current code (HEAD `976e2845c`; citations in
`research/hol4-translation-audit.md`):

- Slice records already carry `format`/`type_enc`/`lam_trans`
  string fields end-to-end (`hhProver.sig:14-17`), serialized into
  journal v2 (`hhEval.sml:277-287`), compared for dedup
  (`hhSlice.sml:62-68`) — but hard-coded `("fof","","")` and read
  by nothing.  `mk_command` receives only
  `{timeout, problem, extra, debug_dir}`, so per-format prover
  flags have no channel yet.
- The single live export site is `hhSchedule.export_problems`
  (`hhSchedule.sml:89-106`), on the calling thread, keyed by
  distinct `nfacts` only; Phase 1 §10 already anticipated re-keying
  by `(format, type_enc, lam_trans, nfacts)`.
- Used-axiom parse-back is exclusively
  `hhProver.axioms_from_tstp`/`unescape_axiom`
  (`hhProver.sml:97-110,203-211`): keep names starting `thm.`,
  strip the prefix, resolve nicknames via
  `mlThmData.dbfetch_of_thmid` (needs the `Theory.` infix).  Live
  FOF premise idents are `escape ("thm." ^ nickname)`
  (`hhExportFof.sml:335-342`) — this is the contract the new core
  must preserve.
- The legacy translation (`hhTranslate.translate`): beta +
  `FUN_EQ`-elimination pre-pass, lambda/formula lifting to fresh
  `F<i>` kept as implication antecedents under one ∀F closure (the
  k-14 capture fix, commit `269a28b84`), `app`-encoding with arity
  equations.  No eta handling anywhere.  Combinator axioms disabled
  since `b7fca5c48` because the *compile-time* `combinTheory`
  dependency broke session parsing; the preamble plumbing still
  folds an empty `combin_axioml`.
- No monomorphization code exists anywhere in `src/holyhammer` or
  `src/AI` (grep-verified); the TF0/TH0 "monomorphism equations"
  are mono↔poly bridge axioms, not instantiation.
- `mleCombinLib.sml` (examples, outside core build) opens
  `hhExportFof` and calls `fof_export_goal`; TacticToe loads
  `holyHammer` by name at runtime — both untouched by this plan.
- HOL4 has **no type classes**: Isabelle's subclass/tcon/tfree/
  phantom machinery has no counterpart and is dropped wholesale —
  a genuine simplification the literature report also notes.

Isabelle reference (citations in
`research/isabelle-translation-deep-read.md`):

- One generator (`generate_atp_problem`) drives every format ×
  encoding × lambda combination over a shared AST whose term heads
  carry native type-argument lists; fixed section order; premise
  idents `fact_<j>_<ascii name>` (numbering because
  monomorphization duplicates facts).
- Monomorphization (`monomorph.ML`): round-based ground-instance
  enumeration; Sledgehammer defaults `max_mono_iters = 3`,
  `max_new_mono_instances = 100` (E 128, Vampire 256),
  `max_thm_instances = 10`, `max_schematics = 20`, first 10 facts
  privileged one round early, subgoal pseudo-theorem seeded at
  round 0; applied iff the encoding is not polymorphic;
  un-instantiable premises dropped; leftover type variables are
  mangled as opaque type names (sound).
- Monotonicity calculus: scan positive equalities for
  possibly-universal ("naked") variables and `fequal` occurrences;
  a type needs encoding iff it intersects `maybe_nonmono_Ts` and is
  not surely infinite; infinity oracle by datatype introspection.
- App operator `aa` + predicator `pp` with the `Sufficient_App_Op`
  minimum-arity policy, switching to `Min_App_Op` for polymorphic
  encodings above 45 facts; proxy constants
  `fFalse/fTrue/fNot/fconj/fdisj/fimplies/fequal/fAll/fEx/fChoice`
  with a helper table (needs-sound flags; `fAll`/`fEx` deliberately
  one-directional; typed-helper `_T` suffix signals "full types" to
  parse-back).
- Format matrix at the pinned commit: E = TX0-minus/TF0/TH0, all
  `mono_*`; Vampire = TX0/TF0/TF1/TX1/TH0-/TH1- (only poly-TFF
  user); Zipperposition = TH1 syntax (with `$ite`, no `$let`, no
  choice) but always `mono_native_higher_fool` + `keep_lams`.

Literature (citations in `research/type-encodings-literature.md`):

- "Hard sorts are superior to any encoding" (ITP 2012); bounded
  monomorphization "vastly outperforms complete encodings of
  polymorphism"; monomorphize *before* introducing the app operator.
- Applicative encoding costs up to 15 % even on lambda-free
  problems (Ehoh) — native TH0/TH1 with kept lambdas for HO provers.
- Lambda handling is per-prover; hybrid best for E/Vampire.
- Encodings should run as a portfolio across slices.

---

## 3. Design overview

New modules (all `src/holyhammer/`, with `.sig` files, hermetically
selftested):

| Module | Role (Isabelle analog) |
|---|---|
| `hhTptpProblem.sml` | TPTP problem AST + printers for FOF/TF0/TX0/TF1/TH0/TH1 (`atp_problem.ML`) |
| `hhTypeEnc.sml` | `type_enc` datatype, string grammar, format adjustment, monotonicity calculus + infinity oracle (`atp_problem_generate.ML` §type-enc) |
| `hhLamTrans.sml` | the four P2-4 lambda modes over HOL terms (`atp_problem_generate.ML` §lam) |
| `hhMonomorph.sml` | bounded monomorphization over HOL terms (`monomorph.ML`) |
| `hhProblemGen.sml` | the generator: presimp, proxies/builtins, firstorderization, helpers, declarations, naming, printing (`atp_problem_generate.ML` core) |

Changed modules: `hhProver` (format capability + per-format argv +
parse-back extension), `hhSlice` (new tables/rotation),
`hhSchedule` (export re-keying + dispatch), `hhConfig` (new keys),
`hhEval` (journal v3: HO flag), `selftest.sml`, `smoke.sml`.

Deleted: `hhTptp.sml/.sig` (dead code, zero callers, superseded).

Untouched (frozen this phase): `hhTranslate`, `hhExportLib`,
`hhExportFof` (legacy live path = anchor guarantee),
`hhExportTf0/Tf1/Th0/Th1/Sexpr` (dataset side; `README_EXPORT`
gains a deprecation note only), `hhReconstruct` (Phase 5),
`hhCache` (content-hash keys already invalidate on format change).

Dispatch rule: a slice with `format = "fof"` and `type_enc = ""`
takes the legacy path (`hhExportFof.fof_export_pb`, byte-identical
problems); every other `(format, type_enc, lam_trans)` takes
`hhProblemGen`.  The vocabulary of the two string fields is defined
in §4.2/§4.3 and validated at slice-construction and `hh_set` time.

---

## 4. Module designs

### 4.1 `hhTptpProblem` — AST and printers

Mirrors `atp_problem.ML` shapes, minus what HOL4 never needs
(type classes, DFG, CNF):

```
datatype tptp_type =
    TyCon of string * tptp_type list      (* tyop applied *)
  | TyVar of string
  | TyFun of tptp_type * tptp_type
  | TyPi of string list * tptp_type       (* !>[A:$tType,...] *)
datatype tptp_term =
    Tm of (string * tptp_type list) * tptp_term list
      (* head with native type args, applied to term args *)
  | TmAbs of (string * tptp_type) * tptp_term   (* THF only *)
datatype tptp_formula =
    Quant of bool * (string * tptp_type option) list * tptp_formula
  | TyQuant of bool * string list * tptp_formula (* TF1/TH1 !> *)
  | Conn of conn * tptp_formula list
  | Atom of tptp_term
datatype syntax = {with_ite : bool, with_let : bool}
datatype fool = NoFool | Fool of syntax
datatype format =
    FOF
  | TFF of {poly : bool, fool : fool}
  | THF of {poly : bool, syntax : syntax, choice : bool}
datatype role = Axiom | Hypothesis | Definition | Conjecture
datatype line =
    TypeDecl of string * string * int          (* ident, tyop, arity *)
  | SymDecl of string * string * tptp_type
  | FormLine of string * role * tptp_formula
type problem = (string * line list) list       (* section heading × lines *)
```

Printer requirements (each backed by the deep-read citations):

- TFF types uncurried (`(a * b) > c`); THF curried; `TyPi` prints
  `!>[A : $tType, ...]:`.
- FO application `f(x,y)`, HO application `(f @ x @ y)`; type
  arguments printed before term arguments.
- `$ite(c,t,e)` only when the format's syntax has `with_ite`
  (never receives one otherwise — generator invariant, asserted);
  `$let` likewise.  No `@+` choice output in Phase 2 (all three
  target provers are driven without choice; `THF.choice` exists in
  the type for extensibility and the printer rejects it).
- Bound variables typed (`X : ty`) in typed formats; `$o`/`$tType`
  builtins; `!!`/`??` never emitted (quantifiers always at formula
  level by construction — the proxy design guarantees it).
- Sections print as `% <heading> (<n>)` + lines, fixed order
  (§4.5); header comment names generator + slice parameters.
- **No readable-names pool** (plan decision): all idents are
  full `aiLib.escape`d names as on the live path today; parse-back
  stays trivial and deterministic.  Revisit only if Phase 8
  measures a cost.

Selftests: golden-printed problems for a fixture AST per format;
uncurrying, type-arg placement, `$ite` gating, section order.

### 4.2 `hhTypeEnc` — encodings and monotonicity

```
datatype type_level = AllTypes | NonmonoNonUniform   (* "??" *)
datatype type_enc =
    Native of {higher : bool, fool : bool, poly : bool}
  | Guards of {poly : bool, level : type_level}
  | LegacySP                                   (* the s()/p() anchor *)
```

String grammar (the slice/`hh_set` vocabulary, validated):
`"mono_native"`, `"mono_native_fool"`, `"mono_native_higher"`,
`"mono_native_higher_fool"`, `"poly_native"`, `"mono_guards"`,
`"mono_guards??"`, and `""` (legacy, only with `format = "fof"`).
`adjust_type_enc format enc` mirrors Isabelle: THF clamps
`higher`/fool syntax to the format's; TFF forces first-order and
mono formats force mangling; a Native encoding on FOF degrades to
`Guards` at the same level; incoherent pairs are errors at slice
construction, not at run time.

Encoding semantics implemented in the generator (§4.5):

- **Mangled monomorphic** (`mono_*`): after monomorphization, each
  ground type instance of a polymorphic constant becomes a distinct
  symbol `c.<thy>.<name>.<mangled tyargs>` (reusing
  `add_tyargltag`-style printing of the type instance); ground
  types become sort names `ty.<mangled>`; leftover type variables
  mangle as opaque names (sound: an opaque type denotes some
  nonempty set).
- **`poly_native`** (TF1): tyops declared
  `$tType > ... > $tType`; constants declared once at most-general
  type under `!>` binders; occurrences apply native type arguments;
  formula type variables bound by `TyQuant`.  No class guards (no
  classes in HOL4).
- **`mono_guards`/`mono_guards??`** (FOF): types reified as
  first-order terms over `ty.` symbols never appear (mono: types
  are *names* baked into symbols); the guard is a family of unary
  predicates `gd.<mangled ty>(x)`.  Guard insertion: at each
  quantifier iff `should_guard` — `AllTypes`: always;
  `NonmonoNonUniform`: only variables occurring naked (either side
  of a positive equality, or as argument of `fequal`) whose type is
  possibly nonmonotonic.  Per-symbol result-guard axioms
  (`gsy.` lines) for encoded result types; one witness constant
  `wit.<ty>` with `gd.<ty>(wit.<ty>)` per guarded type keeps
  domains inhabited (HOL types are nonempty, so this is sound).
- **Monotonicity calculus** (for `??`): single linear scan of all
  formulas (post-lambda-handling, pre-encoding): collect types of
  possibly-universal variables in positive equalities and of
  `fequal` instances; `maybe_nonmono` starts at `{bool}`.
  Infinity oracle `surely_infinite : hol_type -> bool`:
  hardwired `num/int/rat/real/string`; `a -> b` infinite if `a`
  has ≥ 2 elements and `b` ≥ 2, or `b` infinite (standard
  cardinality composition as in `tiny_card_of_type`); a `TypeBase`
  datatype is infinite if recursive or if some constructor
  argument type is infinite; otherwise unknown → treat as possibly
  finite (conservative = more guards, never unsound).
  A type needs encoding iff it intersects `maybe_nonmono` and is
  not surely infinite.

Selftests: grammar round-trip and rejection table; adjust matrix;
oracle unit tests (`num`, `bool`, `bool -> bool`, `num list`,
`'a list`, unit, fixture enumerated datatype); calculus decisions
on fixture formula sets (naked vs guarded occurrences).

### 4.3 `hhLamTrans` — lambda handling

Vocabulary: `"lifting"`, `"combs"`, `"combs_and_lifting"`,
`"keep_lams"`, `""` (legacy path only).  Interface:

```
val translate :
  string -> term list -> term list * (string * term) list
  (* mode -> formulas -> (rewritten formulas, lambda-def facts) *)
```

- **`lifting`**: close each formula over free variables; descend
  through the logical skeleton; replace each maximal
  lambda-abstraction (after the presimp beta-eta pass, §4.5) by a
  fresh constant-like symbol `lam.<j>` applied to its captured
  term *and type* variables — the definition fact
  `∀vs. lam.<j> vs = body` is returned as a separate named fact,
  **closed over its type variables by construction** (the k-14
  lesson: the definition's type variables are exactly those of the
  closed body, and each fact is printed under its own type-variable
  binding — there is no cross-formula capture channel because
  definitions are top-level facts here, not shared hypotheses; in
  mono encodings the definitions are monomorphized with everything
  else, in `poly_native` they carry their own `TyQuant`).
- **`combs`**: standard Schönfinkel–Turner abstraction elimination
  to `S K I B C` (the `combin` constants, obtained at runtime via
  `prim_mk_const {Thy="combin", ...}` — no compile-time
  `combinTheory` dependency; a selftest asserts that linking
  holyHammer does not alter the ambient term grammar).  Helper
  equations (the five defining theorems, fetched via `DB.fetch
  "combin"`) are injected by the generator's helper table iff a
  combinator occurs in the final symbol table.
- **`combs_and_lifting`**: run `lifting`; for each definition also
  emit the combinator translation of its intentionalized form
  (`c = λvs. body` combinator-eliminated), both facts named from
  the same `lam.<j>` stem.
- **`keep_lams`**: eta-contract only; lambdas reach the printer as
  `TmAbs`.  The generator downgrades `keep_lams` to `lifting`
  whenever the format is not full higher-order.

Selftests: each mode on fixture terms (nested lambdas, lambdas
under quantifiers, polymorphic lambdas — the k-14 shape),
round-trip well-formedness (no residual abstractions except under
`keep_lams`), combinator-elimination correctness by
beta-normalizing the result against the input.

### 4.4 `hhMonomorph` — bounded monomorphization

Term-level port of `monomorph.ML` (no `Thm.instantiate` needed —
premises are terms; instantiation is `Term.inst` with a type
substitution):

- Classify each fact: ground (no type vars), ignored (a type var
  outside every polymorphic-constant occurrence — dropped),
  schematic (list of polymorphic constant occurrences).
- Grounds table: constant name → ground type instances, seeded
  from ground facts *and the goal* (the goal is round 0; the first
  10 facts in premise-rank order are round 1; the rest round 2 —
  Isabelle's privileged-facts rule).
- Rounds: up to `max_mono_iters`; per round, per schematic fact,
  enumerate complete type substitutions matching each polymorphic
  occurrence against grounds, requiring at least one *new* ground;
  new instances' ground constants seed the next round; caps:
  `max_new_mono_instances` global (per-prover override from the
  registry: E 128, Vampire 256, else 100), 10 instances per fact,
  20 polymorphic occurrences per fact (skip beyond), smallest
  types first.
- Output: ground facts unchanged; per schematic fact up to 10
  instances (earlier rounds, smaller substitutions preferred),
  each carrying the *same premise nickname* (ident disambiguation
  in §4.5); leftover type variables permitted (mangled opaquely).
- Applied by the generator iff the encoding is monomorphic
  (`mono_*`); `poly_native` and the legacy path skip it.

Defaults `max_mono_iters = 3`, `max_new_mono_instances = 100` live
in `hhConfig` (§4.6) with per-prover overrides in the registry.

Selftests: fixture premise sets with known instantiation closures
(list/num/pair chains), cap enforcement per cap, privileged-fact
round behavior, ignored-fact dropping, determinism.

### 4.5 `hhProblemGen` — the generator

Interface (consumed by `hhSchedule.export_problems`):

```
val export_pb :
  {format : hhTptpProblem.format, type_enc : hhTypeEnc.type_enc,
   lam_trans : string, mono_iters : int, mono_instances : int}
  -> string                                (* problem file path *)
  -> term * (string * thm) list            (* conjecture, premises *)
  -> unit
```

Pass order (mirrors `generate_atp_problem`; each pass a named
function unit-testable in isolation):

1. **presimp** per formula: beta-eta contraction (eta is new —
   the audit found none anywhere); `LET` unfolded unless the
   format has `$let`; `COND` kept iff the format has `$ite`, else
   eliminated by the `if_True/if_False + bool-cases` helper route
   (the constant stays, helpers characterize it — Isabelle's
   choice for the no-`$ite` case); elim-rule normalization is
   Isabelle-specific and dropped.
2. **Lambda handling** (§4.3) over conjecture + premises together;
   definition facts join the premise list under `lam.` names.
3. **Monomorphization** (§4.4) iff mono encoding.
4. **Formula skeleton**: outer connectives/quantifiers map to
   `Conn`/`Quant`; boolean equality at formula level becomes iff.
5. **Proxies/builtins** (per occurrence, FOOL-aware): logical
   constants in term position become proxy symbols `pxy.not`,
   `pxy.conj`, `pxy.disj`, `pxy.imp`, `pxy.eq`, `pxy.all`,
   `pxy.ex`, `pxy.true`, `pxy.false` — except: full-HO formats use
   native connectives/quantifiers (eta-expanding as needed); FOOL
   formats use the native builtin when fully applied and the proxy
   otherwise.  `COND` with ≥ 3 args becomes `$ite` when available.
   This replaces the legacy formula-lifting approach for formulas
   in term position (proxies are the studied mechanism, create no
   per-problem fresh symbols, and interact correctly with
   monomorphization).
6. **Firstorderization** (non-HO formats): symbol table with
   occurrence arities; `Sufficient_App_Op` minimum-arity policy
   (partial application only where a function-typed variable could
   consume it), switching to `Min_App_Op` for `poly_native` above
   45 facts (Isabelle's threshold); explicit application operator
   `app.` and predicator `pp.` for boolean terms in term position
   (FOOL formats: native bool, no predicator).
7. **Monotonicity scan** (§4.2) iff `mono_guards??`.
8. **Encoding application** (§4.2): native type args / mangling /
   guards; declarations (tyop decls, sym decls, guard axioms,
   witness constants) for typed formats; nothing declared for FOF.
9. **Helpers** from the final symbol table: combinator equations
   (iff combs mode and the symbol occurs), proxy characterizations
   (`pxy.eq` both directions; `pxy.all`/`pxy.ex` one-directional as
   in Isabelle), `pp.`/`pxy.true/false` laws, `COND` helpers when
   no `$ite`, extensionality `EQ_EXT` iff `app.` occurs (the
   thesis-verified rule).  Helper facts are translated through the
   same passes (lambda mode forced to the slice's, monomorphized
   against the problem's grounds, specialized per used type
   instance in mono encodings).
10. **Sections and naming** (fixed order): `Declarations`,
    `Helpers`, `Facts`, `Conjecture`.  Idents: premises
    `escape ("thm." ^ nickname)`; monomorphic copies beyond the
    first get `escape ("thm" ^ j ^ "." ^ nickname)` (`thm2.`,
    `thm3.`, …) — unambiguous against the `thm.` prefix, TPTP-
    unique, and parse-back-recoverable; lambda definitions
    `lam.<j>`; helpers `help.<name>`; guards/witness/decl lines
    `gsy./wit./ty./sy.` prefixes.  The conjecture is the single
    implication `asl ⟹ w` as one `Conjecture` line named
    `conjecture` (as the live path today).
11. **Print** via `hhTptpProblem`.

Thread-safety: `export_pb` runs on the calling thread only (the
Phase 1 invariant); per-`(lam_trans)` intermediate results are
memoized within one `export_problems` call so eight slices do not
redo lambda handling eight times (no cross-call global cache —
monomorphization is goal-dependent).

Selftests: golden problem files per
`(format, type_enc, lam_trans)` on a fixture goal+premise set
(covering polymorphic premises, lambdas, `COND`, boolean terms,
naked equalities); pass-level unit tests; the naming round-trip
(export → recorded fake TSTP → `axioms_from_tstp` → exactly the
original nicknames, helpers dropped, `thm<j>.` copies deduped).

### 4.6 Wiring: `hhProver`, `hhSlice`, `hhSchedule`, `hhConfig`

- **`hhProver`**: `prover_config` gains
  `supported_formats : string list` (validated against smoke
  recordings) and `format_args : string -> string list` (per-format
  extra argv).  Verified needs at the pinned versions: E and
  Zipperposition auto-detect TPTP dialects from the input (no new
  flags expected); Vampire may need `--input_syntax tptp` variants
  only — exact flags fixed at implementation time from the §7
  smoke recordings, recorded in the registry (never guessed).
  `mk_command` gains the slice's format string.
  `unescape_axiom` extended: accept `thm<digits>.` as a copy of
  `thm.`; result list deduped.  Registry carries per-prover
  `mono_instances` overrides (E 128, Vampire 256).
- **`hhSlice`**: slice constructors take the full
  `(format, type_enc, lam_trans)` triple; construction validates
  the triple via `hhTypeEnc.adjust_type_enc` + the prover's
  `supported_formats`.  New tables and rotation in §4.7.
  `same_slice`/dedup unchanged (already compares the fields).
- **`hhSchedule`**: `export_problems` re-keys problems by
  `(format, type_enc, lam_trans, nfacts)`; path
  `problems/<format>.<enc>.<lam>.<nfacts>/atp_in` (dots escaped as
  needed); dispatch per §3.  Everything else (pool, budgets, kill,
  cache, reconstruction queue) untouched — `hhCache` keys already
  include problem content and argv, so new formats miss correctly.
- **`hhConfig`** new keys (same namespace/validation/provenance
  machinery as Phase 1): `type_enc` (default `""` = per-slice),
  `lam_trans` (default `""` = per-slice), `format` (default `""` =
  per-slice) — all three act as schedule-wide overrides exactly
  like `max_facts`/`filter` do; `mono_iters` (default 3),
  `mono_instances` (default 100, per-prover override wins when the
  key is unset).  Validation rejects unknown vocabulary at
  `hh_set` time.

### 4.7 Slice tables and rotation (initial, smoke-gated)

The Phase 1 eight-slice gate prefix is frozen verbatim (legacy
FOF/""/"" slices; identities and order exactly as
`PLAN_phase_1.md` §5).  Eight new slices are appended, chosen from
Isabelle's per-prover tables restricted to our portfolio and
encodings (P2-2/P2-3), fact counts bracketing the anchors:

| # | prover | format | type_enc | lam_trans | nfacts |
|---|---|---|---|---|---|
| 9  | vampire | tx0 | mono_native_fool | lifting | 96 |
| 10 | e | tx0- | mono_native_fool | lifting | 128 |
| 11 | zipperposition | th1 | mono_native_higher_fool | keep_lams | 128 |
| 12 | e | th0 | mono_native_higher | keep_lams | 512 |
| 13 | vampire | tf1 | poly_native | lifting | 512 |
| 14 | e | tf0 | mono_native | combs_and_lifting | 1024 |
| 15 | vampire | tx0 | mono_native_fool | combs | 512 |
| 16 | zipperposition | fof | mono_guards?? | lifting | 32 |

Rotation: the Phase 1 rotation extended by
`vampire e zipperposition e vampire e vampire zipperposition`
(new-slice consumption order = the table order above).  Rules,
mirroring the Phase 1 gate discipline:

- Every new slice must pass the §7 smoke suite (prover parses the
  format, SZS status extracted, used axioms parsed back) before
  the gate; a slice whose format a pinned prover cannot parse is
  *replaced* by the next table candidate and the substitution is
  recorded — parser-failure substitutions are command-equivalence
  corrections, not tuning.
- The 16-slice identities are frozen before the gate; Phase 8
  tunes.
- Vampire TH0-/TH1- and E TF0/combs variants etc. remain table
  candidates for Phase 8; the eight above maximize format coverage
  (every new format and every new encoding appears at least once)
  within one wave.

### 4.8 `hhEval` — journal v3 and the HO-subset metric

- **HO-goal classifier** (pure function, exported for tests):
  a goal (its statement term, after beta-eta contraction) is HO
  iff it contains a lambda not immediately consumed by a binder
  representation, a function-typed bound variable applied in the
  body, or a logical connective/quantifier in term position.  This
  is computable from the goal alone (no instrumentation of the
  translation), stable across conditions, and matches the parent
  plan's intent ("goals `hhTranslate` currently mangles through
  `app`-encoding").
- **Journal schema v3**: cell entries gain `"ho" : bool` (from the
  classifier) — all other fields unchanged.  Parsers accept
  v1/v2/v3 (v2 journals — the Phase 1 gates — remain readable);
  `report` gains per-subset (HO vs non-HO) proved/reconstructed
  rows and a slice-contribution table (which slice won, per
  format/encoding) so the gate's HO claim and Phase 8's tuning
  seed come from the same journals.
- `run_smoke` grows: one goal per new format through the full
  pipeline (export → prover → parse-back → reconstruction), plus
  the §7 soundness cases.

---

## 5. What Phase 2 explicitly does *not* change

No premise-selection changes (Phase 3; `filter` stays `knn`).  No
learning persistence (Phase 4).  Reconstruction stays
metis + `psMinimize` behind `hh_reconstruct` (Phase 5) — new
encodings only change *which premises* parse back, never how
replay works; lambda-definition (`lam.`) and helper (`help.`)
axioms are dropped by parse-back by design, and metis replays from
the original HOL theorems.  No SMT (Phase 6, gated).  No UX
changes (Phase 7).  No slice-table tuning beyond parser-failure
substitutions (Phase 8).  The legacy FOF path, `hhTranslate`,
`hhExportLib`, `hhExportFof` and the dataset exporters are
byte-identical this phase; `mleCombinLib`'s `fof_export_goal` and
TacticToe's runtime API are unaffected.  The Z3 legacy TPTP entry
remains callable and schedule-less (parity §5).

---

## 6. Measurement protocol (the Phase 2 exit numbers)

All runs on the harness, full frozen corpus (24,721 goals, 253
theories), chainy regime, kNN selector, reconstruction enabled,
32-core machine, pinned binaries (absolute path/version/SHA-256
triples verified per run header), isolated initially-empty caches
per experiment, resumable journals.  Recorded in
`.agent-files/reports/PHASE2_SCHEDULE.md` + `PHASE2_EXIT.md`.

| run | conditions | purpose |
|---|---|---|
| P (preflight) | `--sample 500` of S30-v2-fresh and S30-v3 | schedule order, one-wave budgets, anchor argv/premise equivalence, new-format smoke at scale, load/cleanup checks |
| S30-v2-fresh | `Sched {8 slices, 8 cores, max_proofs 4}`, 30 s, gate source state | fresh like-for-like baseline; also validates the legacy path is unchanged after rewiring (its cells must be command- and premise-equivalent to Phase 1's S30-v2) |
| S30-v3 (gate) | `Sched {16 slices, 16 cores, max_proofs 4}`, 30 s | must be ≥ S30-v2-fresh on both proved and reconstructed counts |
| K (cache witness) | re-run of a completed S30-v3 subset | cache hit = zero spawns on new-format slices too |

Gate interpretation (same guard as Phase 1): equal-wall-time,
deliberately unequal-CPU; valid as a non-regression gate because
slices 1–8 of S30-v3 are exact copies of S30-v2's attempts at full
timeout.  Any S30-v3 loss vs S30-v2-fresh is a regression to
investigate without tuning.  Separately reported fixed thresholds:
historical S30-v2 12,531 / 10,797 (and the historical B30
9,507 / 8,050 for continuity).  HO criterion: on the journal v3
HO subset, S30-v3 proved and reconstructed counts strictly exceed
S30-v2-fresh's.

Compute budget (worst case, ~60 % failure rate): S30-v2-fresh with
four 8-core cells ≈ 24,721 × 30 s / 4 ≈ 52 h; S30-v3 with two
16-core cells ≈ 103 h; P ≈ 1 h; K ≈ 2 h.  Runs strictly
sequential: P, S30-v2-fresh, S30-v3, K.  The Phase 1 operating
envelope applies unchanged (32-core cap, `MemoryHigh=124G`,
10-minute worker recycling, tmpfs scratch, durable copy-back of
gate evidence).

---

## 7. Testing, CI, style

- **Hermetic selftests** (no prover binaries), per module as in
  §4.1–4.5, plus: the parse-back round-trip corpus (recorded fake
  TSTP outputs referencing `thm.`/`thm<j>.`/`lam.`/`help.` names);
  a grammar-pollution test (linking the hammer must not change
  parsing of a fixture source — the `b7fca5c48` regression);
  golden problems under `src/holyhammer/test-data/problems/`
  (the established recorded-corpus convention).
- **Smoke suite** (pinned provers, CI `hammer-smoke.yml`):
  one end-to-end goal per new format per prover that supports it
  (parse, SZS, used-axiom parse-back, reconstruction);
  **adversarial soundness cases**: a fixture set of
  *non-theorems* whose truth depends on type cardinality (e.g.
  pigeonhole-style statements over `bool`/small enumerated
  datatypes that an erasing translation would let a prover
  "prove") exported under every Phase 2 encoding — assert no SZS
  `Theorem` (accept `CounterSatisfiable`/`Satisfiable`/timeout/
  `GaveUp`), and assert end-to-end `hh` yields no verified
  suggestion.  The kernel-recheck invariant (only
  reconstruction-verified suggestions are proofs) remains the
  architectural backstop and is asserted by the existing
  scheduler tests.
- Recorded prover outputs for the new formats join `test-data/`
  with versioned filenames (parser drift discipline of Phase 0).
- `bin/build -t --seq=tools/sequences/upto-parallel` green after
  every task; `tools/h4pedant` clean; no tabs, no trailing
  whitespace, < 80 columns.

---

## 8. Work breakdown (order = dependency order)

| id | task | size | depends |
|---|---|---|---|
| T1 | `hhTptpProblem` AST + printers + goldens | M | — |
| T2 | `hhTypeEnc` (grammar, adjust, monotonicity calculus, oracle) + tests | M | — |
| T3 | `hhLamTrans` (4 modes, parser-safe combinators) + tests | M | — |
| T4 | `hhMonomorph` + tests | M | — |
| T5 | `hhProblemGen` (presimp, proxies, firstorderize, helpers, naming, memoization) + goldens + parse-back round-trip | L | T1–T4 |
| T6 | Wiring: `hhProver` formats/argv/parse-back, `hhSchedule` re-keying/dispatch, `hhConfig` keys, `hhTptp` deletion, `README_EXPORT` note | M | T5 |
| T7 | Slice tables + rotation; smoke suite incl. new formats and soundness cases; journal v3 + HO classifier + report subsets | M | T6 |
| T8 | P, S30-v2-fresh, S30-v3, K; `PHASE2_SCHEDULE.md` + `PHASE2_EXIT.md`; README/release-notes | M (compute) | T7 |

T1–T4 are mutually independent (parallelizable).

## 9. Exit criteria (must all hold; = parity plan Phase 2 exit)

1. Format/encoding/lambda selectable per slice: the 16-slice
   schedule of §4.7 runs end-to-end with every new
   `(format, type_enc, lam_trans)` combination live, validated at
   slice construction, journaled, and cache-correct.
2. Gate: full-corpus S30-v3 ≥ S30-v2-fresh on both proved and
   reconstructed counts; anchors command- and premise-equivalent;
   historical thresholds separately reported and not weakened.
3. HO subset: S30-v3 strictly exceeds S30-v2-fresh on the journal
   v3 HO subset, both counts.
4. No soundness regression: every reconstructed proof is a kernel
   theorem (architectural invariant, asserted by tests); the
   adversarial soundness smoke cases pass under every Phase 2
   encoding; the grammar-pollution selftest passes.
5. Used-axiom parse-back works across all formats: the hermetic
   round-trip corpus covers every ident scheme
   (`thm.`, `thm<j>.`, `lam.`, `help.`, decl prefixes) and the
   live smoke goals reconstruct on every new format.
6. Legacy surfaces intact: `hhTranslate`/`hhExportLib`/
   `hhExportFof`/dataset exporters byte-identical
   (path-restricted diff empty); `fof_export_goal` and the
   TacticToe runtime API unchanged; `hhTptp` deleted with zero
   remaining references.
7. `bin/build -t --seq=tools/sequences/upto-parallel` green;
   selftests hermetic; h4pedant clean; reports checked into
   `.agent-files/reports/`.

## 10. Risks

1. **Encoding soundness** (parity plan risk 2): a subtly wrong
   guard/helper/mangling rule could let a prover "prove"
   non-theorems, wasting slices (the kernel invariant prevents
   false theorems, not wasted time, and premise sets from unsound
   proofs poison learning later).  Mitigation: per-encoding
   soundness argument recorded in the code + goldens; adversarial
   smoke cases per encoding; `mono_guards??`'s oracle errs
   conservative (unknown ⇒ possibly finite ⇒ guard).
2. **Prover parser drift on new formats**: the pinned E/Vampire/
   Zipperposition may reject TX0/TH0/TF1/TH1 details (Vampire TFF
   idiosyncrasies, Zipperposition's no-`$let`, E's TX0-minus).
   Mitigation: smoke-gated slices with recorded-output tests per
   pinned version; the §4.7 substitution rule keeps the gate
   honest; format feature flags make per-prover syntax subsets
   first-class.
3. **Monomorphization blowup or starvation**: too many instances
   slow export and provers; too few lose proofs.  Mitigation:
   Isabelle's empirically tested caps and privileged-fact rule
   ported verbatim; per-prover overrides; export memoization keeps
   the calling-thread cost bounded; journal records per-slice
   problem sizes for Phase 8.
4. **Compute cost** (~155 h worst case for the two full-corpus
   runs): resumable journals, per-experiment caches, strict
   sequencing, and the Phase 1 operating envelope; the preflight
   catches protocol errors before the expensive runs (the Phase 1
   lesson).
5. **Combinator route regression**: the runtime-fetch route could
   still perturb sessions.  Mitigation: the grammar-pollution
   selftest is written *before* the combs mode lands (test-first);
   `combin` is an ancestor of every bossLib session so
   `prim_mk_const` cannot fail on the live path; if a session
   without `combin` is ever hammered, combs slices are skipped
   with a recorded warning (never a crash).
6. **Proxy-vs-lifting behavior change on formulas in term
   position**: the new core's proxy approach differs from the
   legacy formula-lifting; a quality regression would surface as
   new-slice underperformance.  Bounded: the legacy path is frozen
   and the gate compares against it directly; proxies are the
   Isabelle-evaluated mechanism.

## 11. Minor plan decisions (recorded, not owner-level)

- Module set and names as §3 (`hhTptpProblem`, `hhTypeEnc`,
  `hhLamTrans`, `hhMonomorph`, `hhProblemGen`); parent §4 table
  deviation recorded in P2-1; `hhTptp` deleted (dead code, zero
  callers, superseded by `hhTptpProblem`).
- Ident scheme: premises `thm.<nickname>` with monomorphic copies
  `thm<j>.<nickname>` (j ≥ 2); lambda defs `lam.<j>`; helpers
  `help.<name>`; declarations `ty./sy./gsy./wit.`; conjecture
  `conjecture`.  Parse-back accepts `thm.`/`thm<j>.` only.
- No readable-names pool (full escaped names as today); revisit in
  Phase 8 only on measured evidence.
- Proxies replace formula-lifting for formulas in term position in
  the new core (§4.5 pass 5 rationale); the legacy path keeps
  lifting.
- presimp adds eta-contraction (new core only); `LET`/`COND`
  handling gated on the format's `$let`/`$ite` flags.
- `EQ_EXT` helper injected iff the app operator occurs;
  `Sufficient_App_Op` policy with Isabelle's threshold 45 for the
  poly downgrade.
- Witness constants (`wit.<ty>`) for guard-encoding inhabitation
  (sound: HOL types are nonempty).
- Monomorphization caps: 3 iterations / 100 new instances
  (E 128, Vampire 256 via registry), 10 per fact, 20 schematic
  occurrences per fact, first 10 facts privileged, goal seeded
  round 0 — Isabelle's tested values as starting points, re-tuned
  Phase 8.
- Conjecture stays one implication line (no per-hypothesis
  conjecture lines; E's `prem_role = Conjecture` quirk not
  adopted — revisit in Phase 8 if E slices lag).
- No choice (`@+`), no `$let` emission in Phase 2 printer output
  (no target prover slice needs them; flags exist for
  extensibility).
- Problem-dir keying `problems/<format>.<enc>.<lam>.<nfacts>/`
  (Phase 1 §10 anticipation fulfilled).
- Journal schema v3 = v2 + `"ho"` flag; v1/v2 parsing kept; HO
  classifier as §4.8 (goal-only, translation-independent).
- New `hhConfig` keys: `format`, `type_enc`, `lam_trans`
  (schedule-wide overrides, default per-slice), `mono_iters`,
  `mono_instances`.
- Slice-table substitution rule for parser failures (§4.7):
  recorded command-equivalence corrections, never tuning.
- `README_EXPORT` gains a deprecation-for-proving note; dataset
  exporters otherwise untouched (owner P2-1).
