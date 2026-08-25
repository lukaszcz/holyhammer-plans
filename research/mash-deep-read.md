# MaSh/MeSh deep read (pinned Isabelle sources)

Sources (all paths relative to `.agent-files/sources/`):

- `M`  = `sledgehammer_mash.ML` (1636 lines, read in full)
- `S`  = `sledgehammer.ML`
- `P`  = `sledgehammer_prover.ML`
- `PM` = `sledgehammer_prover_minimize.ML`
- `F`  = `sledgehammer_fact.ML`
- `U`  = `sledgehammer_util.ML`
- `G`  = `atp_problem_generate.ML`

Every claim below is cited `file:line`.  Constants marked `FUDGE` in
the source are quoted verbatim.  "Fact index" means the integer a fact
name maps to in the fact xtab; likewise for features.

---

## 0. Shared machinery used by both learners

### 0.1 Model vectors

The trained model is three parallel vectors plus frequency tables
(`ffds`, `freqs`, M:598-599):

```
type ffds = string vector * int list vector * int list vector
type freqs = int vector * int Inttab.table vector * int vector
```

- `ffds = (fact_names, featss, depss)`: per fact index, its name, its
  feature indices, its dependency fact-indices (M:598, filled at
  M:619-630).
- `freqs = (tfreq, sfreq, dffreq)`:
  - `tfreq[i]`  : int, "times fact i was (self-)used" (see NB below)
  - `sfreq[i]`  : `int Inttab.table`, feature index -> count of
    co-occurrences of that feature with uses of fact i
  - `dffreq[f]` : int, number of facts whose feature set contains f
    (document frequency; M:308-338).

### 0.2 `select_fact_idxs` — visibility boost

M:294-298:

```
fun select_fact_idxs (big_number : real) recommends =
  List.app (fn at =>
    let val (j, ov) = Array.sub (recommends, at) in
      Array.update (recommends, at, (j, big_number + ov))
    end)
```

Called with the list of fact indices *present in the current proof
context* (`fact_idxs`, computed at M:1200 as
`map_filter (Symtab.lookup fact_tab o nickname_of_thm o snd) facts`).
Adds `big_number` (NB: `100000.0`, M:378; kNN: `1000000000.0`, M:454)
to the score of every visible fact, so visible facts always outrank
learned-but-not-visible facts (e.g. anonymous proof nodes).

### 0.3 Rank-decay weight curves

M:195-199:

```
fun smooth_weight_of_fact rank =
  Math.pow (1.3, 15.5 - 0.2 * Real.fromInt rank) + 15.0 (* FUDGE *)
fun steep_weight_of_fact rank =
  Math.pow (0.62, log2 (Real.fromInt (rank + 1))) (* FUDGE *)
fun weight_facts_smoothly facts = map_index (swap o apfst smooth_weight_of_fact) facts
fun weight_facts_steeply facts = map_index (swap o apfst steep_weight_of_fact) facts
```

`log2 n = Math.log10 n / log10_2` (U:35).  Ranks are 0-based
(`map_index`).  So steep weight of rank r is `0.62^log2(r+1)`
(= 1.0 at rank 0), smooth weight is `1.3^(15.5-0.2r) + 15`.

### 0.4 Partial sort

`sort_array_suffix cmp needed a` (M:201-268) is a ternary-heap
partial heapsort that guarantees only the *last* `needed` array slots
are sorted (ascending by `cmp`); used everywhere to grab top-N by
score without a full sort.  `rev_sort_list_prefix cmp needed xs`
(M:270-274) wraps it and reverses, giving a list whose first `needed`
elements are the greatest.

---

## 1. The k-NN algorithm (`MaSh.k_nearest_neighbors`, M:383-457)

```
val initial_k = 0                                              (M:383)
```

Signature (M:385):
`k_nearest_neighbors dffreq num_facts num_feats depss featss
  max_suggs fact_idxs goal_feats`.

### 1.1 Feature weighting: pure IDF, degree-6 kernel

M:389-390:

```
val ln_afreq = Math.ln (Real.fromInt num_facts)
fun tfidf feat = ln_afreq - Math.ln (Real.fromInt (Vector.sub (dffreq, feat)))
```

i.e. `idf(f) = ln(num_facts / dffreq[f])`.  Despite the name there is
no TF component.  Per goal feature `(s, sw0)` (sw0 = the query-side
feature weight from §3.4):

M:398-409:

