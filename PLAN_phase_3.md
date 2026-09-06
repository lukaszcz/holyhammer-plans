# Plan: Phase 3 — premise-selection ensemble (MePo, NB, MeSh, rotation)

Status: owner decisions recorded 2026-08-25; P3-4 acceptance revised
2026-09-05.
Owner: Łukasz.  Branch: `holyhammer`.  Parent plan:
`.agent-files/PLAN_sledgehammer_parity.md` (§7 Phase 3); this plan
makes that phase directly implementable.  All paths relative to the
repo root; sources live in `src/holyhammer/`.

Evidence base (all claims below are verified against these):

- Current code on this branch, HEAD `788f0b881` (Phase 2 complete;
  see `.agent-files/reports/PHASE2_EXIT.md`).  Audited for this plan
  in `.agent-files/research/phase3-hol4-current-state.md`
  (2026-08-25): mlFeature/mlNearestNeighbor/mlThmData internals, the
  post-Phase-2 selection path and its per-slice-filter gaps, the
  HOL4 stature sources, TacticToe surface, test conventions.
- `.agent-files/research/mepo-deep-read.md` (2026-08-25): complete
  read of `sledgehammer_mepo.ML` + `sledgehammer_fact.ML` at the
  pinned mirror commit `f7e02b7e1f31` (files archived in
  `.agent-files/sources/`): pconsts, all fudge constants, the
  iteration, special heuristics, stature computation, dispatch,
  induction handling.
- `.agent-files/research/mash-deep-read.md` (2026-08-25): complete
  read of `sledgehammer_mash.ML`: NB and kNN algorithms with every
  constant, feature extraction, `mesh_facts`, channel weights,
  dispatch, model shape, engine selection.
- `.agent-files/research/mash2-paper-notes.md` (2026-08-25):
  verified JAR 2016 paper notes (published formulas and constants,
  evaluation methodology, MePo-vs-learner shape); confirms the
  paper describes the archived SML implementation.
- Phase 2 gate numbers (`PHASE2_EXIT.md`): S30-v3 13,198 proved /
  11,155 reconstructed of 24,721 (HO subset 4,538 / 3,485); gate
  journal digest `d2b145c9…`; paired-derivation technique with
  zero prover spawns established there.

---

## 1. Owner decisions (record, 2026-08-25)

- **P3-1 — Learner leg: NB + existing kNN.**  The `mash` filter
  runs the sparse-naive-Bayes port and the existing
  `mlNearestNeighbor.thmknn` ranking, meshed 0.5/0.5 on steep rank
  weights (Isabelle's `MaSh_NB_kNN` shape), followed by
  thmknn-style dependency expansion (`add_thmdep`) of the meshed
  list.  The kNN sub-engine is HOL4's existing one (parent D4:
  "existing kNN kept"), not a port of Isabelle's
  dependency-propagating kNN — recorded delta; Phase 8 may upgrade
  or drop the kNN leg on harness evidence.
- **P3-2 — Feature space: `mlFeature` as-is.**  Both learners
  consume the existing hashed `mlFeature` features; `hhLearn`
  computes its own plain-IDF table from the shared fact/feature
  list (the ^6-kernel weights remain kNN-only).  The NB query
  interface takes weighted goal features (all weights 1.0 in
  Phase 3) so Isabelle's chained/recency feature channels can be
  added as Phase 8 experiments.  No theory-name/`local` features
  and no depth/breadth caps in Phase 3 — recorded delta vs
  Isabelle, revisited with harness evidence in Phase 8.  No edits
  to `src/AI/machine_learning/`.
- **P3-3 — Induction rules: excluded from the new filters only.**
  `mepo`/`mash`/`mesh` outputs drop Induction-status facts, with
  Isabelle's 51/50 over-request slack; the `knn` filter is
  untouched so every frozen anchor stays premise-equivalent.
  Filter-dependent semantics recorded; unification (including
  possible per-format inclusion for HO slices) is Phase 8.
- **P3-4 — Revised gate: paired S30-v5 sample, derived baseline.**
  The schedule remains the 16 frozen Phase 2 slices (all `knn`) as
  an exact prefix plus 8 appended ensemble slices (§4.7), one
  24-core wave per goal with every slice at 30 s.  The owner stopped
  the original full-corpus attempt at the next atomic checkpoint
  after 26+ hours; its 3,119-goal fixed-order completed frame is
  endurance/resume evidence.  TASK12 selects the lowest 3,000
  bytewise `SHA-256(goal_id)` values from that frame before the
  outcome join and performs an exact per-goal comparison to the
  Phase 2 S30-v3 journal, with paired 95% confidence intervals and
  investigation of every loss.  Exit requires no statistically
  credible sampled regression.  Full-corpus S30-v5 totals were not
  measured and must not be claimed.  The full-corpus prover-free
  anchor derivation remains valid historical equivalence evidence;
  no separate fresh 16-slice rerun or tuning is permitted.
- **P3-5 — Ensemble evidence: 2 provers × 4 filters, full
  corpus.**  Matched one-shot prover cells: Vampire at nfacts 96
  and E at nfacts 128, each with filter ∈ {knn, mepo, mash, mesh}
  at 30 s over the full corpus (8 conditions).  Exit requires
  mesh ≥ each single filter on proved and reconstructed counts for
  both provers; the report additionally splits goals into
  seen-dependency vs fresh-symbol subsets to check the expected
  qualitative shape (§6).

---

## 2. Verified ground facts this plan builds on

Current code (HEAD `788f0b881`; citations in
`research/phase3-hol4-current-state.md`):

- Features: four hashed families (zeroed subterms, `Name.Thy.c`
  constants, vars, zeroed types), goal sides tagged `.w`/`.h`;
  terms > 2000 fall back to constants only; tf-idf weight
  `(ln n − ln freq)^6` (`mlFeature.sml:89-169`).  Fact features
  come from `dest_thm`, so they carry the same tags.
- kNN: score = sum of ^6 weights over the feature intersection;
  goal features absent from the weight table silently dropped;
  `thmknn_wdep` appends each prediction's still-fetchable deps and
  truncates (`mlNearestNeighbor.sml:25-75`).
