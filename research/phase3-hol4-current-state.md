# Phase 3 research: current state of premise selection (branch HEAD)

Audited at holyhammer branch HEAD (post-Phase-2).  All paths relative to
repo root `/home/lukasz/dev/HOL/worktrees/holyhammer`.  Line numbers are
from this checkout.  "Does not exist" statements were verified by grep.

## A. mlFeature (src/AI/machine_learning/mlFeature.sml/.sig)

Types (mlFeature.sml:15-17):
- `fea = int list` (hashed features, sorted, deduped)
- `symfreq = (int,int) dict`, `symweight = (int,real) dict`

Four string-feature families over a term:
- Constants: `constfea_of` (sml:25-29); a constant renders as
  `Name ^ "." ^ Thy ^ ".c"` (`string_of_const`, sml:25-26).
- Variables: `varfea_of` (sml:31-34), `name ^ ".v"`.
- Types: `typefea_of` (sml:47-50) — the zeroed types of every const and
  var occurrence; `zeroed_type` (sml:36-45) maps type vars to `"T"` and
  renders ops as `Tyop.Thy.t` with args.
- Subterms: `subfea_of` (sml:77-83) — the goal is split into "atoms" by
  stripping the boolean skeleton (`atoms_of`, sml:56-64: bool-eq, conj,
  disj, imp, neg, forall, exists), then ALL subterms of each atom are
  rendered by `zeroed_term` (sml:66-75): every variable becomes `"A"`,
  abstractions become `(Abs body)`, constants keep `Name.Thy.c`.

Assembly (`sfea_of_term`, sml:89-92): with flag `b=true` and
`term_size tm <= 2000` the features are
`subfea_of @ constfea_of @ varfea_of @ typefea_of`; with `b=false` or a
term larger than 2000 it degrades to constants only.  This is the only
size constant in the module.

Goal features (`sfea_of_goal`, sml:94-101): conclusion features are
suffixed `".w"`, assumption features `".h"`, then string-deduped.  So
assumptions DO reach the feature vector, tagged separately.

Hashing: `fea_of_term`/`fea_of_goal` (sml:107-114) hash each string via
`aiLib.hash_string` = `hash_string_mod hash_modulo`, a mod-263
rolling hash (src/AI/aiLib.sml:34-51); `hash_modulo` = 792606555396977
on 64-bit.  Per-goal feature caches with explicit cleaners
(`fea_of_goal_cached`, sml:116-132), separate caches for subterm (b=true)
and const-only (b=false) features.

TF-IDF (sml:135-169): weight of a symbol occurring in `freq` of `n`
theorems is `(ln n - ln freq)^6` — the comment at sml:136-137 says the
6th power "comes from the nearest neighbor distance".
Three entry points:
- `learn_tfidf : ('a * fea) list -> symweight` (sml:150)
- `learn_tfidf_symfreq n symres symfreq` (sml:152-160) — weights only
  the listed symbols; missing symbols get freq 0 (weight `(ln n)^6`).
- `learn_tfidf_symfreq_nofilter n symfreq` (sml:162-169) — weights every
  symbol in the freq table; used by `create_thmdata`.

## B. mlNearestNeighbor (src/AI/machine_learning/mlNearestNeighbor.sml)

Distance (`knn_dist`, sml:25-32): for goal features `feao` and theorem
features `feap`, the score is the SUM of tf-idf weights of features in
the intersection (`inter_increasing`; both must be sorted int lists).
Bigger = closer.  There is no normalisation by feature-vector length —
this is the unnormalised "sum of weights of shared features" scoring;
the kernel shape is entirely in the `^6` of the tf-idf weight (A above).
`knn_dist` raises `ERR "knn_dist"` on a feature missing from its
weight table, but `knn_sortu` (sml:38-45) prefilters: it builds a
goal-local `feaosymweight` containing only goal features present in the
global symweight (`List.mapPartial`, sml:40-41), so unknown goal
features are silently dropped and theorem-only features never matter.