```
fun do_feat (s, sw0) =
  let
    val sw = sw0 * tfidf s
    val w6 = Math.pow (sw, 6.0 (* FUDGE *))
    fun inc_overlap j = ... (j, w6 + ov) ...
  in
    List.app inc_overlap (Array.sub (feat_facts, s))
  end
```

`feat_facts` is an inverted index feature -> facts built from `featss`
(M:394-396).  So the similarity of fact j to the goal is

```
overlaps_sqr[j] = sum over shared features s of (sw0_s * idf(s))^6
```

The power-6 kernel is the whole "distance" function; there is no
normalisation by fact size.  `overlaps_sqr` is then partial-sorted
ascending so the nearest neighbours are at the array's end
(M:412, sorted with `needed = num_facts`, i.e. fully).

### 1.2 Neighbour loop with age and dependency propagation

State: `no_recommends` (count of facts given a score), `recommends`
(score array), `age` starting at `500000000.0` (M:413-415).

M:417-423:

```
fun inc_recommend v j =
  let val (_, ov) = Array.sub (recommends, j) in
    if ov <= 0.0 then
      (no_recommends := !no_recommends + 1;
       Array.update (recommends, j, (j, !age + ov)))
    else
      Array.update (recommends, j, (j, v + ov))
  end
```

Subtle and load-bearing: the *first* time a fact is recommended its
score is set to the current `age` (the passed `v` is ignored; `ov` is
0.0).  Later recommendations add `v`.  Since `age` starts at 5e8 and
drops by 10000.0 per neighbour (M:446), the primary sort key is "how
early (by which neighbour) was this fact first recommended"; repeated
recommendations only add small in-band increments.

M:425-438:

```
val k = Unsynchronized.ref 0
fun do_k k =
  if k >= num_facts then raise EXIT ()
  else
    let
      val deps_factor = 2.7 (* FUDGE *)
      val (j, o2) = Array.sub (overlaps_sqr, num_facts - k - 1)
      val _ = inc_recommend o2 j
      val ds = Vector.sub (depss, j)
      val l = Real.fromInt (length ds)
    in
      List.app (inc_recommend (deps_factor * o2 / l)) ds
    end
```

For the k-th nearest neighbour j (overlap `o2`):
- recommend j itself with `o2`;
- recommend each dependency d of j with `2.7 * o2 / |deps(j)|`.

Dependency propagation is exactly ONE level deep (deps of the
neighbour, taken from the stored `depss` vector).  It is not
transitive/recursive — deps of deps are never touched.

Termination (M:440-447):

```
fun while1 () =
  if !k = initial_k + 1 then () else (do_k (!k); k := !k + 1; while1 ())
  handle EXIT () => ()
fun while2 () =
  if !no_recommends >= max_suggs then ()
  else (do_k (!k); k := !k + 1; age := !age - 10000.0; while2 ())
  handle EXIT () => ()
```

- `while1` processes exactly `initial_k + 1 = 1` neighbour with no
  age decay.
- `while2` keeps consuming neighbours (decaying `age` by 10000.0
  each) until at least `max_suggs` distinct facts have received a
  score, or all `num_facts` neighbours are exhausted (`EXIT`).

So the number of neighbours is NOT a fixed k; it is dynamic — as many
as needed to gather `max_suggs` recommended facts.

Finish (M:451-456): visible facts get `+1e9`
(`select_fact_idxs 1000000000.0`), partial sort by score, return the
top `max_suggs` `(fact_index, score)` pairs in descending order.

### 1.3 There is no explicit proximity/recency term inside kNN

The `age` variable is the only "age" notion, and it encodes
neighbour-iteration order, not theory recency.  Recency enters the
pipeline elsewhere (proximity channel of `find_mash_suggestions`, §4).

---

## 2. The sparse naive Bayes algorithm (`MaSh.naive_bayes`, M:340-381)

### 2.1 Training counts (`MaSh.learn_facts`, M:306-338)

```
val nb_def_prior_weight = 1000 (* FUDGE *)                     (M:306)
```

For each newly learned fact i with feature indices `feats` and
dependency indices `deps` (M:314-330):

```
fun add_th weight t =
  ... tfreq[t] += weight;
      for s in feats: sfreq[t][s] += weight ...
```

- `add_th nb_def_prior_weight th` — the fact itself counts as a
  "use of itself" with weight 1000: `tfreq[i] += 1000` and
  `sfreq[i][s] += 1000` for each of i's own features (M:327).