- `thmdata = (symweight, (thmid × fea) list)` — no stature, no
  terms retained; ancestry pass cached by ancestry list, current
  theory + namespace + full tf-idf recomputed per call
  (`mlThmData.sml:140-166`).  `nickname_of_thm` does not exist in
  this tree; fact identity is the `fooTheory.bar` thmid.
- Live path: selection runs once per goal —
  `premise_order options thmdata (max_schedule_facts schedule)`
  (`holyHammer.sml:146-172`); slices consume prefixes via
  `export_problems.named_for`, memoised by count only
  (`hhSchedule.sml:95-146`).
- The slice record already carries `filter` (`hhProver.sig:14-17`)
  and `same_slice` compares it, but `hhSlice.adjust_slice:76`
  unconditionally stomps it with the global option, `hhConfig`
  validates only `["knn","none"]` (`hhConfig.sml:279-281`), and
  `problem_key` is filter-blind (`hhSchedule.sml:58-71`) — two
  slices differing only in filter would share one problem file.
- `hhEval` journals the full slice (including `filter`) per
  schedule slice already; the condition-level `selector` grammar
  has no ensemble spellings (`hhEval.sml:85-90`); `select_knn`
  restricts the fact list to the chainy pool with a linear
  `List.exists` per row (a known hotspot, `hhEval.sml:1330-1338`).
- Stature sources exist and are enumerable with names:
  ThmSetData `settype = "simp"` deltas
  (`ADD of kernelname * thm | REMOVE of string`) cover
  `export_rewrites`/`[simp]` (`BasicProvers.sml:1208-1217`;
  caveat: `augment_srw_ss` frags and typebase simpls are not in
  it); `DefnBaseCore.current_userdefs/thy_userdefs/lookup_userdef`
  and `lookup_indn` (`DefnBaseCore.sig`); `DB` per-theorem class
  `Thm | Axm | Def`; `TypeBase.elts` + `induction_of`
  (thms without names — reverse lookup by concl needed);
  `Theory.current_theory` for locality.  Goal assumptions reach
  `hh` as `asl` and the ATP only inside `list_mk_imp goal`.
- Kernel APIs for the MePo port exist: `Term.prim_mk_const`,
  `Term.dest_thy_const`, `Type.match_type`, `Type.type_vars`
  (`FinalTerm-sig.sml:38,47`, `FinalType-sig.sml:27,48`).
  Set-heuristic targets verified: `bool$IN` (`boolScript.sml:252`),
  `pred_set$GSPEC` with `pred_setTheory.GSPECIFICATION`
  (`pred_setScript.sml:171`) and `pred_setTheory.SPECIFICATION`
  (`pred_setScript.sml:92`); extensionality `boolTheory.EQ_EXT`
  (`boolScript.sml:1188`).
- TacticToe contract: `main_hh_lemmas :
  string -> thmdata -> goal -> string list option`
  (`holyHammer.sig:16`), installed via `import_hh`
  (`tacticToe.sml:93-100`); first argument ignored.

Isabelle reference (citations in `research/mepo-deep-read.md` = R1,
`research/mash-deep-read.md` = R2, paper notes = R3):

- **MePo** (R1): pconst = constant name × `PType (order, typargs)`
  (type-argument instantiations, not full types); `match_ptype`
  = "instance of", used in both directions (`I`/`swap`); fact
  score = rel/(rel+irrel) with the stature bonus subtracted from
  irrel; rarity bonus `1 + 2/ln(freq+1)`; irrel penalty rises to
  freq 100 then falls, × `1.05^(order−1)`; frees ×1.5; abs
  pseudo-const 0.5/2.0; theory pseudo-const 0.5/0.25; chained
  const discount 0.25; bonuses Intro/Elim/Simp 0.15 (Elim dead —
  detection commented out), Local 0.55, Assum 1.05, Chained 1.5,
  status rows shadow scope rows; thresholds (0.45, 0.85), decay
  `(0.15/0.55)^(1/(max_facts+1))`, threshold halving on an empty
  first iteration down to 0.1; `take_most_relevant` accepts all
  "perfect" (> 0.99999) plus ceil(11.5^(remaining/max))
  imperfect; hopeless facts < 0.001 purged at iteration 5;
  `Collect`/`member` skipped as pconsts with three set theorems
  (+ `ext` on arity inconsistency) force-inserted at index 45;
  facts with no pconsts dropped up front; MePo output
  steep-weighted before meshing.
- **NB** (R2, R3): score = `30·ln T` + Σ over goal features known
  to the fact: `w·idf·ln(5·S/T)` + Σ over goal features unknown
  to the fact: `w·idf·(−18)` + `0.2·Σ` over the fact's non-goal
  features: `idf·ln(1−(S−1)/T)`; self-training prior weight 1000;
  each proof use adds 1; goal features unknown to the *model* are
  dropped pre-query; visibility boost 1e5.  Pure IDF
  (`ln(nfacts/df)`), no TF.
- **kNN** (R2): similarity Σ `(w·idf)^6`; per neighbour, itself at
  its overlap and each dependency at `2.7·overlap/|deps|` — one
  level only; dynamic k until `max_suggs` facts touched; age
  5e8 − 1e4/step makes rank ≈ first-recommendation order.
- **MeSh** (R2): `mesh_facts` normalizes each channel by the mean
  of its top-N scores, then per-fact weighted average with
  unranked-but-known = 0.0 and channel `unks` excluded from the
  denominator; the final mepo/mash mesh is 0.5/0.5 over
  steep-rank-weighted lists, not raw scores; MaSh-internal
  channels: chained 0.9 / proximity (100 newest unknown) 0.4 /
  learner 0.1; learner asked for `2·max_facts + 25`; caller
  budget = max slice fact count × 51/50 (induction slack).
- **Dispatch** (R1, R2): filters `mesh`/`mepo`/`mash`; default =
  mesh iff the learner is enabled and already trained, else mepo;
  with no explicit filter three labeled lists are returned and
  every prover's slice list is triplicated with rotated filters;
  induction facts participate in scoring and are excluded
  afterwards (default `Exclude`).
