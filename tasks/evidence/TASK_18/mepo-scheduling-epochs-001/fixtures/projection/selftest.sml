structure selftest = struct
open HolKernel boolLib aiLib testutils
fun expect label truth = (tprint label;
  if truth then OK () else die ("FAILED: " ^ label))
fun run_primary f = f ()
fun mepo_has_pconst name ptype pconsts =
  List.exists (fn (name', ptype') =>
    name = name' andalso hhMePo.ptype_eq (ptype, ptype')) pconsts

fun mepo_has_name name pconsts =
  List.exists (fn (name', _) => name = name') pconsts

fun test_hhMePo_matching_and_defaults () =
  let
    val alpha = Term.type_of ``x : 'a``
    val beta = Term.type_of ``x : 'b``
    val bool_list = Term.type_of ``[T]``
    val alpha_list = Term.type_of ``[] : 'a list``
    val bool_type = Type.bool
    val num_type = Term.type_of ``0``
    val fudge = hhMePo.default_fudge
    fun real_eq left right = Real.compare (left, right) = EQUAL
  in
    expect "hhMePo keeps all Isabelle defaults in its fudge record"
      (real_eq (#local_const_multiplier fudge) 1.5 andalso
       real_eq (#worse_irrel_freq fudge) 100.0 andalso
       real_eq (#higher_order_irrel_weight fudge) 1.05 andalso
       real_eq (#abs_rel_weight fudge) 0.5 andalso
       real_eq (#abs_irrel_weight fudge) 2.0 andalso
       real_eq (#theory_const_rel_weight fudge) 0.5 andalso
       real_eq (#theory_const_irrel_weight fudge) 0.25 andalso
       real_eq (#chained_const_irrel_weight fudge) 0.25 andalso
       real_eq (#intro_bonus fudge) 0.15 andalso
       real_eq (#elim_bonus fudge) 0.15 andalso
       real_eq (#simp_bonus fudge) 0.15 andalso
       real_eq (#local_bonus fudge) 0.55 andalso
       real_eq (#assum_bonus fudge) 1.05 andalso
       real_eq (#chained_bonus fudge) 1.5 andalso
       real_eq (#max_imperfect fudge) 11.5 andalso
       real_eq (#max_imperfect_exp fudge) 1.0 andalso
       real_eq (#threshold_divisor fudge) 2.0 andalso
       real_eq (#ridiculous_threshold fudge) 0.1 andalso
       real_eq (#fact_threshold0 fudge) 0.45 andalso
       real_eq (#fact_threshold1 fudge) 0.85 andalso
       real_eq (#perfect_threshold fudge) 0.99999 andalso
       real_eq (#hopeless_threshold fudge) 0.001 andalso
       #special_fact_index fudge = 45 andalso #hopeless_iter fudge = 5);
    expect "hhMePo type variables match arbitrary instances"
      (hhMePo.match_patternT (alpha, bool_type) andalso
       hhMePo.match_patternT (beta, bool_list));
    expect "hhMePo concrete type matching is structural"
      (hhMePo.match_patternT (alpha_list, bool_list) andalso
       not (hhMePo.match_patternT (bool_list, alpha_list)) andalso
       not (hhMePo.match_patternT (bool_type, num_type)));
    expect "hhMePo match_ptype ignores order in the I direction"
      (hhMePo.match_ptype ((0, [alpha]), (7, [bool_type])));
    expect "hhMePo match_ptype distinguishes the swap direction"
      (not (hhMePo.match_ptype ((7, [bool_type]), (0, [alpha]))));
    expect "hhMePo match_ptype accepts a shorter instance list only"
      (hhMePo.match_ptype ((0, [alpha, bool_type]),
                           (0, [bool_type])) andalso
       not (hhMePo.match_ptype ((0, [bool_type]),
                                (0, [alpha, bool_type]))))
  end

val _ = run_primary test_hhMePo_matching_and_defaults

fun test_hhMePo_extraction () =
  let
    val bool_type = Type.bool
    val instantiated = hhMePo.pconsts_in_term "fixture"
      ``CONS T [] = [T]``
    val skeleton = hhMePo.pconsts_in_term "fixture"
      ``!x : bool. ?y : bool. ?!z : bool.
          (p x /\ q y) \/ ~r z ==>
          (s x = if c then t y else u z)``
    val restricted =
      let
        val function_type = Type.mk_type ("fun", [Type.bool, Type.bool])
        val x = Term.mk_var ("x", Type.bool)
        val restriction = Term.mk_var ("restriction", function_type)
        val body = Term.mk_comb (Term.mk_var ("body", function_type), x)
      in
        hhMePo.pconsts_in_term "fixture"
          (boolSyntax.mk_res_forall (x, restriction, body))
      end
    val restricted_exists =
      let
        val function_type = Type.mk_type ("fun", [Type.bool, Type.bool])
        val x = Term.mk_var ("x", Type.bool)
        val restriction = Term.mk_var ("exists_restriction", function_type)
        val body = Term.mk_comb
          (Term.mk_var ("exists_body", function_type), x)
      in
        hhMePo.pconsts_in_term "fixture"
          (boolSyntax.mk_res_exists (x, restriction, body))
      end
    val set_term = hhMePo.pconsts_in_term "fixture"
      ``x IN {y | p y}``
    val bare_abs = hhMePo.pconsts_in_term "fixture"
      ``\x : bool. p x``
    val equality_rhs = hhMePo.pconsts_in_term "fixture"
      ``(f : bool -> bool) = (\x. p x)``
    val applied_abs = hhMePo.pconsts_in_term "fixture"
      ``h (\x : bool. p x)``
    val skeleton_names = ["p", "q", "r", "s", "c", "t", "u"]
    val skeleton_consts =
      ["min$=", "min$==>", "bool$T", "bool$F", "bool$~",
       "bool$/\\", "bool$\\/", "bool$COND", "bool$LET", "bool$!",
       "bool$?", "bool$?!"]
  in
    expect "hhMePo extracts polymorphic constant type arguments"
      (mepo_has_pconst "list$CONS" (1, [bool_type]) instantiated andalso
       mepo_has_pconst "list$NIL" (0, [bool_type]) instantiated);
    expect "hhMePo adds one collision-free theory pseudo-constant"
      (mepo_has_pconst "%thy%fixture" (0, []) instantiated);
    expect "hhMePo strips the complete formula skeleton"
      (List.all (fn name => mepo_has_name name skeleton) skeleton_names andalso
       List.all (fn name => not (mepo_has_name name skeleton))
         skeleton_consts);
    expect "hhMePo traverses restricted quantifier predicates and bodies"
      (mepo_has_name "restriction" restricted andalso
       mepo_has_name "body" restricted andalso
       not (mepo_has_name "bool$RES_FORALL" restricted) andalso
       mepo_has_name "exists_restriction" restricted_exists andalso
       mepo_has_name "exists_body" restricted_exists andalso
       not (mepo_has_name "bool$RES_EXISTS" restricted_exists));
    expect "hhMePo skips set constants but traverses their arguments"
      (mepo_has_name "x" set_term andalso mepo_has_name "p" set_term andalso
       not (mepo_has_name "bool$IN" set_term) andalso
       not (mepo_has_name "pred_set$GSPEC" set_term));
    expect "hhMePo records unapplied abstractions"
      (mepo_has_pconst "%abs" (1, []) bare_abs andalso
       mepo_has_pconst "%abs" (1, []) applied_abs andalso
       not (mepo_has_name "x" bare_abs));
    expect "hhMePo suppresses an equality RHS abstraction"
      (not (mepo_has_name "%abs" equality_rhs))
  end

val _ = run_primary test_hhMePo_extraction

fun test_hhMePo_frequency () =
  let
    val bool_type = Type.bool
    val alpha = Term.type_of ``x : 'a``
    val table = hhMePo.count_fact_consts
      [("A", ``(f : bool -> bool) x /\ f x``),
       ("B", ``(f : bool -> bool) x = x``)]
    val typed_table = hhMePo.count_fact_consts
      [("C", ``MEM T [T]``), ("D", ``MEM 0 [0]``)]
    val abstraction_table = hhMePo.count_fact_consts
      [("E", ``\bound : bool. predicate bound``)]
    fun exact table pconst =
      hhMePo.pconst_freq (fn (left, right) =>
        hhMePo.ptype_eq (left, right)) table pconst
  in
    expect "hhMePo raw frequency counts repeated function occurrences"
      (exact table ("f", (1, [])) = 3);
    expect "hhMePo raw frequency counts repeated arguments"
      (exact table ("x", (0, [])) = 4);
    expect "hhMePo raw frequency retains conjunction"
      (exact table ("bool$/\\", (1, [])) = 1);
    expect "hhMePo raw frequency retains polymorphic equality"
      (exact table ("min$=", (1, [bool_type])) = 1);
    expect "hhMePo raw frequency counts each fact's theory once"
      (exact table ("%thy%A", (0, [])) = 1 andalso
       exact table ("%thy%B", (0, [])) = 1);
    expect "hhMePo frequency matching sums polymorphic instances"
      (hhMePo.pconst_freq hhMePo.match_ptype typed_table
         ("list$CONS", (0, [alpha])) = 2);
    expect "hhMePo frequency matching keeps concrete instances distinct"
      (hhMePo.pconst_freq hhMePo.match_ptype typed_table
         ("list$CONS", (0, [bool_type])) = 1);
    expect "hhMePo absent frequencies are total and zero"
      (exact table ("missing", (0, [])) = 0);
    expect "hhMePo raw frequencies ignore binders and abs pseudo-constants"
      (exact abstraction_table ("predicate", (1, [])) = 1 andalso
       exact abstraction_table ("bound", (0, [])) = 0 andalso
       exact abstraction_table ("%abs", (1, [])) = 0)
  end

val _ = run_primary test_hhMePo_frequency

fun mepo_real_close expected actual =
  Real.abs (expected - actual) < 0.000000001

val mepo_plain_stature : hhStature.stature =
  {simp = false, local_ = false, def = false, induction = false}

val mepo_local_stature : hhStature.stature =
  {simp = false, local_ = true, def = false, induction = false}

fun test_hhMePo_weight_arithmetic () =
  let
    val fudge = hhMePo.default_fudge
    val function_type = Type.mk_type ("fun", [Type.bool, Type.bool])
    val f = Term.mk_var ("f", function_type)
    val x = Term.mk_var ("x", Type.bool)
    val frequency = hhMePo.count_fact_consts
      [("Fixture", Term.mk_comb (f, x))]
    val f_pconst = ("f", (1, []))
    val x_pconst = ("x", (0, []))
    val rel_table = hhMePo.add_pconst_to_table f_pconst
      (hhMePo.empty_pconst_table ())
    val chained_table = hhMePo.add_pconst_to_table x_pconst
      (hhMePo.empty_pconst_table ())
    val rel = 1.5 * (1.0 + 2.0 / Math.ln 2.0)
    val irrel =
      1.5 * (Math.ln 2.0 / Math.ln 100.0) / 1.05 * 0.25
    val score = hhMePo.fact_weight fudge mepo_plain_stature frequency
      rel_table chained_table [f_pconst, x_pconst]
    val simp_local : hhStature.stature =
      {simp = true, local_ = true, def = false, induction = false}
    val candidates =
      ("perfect-a", 1.1) :: ("perfect-b", 1.0) ::
      List.tabulate (20, fn index =>
        ("imperfect-" ^ Int.toString index,
         0.9 - Real.fromInt index / 100.0))
    val (accepted, left) = hhMePo.take_most_relevant fudge
      {max_facts = 20, remaining_max = 20, candidates = candidates}
    val before_purge = [("low", 0.0009), ("boundary", 0.001)]
  in
    expect "hhMePo relevant rarity weight is verbatim"
      (mepo_real_close (1.0 + 2.0 / Math.ln 2.0)
        (hhMePo.rel_weight_for 7 1));
    expect "hhMePo irrelevant frequency and order curve is verbatim"
      (mepo_real_close (Math.ln 2.0 / Math.ln 100.0 / 1.05)
        (hhMePo.irrel_weight_for fudge 0 1));
    expect "hhMePo applies free and chained multipliers in fact_weight"
      (mepo_real_close (rel / (rel + irrel)) score);
    expect "hhMePo uses fixed abstraction and theory weights"
      (mepo_real_close 0.5
         (hhMePo.rel_pconst_weight fudge frequency ("%abs", (3, [])))
       andalso
       mepo_real_close 0.25
         (hhMePo.irrel_pconst_weight fudge frequency chained_table
           ("%thy%Fixture", (0, []))));
    expect "hhMePo simp status shadows the local stature bonus"
      (mepo_real_close 0.15
        (hhMePo.stature_bonus fudge simp_local) andalso
       mepo_real_close 0.55
        (hhMePo.stature_bonus fudge mepo_local_stature));
    expect "hhMePo accepts all perfect and at most twelve imperfect facts"
      (length accepted = 14 andalso length left = 8 andalso
       map #1 (List.take (accepted, 2)) = ["perfect-a", "perfect-b"]);
    expect "hhMePo purges only sub-0.001 hopeless facts at iteration five"
      (map #1 (hhMePo.purge_hopeless fudge 4 before_purge) =
         ["low", "boundary"] andalso
       case hhMePo.purge_hopeless fudge 5 before_purge of
           [(name, weight)] =>
             name = "boundary" andalso mepo_real_close 0.001 weight
         | _ => false)
  end

val _ = run_primary test_hhMePo_weight_arithmetic

fun mepo_context current facts =
  hhMePo.make_context {current_theory = current, facts = facts}

fun mepo_fixture thmid theory concl stature =
  {thmid = thmid, theory = theory, concl = concl, stature = stature}

fun test_hhMePo_loop_thresholds_and_goal_context () =
  let
    val p = Term.mk_var ("mepo_p", Type.bool)
    val q = Term.mk_var ("mepo_q", Type.bool)
    val noise = List.tabulate (50, fn index =>
      Term.mk_var ("mepo_noise_" ^ Int.toString index, Type.bool))
    val threshold_fact = boolSyntax.list_mk_conj (p :: noise)
    val threshold_context = mepo_context "Fixture"
      [mepo_fixture "FixtureTheory.threshold_halved" "Fixture"
        threshold_fact mepo_plain_stature]
    val fallback_context = mepo_context "Fixture"
      [mepo_fixture "FixtureTheory.local_fallback" "Fixture" p
         mepo_local_stature,
       mepo_fixture "OtherTheory.not_local" "Other" q
         mepo_plain_stature]
    val assumption_context = mepo_context "Fixture"
      [mepo_fixture "FixtureTheory.from_asl" "Fixture" q
         mepo_plain_stature]
    val dirty_context = mepo_context "Fixture"
      [mepo_fixture "FixtureTheory.first_round" "Fixture"
         (boolSyntax.mk_conj (p, q)) mepo_plain_stature,
       mepo_fixture "OtherTheory.dirty_rescore" "Other" q
         mepo_plain_stature]
    val duplicate_context = mepo_context "Fixture"
      [mepo_fixture "FixtureTheory.duplicate" "Fixture"
         (boolSyntax.mk_conj (p, q)) mepo_plain_stature,
       mepo_fixture "FixtureTheory.duplicate" "Fixture"
         (boolSyntax.mk_conj (p,
           Term.mk_var ("mepo_duplicate_other", Type.bool)))
         mepo_plain_stature,
       mepo_fixture "OtherTheory.after_duplicate" "Other" q
         mepo_plain_stature]
    val typed_goal : Abbrev.goal =
      ([], ``(MAP : (num -> num) -> num list -> num list) = MAP``)
    val typed_context = mepo_context "Fixture"
      [mepo_fixture "FixtureTheory.poly" "Fixture"
         ``(MAP : ('a -> 'b) -> 'a list -> 'b list) = MAP``
         mepo_plain_stature,
       mepo_fixture "FixtureTheory.mono" "Fixture" (#2 typed_goal)
         mepo_plain_stature,
       mepo_fixture "FixtureTheory.alias" "Fixture" (#2 typed_goal)
         mepo_plain_stature]
    val chain_symbols = List.tabulate (7, fn index =>
      Term.mk_var ("mepo_chain_" ^ Int.toString index, Type.bool))
    val chain_facts = List.tabulate (6, fn index =>
      mepo_fixture ("ChainTheory.step_" ^ Int.toString index)
        ("Chain" ^ Int.toString index)
        (boolSyntax.mk_conj (List.nth (chain_symbols, index),
          List.nth (chain_symbols, index + 1))) mepo_plain_stature)
    val purge_context = mepo_context "Fixture"
      (chain_facts @
       [mepo_fixture "HopelessTheory.never_relevant" "Hopeless"
          (Term.mk_var ("mepo_hopeless", Type.bool))
          mepo_plain_stature])
    val restricted = hhMePo.restrict_context fallback_context
      ["OtherTheory.not_local"]
  in
    expect "hhMePo retries an empty first iteration at half threshold"
      (hhMePo.mepo_rank threshold_context ([], p) 1 =
       ["FixtureTheory.threshold_halved"]);
    expect "hhMePo falls back from a constant-free goal to local facts"
      (hhMePo.mepo_rank fallback_context ([], boolSyntax.T) 1 =
       ["FixtureTheory.local_fallback"]);
    expect "hhMePo adds assumptions to the goal and chained tables"
      (hhMePo.mepo_rank assumption_context ([q], boolSyntax.T) 1 =
       ["FixtureTheory.from_asl"]);
    expect "hhMePo invalidates cached weights for newly relevant constants"
      (hhMePo.mepo_rank dirty_context ([], p) 2 =
       ["FixtureTheory.first_round", "OtherTheory.dirty_rescore"]);
    expect "hhMePo keeps duplicate-thmid candidate payloads distinct"
      (hhMePo.mepo_rank duplicate_context ([], p) 3 =
       ["FixtureTheory.duplicate", "FixtureTheory.duplicate",
        "OtherTheory.after_duplicate"]);
    expect "hhMePo full loop reaches iteration-five hopeless purging"
      (hhMePo.mepo_rank purge_context
         ([], hd chain_symbols) 6 = map #thmid chain_facts);
    expect "hhMePo optimized scorer preserves empty and nonpositive bounds"
      (null (hhMePo.mepo_rank threshold_context ([], p) 0) andalso
       null (hhMePo.mepo_rank threshold_context ([q], p) ~1) andalso
       null (hhMePo.mepo_rank (mepo_context "Fixture" []) ([q], p) 5));
    expect "hhMePo optimized scorer matches literal iteration on fixtures"
      (List.all (fn (context, goal, n) =>
        hhMePo.mepo_rank context goal n =
        hhMePo.mepo_rank_with_fudge hhMePo.default_fudge context goal n)
        [(threshold_context, ([], p), 1),
         (fallback_context, ([], boolSyntax.T), 1),
         (assumption_context, ([q], boolSyntax.T), 1),
         (dirty_context, ([], p), 2),
         (duplicate_context, ([], p), 3),
         (purge_context, ([], hd chain_symbols), 6),
         (restricted, ([], q), 5), (typed_context, typed_goal, 1),
         (typed_context, typed_goal, 3)]);
    expect "hhMePo context restriction preserves requested pool order"
      (hhMePo.context_thmids restricted = ["OtherTheory.not_local"])
  end

val _ = run_primary test_hhMePo_loop_thresholds_and_goal_context

fun test_hhMePo_sparse_relevance_oracle () =
  let
    val a = Type.mk_vartype "'a"
    val types = [Type.bool, a, Type.mk_type ("fun", [a, a]),
      Type.mk_type ("fun", [Type.bool, Type.bool])]
    fun proposition seed =
      let
        val ty = List.nth (types, seed mod length types)
        val x = Term.mk_var ("typed_x_" ^ Int.toString (seed mod 7), ty)
        val f = Term.mk_var ("typed_f_" ^ Int.toString (seed mod 5),
          Type.mk_type ("fun", [ty, ty]))
      in boolSyntax.mk_eq (Term.mk_comb (f, x), x) end
    fun fixture seed =
      let val facts = List.tabulate (37, fn i =>
        mepo_fixture ("FixtureTheory.row" ^ Int.toString (i mod 29))
          (if i mod 3 = 0 then "Fixture" else "Other")
          (if i mod 4 = 0 then proposition (i + seed) else
             boolSyntax.mk_conj (proposition (i + seed),
               proposition (seed * 7 + i * 3)))
          (if i mod 5 = 0 then mepo_local_stature else mepo_plain_stature))
          val context = mepo_context "Fixture" facts
          val goals = [( [], proposition seed),
            ([proposition (seed + 3)], proposition (seed + 8)),
            ([], boolSyntax.T)]
      in List.all (fn goal => List.all (fn n =>
        hhMePo.mepo_rank context goal n =
          hhMePo.mepo_rank_with_fudge hhMePo.default_fudge context goal n)
        [~1, 0, 1, 5, 17, 50]) goals end
  in expect "hhMePo sparse relevance matches original typed loop exactly"
    (List.all fixture (List.tabulate (16, fn i => i))) end

val _ = run_primary test_hhMePo_sparse_relevance_oracle

fun test_hhMePo_alias_recipe_oracle () =
  let
    val p = Term.mk_var ("recipe_p",Type.bool)
    val q = Term.mk_var ("recipe_q",Type.bool)
    val simp : hhStature.stature =
      {simp=true,local_=true,def=true,induction=false}
    val facts = List.tabulate (36,fn i =>
      mepo_fixture ("FixtureTheory.alias" ^ Int.toString (i mod 17)) "Fixture"
        (boolSyntax.mk_conj (p,q))
        (case i mod 3 of 0 => mepo_plain_stature
          | 1 => mepo_local_stature | _ => simp))
    val context = mepo_context "Fixture" facts
    val goals = [([],p),([q],p),([],boolSyntax.T),([],p)]
  in expect "hhMePo exact alias recipes preserve bonuses/ties/request freshness"
    (List.all (fn goal => List.all (fn n =>
      hhMePo.mepo_rank context goal n =
        hhMePo.mepo_rank_with_fudge hhMePo.default_fudge context goal n)
      [~1,0,1,7,36,40]) goals) end

val _ = run_primary test_hhMePo_alias_recipe_oracle

fun test_hhMePo_special_facts () =
  let
    val p = Term.mk_var ("mepo_special_p", Type.bool)
    val arity_zero =
      ``(CONS : bool -> bool list -> bool list) = CONS``
    val arity_one = ``CONS T = CONS T``
    val goal =
      ``mepo_special_p /\
        ((CONS : bool -> bool list -> bool list) = CONS) /\
        mepo_special_x IN (mepo_special_s : bool set)``
    val regular =
      mepo_fixture "FixtureTheory.arity_zero" "Fixture" arity_zero
        mepo_plain_stature ::
      mepo_fixture "FixtureTheory.arity_one" "Fixture" arity_one
        mepo_plain_stature ::
      List.tabulate (48, fn index =>
        mepo_fixture ("FixtureTheory.regular_" ^ Int.toString index)
          "Fixture" p mepo_plain_stature)
    val specials =
      [mepo_fixture "boolTheory.EQ_EXT" "bool" p mepo_plain_stature,
       mepo_fixture "pred_setTheory.SPECIFICATION" "pred_set" p
         mepo_plain_stature,
       mepo_fixture "pred_setTheory.GSPECIFICATION" "pred_set" p
         mepo_plain_stature,
       mepo_fixture "boolTheory.IN_DEF" "bool" p mepo_plain_stature]
    val context = mepo_context "Fixture" (regular @ specials)
    val ranking = hhMePo.mepo_rank context ([], goal) 54
  in
    expect "hhMePo inserts set and arity-extensionality facts at index 45"
      (length ranking = 54 andalso
       ranking = hhMePo.mepo_rank_with_fudge hhMePo.default_fudge context
         ([], goal) 54 andalso
       List.take (List.drop (ranking, 45), 4) =
         ["boolTheory.EQ_EXT", "pred_setTheory.SPECIFICATION",
          "pred_setTheory.GSPECIFICATION", "boolTheory.IN_DEF"])
  end

val _ = run_primary test_hhMePo_special_facts


end