- `add_th 1 d` for each dependency d — a proof using d contributes
  `tfreq[d] += 1` and `sfreq[d][s] += 1` for each feature s of the
  *goal* fact i (M:328).
- `dffreq[s] += 1` for each feature of i (M:325, 329).

So positive evidence for fact t is: features of goals whose proofs
used t, plus (heavily, x1000) t's own statement features.  Learning is
incremental: `learn_facts` re-uses the old arrays and only iterates
over fact indices `num_facts0 ..< num_facts` (M:308-336).

### 2.2 Query (`naive_bayes`, M:340-381)

Constants (M:342-345):

```
val tau = 0.2 (* FUDGE *)
val pos_weight = 5.0 (* FUDGE *)
val def_val = ~18.0 (* FUDGE *)
val init_val = 30.0 (* FUDGE *)
```

IDF (M:347-350):

```
val ln_afreq = Math.ln (Real.fromInt num_facts)
val idf = Vector.map (fn i => ln_afreq - Math.ln (Real.fromInt i)) dffreq
fun tfidf feat = Vector.sub (idf, feat)
```

Log-space score of fact i against weighted goal features
`goal_feats = [(f, fw0), ...]` (M:352-371), verbatim:

```
fun log_posterior i =
  let
    val tfreq = Real.fromInt (Vector.sub (tfreq, i))

    fun add_feat (f, fw0) (res, sfh) =
      (case Inttab.lookup sfh f of
        SOME sf =>
        (res + fw0 * tfidf f * Math.ln (pos_weight * Real.fromInt sf / tfreq),
         Inttab.delete f sfh)
      | NONE => (res + fw0 * tfidf f * def_val, sfh))

    val (res, sfh) =
      fold add_feat goal_feats (init_val * Math.ln tfreq, Vector.sub (sfreq, i))

    fun fold_sfh (f, sf) sow =
      sow + tfidf f * Math.ln (1.0 - Real.fromInt (sf - 1) / tfreq)

    val sum_of_weights = Inttab.fold fold_sfh sfh 0.0
  in
    res + tau * sum_of_weights
  end
```

In formula form, with `T = tfreq[i]`, `S(f) = sfreq[i][f]`:

```
score(i) = 30 * ln T                                (prior)
  + sum over goal features f with S(f) defined:
        w(f) * idf(f) * ln(5 * S(f) / T)            (positive)
  + sum over goal features f with S(f) undefined:
        w(f) * idf(f) * (-18)                       (absent-feature
                                                     penalty)
  + 0.2 * sum over i's features f NOT in the goal:
        idf(f) * ln(1 - (S(f)-1) / T)               (negative evidence,
                                                     tau-discounted)
```

Notes:
- Evidence is per-feature multiplied by the goal-side feature weight
  `fw0` (§3.4) AND by idf.  The negative-evidence term uses idf but
  not `fw0` (those features are not in the goal).
- "Unseen feature" has two distinct cases: a goal feature absent from
  the model's feature table is dropped *before* the query
  (`int_goal_feats`, M:1213-1214), contributing nothing; a goal
  feature known to the model but absent from fact i's `sfreq` gets
  `def_val = -18`.
- Because of the self-learning weight 1000, `S(f) ~ T` for i's own
  statement features, making `ln(5*S/T) ~ ln 5 > 0`.
- Result: `select_fact_idxs 100000.0` visibility boost (M:378), then
  partial sort, top `max_suggs` descending (M:379-380).

### 2.3 Per-fact tables

`sfreq` is a vector indexed by fact, each entry an `Inttab` from
feature index to count — the "sparse" in sparse NB (M:599, 311).
The query walks only the goal features plus fact i's own table; no
dense feature loop.

---

## 3. Feature extraction (`features_of`, M:875-981)

### 3.1 Feature namespaces

M:811-815:

```
fun free_feature_of s = "f" ^ s
fun thy_feature_of s = "y" ^ s
fun type_feature_of s = "t" ^ s
fun class_feature_of s = "s" ^ s
val local_feature = "local"
```

Constant-pattern features carry NO prefix (they are the raw pattern
strings, see below).

### 3.2 Top level

M:973-981:

```
val term_max_depth = 2
val type_max_depth = 1

fun features_of ctxt thy_name (scope, _) ts =
  thy_feature_of thy_name ::
  term_features_of ctxt thy_name term_max_depth type_max_depth ts
  |> scope <> Global ? cons local_feature
```