- **Numbers** (R3): MePo union 48.5 % → 66.1 % with MaSh+MeSh
  (4,896 goals); NB peaks 48.2 % @ 181 facts vs MePo 38.9 % @ 724;
  NB ≥ kNN in every Fig. 11 cell; Judgment Day MeSh 919 vs MePo
  801 of 1,230, but MaSh loses to MePo for E and Vampire there
  (goal-level reliance on unlearned local facts).  Expected shape:
  learners dominate on seen/learned material, MePo competitive on
  fresh symbols, MeSh best or tied.

---

## 3. Design overview

New modules (all `src/holyhammer/`, with `.sig` files, hermetically
selftested):

| Module | Role (Isabelle analog) |
|---|---|
| `hhStature.sml` | Per-thmid stature: simp / local / def / induction flags from ThmSetData "simp" deltas, `current_theory`, DefnBase + DB class, TypeBase + shape test (`sledgehammer_fact.ML` statures) |
| `hhMePo.sml` | MePo relevance filter over HOL terms (`sledgehammer_mepo.ML`) |
| `hhLearn.sml` | IDF table, sparse NB, `mesh_facts`, rank-weight curves, channel merge, the mash leg, filter dispatch `rank`, induction exclusion (`sledgehammer_mash.ML` minus persistence) |

Changed modules: `hhSlice` (filter no longer stomped; new table
entries + rotation), `hhConfig` (filter vocabulary + `""` default),
`hhSchedule` (filter-keyed rankings and problem keying),
`holyHammer` (per-filter ranking production), `hhEval` (selector
spellings, per-slice-filter schedule cells, journal v4 `fresh`
flag, report subsets, F30/derivation support), `selftest.sml`,
`smoke.sml`.

Untouched (frozen this phase): everything under
`src/AI/machine_learning/` (P3-2 — `mlFeature`,
`mlNearestNeighbor`, `mlThmData` byte-identical), the translation
layer (`hhProblemGen`, `hhTptpProblem`, `hhTypeEnc`, `hhLamTrans`,
`hhMonomorph`, `hhTranslate`, `hhExport*`), `hhProver` (slice type
already carries `filter`), `hhCache` (content+argv keys are
filter-safe once problems differ), `hhReconstruct` (Phase 5),
TacticToe sources.

Filter vocabulary (validated at slice construction and `hh_set`
time): `"knn"` (existing kNN, `thmknn_wdep` — the anchor filter,
byte-equivalent to Phase 2 behavior), `"mepo"`, `"mash"`,
`"mesh"`, `"none"` (thmdata order), and `""` as the `hhConfig`
option value meaning "per-slice table value" (the same convention
as `format`/`type_enc`/`lam_trans`).

---

## 4. Module designs

### 4.1 `hhStature` — stature flags

```
type stature = {simp : bool, local_ : bool, def : bool,
                induction : bool}
type statures                          (* thmid-keyed store *)
val create_statures : unit -> statures
val stature_of : statures -> string -> stature   (* thmid *)
```

Sources (each a one-pass, session-cached set build):

- `simp`: fold the ThmSetData `settype = "simp"` deltas
  (`current_data`): `ADD (kernelname, _)` inserts
  `Thy ^ "Theory." ^ Name`, `REMOVE name` deletes.  This covers
  `export_rewrites`/`[simp]` exactly; `augment_srw_ss` frags and
  typebase-derived simpls are anonymous and stay uncovered —
  recorded limitation (no simpLib edits in Phase 3; a
  `frag_named_rewrites` accessor is a Phase 8 option if measured
  to matter).
- `local_`: the thmid's theory prefix equals
  `Theory.current_theory ()`.
- `def`: the thmid appears in `DefnBaseCore.current_userdefs`
  (via each presentation's `thmname`) or its `DB` class is `Def`.
  Used by NB training (§4.3) — MePo gives definitions no bonus
  (verified, R1 §2.6).
- `induction`: (a) concl matches (by `goal_compare` against a
  dict built from `TypeBase.elts` `induction_of` conclusions), or
  (b) the thmid's base name contains `"induct"`
  (case-insensitive) *and* the concl, with outer universals
  stripped, binds a variable of type `_ -> ... -> bool` — the
  HOL4 rendering of Isabelle's ".induct"-name + schematic-
  predicate test (R1 §6.2).  Both prongs are pure functions
  exported for tests.

Statures are computed for theory-named thmids; namespace thms get
all-false.  `create_statures` is cached alongside the `hhLearn`
context (§4.3) with the same invalidation.

### 4.2 `hhMePo` — the relevance filter

Port of `relevance_filter` with all constants verbatim (R1 §2);
`fudge` values live in one record with the Isabelle defaults, not
scattered.  Re-tuning is Phase 8.

Representation:

- pconst = `(string, ptype)`; the name is `Thy ^ "$" ^ Name` for
  constants, the variable name for frees.  `ptype = int * hol_type
  list`: the order (`order_of_type` port) and the type-argument
  instantiation, computed as
  `map (fn v => type_subst theta v) (type_vars generic_ty)` where
  `theta = match_type generic_ty (type of the occurrence)` and
  `generic_ty = type_of (prim_mk_const {Thy, Name})`; on any
  match failure the list degrades to `[]` (as Isabelle's
  `try Sign.const_typargs`).  Frees get `[]`.
- `match_patternT`: a vartype in the pattern matches anything;
  `Type(s, ps)` vs `Type(t, qs)` requires `s = t` and pointwise
  match with Isabelle's asymmetric list rule (shorter *instance*
  lists match).  HOL4 has no TFree/TVar distinction, so the
  TFree-by-name clause drops; goal and fact type variables both
  behave as wildcards — recorded delta with rationale (HOL4 fact
  and goal type variables are both implicitly universal).