Selection: `best_n_rmaxu cmp n` (aiLib.sml:480-494) — max-heap top-n,
deduplicated by `cmp`.  Predictors: `termknn` (sml:51-52), `thmknn`
(sml:58-59, key `String.compare` on thmid), `tacknn`, `callknn`.

Dependency expansion (`add_thmdep`, sml:65-72): each predicted thmid is
followed by `validdep_of_thmid` (its still-fetchable named
dependencies), the concatenation is order-preserving-deduped, then cut
to `n` with `first_n`.  `thmknn_wdep` (sml:74-75) = `thmknn` then
`add_thmdep n`.  Note: expansion happens once at the requested `n`; the
deps of a low-ranked prediction can displace nothing (list is truncated
after dedup, preserving "prediction, its deps, next prediction, ..."
order).

Interfaces (mlNearestNeighbor.sig:20-26): all take
`symweight * 'a afea` where `'a afea = ('a * fea) list`.  Timing refs
`inter_time`/`dfind_time`/`sum_time` (sig:15-17).

There is NO MePo, no relevance-filter, no ensemble/mesh combiner
anywhere under src/AI/machine_learning — kNN is the only premise
ranker in the tree (verified: no "mepo"/"mesh" identifiers exist
outside hhConfig's rejected-value error paths, which have none either).

## C. mlThmData (src/AI/machine_learning/mlThmData.sml)

`type thmdata = (int,real) dict * (thmid * fea) list` (sml:16;
sig:7) — symweight plus the theorem feature list.  `thmid = string` of
the form `thy ^ "Theory." ^ name` (sml:112) or
`"namespace_tag" ^ "Theory." ^ name` for session-namespace values
(`namespace_tag`, sml:24).  There is NO other metadata: no stature, no
class, no home-theory field beyond the thmid prefix.
`empty_thmdata` (sml:17).

Creation (`create_thmdata`, sml:149-166):
1. `thy = current_theory ()`, `thyl = ancestry thy`.
2. Ancestry accumulator cached in `create_thmdata_cache` keyed by the
   ancestry theory-name LIST (sml:140, 154-156; cleaner at 142-143).
   The accumulator (`thmfea_from_thyl`, sml:130-131) folds
   `add_thmfea` (sml:109-125) over `DB.thms thy` for each ancestor:
   skips duplicate goals (a `goal_compare` dict) and out-of-date thms,
   computes `fea_of_goal_cached true (dest_thm thm)`, counts symbol
   freqs.  So the expensive full-ancestry feature pass runs once per
   session (per distinct ancestry) and is amortised by the per-goal
   feature cache in mlFeature.
3. EVERY call then re-adds the current theory's theorems
   (`add_cthy_time`, sml:158) and the Poly/ML global-namespace
   theorems (`add_namespacethm` → `unsafe_namespace_thms`, sml:133-136,
   30-38 — enumerates `PolyML.globalNameSpace`, compiles strings via
   smlExecute), then recomputes tf-idf over the whole symfreq
   (`learn_tfidf_symfreq_nofilter`, sml:164-165), and prints
   `"Loading N theorems"` (sml:163).  Timing refs: `create_thmdata_time`
   (declared sml:138 but not currently wrapped around anything),
   `add_cthy_time`, `add_namespace_time`, `thmdata_tfidf_time`
   (sml:145-147).

Dependencies:
- `depnumber_of_thm` (sml:68-70) via kernel `Dep`/`Tag`.
- `thmid_of_depid` (sml:80-88): resolves a depid `(thy,n)` to a NAMED,
  still-fetchable, up-to-date theorem, else NONE — anonymous deps
  resolve to NONE.
- `intactdep_of_thm` (sml:90-96): `(all deps named, thmid list)`; the
  bool is hhEval's Bushy "BrokenDeps" gate.
- `validdep_of_thmid` (sml:98-103): named deps of a thmid; `[]` for
  namespace thms.

Name→thm: `thm_of_name`/`thml_of_namel` (sml:174-184) — DB.fetch for
theory thms, string compilation for namespace thms.
`dbfetch_of_thmid` (sml:52-58) renders a thmid back to SML text
(`DB.fetch` for the current theory, bare name for namespace).
NOTE: `nickname_of_thm`, mentioned in src/holyhammer/CLAUDE.md
("Boundaries"), does NOT exist in this tree — fact identity is the
`fooTheory.bar` thmid above (doc drift to be aware of).

## D. src/holyhammer pipeline (post-Phase-2)

### D1. Where premise selection happens on the live path

`holyHammer.sml`:
- `hh` tactic → `hh_goal` (183-190): checks bool goal, then
  `val thmdata = hidef create_thmdata ()` (187) — thmdata is built per
  `hh` invocation (amortised by the caches in C) — then `main_hh`.
- `main_hh_result` (161-172): builds options from
  `hhConfig.snapshot ()` restricted to available provers, builds the
  schedule with `hhSlice.mk_schedule options` (167), and computes
  `premises = premise_order options thmdata (max_schedule_facts
  schedule) goal` (168-169) where `max_schedule_facts` (143-144) is the
  MAX `nfacts` over the whole schedule.
- `premise_order` (146-148):
  ```
  if #filter options = "none" then map #1 (#2 thmdata)
  else thmknn_wdep thmdata n (fea_of_goal true goal)
  ```
  So: selection runs ONCE PER GOAL, a single kNN call at the largest
  slice's fact count; each slice consumes a prefix.  With
  filter="none" the raw thmdata order is used (which is reverse
  accumulation order — namespace first, then current theory, then
  ancestry — NOT a relevance order).
- `run_schedule` (152-162) → `hhSchedule.run`, which re-derives the
  same schedule internally (hhSchedule.sml:169).
- `hh_pb` (178-180) skips selection entirely: caller-supplied premise
  list.  Its first arg and `main_hh`'s string arg are ignored (`_`).

Slice truncation point: `hhSchedule.export_problems`
(hhSchedule.sml:91-133):
- `conjecture = list_mk_imp goal` (94) — assumptions become
  implication antecedents of one conjecture formula, never separate
  ATP facts.
- `named_for nfacts` (97-146): count = slice `nfacts`, except with
  `#filter options = "none"` it becomes `length premises` capped by
  `max_facts` (98-104); then `first_n count premises` (111) and
  `thml_of_namel` (112), memoised BY COUNT ONLY (`named_memo`,
  95, 105-113).  This is the exact spot where a per-slice filter must
  change the memo key from `nfacts` to (filter, nfacts) and where a
  second ranking would be consumed.
- Problems are deduplicated by `problem_key`/`same_problem_key`
  (hhSchedule.sml:58-66, 68-71): prover, format, type_enc, lam_trans,
  nfacts — the `filter` field is NOT part of the problem key or the
  problem directory name.  Two slices differing only in filter would
  currently share one problem file.  Phase 3 must extend
  `problem_key`/`same_problem_key` (and `distinct_problem_slices`,
  73-81) or per-slice filters will silently collapse.

`hhSchedule.run` (hhSchedule.sml:166-512) takes a single
`premises : string list` for the whole schedule (sig:26-28); workers
never re-rank.  So "selection per slice" has no plumbing today: the
natural plug-in is (a) compute one ranking per distinct filter in the
caller (holyHammer.main_hh_result / hhEval.schedule_cell_entry),
(b) pass a map or make `export_problems` filter-aware.

### D2. The slice record and schedule construction

`hhProver.slice` (hhProver.sig:14-17):
```
{prover : string, format : string, type_enc : string,
 lam_trans : string, nfacts : int, filter : string,
 extra_opts : string list, slice_size : int}
```
YES — `filter` already exists on the slice.  `same_slice` compares all
eight fields including filter (hhProver.sml:342-348).  All built-in
slice tables set `filter = "knn"` via `mk_slice` (hhProver.sml:350-353).

Slice tables (hhProver.sml:399-455): e has 5 slices (fof/128, fof/512,
tx0-/mono_native_fool/lifting/128, th0/mono_native_higher/keep_lams/512,
tx0-/combs_and_lifting/1024); vampire 7 (fof 96/512/32/1024,
tx0/lifting/96, th0/keep_lams/512, tx0/combs/512); zipperposition 4
(fof 128/512, th1/keep_lams/128, fof/32); z3 is legacy with an empty
table.  Every slice has `slice_size = 1`.

`hhSlice.mk_schedule` (hhSlice.sml:81-118): the frozen 16-name
`rotation` (hhSlice.sml:11-15; first 8 = Phase 1 gate anchors, last 8 =
Phase 2 table order), `schedule_of_provers` filters the rotation to the
requested provers and round-robins beyond it (29-38); `walk/consume`
pops each named prover's next table slice, `adjust_slice` (69-77)
applies global option overrides — format/type_enc/lam_trans via
`overridden` (empty string means keep), `nfacts` capped by `max_facts`,
and crucially `filter = #filter options` UNCONDITIONALLY (76): the
global option stomps the table's per-slice value, so per-slice filters
require changing this line (e.g. to `overridden`-style semantics).
`validate_slice` (46-67) checks format/type-enc/lam-trans coherence;
duplicates are dropped via `same_slice` (108-114).
`slice_budget` (120-131):
`slice_size * timeout / ceil(schedule_len / cores)` (uses actual
schedule length, deliberately unlike Sledgehammer — comment 125-126).

Options (`hhConfig.hh_options`, hhConfig.sig:74-93) already carry
`filter : string`; the option spec (hhConfig.sml:279-281) is
```
{name = "filter", default = fn () => "knn",
 expected = "knn or none", doc = "premise filter",
 valid = one_of ["knn", "none"]}
```
Phase 3 must widen this validator.  Option sources in precedence order
(hhConfig.sml:342-355): `hh_set` runtime > config file > environment >
default; env var name = `"HOL4_HAMMER_" ^ upper(key, "."→"_")`
(hhConfig.sml:338-341), so `HOL4_HAMMER_FILTER`.

### D3. hhEval

Types (hhEval.sig:3-27): `regime = Bushy | Chainy`,
`selector = Deps | Knn of int`, `engine = Prover name | Sched {...}`,
`condition = {cond_id, regime, selector, engine, timeout, reconstruct}`.
The premise-selection method IS recorded: every `journal_entry` carries
`selector` (serialised `"deps"` / `"knn" ^ n`, hhEval.sml:81-90) and
each schedule slice is journalled in full via `json_slice`
(hhEval.sml:345-355) INCLUDING its `filter` string, ditto `winner` and
`parse_slice` (409-417).  So a per-slice filter is already round-tripped
by the journal with no schema change; the top-level `selector` string
would need a new spelling for an ensemble (e.g. `mepo`/`mesh` fail
`selector_of_string`, hhEval.sml:85-90).

Journal: JSONL, one object per cell, append-only with torn-line
tolerance (`read_journal`, sml:525-539); `journal_path expdir thy` =
`<expdir>/journal/<thy>.jsonl` (336-337); run header `run.json` with
`schema: 3`, prover identities incl. sha256, corpus dep-stamps
(`Theory.hash`), conditions, sample (sml:640-676).  Resume: a cell is
complete unless szs is retryable `Error`/`RunFailure` (544-548);
`journal_complete` per theory.  Reports: `report expdir` writes
`report.md` + `summary.json` from latest cells (1210-1218).

Regimes (sml:1547-1596 `eval_loaded_theory`):
- Bushy: premise pool = the theorem's own intact named deps; broken
  deps → `BrokenDeps` cell (1581-1583).
- Chainy: pool = all named theorems of strictly earlier theories plus
  earlier-in-theory theorems (`chainy_pools`, 1306-1323, using
  `hhExportLib.sorted_ancestry`/`older_than`/`thmidl_in_thy` —
  hhExportLib.sig:75,94,103-104).

Selection per cell (`selected_premises_at`, sml:1340-1352):
- `Deps`: the dep list (chainy-filtered to the pool).
- `Knn count`: `select_knn` (1330-1338) — calls
  `mlThmData.create_thmdata ()` PER CELL (amortised by its caches),
  restricts the feature list to the pool with a linear `List.exists`
  per feature row (O(|features| x |pool|) — a known cost hotspot for
  chainy), then `thmknn_wdep`.
- Schedule cells override the count with the schedule's max nfacts
  (`SOME maximum`, sml:1414, comment 1411-1413: "share one
  longest-first ranking and consume prefixes").
- Prover cells export a single FOF problem with ALL selected premises
  (`prover_cell_entry`, 1475-1493) — nfacts is the selector's count.

Schedule cells (`schedule_cell_entry`, 1405-1473): builds
`hh_options` from the condition + snapshot (`schedule_options`,
1379-1394; note `filter = #filter snapshot` — the eval harness's slice
filter field currently reflects the ambient config, while actual
selection is governed by the CONDITION's selector; these are parallel
mechanisms), runs `hhSchedule.run`, journals every slice with szs,
time, cached flag, stop reason, winner.

Driver (`run_eval`, 1691-1749): per-theory worker scripts written into
the theory's SOURCE directory (`write_evalscript`, 1646-1668;
`.hheval_<exp>_<thy>.sml`), executed via
`smlParallel.parapp_queue` / `smlExecScripts.exec_script`, largest
theories first; workers get conditions/sample via
`set_worker_settings` text (1228-1233).  Corpus = `stdlib_theories`
from `sigobj/SRCFILES` plus `*Theory.dat` scan (231-263).

Env/config knobs (all via hhConfig, not HOLBENCHFAMILY-style):
- `eval.dir` → `HOL4_HAMMER_EVAL_DIR` (sml:330-334; default
  `$HOLDIR/src/holyhammer/eval`).
- `eval.sample` → `HOL4_HAMMER_EVAL_SAMPLE` (1670-1675); deterministic
  per-goal hash sampling (`sample_goal`, 669-682).
- `HOLDIR` required (266-269).
- Test gates (selftest): `HHCONFIG_TEST_ROOT` (hermetic root,
  hhConfig.sml:59), `HHEVAL_INTEGRATION_TEST` (selftest.sml:2968-3007).

Smoke (`run_smoke`, 1940-2029 + fixtures 1756-1938): 12 prover goals +
1 sched goal (`smoke_goals`, 1756-1768), per-encoding format smoke
(`phase2_smoke_slices`, 1801-1804), cache-repeat check (spawn_count =
0), and a pigeonhole soundness matrix over all Phase 2 encodings
(1838-1930) that includes `holyHammer.main_hh_lemmas` on
`empty_thmdata` expecting NONE.

### D4. Schedule x selection interaction summary

Selection is once per goal (live path: `premise_order` at max nfacts;
eval path: `selected_premises_at ... (SOME maximum)`); slices differ
only by prefix length via `named_for`.  Plug-in points for a per-slice
`filter`:
1. `hhSlice.adjust_slice` (hhSlice.sml:76) — stop stomping the table's
   filter; validate slice filter values.
2. `hhConfig` option spec (hhConfig.sml:279-281) — accept new values
   (global override / default).
3. Ranking production: `holyHammer.premise_order`+`main_hh_result`
   (holyHammer.sml:146-172) and `hhEval.select_knn`/
   `selected_premises_at` (hhEval.sml:1330-1352) must yield one
   ordering per distinct filter.
4. Ranking consumption: `hhSchedule.run`'s `premises : string list`
   parameter (hhSchedule.sig:26-28) and `export_problems.named_for`
   (hhSchedule.sml:97-146) — needs filter-keyed premise lists.
5. Problem identity: `problem_key`/`same_problem_key`
   (hhSchedule.sml:58-71) must include the filter or distinct-filter
   slices share files.  (`hhCache` keys on prover+version+argv+problem
   content, so it is filter-safe once problems differ.)

### D5. create_thmdata cost and harness handling

- Live `hh`: once per tactic call (holyHammer.sml:187), under `hidef`.
  First call in a session pays the full-ancestry feature extraction;
  the ancestry accumulator is then cached (mlThmData.sml:154-156), but
  current-theory + namespace + full tf-idf recomputation happen on
  every call (sml:158-165).  No numbers are recorded in-tree; the
  timing refs exist for measurement (sml:145-147).
- hhEval: `select_knn` calls it once per Knn CELL (hhEval.sml:1332);
  workers are fresh processes per theory, so each worker pays the
  ancestry pass once (for its theory's ancestry) on its first Knn
  cell.  Deps cells never call it.  The selftest never calls it with a
  real corpus (soundness smoke uses `empty_thmdata`).
- TacticToe builds thmdata once per invocation and hands it to
  holyhammer (see F).

## E. Stature sources for a MePo port

### E1. Simp-rule membership (srw_ss)

- `BasicProvers.srw_ss : unit -> simpset`
  (src/basicProof/BasicProvers.sig:21; impl BasicProvers.sml:1253-1255).
- `simpLib.ssfrags_of : simpset -> ssfrag list` (simpLib.sig:131) and
  `frag_rewrites : ssfrag -> thm list` (sig:78) enumerate rewrites but
  DROP NAMES: `frag_rewrites ssf = map #2 (#rewrs (D ssf))`
  (simpLib.sml:188), although the internal field is
  `rewrs : (thname option * thm) list` with
  `thname = KernelSig.kernelname` (simpLib.sml:94-103; sig:45,68).
  There is NO exported getter for the named rewrite list of a frag
  (verified: sig exports only `frag_rewrites`, `frag_name`,
  `ssf_upd_rewrs`).  Workaround without touching simpLib:
  `ssf_upd_rewrs` (sig:75-77) takes
  `(thname option * thm) list -> (thname option * thm) list`, so an
  identity function with a side effect can OBSERVE the named list.
  Adding a proper `frag_named_rewrites` accessor would be a one-line
  simpLib change if preferred.
- Cleaner primary source: the "simp" ThmSetData set.
  `BasicProvers` registers its srw state via
  `ThmSetData.export_with_ancestry {... settype = "simp"}`
  (BasicProvers.sml:1208-1217), which records every
  `export_rewrites` / `[simp]` attribute delta as
  `ADD (kernelname, thm)` or `REMOVE name`
  (ThmSetData.sig:8 `datatype setdelta = ADD of thname * thm |
  REMOVE of string`).  Enumeration APIs (ThmSetData.sig:19-21):
  `current_data {settype="simp"}` (all visible deltas),
  `theory_data {settype,thy}`, `all_data`.  A membership test is:
  fold the deltas, apply REMOVEs, map kernelname {Thy,Name} to the
  mlThmData thmid `Thy ^ "Theory." ^ Name`.
  Caveats: (a) fragments added by `augment_srw_ss` (BasicProvers.sml:
  1233-1239) and typebase-derived simpls (`update_fn`/
  `TypeBase.register_update_fn`, 1247-1251) are NOT in the "simp" set
  data — they are anonymous or frag-level; (b) `export_rewrites` itself
  (1324-1329) goes through `ThmSetData.mk_add`, so it IS covered;
  (c) `diminish_srw_ss`/`temp_delsimps` removals may live only in the
  simpset state.  For MePo-style "is a simp rule" boosting, the "simp"
  set deltas are the accurate named source.
- `simpLib.ssfrag_names_of` (sig:142) gives frag names only (theory
  names for exported frags) — not theorem-level.

### E2. Definitions, TypeBase

- `DefnBaseCore` (src/1/DefnBaseCore.sig):
  `type defn_presentation = {const : term, thmname : kname,
  thm : defn_thm}` (line 18);
  `lookup_userdef : term -> defn_presentation option` (23),
  `current_userdefs : unit -> defn_presentation list` (24),
  `thy_userdefs : {thyname:string} -> defn_presentation list` (25) —
  named enumeration of registered (Define-style) definitions, keyed by
  constant.  Induction: `lookup_indn : term -> (thm * kname list)
  option` (28).  `constants_of_defn`/`defn_eqns` (src/1/
  DefnBaseCore.sig:71-72) map a defn thm to its constants.
- Primitive-definition class: `DB` records a class per stored theorem:
  `datatype class = Thm | Axm | Def`
  (src/portableML/rawtheory/RawTheory_dtype.sml:4), carried in
  `thminfo = {private, loc, class}` (src/postkernel/DB.sig:16) and in
  `DB.thy : string -> data list` rows
  (`data = ((thy,name), (thm, thminfo))`, DB_dtype.sml:50-56).
  Convenience splits: `DB.definitions/theorems/axioms : string ->
  (string * thm) list` (DB.sig:28-30).  NOTE `Def` here means
  primitive kernel definition (new_definition etc.), which differs
  from DefnBase "user" definitions (Define with termination); a MePo
  "is definition of const c" test should consult both.
- TypeBase: `TypeBase.elts : unit -> tyinfo list`
  (src/1/TypeBase.sig:22) enumerates all tyinfos;
  per-type accessors `induction_of`, `case_def_of`, `nchotomy_of`,
  `distinct_of`, `one_one_of`, `accessors_of`, ... (sig:25-41).
  tyinfos store thms, not theorem NAMES — matching them to thmids
  requires concl comparison against DB (the `dbfetch_of_depid` pattern,
  mlThmData.sml:190-206, already does goal-keyed reverse lookup).

### E3. Home theory, current theory, assumptions

- A fact's home theory is the thmid prefix (`split_string "Theory."`),
  or `Dep.depid_of` via `mlThmData.depid_of_thm` (sml:76-78).
- `Theory.current_theory : unit -> string`
  (src/postkernel/Theory.sig:41); `Theory.ancestry` (sig:45);
  `Theory.current_definitions : unit -> (string * thm) list` (sig:50).
  "Is local" test used in-tree: `a = current_theory ()`
  (mlThmData.sml:53-55).
- Goal assumptions: the `hh` tactic receives the full `goal =
  (asl, w)`; `main_hh`/`main_hh_lemmas` take a goal (holyHammer.sig:
  15-16).  They influence selection only through the `".h"`-tagged
  features (mlFeature.sml:94-101) and reach the ATP only inside the
  conjecture `list_mk_imp goal` (hhSchedule.sml:94).  There is no
  Isabelle-style "chained facts"/Assum stature channel.

## F. TacticToe surface (post-Phase-1)

src/tactictoe/src/tacticToe.sml:84-100 and .sig:9-16:
- `hh_use : bool ref` (default false), `hh_time : int ref` (30),
  `hh_lemmas : (string -> mlThmData.thmdata -> goal ->
  string list option) option ref`, `atp_dir : string ref` +
  `atp_dir_of` (defaults to `<tactictoe_dir>/provers`, sml:87-89 —
  vestigial: the value is passed but ignored, see below).
- `import_hh ()` (sml:93-100): if metis is available, runtime-loads
  holyHammer via `quse_string` and installs
  `holyHammer.main_hh_lemmas` into `hh_lemmas`, after
  `holyHammer.set_timeout (!hh_time)`.
- In `build_searchobj` (sml:142-149): `hho = if !hh_use then
  import_hh () else NONE`; `predhh g = (valOf hho) (atp_dir_of ())
  thmdata g`, memoised per goal in `hh_cache`.  The string argument is
  ignored by `main_hh_lemmas` (holyHammer.sml:197: `fun main_hh_lemmas
  _ thmdata goal`).  `tttEval.sml:52-54` similarly installs
  `holyHammer.main_hh` for evaluation.
- So Phase 3 keeps the contract:
  `main_hh_lemmas : string -> thmdata -> goal -> string list option`
  (holyHammer.sig:16) returning the winning suggestion's lemma list
  (`SOME (#lemmas ...)`, holyHammer.sml:197-199) or NONE on failure.

## G. Selftest and test-data conventions

- src/holyhammer/selftest.sml (3025 lines): uses `testutils`
  (`tprint` + `OK`/`die`); local helper `expect message truth`
  (selftest.sml:53-54).  Tests are top-level `fun test_X ()` sections
  invoked by `val _ = test_X ()` at the section's end/bottom
  (e.g. selftest.sml:2434-2441); no per-test flag (src/holyhammer/
  CLAUDE.md "Build & test").
- Hermeticity: sections gate on env vars —
  `HHCONFIG_TEST_ROOT` makes hhConfig use a fixture home/holdir
  (hhConfig.sml:58-72) and switches many sections into hermetic mode
  or self-skip (e.g. selftest.sml:2400-2405); real-prover sections
  self-skip with an `OK` when `hhProver.probe` finds no binary
  (2405-2411); `HHEVAL_INTEGRATION_TEST` + `HOL4_HAMMER_EVAL_DIR`
  gate the run_eval integration test (2965-3007).
- Fixture provers: shell-script runners in test-data
  (`runner-print-e.sh`, `runner-forking-sleeper.sh`) wrapped in
  synthetic `prover_config`s (`printer_config`/`sleeper_config`,
  selftest.sml:2452-2470) with `fixture_slice` records
  (2448-2450, note `filter = "none"`), plus `fixture_options`
  (2472-2480).  Recorded prover stdout lives flat in `test-data/` with
  names `<prover>-<version>-<encoding>[-<lamtrans>].out`,
  `<prover>-<szs>.out`, `<prover>-version.out`, and
  `schedule-*.out`; golden TPTP problems in `test-data/problems/*.p`;
  journal fixtures `test-data/hheval-journal-v2.jsonl` and
  `test-data/hheval-report/journal/*.jsonl` (README documents capture
  provenance and dates; parser tests replay recordings instead of
  invoking binaries — test-data/README, src/holyhammer/CLAUDE.md).
- Registration in the build: Holmakefile builds `selftest.exe` and,
  under `HOLSELFTESTLEVEL`, runs it with a throwaway
  `HOL4_HAMMER_DIR` tempdir (Holmakefile:44-52).
- Precedent for Phase 3 tests: hermetic golden-file tests for new
  ranking code (record inputs/expected orders as fixtures), config
  validation tests via `option_error` (selftest.sml:60-66), and
  fixture-prover schedule tests for per-slice filter routing
  (extend `fixture_slice`'s filter field, assert per-slice problem
  contents/paths via `hhSchedule.problem_path`).

## Key gaps Phase 3 must fill (verified absent)

1. No MePo, no mesh/ensemble combiner, no relevance filter other than
   kNN anywhere in the tree.
2. `hhConfig` filter option accepts only `"knn"`/`"none"`
   (hhConfig.sml:281).
3. `hhSlice.adjust_slice` overwrites every slice's `filter` with the
   global option (hhSlice.sml:76) — per-slice values cannot survive.
4. `hhSchedule` has single-ranking plumbing (`premises : string list`)
   and a filter-blind `problem_key` (hhSchedule.sml:58-66).
5. `hhEval.selector` has no ensemble spelling (`selector_of_string`,
   hhEval.sml:85-90) and eval selection ignores the slice filter
   field entirely (condition selector governs).
6. `mlThmData.thmdata` carries no stature metadata; simp/def/induct
   statures must be derived at selection time from the sources in E
   (ThmSetData "simp" deltas, DefnBaseCore userdefs, DB class,
   TypeBase) — all of which exist and are enumerable with names,
   except frag-level named rewrites which need the `ssf_upd_rewrs`
   observation trick or a small simpLib accessor.