So every fact/goal gets: its theory name (`"y<thy>"`), `"local"` if
its scope is not `Global`, plus term features.  Fact features are
computed from `[Thm.prop_of th]` with the fact's own theory name and
stature (M:1395, learning; M:1174-1177, query-side chained/extra);
goal features from `concl_t :: hyp_ts` with the current theory and
stature `(Local, General)` (M:1183-1184).

### 3.3 Term features (`term_features_of`, M:889-971)

Breadth cap: `val max_pat_breadth = 5 (* FUDGE *)` (M:887).
Excluded types: `bad_types = [prop, bool, fun]` (M:875).

Term patterns (M:930-948):
- `Const (s, _)`: feature is the full (long) constant name `s`,
  UNLESS `is_widely_irrelevant_const s` (M:931-932).  That predicate
  (G:425) covers `atp_logical_consts` (Pure.prop/conjunction/all/
  imp/eq, Trueprop, All, Ex, Ex1, Ball, Bex; G:406-410) plus
  `atp_irrelevant_consts` (False, True, Not, conj, disj, implies,
  HOL.eq, If, Let; G:414-417).  Note: constant TYPES are not part of
  the constant feature — only the name.
- `Free (s, T)`: the crude string of its type; and additionally, if s
  is a fixed variable of the context, `"f" ^ thy_name ^ "." ^ s`
  (M:933-936, via `Long_Name.append`).
- `Var (_, T)`, `Bound j`: crude string of the type (M:937-940).
- Application `t $ u` at depth d: cross-product of (patterns of t at
  depth d) x ("" :: patterns of u at depth d-1), each list truncated
  to `max_pat_breadth`; `p` and `p(q)` forms (M:941-947).  The `""`
  padding means every partial application pattern is also emitted.
- Abstractions/other: no term pattern (M:948).

Depth iteration (M:952-955): `add_term_pats Ts depth t` emits
patterns for depth, depth-1, ..., 1 — so with `term_max_depth = 2`
each pattern-rooted subterm yields both its depth-2 and depth-1
patterns ("N-gram-like" nesting, but by application structure, not
token adjacency).

Subterm traversal (M:957-968): `add_subterms` walks every subterm.
At a `Const` head (not widely irrelevant): emit term patterns for the
whole application, add type features of the const's type, recurse
into args.  At a `Free` head: term patterns + its type's features.
`Var` head: only type features.  `Abs`: type features of the bound
type, recurse into body with the bound type pushed (so `Bound`
features can be resolved, M:939-940).

Type features (M:904-927): `pattify_type` mirrors `pattify_term` with
`type_max_depth = 1` and the same breadth cap; excludes `bad_types`
at arity 0 (M:905); `TFree`/`TVar` contribute their sort's crude
string (M:914-915).  `add_type` also walks the type's sorts and adds
class features for each class and all its superclasses, except `type`
(M:896-902, 923-925).  `add_subtypes` recurses through all type
arguments (M:927-928).

`crude_str_of_typ` (M:879-882) concatenates base names of type
constructors, e.g. `list(nat)` becomes `listnat`-style strings
(no separators beyond concatenation).

### 3.4 Query-side feature weights (M:1139-1198)

```
val chained_feature_factor = 0.5 (* FUDGE *)                  (M:1139)
val extra_feature_factor = 0.1 (* FUDGE *)                    (M:1140)
val num_extra_feature_facts = 10 (* FUDGE *)                  (M:1141)
```

In `mash_suggested_facts` (M:1162-1225):
- `facts` are prefix-sorted newest-first to depth
  `Int.max (num_extra_feature_facts, max_proximity_facts)` = 100
  (M:1166-1168).
- `chained` = facts with scope `Chained` (M:1170).
- Goal features `goal_feats0` get weight 1.0 (M:1183-1184, 1197).
- Chained-fact features: each chained fact's features with weight
  `1.0 * chained_feature_factor = 0.5` (M:1185-1188, via
  `chained_or_extra_features_of`, M:1174-1177: weight * factor).
- Extra features: the newest `num_extra_feature_facts - #chained`
  facts *from the current theory* (`fact_has_right_theory`, M:1172,
  1189-1191), rank-weighted steeply, features weighted
  `steep_weight * 0.1` (M:1192-1194).
- Merge (M:1196-1197):
  `fold (union (eq_fst (op =))) [chained_feats, extra_feats]
     (map (rpair 1.0) goal_feats0)` — union by feature string; a
  feature already present keeps its existing weight, so genuine goal
  features always keep weight 1.0.