- Extraction `add_pconsts_in_term`: formula-skeleton walk through
  `=`(bool), `/\`, `\/`, `==>`, `~`, `!`, `?`, `?!`, `COND`
  (boolean branches as formulas), `RES_FORALL`/`RES_EXISTS` (the
  `Ball`/`Bex` analogs, set argument as formula applied to a
  dummy); equality RHS processed with `ext_arg = true`;
  irrelevant consts (`min$=`, `min$==>`, `bool$T/F/~//\/\//COND/
  LET`) never recorded; `bool$IN` and `pred_set$GSPEC` skipped
  (arguments still traversed); unapplied non-`ext_arg`
  abstractions record the pseudo-const `"%abs"` at
  `(order+1, [])`; every fact and the goal also records the
  theory pseudo-const `"%thy%" ^ thy` (weights 0.5 / 0.25).
- Frequency table over the candidate pool via raw `strip_comb`
  recursion (no skeleton stripping), as Isabelle's
  `count_fact_consts`.

Scoring and loop: verbatim ports of `fact_weight` (partition with
`I`/`swap` hyper-membership, odd-const zeroing, own-rel instance
drop, `rel/(rel+irrel)` with non-finite → 0), `take_most_relevant`
(perfect > 0.99999, imperfect cap `ceil(11.5^x)`),
`iter` (dirty-const re-scoring, hopeless purge at iteration 5,
first-iteration threshold halving to 0.1, decay
`thres := 1 − (1−thres)·decay^accepts`), and
`insert_special_facts` (set theorems
`pred_setTheory.SPECIFICATION`, `pred_setTheory.GSPECIFICATION`,
`boolTheory.IN_DEF`; `boolTheory.EQ_EXT` iff some accepted fact
uses a constant at two arities; inserted at index 45 iff present
in the candidate pool, silently dropped otherwise).

Stature wiring (P3-3 context; parent §7 "goal assumptions ≈
chained/assum"): bonuses `simp` 0.15 and `local_` 0.55, subtracted
from the irrelevant weight as in Isabelle; Intro/Elim have no HOL4
source (no claset) and Assum/Chained scopes have no fact
counterpart — those bonuses never fire (recorded exclusions).  The
goal's `asl` terms populate both `goal_const_tab` (with `concl`)
and the chained-const table (irrel discount 0.25) — the parent
plan's mapping of assumptions onto the chained channel.  The
goal-constant fallback chain reduces to: asl+concl pconsts, else
current-theory facts' pconsts (`Local` step; the Chained/Assum
steps have no fact sources).

Interface:

```
val mepo_rank :
  context -> goal -> int -> string list
  (* context (§4.3): pool facts + cached pconsts + statures;
     returns up to n thmids, selection order *)
```

Facts enter as `(thmid, concl term)`; terms are fetched once per
context via `mlThmData.thm_of_name` and pconst lists are cached
per fact (goal-independent), so per-goal work is table folding +
the loop, as in Isabelle.  Fact conclusions only (HOL4 stored
theorems are closed; hyps are not exported anyway — recorded).
Facts with no pconsts are dropped up front (R1 §1.4).

### 4.3 `hhLearn` — learners, mesh, dispatch

Context (one per session state, cached with the same
ancestry-list key discipline as `create_thmdata_cache`, plus the
current theory's fact count so same-session growth invalidates;
staleness affects ranking quality only, never soundness):

```
type context
val create_context : mlThmData.thmdata -> context
  (* idf table, NB model, statures (§4.1), MePo pconst cache,
     dep table (thmid -> validdep_of_thmid), pool order *)
val rank : context -> {filter : string, pool : string list option,
                       goal : goal, n : int} -> string list
```

`pool = NONE` means the whole context (live path); `SOME l`
restricts candidates and NB/kNN scoring to `l` (harness chainy
pools) — the Isabelle "visible = the caller's fact list" rule.

- **IDF**: `idf f = ln nfacts − ln (dffreq f)` with `dffreq`
  counted by one fold over the `(thmid × fea)` list.  Not the ^6
  `symweight` (that stays kNN-internal).
- **NB model**: vectors/dicts over fact indices;
  training from the context's facts: each fact self-trains with
  prior weight 1000 on its own features; for each fact with
  intact deps, each dep gains weight 1 on the fact's features
  (`tfreq`/`sfreq` exactly as R2 §2.1).  Isabelle's learning
  filters ported: facts with > 20 deps train self-only
  (`max_dependencies`); `def`-stature facts train empty deps;
  deps whose concl mentions only `min`/`bool` constants are
  dropped (the pure-logic-tautology rule, R3 §3).  Query: the
  exact log-posterior of R2 §2.2 with constants 30 / 5.0 / −18 /
  0.2, goal features unknown to the model dropped pre-query,
  weighted-goal-feature interface (weights 1.0 in Phase 3,
  P3-2), scores computed for pool candidates only (no separate
  visibility boost needed — non-candidates are simply not
  scored).
- **Curves and mesh**: `steep_weight rank = 0.62^log2(rank+1)`,
  `smooth_weight rank = 1.3^(15.5−0.2·rank) + 15`; `mesh_facts`
  ported exactly (top-N-mean score normalization, per-fact
  weighted average, unranked-but-known = 0.0, `unks` excluded
  from the denominator, `scaled_avg` 1e8).
- **mash leg** (P3-1): `max_suggs = 2n' + 25` where
  `n' = n·51 div 50`; NB ranks and `thmknn` ranks (both to
  `max_suggs`, pool-restricted) are reduced to rank lists,
  steep-weighted, meshed 0.5/0.5 with empty `unks`; then
  `find_mash_suggestions`-style channel merge — chained 0.9
  (structurally empty: HOL4 has no chained facts; mechanism kept
  and tested with fixtures, recorded), proximity 0.4 (the 100
  newest pool facts absent from the model — inert while the
  in-session model covers the pool, live in Phase 4 when the
  persistent model lags), learner 0.1 with model-absent facts as
  `unks`; then `add_thmdep` dependency expansion at `n'`.
- **mesh filter**: `mesh_facts` 0.5/0.5 over the steep-weighted
  *final* mepo and mash lists (each leg self-contained: mepo
  includes its special-fact insertion, mash its dependency
  expansion), mepo `unks = []`, mash `unks` = model-absent facts.
- **Induction exclusion** (P3-3): applied inside `rank` for
  `mepo`/`mash`/`mesh` only — each leg over-requests by 51/50,
  drops `induction`-stature facts, cuts to `n`.  `knn` and
  `none` are byte-identical to Phase 2 behavior.
- **`knn`**: delegates to `premise_order`'s existing
  `thmknn_wdep` call unchanged (anchor guarantee).

### 4.4 Wiring: `hhConfig`, `hhSlice`, `hhSchedule`, `holyHammer`

