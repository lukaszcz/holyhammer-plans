# MePo deep read (pinned Isabelle sources)

Sources read completely, in `.agent-files/sources/`:

- `sledgehammer_mepo.ML` (553 lines) — the MePo filter
- `sledgehammer_fact.ML` (587 lines) — fact collection + stature
- `sledgehammer_mash.ML` — `relevant_facts` dispatch, meshing
- `sledgehammer.ML`, `sledgehammer_prover.ML`,
  `sledgehammer_prover_minimize.ML`, `sledgehammer_prover_tactic.ML`,
  `sledgehammer_atp_systems.ML`, `sledgehammer_commands.ML` — slices,
  params, defaults
- `atp_problem_generate.ML` — stature datatype, irrelevant-const lists

All line numbers refer to these pinned files.  Everything below is
read from the code; quoted where the behaviour is subtle.


## 1. Data structures and pconst extraction

### 1.1 Fact and stature types

- `type lazy_fact = ((unit -> string) * stature) * thm`,
  `type fact = (string * stature) * thm`
  (sledgehammer_fact.ML:52-53).
- `stature = scope * status`;
  `datatype scope = Global | Local | Assum | Chained`;
  `datatype status = General | Induction | Intro | Inductive | Elim |
  Simp | Non_Rec_Def | Rec_Def`
  (atp_problem_generate.ML:131-134).  NB: in this version there is no
  plain `Def` constructor; definitions are `Rec_Def`/`Non_Rec_Def`.

### 1.2 Patterns and ptypes

sledgehammer_mepo.ML:104-107:

    (* An abstraction of Isabelle types and first-order terms *)
    datatype pattern = PVar | PApp of string * pattern list
    datatype ptype = PType of int * typ list

`pattern` is declared but *never used*; the real representation keeps
raw `typ` lists inside `PType`.  The `int` in `PType (order, Ts)` is
the type's higher-order order:

    fun order_of_type (Type ("fun", [T1, T2])) =
        Int.max (order_of_type T1 + 1, order_of_type T2)
      | order_of_type (Type (_, Ts)) =
        fold (Integer.max o order_of_type) Ts 0
      | order_of_type _ = 0                       (mepo.ML:99-102)

A "pconst" is `string * ptype`: constant name paired with its list of
*type arguments* (the instantiation of the constant's declared type
variables), not its full type:

    fun ptype thy const x =
      (if const then these (try (Sign.const_typargs thy) x) else [])
    fun rich_ptype thy const (s, T) =
      PType (order_of_type T, ptype thy const (s, T))
    fun rich_pconst thy const (s, T) = (s, rich_ptype thy const (s, T))
                                                  (mepo.ML:132-134)

So `Free`s (const = false) always get `PType (order, [])`, and a
constant whose typargs cannot be computed also degrades to `[]`.

### 1.3 Type-pattern matching (order of arguments matters)

mepo.ML:114-122 — "Is the second type an instance of the first one?":

    fun match_patternT (TVar _, _) = true
      | match_patternT (Type (s, ps), Type (t, qs)) =
        s = t andalso match_patternsT (ps, qs)
      | match_patternT (TFree (s, _), TFree (t, _)) = s = t
      | match_patternT (_, _) = false
    and match_patternsT (_, []) = true
      | match_patternsT ([], _) = false
      | match_patternsT (p :: ps, q :: qs) =
        match_patternT (p, q) andalso match_patternsT (ps, qs)
    fun match_ptype (PType (_, ps), PType (_, qs)) =
      match_patternsT (ps, qs)

So `match_ptype (p, q)` = "q is an instance of p" (a `TVar` in the
pattern matches anything; `TFree`s match only by name).  Note the
asymmetric list case: a *shorter instance* list still matches
(`match_patternsT (_, []) = true`) but a shorter pattern list does
not.  The `int` order component is ignored by matching.

Membership tests (mepo.ML:124-129):

    fun pconst_mem f consts (s, ps) =
      exists (curry (match_ptype o f) ps)
        (map snd (filter (curry (op =) s o fst) consts))
    fun pconst_hyper_mem f const_tab (s, ps) =
      exists (curry (match_ptype o f) ps)
        (these (Symtab.lookup const_tab s))

With `f = I` the fact's pconst is the *pattern* and the table entry
the instance; with `f = swap` the table entry is the pattern.  Both
directions are used (see section 3, steps 1-5).

Equality on ptypes ignores TVar names but not TFree names or the
order component (`ptype_eq`, mepo.ML:138-147).  Table insertion:

    fun add_pconst_to_table (s, p) =
      Symtab.map_default (s, [p]) (insert ptype_eq p)   (mepo.ML:150)

A total order `ptype_ord` (mepo.ML:234-252) — lexicographic
`patternT_ord` on the typ lists, ties broken by the order int; all
`TVar`s are `EQUAL`, `TVar < Type < TFree` — keys the two-dimensional
frequency table `PType_Tab` (mepo.ML:252).

### 1.4 pconst extraction from a fact: `add_pconsts_in_term`

mepo.ML:157-207.  A mutual recursion of `do_const` / `do_term` /
`do_term_or_formula` / `do_formula`:

- `do_formula` walks through the logical skeleton *without recording
  the connectives*: `Pure.all`, `Pure.imp`, `Pure.eq`, `Trueprop`,
  `False`, `True`, `Not`, `All`, `Ex`, `conj`, `disj`, `implies`,
  `HOL.eq`, `If` (with boolean branches recursed as formulas),
  `Ex1`, `Ball`, `Bex` (mepo.ML:179-201).  For `Ball`/`Bex` the set
  argument is processed as a formula applied to `Bound ~1`
  (mepo.ML:198-201).
- Equalities and `If`-branches dispatch on the type: boolean sides
  are formulas, others terms (`do_term_or_formula`, mepo.ML:176-177).
  For both `Pure.eq` and `HOL.eq` the RHS is processed with
  `ext_arg = true` (`do_term_or_formula false T t1 #>
  do_term_or_formula true T t2`, mepo.ML:182-183, 193-194).
- The special case `(t0 as Const (_, bool)) $ t1 =>
  do_term false t0 #> do_formula t1` (mepo.ML:202-203) exists to
  record the injected "theory constant" (see 5.3).
- `do_term` strips the combination: constants go through `do_const`
  with `const = true`, frees with `const = false`; both record
  `rich_pconst` unless `is_irrelevant_const s`
  (mepo.ML:159-168).  `is_irrelevant_const` covers only
  `False, True, Not, conj, disj, implies, HOL.eq, If, Let`
  (`atp_irrelevant_consts`, atp_problem_generate.ML:414-417;
  `is_irrelevant_const`, atp_problem_generate.ML:424).
- Set constants: `Collect` and `Set.member` are skipped entirely
  (their arguments are still traversed) —

      val set_consts = [Collect, Set.member]
      val set_thms = @{thms Collect_mem_eq mem_Collect_eq Collect_cong}
                                                  (mepo.ML:152-155)
      fun do_const const (x as (s, _)) ts =
        if member (op =) set_consts s then fold (do_term false) ts
        else ...                                  (mepo.ML:159-163)