- Features unknown to the model are dropped for internal engines
  (`int_goal_feats`, M:1213-1214).

---

## 4. MeSh: `mesh_facts` and the MaSh channel mix

### 4.1 `mesh_facts` (M:164-193)

Helpers (M:164-172):

```
fun scaled_avg [] = 0
  | scaled_avg xs =
    Real.ceil (100000000.0 * fold (curry (op +)) xs 0.0) div length xs
fun avg [] = 0.0
  | avg xs = fold (curry (op +)) xs 0.0 / Real.fromInt (length xs)
fun normalize_scores _ [] = []
  | normalize_scores max_facts xs =
    map (apsnd (curry (op *) (1.0 / avg (map snd (take max_facts xs))))) xs
```

So each channel's scores are divided by the mean of its own top
`max_facts` scores (NOT rank-normalised — score-normalised).

Single-channel fast path (M:174-176): with one message
`(_, (sels, unks))`, the result is `top max_facts of sels` followed by
`unks` filling up to `max_facts`, deduplicated by `maybe_distinct`.

Multi-channel merge (M:177-193):

```
fun score_in fact (global_weight, (sels, unks)) =
  let val score_at = try (nth sels) #>
        Option.map (fn (_, score) => global_weight * score) in
    (case find_index (curry fact_eq fact o fst) sels of
      ~1 => if member fact_eq unks fact then NONE else SOME 0.0
    | rank => score_at rank)
  end
fun weight_of fact = mess |> map_filter (score_in fact) |> scaled_avg
```