- **`hhConfig`**: `filter` option becomes
  `valid = one_of ["", "knn", "mepo", "mash", "mesh", "none"]`,
  default `""` = per-slice table value (the `format` convention).
  A non-empty value is a schedule-wide override, as today.
  `HOL4_HAMMER_FILTER` unchanged in spelling.
- **`hhSlice`**: `adjust_slice` applies `overridden`-style
  semantics to `filter` (global `""` keeps the table value) —
  the one-line stomp at `hhSlice.sml:76` is the bug this fixes.
  `validate_slice` checks the filter vocabulary (`""` invalid on
  a slice).  New table entries and rotation in §4.7.
- **`hhSchedule`**: `run` takes
  `rankings : (string * string list) list` (filter → ranked
  thmids; replaces the single `premises`); `export_problems`
  re-keys `named_memo` by `(filter, nfacts)` and `problem_key` /
  `same_problem_key` / `distinct_problem_slices` gain the filter
  field; problem dirs become
  `problems/<filter>.<format>.<enc>.<lam>.<nfacts>/`.  A slice
  whose filter has no entry in `rankings` is a construction-time
  error (never a silent empty problem).  Everything else (pool,
  budgets, kill, cache, reconstruction queue) untouched.
- **`holyHammer`**: `main_hh_result` builds the `hhLearn` context
  once per invocation (after `create_thmdata`) and computes one
  ranking per distinct filter in the schedule, each at that
  filter's max nfacts over its slices (`premise_order` becomes
  the `knn`/`none` legs of `hhLearn.rank`).  `hh_pb` (explicit
  premise list) is unchanged.  `main_hh_lemmas` keeps its
  signature and semantics (TacticToe contract, §2).

### 4.5 `hhEval` — selectors, journal v4, F30, derivation

- **Selector grammar**: `selector` gains `Mepo of int`,
  `Mash of int`, `Mesh of int` (spellings `"mepo" ^ n` etc.) for
  one-shot `Prover` cells, and `PerSlice` (spelling
  `"perslice"`), valid only for `Sched` engines: each slice's
  filter governs, and the cell computes one ranking per distinct
  filter at that filter's schedule-max nfacts (the live-path
  rule, §4.4).  `Deps`/`Knn` unchanged.
- **Journal schema v4**: cell entries gain `"fresh" : bool` from
  a pure, exported classifier: a goal is *fresh-symbol* iff its
  statement (after stripping) contains a constant whose `Thy` is
  the goal's own theory.  Parsers accept v1–v4; the Phase 2 gate
  journals (v3) remain readable.  Per-slice filter strings are
  already journalled (§2) — no other schema change.
- **Report**: per-filter condition rows; a seen-vs-fresh subset
  table (proved / reconstructed per filter per subset) — the
  §6 shape evidence; slice-contribution rows now keyed by
  (slice, filter).
- **Pool-restriction fix**: `select_knn`'s linear pool test is
  replaced by a `Redblackset` membership test (same rows, same
  order — premise-equivalence preserved; asserted by a selftest
  comparing against the old implementation on a fixture).
- **Paired anchor derivation** (P3-4): a prover-free mode (the
  Phase 2 TASK13 technique) that, per goal, constructs the
  16-slice anchor schedule on the gate source state, asserts
  premise-list and normalized-argv equality against the recorded
  Phase 2 baseline TSV/journal, and records `hhCache.key_of`
  request equality — zero prover spawns.
- **Smoke** (`run_smoke`): one end-to-end goal per new filter
  (mepo/mash/mesh) through export → prover → parse-back →
  reconstruction; the Phase 2 soundness matrix unchanged.

### 4.6 What plays Isabelle's roles (summary of adaptations)