- Abstractions record a pseudo-constant `"Sledgehammer.abs"`
  (`pseudo_abs_name`, mepo.ML:54-55) with
  `PType (order_of_type T + 1, [])`, but only when the `Abs` is not
  applied (`null ts`) and not the RHS of an equality
  (`not ext_arg`):

      | (Abs (_, T, t'), ts) =>
        ((null ts andalso not ext_arg)
         (* Since lambdas on the right-hand side of equalities are
            usually extensionalized later by
            "abs_extensionalize_term", we don't penalize them
            here. *)
         ? add_pconst_to_table
             (pseudo_abs_name, PType (order_of_type T + 1, [])))
        #> fold (do_term false) (t' :: ts)        (mepo.ML:169-174)

- There is no skolem pseudo-constant in this version of the file
  (only `pseudo_abs_name`; grep confirms no `pseudo_skolem`).

`pconsts_in_fact` flattens the table to a `(string * ptype) list`
(mepo.ML:209-211).  `pair_consts_fact` (mepo.ML:225-228) pairs each
fact with its pconst list and **drops facts with an empty list**
(`[] => NONE`) — such facts can never be selected by the loop (only
re-inserted by the special-facts step, 5.4).

### 1.5 The frequency table

`count_fact_consts` (mepo.ML:254-267) builds a two-dimensional table
`Symtab (constant name) -> PType_Tab (ptype) -> int count` over *all*
candidate facts, using raw `do_term` (no formula-skeleton stripping,
no `is_irrelevant_const` filtering, no set-const or abs handling —
plain `strip_comb` recursion counting every `Const`/`Free`
occurrence).  It counts the theory-constified prop (see 5.3).

Frequency of a pconst = sum over matching instantiations:

    fun pconst_freq match const_tab (c, ps) =
      PType_Tab.fold (fn (qs, m) => match (ps, qs) ? Integer.add m)
        (the (Symtab.lookup const_tab c)) 0       (mepo.ML:274-275)

For relevant weights the match is `match_ptype o I` (count all
*instances* of the fact's pconst); for irrelevant weights it is
`match_ptype o swap` (count all *generalizations*) — see 2.3-2.5.
NB `the (Symtab.lookup ...)`: a pconst absent from the table would
raise; cannot happen since the table counts every occurrence.


## 2. Numeric constants and weighting functions

### 2.1 The fudge record and defaults (mepo.ML:78-97)

    val default_relevance_fudge =
      {local_const_multiplier = 1.5,
       worse_irrel_freq = 100.0,
       higher_order_irrel_weight = 1.05,
       abs_rel_weight = 0.5,
       abs_irrel_weight = 2.0,
       theory_const_rel_weight = 0.5,
       theory_const_irrel_weight = 0.25,
       chained_const_irrel_weight = 0.25,
       intro_bonus = 0.15,
       elim_bonus = 0.15,
       simp_bonus = 0.15,
       local_bonus = 0.55,
       assum_bonus = 1.05,
       chained_bonus = 1.5,
       max_imperfect = 11.5,
       max_imperfect_exp = 1.0,
       threshold_divisor = 2.0,
       ridiculous_threshold = 0.1}

`mepo_suggested_facts` takes `fudge : relevance_fudge option`; every
in-tree caller passes `NONE`, i.e. the defaults
(sledgehammer_mash.ML:1055, 1611).

### 2.2 Thresholds and decay

Params default `fact_thresholds = (0.45, 0.85)`
(sledgehammer_commands.ML:67; parsed at 267).  In
`mepo_suggested_facts` (mepo.ML:535-551):

    val decay = Math.pow ((1.0 - thres1) / (1.0 - thres0),
                          1.0 / Real.fromInt (max_facts + 1))
    ...
    (if thres1 < 0.0 then facts        (* all facts, unfiltered *)
     else if thres0 > 1.0 orelse thres0 > thres1
             orelse max_facts <= 0 then []
     else relevance_filter ...)

With defaults, `decay = (0.15/0.55)^(1/(max_facts+1))`.  After each
iteration the threshold moves toward 1 by
`thres := 1 - (1 - thres) * decay^(#accepted)` (mepo.ML:463).

### 2.3 Relevant-constant weight

    fun rel_weight_for _ freq =
      1.0 + 2.0 / Math.ln (Real.fromInt freq + 1.0)  (mepo.ML:283)

Order-independent; rare constants score higher (freq 1 → ~3.89,
freq 100 → ~1.43).

### 2.4 Irrelevant-constant weight

    fun irrel_weight_for {worse_irrel_freq,
                          higher_order_irrel_weight, ...} order freq =
      let val (k, x) = worse_irrel_freq |> `Real.ceil in
        (if freq < k then
           Math.ln (Real.fromInt (freq + 1)) / Math.ln x
         else rel_weight_for order freq / rel_weight_for order k)
        * pow_int higher_order_irrel_weight (order - 1)
      end                                         (mepo.ML:289-295)

`k = ceil 100.0 = 100`, `x = 100.0`.  Rising `ln(freq+1)/ln 100` up
to freq 100 (≈1.0 there), then *decreasing*
`rel_weight_for freq / rel_weight_for 100` (common constants are
harmless).  The whole thing is multiplied by
`1.05^(order-1)` — higher-order irrelevant constants penalized ~5%
per order above 1.  `pow_int` is exact integer exponentiation with
negative-exponent support (mepo.ML:269-271).

### 2.5 Generic pconst weight (both directions)

mepo.ML:297-323:

    fun multiplier_of_const_name local_const_multiplier s =
      if String.isSubstring "." s then 1.0 else local_const_multiplier

    fun generic_pconst_weight local_const_multiplier abs_weight
        theory_const_weight chained_const_weight weight_for f
        const_tab chained_const_tab (c as (s, PType (m, _))) =
      if s = pseudo_abs_name then abs_weight
      else if String.isSuffix theory_const_suffix s then
        theory_const_weight
      else
        multiplier_of_const_name local_const_multiplier s
        * weight_for m (pconst_freq (match_ptype o f) const_tab c)
        |> (if chained_const_weight < 1.0 andalso
               pconst_hyper_mem I chained_const_tab c then
              curry (op *) chained_const_weight
            else I)

- Constants whose name has no `.` (i.e. local frees/skolems — all
  Isabelle global constants are qualified) get their weight
  multiplied by `local_const_multiplier = 1.5`.
- `rel_pconst_weight` = `generic_pconst_weight lcm 0.5 0.5 0.0
  rel_weight_for I const_tab Symtab.empty` (mepo.ML:315-318): the
  chained table passed is *empty*, so the chained discount never
  fires on the relevant side.
- `irrel_pconst_weight` = `generic_pconst_weight lcm 2.0 0.25 0.25
  (irrel_weight_for fudge) swap const_tab chained_const_tab`
  (mepo.ML:320-323): irrelevant constants that also occur in a
  chained fact have their penalty multiplied by 0.25.

### 2.6 Stature bonus (mepo.ML:325-331)

    fun stature_bonus {intro_bonus, ...} (_, Intro) = intro_bonus
      | stature_bonus {elim_bonus, ...} (_, Elim) = elim_bonus
      | stature_bonus {simp_bonus, ...} (_, Simp) = simp_bonus
      | stature_bonus {local_bonus, ...} (Local, _) = local_bonus
      | stature_bonus {assum_bonus, ...} (Assum, _) = assum_bonus
      | stature_bonus {chained_bonus, ...} (Chained, _) = chained_bonus
      | stature_bonus _ _ = 0.0

Clause order matters: status rows (Intro/Elim/Simp) shadow scope
rows.  A chained Simp rule gets 0.15, not 1.5.  There is *no* bonus
for `Rec_Def`, `Non_Rec_Def`, `Inductive`, `Induction`, or `General`
statuses; those fall through to the scope rows (or 0.0 for Global).
The bonus is *subtracted from the irrelevant weight* (see 3.5), so
chained facts effectively start with irrel_weight = -1.5.

### 2.7 Other numeric constants

- `special_fact_index = 45` (mepo.ML:411) — insertion point for
  special facts, with the comment: high enough not to look very
  relevant to prover-side weighting, low enough not to be truncated.
- `really_hopeless_get_kicked_out_iter = 5` (mepo.ML:415).
- `mepo_weight = 0.5`, `mash_weight = 0.5`
  (sledgehammer_mash.ML:1526-1527).
- Meshing rank weights: `steep_weight_of_fact rank =
  0.62^log2(rank+1)`; `smooth_weight_of_fact rank =
  1.3^(15.5 - 0.2*rank) + 15.0` (sledgehammer_mash.ML:195-196).
  MePo output is weighted *steeply* before meshing
  (sledgehammer_mash.ML:1610-1612).


## 3. `fact_weight` — scoring one fact

mepo.ML:336-354:

    fun fact_weight fudge stature const_tab rel_const_tab
                    chained_const_tab fact_consts =
      (case fact_consts
            |> List.partition (pconst_hyper_mem I rel_const_tab)
            ||> filter_out (pconst_hyper_mem swap rel_const_tab) of
        ([], _) => 0.0
      | (rel, irrel) =>
        if forall (forall (is_odd_const_name o fst)) [rel, irrel] then
          0.0
        else
          let
            val irrel = irrel |> filter_out (pconst_mem swap rel)
            val rel_weight =
              0.0 |> fold (curry (op +)
                            o rel_pconst_weight fudge const_tab) rel
            val irrel_weight =
              ~ (stature_bonus fudge stature)
              |> fold (curry (op +)
                        o irrel_pconst_weight fudge const_tab
                            chained_const_tab) irrel
            val res = rel_weight / (rel_weight + irrel_weight)
          in
            if Real.isFinite res then res else 0.0
          end)

Step by step:

1. Partition the fact's pconsts into `rel` = those where some
   rel-table entry is an *instance* of the fact's pconst
   (`pconst_hyper_mem I`), and the rest.
2. From the rest, drop pconsts that are *instances of* a rel-table
   pattern (`pconst_hyper_mem swap`) — these count as neither
   relevant nor irrelevant.
3. No relevant pconst at all → weight 0.0.
4. If every remaining pconst (both lists) is "odd" — the abstraction
   pseudo-constant or a theory constant
   (`is_odd_const_name`, mepo.ML:333-334) — weight 0.0.
5. Drop from `irrel` any pconst that is an instance of one of the
   fact's *own* `rel` pconsts (`pconst_mem swap rel`, mepo.ML:346).
6. `rel_weight` = sum of relevant weights; `irrel_weight` = sum of
   irrelevant penalties *minus* the stature bonus (a negative start).
7. Score = `rel/(rel+irrel)`, clamped to 0.0 if not finite (this is
   how a large stature bonus can push the score above 1.0 — a
   chained fact with tiny penalties gets rel/(rel - 1.5 + eps),
   possibly > 1 or negative-denominator → non-finite → 0.0).

Scores > 0.99999 are treated as "perfect" in `take_most_relevant`
(mepo.ML:365).


## 4. The iteration structure

### 4.1 Setup (`relevance_filter`, mepo.ML:417-533)

    val const_tab = fold (count_fact_consts thy fudge) facts
                      Symtab.empty
    val chained_ts = facts |> map_filter
      (try (fn ((_, (Chained, _)), th) => Thm.prop_of th))
    val chained_const_tab = Symtab.empty |> fold add_pconsts chained_ts
    val goal_const_tab =
      Symtab.empty
      |> fold add_pconsts hyp_ts
      |> add_pconsts concl_t
      |> (fn tab => if Symtab.is_empty tab then chained_const_tab
                    else tab)
      |> fold (if_empty_replace_with_scope thy facts)
              [Chained, Assum, Local]              (mepo.ML:420-431)

Goal-constant fallback chain: hyps+concl pconsts; if empty, the
chained-fact pconsts; if still empty, successively the pconsts of all
facts of scope Chained, then Assum, then Local
(`if_empty_replace_with_scope`, mepo.ML:378-384 — each step only
fills the table if it is still empty).

The initial hopeful list is `facts |> map_filter (pair_consts_fact
thy fudge)` — each element `((lazy_fact, pconsts), cached_weight
option)` with `NONE` cache; the loop starts as
`iter 0 max_facts thres0 goal_const_tab []` (mepo.ML:527-529).

### 4.2 One iteration (`iter j remaining_max thres rel_const_tab
hopeless hopeful`, mepo.ML:433-500)

- On entry, at iteration `j = 5` exactly
  (`really_hopeless_get_kicked_out_iter`), hopeless facts with
  cached weight < 0.001 are discarded for good (mepo.ML:435-436).
- `relevant candidates rejects hopeful` walks the hopeful list:
  each fact's weight is its cached weight if present, else
  `fact_weight` (mepo.ML:477-490).  `weight >= thres` → candidate,
  else → reject (with its weight cached).
- When the hopeful list is exhausted **and there are candidates**
  (mepo.ML:444-476):
  1. `take_most_relevant` picks the accepted facts (see 4.3).
  2. All pconsts of accepted facts are added to `rel_const_tab'`.
  3. `is_dirty (s, _) = Symtab.lookup rel_const_tab' s <>
     Symtab.lookup rel_const_tab s` (mepo.ML:452) — the constant's
     entry changed this round.
  4. `rejects @ hopeless` are re-partitioned: facts with at least
     one dirty pconst go back to hopeful with cache `NONE`
     (re-scored next round); the rest become hopeless with their old
     weight (mepo.ML:454-458).
  5. `more_rejects` (overflow from take_most_relevant) are appended
     to hopeful, keeping their cached weight unless dirty
     (mepo.ML:459-462).
  6. `thres := 1.0 - (1.0 - thres) *
     Math.pow (decay, Real.fromInt (length accepts))`
     (mepo.ML:463); `remaining_max -= length accepts`.
  7. Result: `map (fst o fst) accepts @ (if remaining_max = 0 then
     [] else iter (j+1) remaining_max thres rel_const_tab'
     hopeless_rejects hopeful_rejects)` (mepo.ML:471-475).
- When the hopeful list is exhausted and **no candidates** were
  found (`relevant [] _ []`, mepo.ML:437-443):

      if j = 0 andalso thres >= ridiculous_threshold then
        (* First iteration? Try again. *)
        iter 0 max_facts (thres / threshold_divisor)
             rel_const_tab hopeless hopeful
      else []

  i.e. only on the *first* iteration the threshold is repeatedly
  halved (divisor 2.0) until something is admitted or the threshold
  drops below 0.1 (`ridiculous_threshold`).  The retry passes
  `hopeless hopeful` — the *parameters of this `iter` call*, i.e.
  the same lists it started with — so the rejects (and their cached
  weights) accumulated during the failed pass are discarded and
  everything is re-scored against the halved threshold.

Termination: `remaining_max = 0`, or a round with no new accepts
(after the first), or hopeful exhausted with everything hopeless.
The accepted facts accumulate in selection order (earlier
iterations first); within an iteration in descending weight order.

### 4.3 `take_most_relevant` (mepo.ML:356-376)

    val max_imperfect =
      Real.ceil (Math.pow (max_imperfect,
        Math.pow (Real.fromInt remaining_max / Real.fromInt max_facts,
                  max_imperfect_exp)))
    val (perfect, imperfect) = candidates
      |> sort (Real.compare o swap o apply2 snd)   (* descending *)
      |> chop_prefix (fn (_, w) => w > 0.99999)
    val ((accepts, more_rejects), rejects) =
      chop max_imperfect imperfect |>> append perfect
      |>> chop remaining_max

Per iteration it accepts *all* "perfect" candidates (w > 0.99999)
plus at most `ceil(11.5^(remaining_max/max_facts))` imperfect ones
(with `max_imperfect_exp = 1.0`), all capped at `remaining_max`.
First round: ceil(11.5) = 12 imperfect facts max; the cap shrinks
toward `ceil(11.5^0) = 1` as the quota fills.  `more_rejects` are
imperfect candidates beyond the cap; `rejects` the overflow beyond
`remaining_max`.


## 5. Special heuristics

### 5.1 Set constants

`Collect` and `Set.member` are never recorded as pconsts (1.4).
After the loop, if any accepted fact or the goal mentions them, the
three theorems `Collect_mem_eq`, `mem_Collect_eq`, `Collect_cong`
are force-inserted (mepo.ML:501-508 `uses_const`/
`uses_const_anywhere`/`add_set_const_thms`, applied at 520-525).

### 5.2 Extensionality

`could_benefit_from_ext` (mepo.ML:386-406): fold `consider_arities`
over all accepted facts starting from `SOME Symtab.empty`;
`consider_arities` maps each non-widely-irrelevant constant to the
number of arguments it is applied to and returns `NONE` on the first
constant used at two different arities.  Overall result `is_none`,
i.e. `ext` is added iff *some accepted fact* uses some constant at
two different arities (comment at mepo.ML:404: "FIXME: This is
currently only useful for polymorphic type encodings.").
`is_widely_irrelevant_const` = the irrelevant consts plus logical
consts `Pure.prop, Pure.conjunction, Pure.all, Pure.imp, Pure.eq,
Trueprop, All, Ex, Ex1, Ball, Bex`
(`atp_logical_consts`, atp_problem_generate.ML:406-410;
`atp_widely_irrelevant_consts`, atp_problem_generate.ML:419;
`is_widely_irrelevant_const`, atp_problem_generate.ML:425).

### 5.3 Theory constants

    val theory_const_suffix = Long_Name.separator ^ " 1"  (mepo.ML:56)

    fun theory_constify {theory_const_rel_weight,
                         theory_const_irrel_weight, ...} thy_name t =
      if exists (curry (op <) 0.0) [theory_const_rel_weight,
                                    theory_const_irrel_weight] then
        Const (thy_name ^ theory_const_suffix, bool) $ t
      else t                                      (mepo.ML:215-220)

Every fact's prop is wrapped as `Const ("Thy. 1", bool) $ prop`
where `Thy` = `Thm.theory_base_name th` (mepo.ML:222-223), and the
goal conclusion likewise with the current theory's base name
(mepo.ML:549).  The name (containing `". 1"`) cannot clash with a
real constant.  The pconst extractor records it via the
`Const (_, bool) $ t1` formula case (mepo.ML:202-203).  Its weight
is fixed: 0.5 when relevant, 0.25 when irrelevant (2.5).  Facts
whose only (ir)relevant constants are odd ones score 0.0 (3. step 4),
so theory constants alone never pull a fact in.

### 5.4 Insertion of special facts

    fun insert_into_facts accepts [] = accepts
      | insert_into_facts accepts ths =
        let
          val add = facts |> filter
            (member Thm.eq_thm_prop ths o snd)
          val (bef, after) = accepts
            |> filter_out (member Thm.eq_thm_prop ths o snd)
            |> take (max_facts - length add)
            |> chop special_fact_index
        in bef @ add @ after end                  (mepo.ML:509-519)

    fun insert_special_facts accepts =
      []
      |> could_benefit_from_ext accepts ? cons @{thm ext}
      |> add_set_const_thms accepts
      |> insert_into_facts accepts                (mepo.ML:520-525)

Special facts are looked up in the *original candidate list* (so
they carry proper names/statures; if absent there, they are silently
dropped), inserted at position 45, and the list is trimmed so the
total stays within `max_facts`.

### 5.5 What is NOT here

- No skolem pseudo-constant, no defs-of-goal-constants forced
  inclusion, no `fact_max_features`-style cap: none of these exist
  in this version of `sledgehammer_mepo.ML` (checked by full read
  and greps).  The only caps are in fact collection (6.4).
- The `pattern` datatype is dead code (1.2).
- `theory_const_rel_weight`/`irrel_weight` exist (2.1); there is no
  `theory_const_bonus`.


## 6. Stature computation (sledgehammer_fact.ML)

### 6.1 Scope

    fun scope_of_thm global assms chained th =
      if is_chained chained th then Chained
      else if global then Global
      else if is_assum assms th then Assum
      else Local                                  (fact.ML:94-98)

- `is_chained` = `member Thm.eq_thm_prop chained` (fact.ML:92) —
  the chained facts are the goal's `using`/`from` facts
  (`#facts (Proof.goal state)`, sledgehammer.ML:598), each also
  inserted with zero var indexes (fact.ML:555).
- `global` is a flag of the fact source: `all_facts` adds local
  facts with `add_facts false ... local_facts` and global facts
  with `add_facts true Facts.fold_static global_facts`
  (fact.ML:538-541).
- `is_assum` = prop `aconv` one of the proof context's assumptions
  (fact.ML:91; `Assumption.all_assms_of ctxt`, fact.ML:473).

### 6.2 Status

`clasimpset_rule_table_of` (fact.ML:302-338) builds a
`status Termtab.table` keyed by `normalize_vars`-normalized props:

- simpset rules → `Simp` (fact.ML:303, 329)
- `Spec_Rules.get` equational rules, partitioned by `is_rec_def` →
  `Rec_Def` / `Non_Rec_Def` (fact.ML:319-323, 330-331)
- classical `intro!`/`intro` declarations → `Intro`
  (fact.ML:310-313, 335)
- `Spec_Rules` relational rules (inductive/coinductive predicate
  intros) → `Inductive` (fact.ML:324-326, 336)
- Elim rules: **commented out** (fact.ML:314-318, 332-334), so
  status `Elim` is never assigned and `elim_bonus` is dead in
  practice.
- The folds use `Termtab.update`, so on key collision the *last*
  fold wins: Inductive > Intro > Non_Rec_Def > Rec_Def > Simp.
- Guard: if the simpset has >= `max_simps_for_clasimpset = 10000`
  simps, the table is empty (fact.ML:65, 304-305) and every status
  becomes General.

`is_rec_def` (fact.ML:83-89): strips `Trueprop`/`Pure.imp` premises,
then for `Pure.eq`/`HOL.eq` checks `is_rec_eq lhs rhs` = the head of
the lhs occurs as a subterm of the rhs.

`status_of_thm css name th` (fact.ML:127-152):

    if Termtab.is_empty css then General
    else if String.isSubstring ".induct" name andalso
            may_be_induction t then Induction
    else (lookup (normalize_vars t); if that fails and the concl is
          Trueprop (l = r), retry with the concl rebuilt as
          Pure.eq l r; default General)

`may_be_induction` (fact.ML:100-102): the prop contains a `Var` of
type `_ => ... => bool` (a schematic predicate variable):

    exists_subterm (fn Var (_, Type ("fun", [_, T])) =>
        body_type T = bool | _ => false)

So `Induction` detection = name substring ".induct" (comment: "FIXME:
use structured name") + schematic-predicate check.

`stature_of_thm global assms chained css name th =
 (scope_of_thm ..., status_of_thm ...)` (fact.ML:154-155).

### 6.3 Which statuses MePo actually uses

Only `Intro`, `Elim`, `Simp` (bonuses 0.15 each; Elim dead) and the
scopes `Local` (0.55), `Assum` (1.05), `Chained` (1.5) — see 2.6.
`Chained` additionally drives `chained_const_tab` (0.25 penalty
discount, 2.5) and the goal-constant fallback (4.1).  `Induction`
status is used *outside* MePo to filter facts (7.).  `Rec_Def` /
`Non_Rec_Def` / `Inductive` / `General` have no MePo effect at all.

### 6.4 Fact collection details relevant to the port

- `all_facts` (fact.ML:464-546) traverses local then global facts;
  rejects hidden/concealed names and blacklisted names unless the
  fact is explicitly `add`-ed (fact.ML:485-488).
- Per-theorem rejection (fact.ML:504-506):
  `is_likely_tautology_too_meta_or_too_technical` (fact.ML:239-271)
  — a fact is kept only if some conjunct is "Interesting": no
  technical-prefix consts (`ATP`, `Meson`, `Metis`, ... list at
  fact.ML:207-211), no low-level class consts, no top-sort type
  vars; must contain an interesting subterm (a non-widely-irrelevant
  `Const` or any `Free`); `@{thm ext}` is exempted (fact.ML:269);
  `is_that_fact` (obtain-`that` facts) rejected (fact.ML:224-226).
- `is_too_complex` = `apply_depth t > max_apply_depth = 18`
  (fact.ML:197-204), skipped when the global fact table has >=
  `max_facts_for_complex_check = 25000` entries (fact.ML:64,
  469-471).
- Name blacklist: `is_package_def` (suffixes `_case_def`,
  `_rec_def`, `_size_def`, `_size_overloaded_def` with qualified
  name, fact.ML:182-188) and `multi_base_blacklist` (`.defs`,
  `.select_defs`, `.update_defs`, `.split`, `.splits`,
  `.split_asm`, `.ext_cases`, `.eq.simps`, `.eq.refl`, `.nchotomy`,
  `.case_cong`, `.case_cong_weak`, ..., fact.ML:191-195, combined
  in `is_blacklisted_or_something`, fact.ML:273-276).
- Result ordering: `singletons @ dotteds @ collections`
  (fact.ML:543-545) — un-dotted single theorems first, then
  dotted names, then members of multi-thm collections.
- `nearly_all_facts` (fact.ML:550-572): `only` + empty `add` → [];
  `only` → just the referenced facts; else `all_facts` minus `del`
  and minus `no_atp`-marked facts (unless `add`-ed); finally
  `instantiate_inducts` when requested (7.).
- `drop_duplicate_facts` (fact.ML:582-585): `fact_distinct (aconv)`
  (via a term net on `normalize_eq`-normalized props, keeping the
  first occurrence, fact.ML:374-381) but only when
  `length facts <= max_facts_for_duplicates = 50000`.


## 7. Dispatch: fact_filter, slices, MaSh fallback, induction

### 7.1 `relevant_facts` (sledgehammer_mash.ML:1534-1633)

Signature: `relevant_facts ctxt params prover max_facts
fact_override hyp_ts concl_t facts` returns
`(string * fact list) list` — an alist from filter name to
selection.

- `fact_filters = [meshN, mepoN, mashN]` with the strings
  `"mesh"/"mepo"/"mash"` (mash.ML:111-115); unknown filter → error
  (1536-1537).
- `only = true` → `[("", take max_facts facts)]` (1538-1539);
  `max_facts <= 0` or no facts → `[("", [])]` (1540-1541).
- Effective filter (1592-1595):

      (case fact_filter of
        SOME ff => ff
      | NONE => if mash_enabled andalso mash_fast then meshN
                else mepoN)

  `mash_enabled` = the `MaSh` system option maps to an algorithm
  (values "yes"/"sml"/"nb"/"knn"/"nb_knn"/"nb_ext"/"knn_ext";
  "none"/"" disable; mash.ML:142-156).  `mash_fast` =
  `mash_can_suggest_facts_fast`: a loaded MaSh state with non-empty
  `access_G` graph (mash.ML:1517-1520).  **So with MaSh disabled or
  untrained, the default is pure MePo.**
- MePo is invoked on duplicate-free facts (1596,
  `drop_duplicate_facts`), as
  `mepo_suggested_facts ctxt params max_facts NONE hyp_ts concl_t
  unique_facts |> weight_facts_steeply` (1610-1612); MaSh gets
  `generous_max_suggestions max_facts = 2*max_facts + 25`
  (1524-1525, 1614-1616).
- Both selectors run in parallel (`Par_List.map`, 1620-1623) —
  mepo only if filter <> "mash", mash only if filter <> "mepo".
- `mesh_facts` (mash.ML:174-193): with a single selector it is just
  `sels @ enough unks` truncated to max_facts; with two, scores are
  normalized by the average of the top max_facts scores (170-172),
  each fact's meshed weight is the scaled average of
  `global_weight * score` per selector (0.5/0.5 here), unknown facts
  score `SOME 0.0`/`NONE`, and the union is sorted by meshed weight.
- Explicit `add` facts are force-prepended by `add_and_take`
  (1602-1608): `add` facts first, then the selection minus them,
  truncated to max_facts.
- Return value (1628-1633): if `fact_filter = NONE` and both ran,
  three entries `[("mesh", ...), ("mepo", ...), ("mash", ...)]`;
  otherwise one entry `[(effective_fact_filter, mesh)]`.
- Side effect: when `learn` and MaSh enabled and filter <> "mepo",
  background MaSh learning may launch (1590, 1546-1586).
  Inside MaSh *learning*, MePo is reused to pad training examples:
  `mepo_suggested_facts ctxt params (the_default
  prover_default_max_facts max_facts)` with
  `prover_default_max_facts = 25` (mash.ML:986, 1053-1056).

### 7.2 Per-slice filters (sledgehammer.ML, prover files)

Each prover has hard-coded "good slices"
`(slice_size, abduce, falsify, num_facts, fact_filter)`
(base_slice), e.g. E's schedule mixes `meshN` slices of 32..2048
facts with occasional `mashN`/`mepoN` slices
(sledgehammer_atp_systems.ML:257-261), SPASS has a 1000-fact mepoN
slice (atp_systems.ML:373), tactic provers use `"mesh"` with fact
counts drawn from `[0, 64, 32, 8, 16, 4, 2, 1]` etc.
(sledgehammer_prover_tactic.ML:31-40).  `get_slices` dispatches
ATP/SMT/tactic (sledgehammer_prover_minimize.ML:68-75).

`prover_slices_of_schedule` (sledgehammer.ML:443-494):

- If the user did not fix `fact_filter`, every slice list is
  *triplicated* with rotated filters
  (mash→mepo, mepo→mesh, mesh→mash; sledgehammer.ML:447-459), so
  all three selections get tried.
- `adjust_slice` (469-488): user-supplied `fact_filter`/`max_facts`
  override the slice's; `num_facts = Int.min (max_facts,
  length (facts_of_filter fact_filter factss))`.
- `facts_of_filter` (sledgehammer_prover.ML:278-281) looks the
  filter name up in the `factss` alist, falling back to the first
  entry.  `facts_of_basic_slice` (prover.ML:283-290) always keeps
  goal facts (name `sledgehammer_goal_as_fact`) and takes
  `num_facts` of the rest.
- `max_max_facts` for the selectors = max over all slices of all
  provers of the slice's num_facts (or the user's `max_facts`),
  times 51/50 — "some slack to account for filtering of induction
  facts below" (sledgehammer.ML:617-625).

### 7.3 Induction rules

`datatype induction_rules = Include | Exclude | Instantiate`
(sledgehammer_prover.ML:133); parsed from "include"/"exclude"/
"instantiate" (135-138); param default is "smart" → NONE
(sledgehammer_commands.ML:65).

- In `run_sledgehammer` (sledgehammer.ML:631-632):

      val induction_rules =
        the_default (if only then Include else Exclude) induction_rules
      val factss = map (apsnd (maybe_filter_out_induction_rules
                                 induction_rules)) factss

  with `maybe_filter_out_induction_rules` removing facts whose
  status is `Induction` only in the `Exclude` case
  (prover.ML:177-179).  So by default induction facts *do*
  participate in MePo scoring (occupying selection slots) and are
  stripped *afterwards* — hence the 51/50 slack.
- `Instantiate`: `inst_inducts = (induction_rules = SOME
  Instantiate)` (sledgehammer.ML:597) makes `nearly_all_facts`
  apply `instantiate_inducts` (fact.ML:430-438): structural
  induction rules — detected by `struct_induct_rule_on`
  (fact.ML:383-392: concl of shape `Trueprop (?P ?a)` with `?a` of
  non-TVar type, >1 premise, `?P` occurring in a premise, `?a` not)
  — are replaced by copies instantiated with `?P :=` the goal
  statement abstracted over each type-compatible goal free variable
  (fact.ML:396-410), each instantiation under a 0.01 s timeout
  (fact.ML:394), named `foo[where P = ...]` (fact.ML:408).
  Non-induction facts pass through unchanged (fact.ML:425).

### 7.4 Caps

MePo itself has no feature cap.  The collection-side caps are
`max_facts_for_duplicates = 50000`,
`max_facts_for_complex_check = 25000`,
`max_simps_for_clasimpset = 10000` (fact.ML:63-65) and
`max_apply_depth = 18` (fact.ML:198).  (`num_extra_feature_facts =
10`, `max_proximity_facts = 100` at mash.ML:1141-1144 are
MaSh-side.)


## 8. Call-graph summary

    run_sledgehammer (sledgehammer.ML:541)
      nearly_all_facts_of_context (fact.ML:574; keywords + css)
        clasimpset_rule_table_of / all_facts / instantiate_inducts
      get_factss (sledgehammer.ML:614)
        relevant_facts (mash.ML:1534)
          drop_duplicate_facts
          mepo_suggested_facts (mepo.ML:535)   [fudge = NONE]
            relevance_filter (mepo.ML:417)
              iter / take_most_relevant / insert_special_facts
          mash_suggested_facts / mesh_facts
        maybe_filter_out_induction_rules (prover.ML:177)
      prover_slices_of_schedule (sledgehammer.ML:443)
        facts_of_basic_slice per launched slice (prover.ML:283)