Per channel: if the fact is ranked, contribute
`global_weight * normalized_score`; if the fact is in the channel's
`unks` (facts the channel could not judge), contribute NOTHING (it is
excluded from the average's denominator); otherwise contribute `0.0`
(a real penalty).  The final score is `scaled_avg` (integer mean
scaled by 1e8) of the contributions.

Candidate set: union of each channel's top `max_facts` (M:190);
sorted descending by weight, take `max_facts` (M:191-192).

### 4.2 The MaSh channel mix (`find_mash_suggestions`, M:1139-1160)

```
val max_proximity_facts = 100 (* FUDGE *)                     (M:1143)

fun find_mash_suggestions ctxt max_facts suggs facts chained raw_unknown =
  let
    val inter_fact = inter (eq_snd Thm.eq_thm_prop)
    val raw_mash = find_suggested_facts ctxt facts suggs
    val proximate = take max_proximity_facts facts
    val unknown_chained = inter_fact raw_unknown chained
    val unknown_proximate = inter_fact raw_unknown proximate
    val mess =
      [(0.9 (* FUDGE *), (map (rpair 1.0) unknown_chained, [])),
       (0.4 (* FUDGE *), (weight_facts_smoothly unknown_proximate, [])),
       (0.1 (* FUDGE *), (weight_facts_steeply raw_mash, raw_unknown))]
    val unknown = raw_unknown
      |> fold (subtract (eq_snd Thm.eq_thm_prop))
           [unknown_chained, unknown_proximate]
  in
    (mesh_facts (fact_distinct (op aconv)) (eq_snd (gen_eq_thm ctxt))
       max_facts mess, unknown)
  end
```

Exact channels and weights:
- 0.9: chained facts *not yet in the model* (each score 1.0);
- 0.4: the 100 most-recent facts not in the model, smooth weights
  (`proximity_of` from older MaSh versions is now just "position in
  the newest-first fact list");
- 0.1: the learner's ranked suggestions, steep weights, with all
  unknown facts as that channel's `unks` (so unknown facts are not
  penalised by the learner channel).

Chained/proximate facts already known to the model do NOT get their
own channel — they are expected to be ranked by the learner itself
(and are visibility-boosted, §0.2).  The returned `unknown` excludes
chained and proximate.  `raw_unknown` = facts absent from `access_G`
(M:1220).  On empty/busy state, `mash_suggested_facts` returns
`([], [])` (M:1179-1180); with an empty graph the 0.9/0.4 channels
still yield chained+recency suggestions.

Dedup: `fact_distinct (op aconv)` (F:374-381) keeps the first
occurrence of each alpha-convertible prop, preserving order.

### 4.3 The final MePo/MaSh mesh (in `relevant_facts`)

```
val mepo_weight = 0.5 (* FUDGE *)                             (M:1526)
val mash_weight = 0.5 (* FUDGE *)                             (M:1527)
```

M:1610-1625:

```
fun mepo () =
  (mepo_suggested_facts ctxt params max_facts NONE hyp_ts concl_t
     unique_facts
   |> weight_facts_steeply, [])
fun mash () =
  mash_suggested_facts ctxt thy_name params
    (generous_max_suggestions max_facts) hyp_ts concl_t facts
  |>> weight_facts_steeply
val mess =
  [] |> effective_fact_filter <> mepoN ? cons (mash_weight, mash)
     |> effective_fact_filter <> mashN ? cons (mepo_weight, mepo)
     |> Par_List.map (apsnd (fn f => f ()))
val mesh =
  mesh_facts (fact_distinct (op aconv)) (eq_snd (gen_eq_thm ctxt))
    max_facts mess
  |> add_and_take
```

Both engines' outputs are re-weighted by rank (steep curve) before
meshing — the mesh consumes ranks, not raw scores.  MePo's channel
has empty `unks`; MaSh's `unks` are its leftover unknown facts.
The two channels run in parallel (`Par_List.map`, M:1623).

---

## 5. `relevant_facts` dispatch (M:1534-1634)

Filter names: `fact_filters = [meshN, mepoN, mashN]` =
`["mesh", "mepo", "mash"]` (M:111-115).

Guards (M:1536-1541): unknown filter -> error; `only` override ->
single unlabeled list of `take max_facts facts`; `max_facts <= 0` or
no facts -> `[("", [])]`.

Default filter choice (M:1592-1595):

```
val effective_fact_filter =
  (case fact_filter of
    SOME ff => ff
  | NONE => if mash_enabled andalso mash_fast then meshN else mepoN)
```

`mash_enabled = is_mash_enabled ()` (system option, §8);
`mash_fast = mash_can_suggest_facts_fast ctxt` = non-blocking peek
that the state is loaded and the graph non-empty (M:1517-1520,
peek/would_load at M:665-670, 751-755).  So mesh is the default
exactly when MaSh is enabled AND a trained state is already in
memory; otherwise mepo, with learning possibly kicked off for next
time.

Learning trigger (M:1589-1590): if `learn` param is set, MaSh
enabled, and the filter is not explicitly mepo, run `please_learn ()`
(M:1565-1587):
- constants: `max_facts_to_learn_before_query = 100` (M:1529),
  `min_secs_for_learning = 10` (M:1532), thread timeout scaled by
  `learn_timeout_slack = 20.0` (M:1262, 1549);
- if <= 100 new facts: learn them SYNCHRONOUSLY before the query
  (M:1574-1580); more: background thread (`maybe_launch_thread`,
  only if prover timeout >= 10 s and no learner thread is already
  running, M:1546-1560).

Return shape (M:1628-1633):

```
(case (fact_filter, mess) of
  (NONE, [(_, (mepo, _)), (_, (mash, _))]) =>
  [(meshN, mesh),
   (mepoN, mepo |> map fst |> add_and_take),
   (mashN, mash |> map fst |> add_and_take)]
| _ => [(effective_fact_filter, mesh)])
```

With no explicit filter and both engines run, THREE labeled lists are
returned (mesh, mepo, mash), each cut independently; otherwise one.
`add_and_take` (M:1602-1608) prepends the user's `add:` override
facts (removing them from the engine ranking) and takes `max_facts`.
Explicit-mash fallback when the model is empty: `mash ()` still runs;
its suggestions are empty but chained/proximity channels fill the
mesh (§4.2), so forced mash degrades to chained+recency, never to
mepo.

---

## 6. Ranking pipeline sizes and consumption (S, P)

- `generous_max_suggestions max_facts = 2 * max_facts + 25 (* FUDGE *)`
  (M:1524) — the learner is asked for that many raw suggestions;
  the mesh then cuts to `max_facts`.
- Caller budget (S:615-628): `max_max_facts` = the user's `max_facts`
  or, by default, the max over all provers' slices' per-slice fact
  counts, times `51 div 50` slack for later induction-rule filtering
  (S:625).  `relevant_facts` is called once with that budget
  (S:627-628); induction rules are filtered from each labeled list
  afterwards (S:632).
- Per-slice consumption: a slice names a filter and a fact count;
  `facts_of_filter` picks the matching labeled list, defaulting to
  the FIRST list if the label is absent (P:278-281) — note the first
  list is "mesh" in the three-list case.  `facts_of_basic_slice`
  keeps goal facts and takes `num_facts` of the rest (P:283-290).
  Slice fact counts are clamped to what the filter returned
  (S:484-486).
- When the user gave no `fact_filter`, every prover's slice list is
  TRIPLICATED with filters rotated mash->mepo, mepo->mesh, else->mash
  (S:448-461, applied at S:493-494) — so all three rankings are
  exercised across slices.
- Sort order everywhere: descending score; ties by the partial-sort
  order.  Final per-filter lists are already cut to `max_facts` by
  `add_and_take`.

---

## 7. Learning interface surface (in-memory model)

### 7.1 State shape (M:601-617)

```
type mash_state =
  {access_G : (proof_kind * string list * string list) Graph.T,
   xtabs : xtab * xtab,
   ffds : ffds,
   freqs : freqs,
   dirty_facts : string list option}
```

- `access_G`: node per fact name; payload = (proof_kind, feature
  strings, dependency names); edges = visibility parenthood AND
  dependency edges (both added acyclically in
  `learn_wrt_access_graph`, M:1232-1238).
- `xtabs = (fact_xtab, feat_xtab)`, `xtab = int * int Symtab.table`
  = (next index, name -> index) (M:125-129); this is the whole
  `num_facts` / `num_features` accounting (destructured at M:1181).
- `ffds`/`freqs`: §0.1; recomputed incrementally from the new learns
  only (`recompute_ffds_freqs_from_learns`, M:619-630, vector
  concat + `learn_facts` from `num_facts0`), or fully from the graph
  after relearns (M:640-647, 1366-1372).
- `dirty_facts`: persistence bookkeeping only.

### 7.2 Visibility

- Query-side "visible" = the fact list the caller passes (already
  visibility-filtered by Sledgehammer's fact collection); mapped to
  indices via `fact_tab` (M:1200) and boosted (§0.2).  The access
  graph is NOT consulted for query-time visibility; it exists for
  parenthood bookkeeping, persistence, and `is_fact_in_graph`
  known/unknown splitting (M:1137, 1220).
- Parenthood computation for learning:
  `attach_parents_to_facts` / `chunks_and_parents_for`
  (M:1085-1135) computes, per fact, the maximal earlier facts under
  `thm_less_eq` = theory-graph subsumption (M:850-851).  NOTE: the
  current code passes `[]` for parents in both learning paths
  ("ignore parents": M:1294 and M:1416), so graph edges effectively
  come from dependencies; `attach_parents_to_facts` is exported but
  unused in this file's learning flow.
- Fact ordering for learning/recency: `crude_thm_ord` (M:817-848) —
  theory-graph order, then ancestor count, then name, with a
  `_def`-before-`I`/`E` tiebreak hack (M:843-845).

### 7.3 The two learning paths

- `mash_learn_proof` (M:1278-1306) — learn from a successful
  interactive Sledgehammer proof: asynchronous thread; node name is
  ANONYMOUS (`"." ^ date ^ serial`, M:98, 1274-1276); kind
  `Automatic_Proof`; features of the goal statement; deps = used
  theorems filtered to graph members (M:1288-1290); parents ignored
  (M:1294).  Anonymous nodes train the counts but can never be
  suggested: suggestions are matched back to real facts by nickname
  (`find_suggested_facts`, M:802-809) and anonymous names never
  match, and they are never in `fact_idxs` so they get no visibility
  boost.  It is invoked per proof round with chained facts before
  launching provers (S:661, 685) and by the minimizer on the
  minimized fact set when `learn` is set (PM:209, 234).
- `mash_learn_facts` (M:1313-1481) — batch learning:
  - Isar path (`run_prover = false`): deps from the theorem's proof
    body (`isar_dependencies_of`, M:1018-1026), with
    `max_dependencies = 20` cap (M:984, 1015-1016) and blacklists
    for typedef/class/fundef/size boilerplate (M:988-1013);
    definitional facts (`Non_Rec_Def`/`Rec_Def` status) learn empty
    deps (M:1339-1341); kind `Isar_Proof`.
  - Prover path (`run_prover = true`, "learn_prover"): re-proves
    each fact with an ATP over MePo facts + Isar deps
    (`prover_dependencies_of`, M:1028-1080,
    `prover_default_max_facts = 25`, M:986); success -> relearn with
    the ATP's used facts, kind `Automatic_Proof`
    (`relearn_wrt_access_graph`, M:1247-1257); failure -> keep Isar
    deps, kind `Isar_Proof_wegen_Prover_Flop` (M:1259-1260,
    1430-1433).  Relearn priority order (M:1448-1462): random 0..20000
    minus 100 per Isar dep; already-Automatic last (`2 * max_isar`),
    flops late (`max_isar`).
  - Commits every `commit_timeout = 30 s` (M:1310, 1399-1402).
- Effect of kind on ranking: NONE at query time — `query_internal`
  never sees kinds.  Kind only steers relearning priority and
  persistence.  (Prover-learned deps still change ranking simply by
  being different training data.)
- `mash_unlearn` resets to `empty_state` (M:612-617, 762-764, 1227).

### 7.4 Concurrency guard

All state access goes through a `Synchronized.var` with a 0.1 s
timeout (`mash_time_limit`, M:286, 740-766).  A busy/unloadable state
makes `get_state` return NONE -> mash returns no suggestions
(M:1179-1180) and `relevant_facts` falls back per §5.

---

## 8. Engine selection (M:135-162, 504-524)

```
datatype mash_algorithm =
  MaSh_NB | MaSh_kNN | MaSh_NB_kNN | MaSh_NB_Ext | MaSh_kNN_Ext
```
(M:135-140.)  Selection from the `MaSh` system option (M:142-153):
`"yes"`/`"sml"`/`"nb_knn"` -> `MaSh_NB_kNN`; `"nb"` -> NB; `"knn"` ->
kNN; `"nb_ext"`/`"knn_ext"` -> external prototypes; `"none"`/`""` ->
disabled.  `the_mash_algorithm` defaults to `MaSh_NB_kNN` (M:156).

Ensemble combination (`query_internal`, M:504-524):

```
| MaSh_NB_kNN =>
  mesh_facts I (op =) max_suggs
    [(0.5 (* FUDGE *), (weight_facts_steeply (nb ()), [])),
     (0.5 (* FUDGE *), (weight_facts_steeply (knn ()), []))])
```

Both engines are run to `max_suggs`, their outputs reduced to RANK
lists (`map fst`, M:509, 512), re-weighted with the steep curve, and
merged by the same `mesh_facts` with weights 0.5/0.5 and empty
`unks` — so a fact suggested by only one engine is averaged against
an explicit 0.0 from the other.  Result indices are mapped back to
names (M:523).  The external engines serialize the whole learn set
and shell out (M:459-502); not relevant for the port.

---

## 9. Constants index (for the plan)

| Constant | Value | Site |
|---|---|---|
| `nb_def_prior_weight` | 1000 | M:306 |
| NB `tau` | 0.2 | M:342 |
| NB `pos_weight` | 5.0 | M:343 |
| NB `def_val` | -18.0 | M:344 |
| NB `init_val` | 30.0 | M:345 |
| NB visibility boost | 100000.0 | M:378 |
| `initial_k` | 0 | M:383 |
| kNN kernel power | 6.0 | M:401 |
| kNN `deps_factor` | 2.7 | M:431 |
| kNN initial age | 500000000.0 | M:415 |
| kNN age step | 10000.0 | M:446 |
| kNN visibility boost | 1000000000.0 | M:454 |
| NB+kNN ensemble weights | 0.5 / 0.5 | M:521-522 |
| smooth curve | 1.3^(15.5-0.2r)+15 | M:195 |
| steep curve | 0.62^log2(r+1) | M:196 |
| `scaled_avg` scale | 1e8 | M:165 |
| `max_pat_breadth` | 5 | M:887 |
| `term_max_depth` | 2 | M:973 |
| `type_max_depth` | 1 | M:974 |
| `max_dependencies` | 20 | M:984 |
| `prover_default_max_facts` | 25 | M:986 |
| `chained_feature_factor` | 0.5 | M:1139 |
| `extra_feature_factor` | 0.1 | M:1140 |
| `num_extra_feature_facts` | 10 | M:1141 |
| `max_proximity_facts` | 100 | M:1143 |
| mash channel weights | 0.9 / 0.4 / 0.1 | M:1153-1155 |
| `learn_timeout_slack` | 20.0 | M:1262 |
| `commit_timeout` | 30 s | M:1310 |
| `generous_max_suggestions` | 2n+25 | M:1524 |
| `mepo_weight` / `mash_weight` | 0.5 / 0.5 | M:1526-1527 |
| `max_facts_to_learn_before_query` | 100 | M:1529 |
| `min_secs_for_learning` | 10 | M:1532 |
| state-access time limit | 0.1 s | M:286 |
| caller fact-budget slack | *51 div 50 | S:625 |