| Isabelle mechanism | Phase 3 counterpart |
|---|---|
| Chained facts (`using`) | none exist; goal `asl` feeds MePo's goal/chained const tables; the 0.9 mesh channel is structurally empty (kept + fixture-tested) |
| `Assum` scope facts | none (assumptions are not pool facts); bonus never fires |
| Intro/Elim statuses | no claset; bonuses never fire (Elim is dead in Isabelle too) |
| Simp status | ThmSetData "simp" deltas |
| Rec/Non-Rec Def status | DefnBase userdefs + DB class `Def`; NB trains defs with empty deps; no MePo bonus (as Isabelle) |
| Induction status | TypeBase concl match, or name contains "induct" + bool-valued outer binder |
| `nickname_of_thm` | thmid `fooTheory.bar` (existing) |
| MaSh access graph / visibility | pool restriction (`rank`'s `pool`); model = session context |
| Learning from new proofs | Phase 4 (persistence) and Phase 5 (learn-on-success) |

### 4.7 Slice table and rotation (frozen before the gate)

The 16 Phase 2 slices are unchanged (all `filter = "knn"`) and
form the exact gate prefix.  Eight ensemble slices are appended
(new per-prover table entries; consumption order = rotation
order):

| # | prover | format/enc/lam | filter | nfacts |
|---|---|---|---|---|
| 17 | vampire | fof legacy | mesh | 96 |
| 18 | e | fof legacy | mesh | 128 |
| 19 | zipperposition | th1 mono_native_higher_fool keep_lams | mesh | 128 |
| 20 | vampire | tx0 mono_native_fool lifting | mesh | 512 |
| 21 | e | fof legacy | mepo | 512 |
| 22 | vampire | fof legacy | mepo | 1024 |
| 23 | e | tx0- mono_native_fool lifting | mash | 128 |
| 24 | vampire | fof legacy | mash | 256 |

Rotation extension:
`vampire e zipperposition vampire e vampire e vampire`.

Rationale (evidence-cited, not tuning): mesh — expected best
(R3: MeSh ≥ both everywhere) — gets the two strongest FOF anchor
identities plus one HO and one FOOL slice; mepo at large fact
counts (JAR: MePo peaks ~724 facts); mash at moderate counts
(NB peaks ~181).  The identities are frozen before the gate;
parser-failure substitutions follow the Phase 2 rule; Phase 8
tunes.  Interactive `hh` uses the same 24-slice tables (with the
default `filter = ""`, table values apply); machines with fewer
cores get the same schedule under the existing budget formula.

---

## 5. What Phase 3 explicitly does *not* change

No `src/AI/machine_learning` edits (P3-2) — `mlFeature`,
`mlNearestNeighbor`, `mlThmData` byte-identical; the `knn` filter
and all 16 anchor slices premise- and command-equivalent to
Phase 2.  No persistence — the NB model and statures are
in-session, rebuilt per context (Phase 4 adds base tables + user
delta on this interface).  No learning from hammer successes
(Phase 4/5).  No translation, reconstruction, SMT, or UX changes
(Phases 2/5/6/7).  No feature-set changes and no constant
re-tuning (Phase 8; every Isabelle constant is ported verbatim
and recorded in one place).  TacticToe's `main_hh_lemmas`
contract unchanged.  The Z3 legacy TPTP entry remains callable
and schedule-less (parity §5).

---

## 6. Measurement protocol (the Phase 3 exit numbers)

P, A, and F30 used the full frozen corpus (24,721 goals, 253
theories).  The revised S30-v5 conclusion is instead limited to a
sealed deterministic sample as specified below.  All prover runs use
the chainy regime, reconstruction enabled, the 32-core machine,
pinned binaries (absolute path/version/SHA-256 verified per run
header), isolated initially-empty caches per experiment, resumable
journals, and the Phase 1/2 operating envelope
(`MemoryHigh=124G`, 10-minute worker recycling, tmpfs scratch,
durable copy-back).  Recorded in
`.agent-files/reports/PHASE3_SCHEDULE.md` + `PHASE3_EXIT.md`.

| run | conditions | purpose |
|---|---|---|
| P (preflight) | `--sample 500` of F30 and S30-v5 + timing probes | schedule order, one-wave budget, filter-keyed export, per-goal ranking cost (all four filters), NB context-build cost, load/cleanup |
| A (derivation) | full-corpus paired anchor derivation (§4.5), prover-free | proves the 16-slice prefix command- and premise-equivalent to the Phase 2 gate journal on the gate source state; zero spawns |
| F30 (ensemble gate) | `Prover` cells: vampire × {Knn 96, Mepo 96, Mash 96, Mesh 96}, e × {Knn 128, Mepo 128, Mash 128, Mesh 128}, 30 s | P3-5: mesh ≥ each single filter, both counts, both provers; seen/fresh shape table |
| S30-v5 (paired sample gate) | lowest 3,000 SHA-256 goal IDs in the sealed 3,119-goal completed atomic endurance frame; `Sched {24 slices, 24 cores, max_proofs 4, PerSlice}`, 30 s | exact per-goal S30-v5 vs Phase 2 S30-v3 deltas and paired 95% intervals; no statistically credible regression; every loss investigated |
| K (cache witness) | fixed first 128 goals of the sealed sample hash order; empty-cache seed, then fresh fail-if-existing prime and replay roots on the identical real cache | all 3,072 cells cached in each post-reset pass and zero post-reset prover spawns; all three versions explicitly resolved first in every HOL process; exact producing scripts, fresh-root/non-resume proof, journals, and equal canonical pre-prime/post-replay cache manifests retained and bound |

Strictly sequential: P, A, F30, S30-v5 sample fold, K.  The
full-corpus attempt was stopped at an atomic boundary and is not an
exit-number run.  F30 carries the phase's core performance claim;
its results are gate evidence, never slice-table tuning input (the
§4.7 identities are frozen at plan time).

The S30-v5 sample frame consists only of whole atoms completed in the
run's predeclared fixed order.  Selection hashes goal identity only,
before reading or joining outcome/timing fields, so neither a fast
goal nor a partially completed atom can enter preferentially.  The
comparison uses the exact same goal IDs from the accepted Phase 2
S30-v3 journal.  For proved and reconstructed outcomes it records
paired wins/losses/ties, risk difference, and a paired
binary-difference normal 95% interval using sample variance.  A
regression is statistically credible only if the interval lies below
zero.  All individual Phase 2 successes lost by S30-v5 remain in the
sealed investigation evidence.  This design supports inference only
for the completed frame, not the full corpus.

The TASK12 verifier independently recomputes the complete semantic fold from
sealed journals: source/sample linkage, every paired count and interval,
loss-row contents, new-slice/filter aggregates, and K row/schedule/cache
decomposition. For K it also verifies that the prime and replay roots were
absent and non-resumable, all three prover versions were resolved in every
HOL process before the counter resets, both post-reset journals contain the
exact subset with every cell cached, both measured spawn totals are zero, and
the same real cache manifest is byte-identical before and after. The Phase 2
side is hard-bound to the pre-existing accepted
full-journal manifest, TASK10 A certificate, and exact maintained extraction
digest, so a compensated baseline swap fails.  It derives each atom's exact
goal set using the real `hhEval.sample_hash`/`goal_partition` semantics over
the sealed canonical inventory and fixed atom plan, and binds the resulting
set plus the actual deterministic worker row order to its atom certificate;
canonical-inventory order is not imposed on the target database.  Certificates
use output-local partial files and atomic rename.  Full
structured systemd terminal records bind invocation IDs, start/stop times,
numeric resources, the two exact restart/resume events and atomic continuity,
envelope, and last atomic copyback.  Their causes and statuses were not
retained and are unknown; no numeric status is asserted.
Cleanup accepts only canonical direct TASK12-owned children under
`/run/user/<uid>/holyhammer-phase3-task12` and rejects broad targets and
symlink escapes.  Because the original untracked runner bytes were compacted,
the evidence explicitly makes no bit-identity claim and instead seals a
self-contained executable equivalent controller/HOL-worker closure with
the accepted source commit and allowed-diff manifest, hash-checked heap,
binaries, host runtime, configuration, all target theory artifacts, an
exhaustive compiled dependency manifest, a shuffled-order bounded fixture,
and a clean end-to-end reproduction of the sample and final certificate.

Subset definitions (computed from journal v4, identical for all
conditions): *fresh* = the goal's statement mentions a constant
declared in the goal's own theory; *seen* = the complement.
Shape evidence was defined as (a) on the seen subset, mash ≥ mepo
on proved count for each prover, and (b) mepo's proved-count ratio
vs mash is higher on the fresh subset than on the seen subset.  F30
showed (a) for E but not Vampire (`2,726 < 2,834`), while (b) held
for both.  The discrepancy was exhaustively paired and is the
recorded Judgment-Day risk, not a coverage or fold artifact.  The
owner accepts this visible criterion-(a) failure without tuning
because the core full-corpus MeSh gate passes for both provers.

Compute budget (worst case = every failing cell runs to
timeout):

| run | drivers | worst-case wall |
|---|---|---|
| P | sample | ≈ 2 h |
| A | 16 prover-free HOL workers | ≈ hours (Phase 2 precedent) |
| F30 | 32 one-shot workers | 8 × 24,721 × 30 s / 32 ≈ 52 h |
| S30-v5 endurance | 1 schedule cell × 24 cores | stopped after 26+ h at the next atomic certificate; no full-corpus continuation |
| S30-v5 paired fold | 3,000 completed goals | prover-free; minutes |
| K | fixed 128-goal seed + cache replay | bounded; approximately 2 h |

Gate interpretation guard: S30-v5 contains the 16 Phase 2 slices
as exact full-time copies (A proves it), but the revised gate is a
paired sample and cannot establish or imply full-corpus totals.  The
historical S30-v3 13,198 / 11,155 and S30-v2 12,531 / 10,797 values
remain historical full-corpus context, not thresholds applied to the
sample.  The ensemble's core full-corpus test is F30.  S30-v5 reports
the eight new slices' winner and anchor-exclusive contributions only
on the sealed sample as Phase 8 seed data.  Anchor/new attribution is by each
slice's exact full schedule key, never its journal-array or completion
position, and the fold must be invariant to arbitrary per-goal slice-row
permutations.  The reported per-slice and per-filter exclusive counts are
slice-attributed sums: the same anchor-failed goal may contribute to multiple
new slices (including slices from different filters), so these sums are not
counts of distinct goals.

---

## 7. Testing, CI, style

- **Hermetic selftests** (no prover binaries):
  - `hhStature`: delta-fold simp membership on fixture deltas
    (ADD/REMOVE sequences); induction shape test on fixture
    theorems (a TypeBase-style induction concl, a
    "..._induct"-named non-induction fact, a P-quantified
    non-induction lemma); def detection on a `DefnBase`-registered
    fixture.
  - `hhMePo`: pconst extraction goldens (type-instantiation
    lists, skeleton stripping, abs/theory pseudo-consts, set-const
    skipping); `match_ptype` direction table; frequency and
    weight arithmetic against hand-computed values; full-loop
    golden rankings on a fixture fact set (including
    threshold-halving, hopeless purge, perfect facts,
    special-fact insertion at 45, EQ_EXT trigger).
  - `hhLearn`: IDF table; NB scores hand-checked on a small
    fixture (self-prior, positive, absent-feature, negative
    terms); training filters (> 20 deps, def facts, pure-logic
    deps); `mesh_facts` semantics (normalization, unks exclusion,
    0.0 penalty) golden tests; steep/smooth curves; channel merge
    with a partial-model fixture (proximity/unknown channels
    live); mash-leg end-to-end golden; induction exclusion +
    51/50 slack; `knn` leg byte-equality with `thmknn_wdep`.
  - Plumbing: `adjust_slice` overridden semantics; filter
    vocabulary validation (config + slice); golden 24-slice
    schedule + rotation; `problem_key` distinctness for
    filter-only-differing slices; `hhSchedule` routing with
    fixture provers (distinct problem dirs and contents per
    (filter, nfacts); missing-ranking construction error);
    `select_knn` pool-restriction equivalence (old vs new
    implementation on a fixture).
  - `hhEval`: selector round-trip incl. new spellings;
    `PerSlice` validation (Sched-only); journal v4 round-trip +
    v3 back-compat; fresh-classifier unit tests; report subset
    aggregation on fixture journals.
- **Smoke suite** (pinned provers, CI): one live goal per new
  filter through the full pipeline; the Phase 2 soundness matrix
  and cache-repeat assertions unchanged.
- `bin/build -t --seq=tools/sequences/upto-parallel` green after
  every task; `tools/h4pedant` clean; no tabs, no trailing
  whitespace, < 80 columns.

---

## 8. Work breakdown (order = dependency order)

| id | task | size | depends |
|---|---|---|---|
| T1 | `hhStature` (simp/local/def/induction, caches) + tests | S | — |
| T2 | `hhMePo` (pconsts, tables, loop, specials, statures) + tests | M | T1 |
| T3 | `hhLearn` (IDF, NB, curves, mesh_facts, channels, mash leg, dispatch, exclusion, context cache) + tests | M | T1 |
| T4 | Wiring: `hhConfig` vocabulary, `hhSlice` overridden filter + tables/rotation, `hhSchedule` rankings/problem keys, `holyHammer` per-filter rankings + context | M | T2, T3 |
| T5 | `hhEval`: selectors, `PerSlice`, journal v4 + fresh flag, report subsets, pool-restriction fix, derivation mode, smoke | M | T4 |
| T6 | Runs P, A, F30; certifies the stopped S30-v5 endurance prefix, paired sample, and K; `PHASE3_SCHEDULE.md` + `PHASE3_EXIT.md`; README + release notes | M (compute) | T5 |

T2 and T3 are parallelizable after T1.

## 9. Exit criteria (must all hold; = parity plan Phase 3 exit)

1. Filter is a live slice parameter: the 24-slice schedule runs
   end-to-end with per-slice filters validated, journalled,
   problem-keyed, and cache-correct; the global `filter` option
   overrides; `""` defaults to table values.
2. F30 ensemble core gate: mesh ≥ each of knn/mepo/mash on both proved
   and reconstructed counts, for both Vampire/96 and E/128.  The owner
   accepts the fully investigated seen-shape criterion (a) failure for
   Vampire (`2,726 < 2,834`); E passes (`2,548 >= 2,430`), direction
   check (b) passes for both, and the failure remains visible without
   tuning (§6).
3. On the sealed 3,000-goal hash sample, the exact paired S30-v5 versus
   Phase 2 S30-v3 proved and reconstructed intervals show no
   statistically credible regression; every sampled loss is retained
   and investigated. K runs fresh prime and replay journals over the fixed
   128-goal subset, with all 3,072 cells cached and zero post-reset prover
   spawns in both passes after explicit per-process version resolution. Its
   exact producing scripts, fresh-root proof, and equal real-cache manifests
   are retained. The paired derivation
   still shows zero mismatches and zero prover spawns for the 16-anchor
   prefix.  Full-corpus S30-v5 totals were not measured and are not an
   exit criterion or permissible claim.
4. Induction exclusion active in mepo/mash/mesh with the 51/50
   slack (selftested); `knn` and all anchors byte-equivalent to
   Phase 2 (derivation + `knn`-leg equality selftest).
5. No `src/AI/machine_learning` changes (path-restricted diff
   empty); TacticToe `main_hh_lemmas` contract unchanged
   (selftested).
6. Soundness invariant intact: reconstruction-verified
   suggestions only; the smoke soundness matrix passes with the
   new filters in the schedule.
7. `bin/build -t --seq=tools/sequences/upto-parallel` green;
   selftests hermetic; h4pedant clean; reports checked into
   `.agent-files/reports/`.

## 10. Risks

1. **MePo transplant quality** (parity plan risk 3): HOL4's
   stature sources are thinner (no claset, no chained facts) and
   the pconst type-matching loses the TFree distinction; a naive
   port may underperform.  Mitigation: the ensemble means MePo
   only has to add coverage (F30 measures exactly that); all
   constants centralized for Phase 8 re-tuning; the fresh-symbol
   subset isolates where MePo should help.
2. **Context-build cost**: NB training + pconst extraction +
   statures over ~25k facts per session/worker could add seconds
   to `hh` startup and harness workers.  Mitigation: ancestry-
   keyed caching mirroring `create_thmdata`; the preflight
   measures it before any expensive run; per-fact pconst and
   feature work is goal-independent and cached.
3. **Shape may not materialize** (JAR's Judgment-Day caveat:
   MaSh lost to MePo for E and Vampire on goal-level
   benchmarks).  This occurred for Vampire's seen subset and was
   fully investigated.  The owner accepts the visible shape failure
   without tuning because the core MeSh gate passes; Phase 8 retains
   it as evidence rather than rewriting the criterion.
4. **Per-goal multi-filter ranking cost** in `PerSlice` cells
   (up to four rankings per goal).  Mitigation: rankings only for
   filters present in the schedule; MePo per-goal work is table
   folds over cached pconsts (Isabelle runs the same per
   invocation at comparable scale); measured in P.
5. **Compute**: the owner stopped the projected 206-hour S30-v5 run
   after 26+ hours at an atomic checkpoint.  The completed prefix is
   retained as endurance/resume evidence; the revised paired sample
   and fixed 128-goal K witness bound remaining work.  F30 carries the
   full-corpus falsifiable claim.
6. **Sample scope and containment**: the S30-v5 comparison is
   deliberately limited to the fixed completed frame.  Identity-only
   hash selection prevents outcome and within-atom speed selection,
   while paired intervals express sampling uncertainty.  Reports must
   not extrapolate full-corpus totals.  The sampled per-slice table
   feeds Phase 8.
7. **Filter-keyed export growth**: up to 4× problem exports per
   goal in mixed schedules.  Bounded: memoized per
   (filter, nfacts); distinct-problem dedup keeps identical
   premise prefixes shared within a filter; measured in P.

## 11. Minor plan decisions (recorded, not owner-level)

- Filter names `mepo`/`mash`/`mesh` (Isabelle vocabulary; `mash`
  = the P3-1 learner leg); `knn` kept as the distinct anchor
  filter, not aliased.
- Module set `hhStature`/`hhMePo`/`hhLearn` (parent §4 names
  `hhMePo`/`hhLearn`; `hhStature` split out for testability).
- `hhConfig.filter` default changes `"knn"` → `""` (per-slice),
  matching the `format`/`type_enc`/`lam_trans` convention; a set
  value remains a schedule-wide override.
- MePo operates on fact conclusions (stored HOL4 theorems; hyps
  are not exported), and the goal as `asl` + `concl`.
- Pseudo-const names `"%abs"` and `"%thy%" ^ thy` (cannot clash
  with `Thy ^ "$" ^ Name` constant keys or variable names used as
  free-var keys).
- Set-heuristic mapping: skip `bool$IN` and `pred_set$GSPEC`;
  insert `pred_setTheory.SPECIFICATION`, `GSPECIFICATION`,
  `boolTheory.IN_DEF` at index 45 when used; `boolTheory.EQ_EXT`
  on the arity-inconsistency trigger (all only when present in
  the candidate pool).
- HOL4 type variables behave as Isabelle TVars in `match_ptype`
  (no TFree clause); recorded with rationale in §4.2.
- NB training filters: > 20-dep facts self-train only; def facts
  train empty deps; deps mentioning only `min`/`bool` constants
  dropped.  Model query restricted to pool candidates (visibility
  by restriction, no boost constant needed).
- mash leg composition order: mesh(NB, thmknn) → channel merge →
  `add_thmdep` → induction exclusion → cut; mesh filter combines
  the two legs' *final* lists (each self-contained).
- Chained mesh channel (0.9) kept structurally but empty in HOL4;
  proximity channel (0.4) inert while the in-session model covers
  the pool (live in Phase 4); both fixture-tested.
- `hhSchedule.run` interface: `rankings` alist replaces
  `premises`; missing-filter ranking is a construction error.
- Problem dirs `problems/<filter>.<format>.<enc>.<lam>.<nfacts>/`;
  `problem_key` gains the filter field.
- Journal schema v4 = v3 + `"fresh"` flag; v1–v3 parsing kept;
  new selector spellings `mepo<n>`/`mash<n>`/`mesh<n>` +
  `perslice` (Sched-only).
- `select_knn` pool test switched to set membership (order
  preserved; equivalence selftested) — a pure performance fix.
- Statures/model cached per ancestry list + current-theory fact
  count; staleness degrades ranking only, never soundness.
- The 8 ensemble slice identities and rotation extension of §4.7
  are frozen at plan time; only parser-failure substitutions
  (Phase 2 rule) may amend them before the gate.
- No simpLib edits (the anonymous-frag simp coverage gap is
  recorded; a `frag_named_rewrites` accessor is a Phase 8 option).
