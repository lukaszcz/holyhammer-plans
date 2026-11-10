structure hhMePo =
struct

open HolKernel boolSyntax aiLib

type ptype = int * hol_type list
type pconst = string * ptype
type pconst_table = (string, ptype list) Redblackmap.dict
type ptype_counts = (ptype, int) Redblackmap.dict
type frequency_table = (string, ptype_counts) Redblackmap.dict

type fudge =
  {local_const_multiplier : real,
   worse_irrel_freq : real,
   higher_order_irrel_weight : real,
   abs_rel_weight : real,
   abs_irrel_weight : real,
   theory_const_rel_weight : real,
   theory_const_irrel_weight : real,
   chained_const_irrel_weight : real,
   intro_bonus : real,
   elim_bonus : real,
   simp_bonus : real,
   local_bonus : real,
   assum_bonus : real,
   chained_bonus : real,
   max_imperfect : real,
   max_imperfect_exp : real,
   threshold_divisor : real,
   ridiculous_threshold : real,
   fact_threshold0 : real,
   fact_threshold1 : real,
   perfect_threshold : real,
   hopeless_threshold : real,
   special_fact_index : int,
   hopeless_iter : int}

(* Isabelle's MePo defaults are kept together so that later tuning cannot
   accidentally produce a mixture of parameter sets. *)
val default_fudge : fudge =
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
   ridiculous_threshold = 0.1,
   fact_threshold0 = 0.45,
   fact_threshold1 = 0.85,
   perfect_threshold = 0.99999,
   hopeless_threshold = 0.001,
   special_fact_index = 45,
   hopeless_iter = 5}

val default_relevance_fudge = default_fudge

val pseudo_abs_name = "%abs"
fun pseudo_theory_name thy = "%thy%" ^ thy

fun order_of_type ty =
  case total Type.dom_rng ty of
      SOME (domain, range) =>
        Int.max (order_of_type domain + 1, order_of_type range)
    | NONE =>
        if Type.is_type ty then
          foldl Int.max 0 (map order_of_type (#Args (Type.dest_thy_type ty)))
        else 0

fun type_name ty =
  let val {Thy, Tyop, Args} = Type.dest_thy_type ty in
    (Thy ^ "$" ^ Tyop, Args)
  end

fun patternT_eq (pattern, instance) =
  if Type.is_vartype pattern then Type.is_vartype instance
  else if Type.is_type pattern andalso Type.is_type instance then
    let
      val (name, patterns) = type_name pattern
      val (name', instances) = type_name instance
    in
      name = name' andalso patternsT_eq (patterns, instances)
    end
  else false
and patternsT_eq ([], []) = true
  | patternsT_eq (pattern :: patterns, instance :: instances) =
      patternT_eq (pattern, instance) andalso
      patternsT_eq (patterns, instances)
  | patternsT_eq _ = false

fun ptype_eq ((order, patterns), (order', instances)) =
  order = order' andalso patternsT_eq (patterns, instances)

fun match_patternT (pattern, instance) =
  if Type.is_vartype pattern then true
  else if Type.is_type pattern andalso Type.is_type instance then
    let
      val (name, patterns) = type_name pattern
      val (name', instances) = type_name instance
    in
      name = name' andalso match_patternsT (patterns, instances)
    end
  else false
and match_patternsT (_, []) = true
  | match_patternsT ([], _ :: _) = false
  | match_patternsT (pattern :: patterns, instance :: instances) =
      match_patternT (pattern, instance) andalso
      match_patternsT (patterns, instances)

fun match_ptype ((_, patterns), (_, instances)) =
  match_patternsT (patterns, instances)

fun patternT_compare (left, right) =
  if Type.is_vartype left then
    if Type.is_vartype right then EQUAL else LESS
  else if Type.is_vartype right then GREATER
  else
    let
      val (name, arguments) = type_name left
      val (name', arguments') = type_name right
    in
      case String.compare (name, name') of
          EQUAL => List.collate patternT_compare (arguments, arguments')
        | order => order
    end

fun ptype_compare ((order, patterns), (order', patterns')) =
  case List.collate patternT_compare (patterns, patterns') of
      EQUAL => Int.compare (order, order')
    | result => result

fun empty_pconst_table () = dempty String.compare

fun add_pconst_to_table (name, ptype) table =
  let
    val old =
      case Redblackmap.peek (table, name) of
          SOME ptypes => ptypes
        | NONE => []
    val ptypes =
      if List.exists (fn old_ptype => ptype_eq (ptype, old_ptype)) old
      then old
      else ptype :: old
  in
    dadd name ptypes table
  end

fun const_ptype tm =
  let
    val {Thy, Name, Ty} = dest_thy_const tm
    val generic = type_of (prim_mk_const {Thy = Thy, Name = Name})
    val arguments =
      case total (Type.match_type generic) Ty of
          NONE => []
        | SOME substitution =>
            map (Type.type_subst substitution) (Type.type_vars generic)
  in
    (Thy ^ "$" ^ Name, (order_of_type Ty, arguments))
  end

fun free_ptype tm =
  let val (name, ty) = dest_var tm in
    (name, (order_of_type ty, []))
  end

fun irrelevant_const name =
  List.exists (fn irrelevant => irrelevant = name)
    ["min$=", "min$==>", "bool$T", "bool$F", "bool$~",
     "bool$/\\", "bool$\\/", "bool$COND", "bool$LET"]

fun set_const name = name = "bool$IN" orelse name = "pred_set$GSPEC"

fun add_pconsts_in_term thy tm initial =
  let
    fun add pconst table = add_pconst_to_table pconst table

    fun do_const bound head arguments table =
      let val pconst as (name, _) = const_ptype head in
        if set_const name then foldl (do_term bound) table arguments
        else
          foldl (do_term bound)
            (if irrelevant_const name then table else add pconst table)
            arguments
      end

    and do_term bound (term, table) =
      do_term_ext bound false term table

    and do_term_ext bound ext_arg term table =
      let val (head, arguments) = strip_comb term in
        if is_const head then do_const bound head arguments table
        else if is_var head then
          foldl (do_term bound)
            (if List.exists (fn variable => aconv variable head) bound then
               table
             else add (free_ptype head) table)
            arguments
        else if is_abs head then
          let
            (* HOL's destructor opens the binder as a free variable.  Keep
               an explicit scope so it retains Isabelle Bound semantics. *)
            val (variable, body) = dest_abs head
            val table' =
              if null arguments andalso not ext_arg then
                add (pseudo_abs_name,
                     (order_of_type (type_of variable) + 1, [])) table
              else table
            val table'' = do_term (variable :: bound) (body, table')
          in
            foldl (do_term bound) table'' arguments
          end
        else foldl (do_term bound) table arguments
      end

    and do_term_or_formula bound ext_arg term table =
      if type_of term = Type.bool then do_formula bound term table
      else do_term_ext bound ext_arg term table

    and do_formula bound term table =
      if is_forall term then do_quantifier dest_forall bound term table
      else if is_exists term then do_quantifier dest_exists bound term table
      else if is_exists1 term then
        do_quantifier dest_exists1 bound term table
      else if is_imp_only term then
        let val (left, right) = dest_imp_only term in
          do_formula bound right (do_formula bound left table)
        end
      else if is_conj term then
        let val (left, right) = dest_conj term in
          do_formula bound right (do_formula bound left table)
        end
      else if is_disj term then
        let val (left, right) = dest_disj term in
          do_formula bound right (do_formula bound left table)
        end
      else if is_neg term then do_formula bound (dest_neg term) table
      else if is_eq term then
        let val (left, right) = dest_eq term in
          do_term_or_formula bound true right
            (do_term_or_formula bound false left table)
        end
      else if is_cond term then
        let
          val (condition, then_branch, else_branch) = dest_cond term
          val table' = do_formula bound condition table
          val table'' =
            do_term_or_formula bound false then_branch table'
        in
          do_term_or_formula bound false else_branch table''
        end
      else if is_res_forall term then
        do_restricted dest_res_forall bound term table
      else if is_res_exists term then
        do_restricted dest_res_exists bound term table
      else do_term_ext bound false term table

    and do_quantifier dest bound term table =
      let val (variable, body) = dest term in
        do_formula (variable :: bound) body table
      end

    and do_restricted dest bound term table =
      let
        val (variable, restriction, body) = dest term
        val restricted = mk_comb (restriction, variable)
        val body_bound = variable :: bound
      in
        do_formula body_bound body
          (do_formula body_bound restricted table)
      end

    val with_theory =
      add (pseudo_theory_name thy, (0, [])) initial
  in
    do_formula [] tm with_theory
  end

fun pconsts_of_table table =
  dfoldl
    (fn (name, ptypes, result) =>
      foldl (fn (ptype, entries) => (name, ptype) :: entries)
        result ptypes)
    [] table

fun pconsts_in_term thy tm =
  pconsts_of_table (add_pconsts_in_term thy tm (empty_pconst_table ()))

fun pconst_hyper_mem match table (name, ptype) =
  case Redblackmap.peek (table, name) of
      NONE => false
    | SOME ptypes => List.exists (fn other => match (ptype, other)) ptypes

fun empty_frequency_table () = dempty String.compare

fun increment_frequency (name, ptype) table =
  let
    val counts =
      case Redblackmap.peek (table, name) of
          SOME old => old
        | NONE => dempty ptype_compare
    val count =
      case Redblackmap.peek (counts, ptype) of
          SOME old => old
        | NONE => 0
  in
    dadd name (dadd ptype (count + 1) counts) table
  end

fun count_term_consts bound (tm, table) =
  let val (head, arguments) = strip_comb tm in
    if is_const head then
      foldl (count_term_consts bound)
        (increment_frequency (const_ptype head) table) arguments
    else if is_var head then
      foldl (count_term_consts bound)
        (if List.exists (fn variable => aconv variable head) bound then table
         else increment_frequency (free_ptype head) table)
        arguments
    else if is_abs head then
      let
        val (variable, body) = dest_abs head
        val table' = count_term_consts (variable :: bound) (body, table)
      in
        foldl (count_term_consts bound) table' arguments
      end
    else foldl (count_term_consts bound) table arguments
  end

fun count_fact ((thy, term), table) =
  count_term_consts []
    (term, increment_frequency (pseudo_theory_name thy, (0, [])) table)

fun count_fact_consts facts =
  foldl count_fact (empty_frequency_table ()) facts

(* One real-term decomposition supplies both projections. These views live
   for one fact only; raw multiplicities are accumulated while building them.
   Formula routing subsequently reads the opened binders and typed heads. *)
datatype projection_head =
    ProjectConst of pconst
  | ProjectVar of term * pconst option
  | ProjectAbs of term * projection_view
  | ProjectOther
and projection_view = ProjectView of
  {term : term, head : projection_head, arguments : projection_view list}

fun projection_view raw bound tm frequency =
  let
    val (head, arguments) = strip_comb tm
    val (projected_head, frequency) =
      if is_const head then
        let val p = const_ptype head
        in (ProjectConst p,
            if raw then increment_frequency p frequency else frequency) end
      else if is_var head then
        let
          val p = if List.exists (fn v => aconv v head) bound then NONE
                  else SOME (free_ptype head)
        in (ProjectVar (head, p),
            case (raw, p) of (true, SOME p) => increment_frequency p frequency
              | _ => frequency) end
      else if is_abs head then
        let
          val (variable, body) = dest_abs head
          val (body, frequency) =
            projection_view raw (variable :: bound) body frequency
        in (ProjectAbs (variable, body), frequency) end
      else (ProjectOther, frequency)
    fun project_arguments [] frequency result = (rev result, frequency)
      | project_arguments (argument :: rest) frequency result =
          let val (view, frequency) =
                projection_view raw bound argument frequency
          in project_arguments rest frequency (view :: result) end
    val (arguments, frequency) = project_arguments arguments frequency []
  in (ProjectView {term = tm, head = projected_head, arguments = arguments},
      frequency) end

fun project_fact thy tm frequency =
  let
    val theory = (pseudo_theory_name thy, (0, []))
    val (view, frequency) = projection_view true [] tm
      (increment_frequency theory frequency)
    fun term_of (ProjectView {term, ...}) = term
    fun feature_view bound term =
      #1 (projection_view false bound term (empty_frequency_table ()))
    fun add p table = add_pconst_to_table p table
    fun do_term bound (view, table) = do_term_ext bound false view table
    and do_term_ext bound ext_arg
        (ProjectView {head, arguments, ...}) table =
      let
        val table = case head of
            ProjectConst (p as (name, _)) =>
              if set_const name orelse irrelevant_const name then table
              else add p table
          | ProjectVar (variable, cached) =>
              if List.exists (fn v => aconv v variable) bound then table
              else add (case cached of SOME p => p
                         | NONE => free_ptype variable) table
          | ProjectAbs (variable, body) =>
              let
                val table = if null arguments andalso not ext_arg then
                    add (pseudo_abs_name,
                      (order_of_type (type_of variable) + 1, [])) table
                  else table
              in do_term (variable :: bound) (body, table) end
          | ProjectOther => table
      in foldl (do_term bound) table arguments end
    and do_term_or_formula bound ext_arg view table =
      if type_of (term_of view) = Type.bool then do_formula bound view table
      else do_term_ext bound ext_arg view table
    and do_formula bound
        (view as ProjectView {term, arguments, ...}) table =
      if is_forall term then do_quantifier dest_forall bound view table
      else if is_exists term then do_quantifier dest_exists bound view table
      else if is_exists1 term then do_quantifier dest_exists1 bound view table
      else if is_imp_only term orelse is_conj term orelse is_disj term then
        (case arguments of [left, right] =>
            do_formula bound right (do_formula bound left table)
          | _ => raise Fail "MePo projection: binary formula")
      else if is_neg term then
        (case arguments of [operand] => do_formula bound operand table
          | _ => raise Fail "MePo projection: negation")
      else if is_eq term then
        (case arguments of [left, right] =>
            do_term_or_formula bound true right
              (do_term_or_formula bound false left table)
          | _ => raise Fail "MePo projection: equality")
      else if is_cond term then
        (case arguments of [condition, left, right] =>
            do_term_or_formula bound false right
              (do_term_or_formula bound false left
                (do_formula bound condition table))
          | _ => raise Fail "MePo projection: conditional")
      else if is_res_forall term then
        do_restricted dest_res_forall bound view table
      else if is_res_exists term then
        do_restricted dest_res_exists bound view table
      else do_term_ext bound false view table
    and do_quantifier dest bound
        (ProjectView {term, arguments, ...}) table =
      case arguments of
          [ProjectView {head = ProjectAbs (variable, body),
                        arguments = [], ...}] =>
            do_formula (variable :: bound) body table
        | _ => let val (variable, body) = dest term
                   val bound = variable :: bound
               in do_formula bound (feature_view bound body) table end
    and do_restricted dest bound
        (ProjectView {term, arguments, ...}) table =
      case arguments of
          [ProjectView {term = restriction_term,
             head, arguments = operands},
           ProjectView {head = ProjectAbs (variable, body),
                        arguments = [], ...}] =>
            let
              val bound = variable :: bound
              (* Only features see this application. Raw counting already
                 visited the real restriction in its outer scope. *)
              val argument = ProjectView {term = variable,
                head = ProjectVar (variable, NONE), arguments = []}
              val restricted = ProjectView
                {term = mk_comb (restriction_term, variable), head = head,
                 arguments = operands @ [argument]}
            in do_formula bound body (do_formula bound restricted table) end
        | _ => let
            val (variable, restriction, body) = dest term
            val bound = variable :: bound
            val restricted = feature_view bound (mk_comb (restriction,variable))
          in do_formula bound (feature_view bound body)
               (do_formula bound restricted table) end
    val features = do_formula [] view
      (add theory (empty_pconst_table ()))
  in (pconsts_of_table features, frequency) end

fun pconst_freq match table (name, ptype) =
  case Redblackmap.peek (table, name) of
      NONE => 0
    | SOME counts =>
        dfoldl
          (fn (other, count, total) =>
            if match (ptype, other) then total + count else total)
          0 counts

fun frequency_entries table =
  dfoldl
    (fn (name, counts, result) =>
      dfoldl (fn (ptype, count, entries) =>
        ((name, ptype), count) :: entries) result counts)
    [] table

fun pow_int _ 0 = 1.0
  | pow_int base exponent =
      if exponent > 0 then base * pow_int base (exponent - 1)
      else pow_int base (exponent + 1) / base

fun rel_weight_for _ frequency =
  1.0 + 2.0 / Math.ln (Real.fromInt frequency + 1.0)

fun irrel_weight_for
      ({worse_irrel_freq, higher_order_irrel_weight, ...} : fudge)
      order frequency =
  let
    val k = Real.ceil worse_irrel_freq
    val weight =
      if frequency < k then
        Math.ln (Real.fromInt (frequency + 1)) /
        Math.ln worse_irrel_freq
      else
        rel_weight_for order frequency / rel_weight_for order k
  in
    weight * pow_int higher_order_irrel_weight (order - 1)
  end

fun is_global_const name = String.isSubstring "$" name

fun generic_pconst_weight local_multiplier abs_weight theory_weight
      chained_weight weight_for match frequency_table chained_table
      (pconst as (name, (order, _))) =
  if name = pseudo_abs_name then abs_weight
  else if String.isPrefix "%thy%" name then theory_weight
  else
    let
      val locality = if is_global_const name then 1.0 else local_multiplier
      val frequency = pconst_freq match frequency_table pconst
      val chained =
        if chained_weight < 1.0 andalso
           pconst_hyper_mem match_ptype chained_table pconst
        then chained_weight
        else 1.0
    in
      locality * weight_for order frequency * chained
    end

fun rel_pconst_weight
      ({local_const_multiplier, abs_rel_weight,
        theory_const_rel_weight, ...} : fudge) frequency_table pconst =
  generic_pconst_weight local_const_multiplier abs_rel_weight
    theory_const_rel_weight 0.0 rel_weight_for match_ptype
    frequency_table (empty_pconst_table ()) pconst

fun swapped_match (left, right) = match_ptype (right, left)

fun irrel_pconst_weight
      (fudge as
       {local_const_multiplier, abs_irrel_weight,
        theory_const_irrel_weight, chained_const_irrel_weight, ...})
      frequency_table chained_table pconst =
  generic_pconst_weight local_const_multiplier abs_irrel_weight
    theory_const_irrel_weight chained_const_irrel_weight
    (irrel_weight_for fudge) swapped_match frequency_table chained_table
    pconst

(* HOL4 exposes simp and locality statures.  The archived Intro, Elim, Assum,
   and Chained bonus cases have no corresponding fact source here. *)
fun stature_bonus ({simp_bonus, local_bonus, ...} : fudge)
      ({simp, local_, ...} : hhStature.stature) =
  if simp then simp_bonus else if local_ then local_bonus else 0.0

fun pconst_mem match pconsts (name, ptype) =
  List.exists
    (fn (other_name, other_ptype) =>
      name = other_name andalso match (ptype, other_ptype))
    pconsts

fun odd_const_name name =
  name = pseudo_abs_name orelse String.isPrefix "%thy%" name

fun fact_weight fudge stature frequency_table rel_table chained_table
      fact_pconsts =
  let
    val (relevant, rest) =
      List.partition (pconst_hyper_mem match_ptype rel_table) fact_pconsts
    val irrelevant =
      List.filter
        (not o pconst_hyper_mem swapped_match rel_table) rest
  in
    if null relevant then 0.0
    else if List.all (odd_const_name o fst) (relevant @ irrelevant) then 0.0
    else
      let
        val irrelevant' =
          List.filter (not o pconst_mem swapped_match relevant) irrelevant
        val rel_weight =
          foldl
            (fn (pconst, total) =>
              total + rel_pconst_weight fudge frequency_table pconst)
            0.0 relevant
        val irrel_weight =
          foldl
            (fn (pconst, total) =>
              total + irrel_pconst_weight fudge frequency_table
                chained_table pconst)
            (~ (stature_bonus fudge stature)) irrelevant'
        val result = rel_weight / (rel_weight + irrel_weight)
      in
        if Real.isFinite result then result else 0.0
      end
  end

val split_at = part_n

fun take count items = #1 (split_at count items)

fun take_most_relevant (fudge : fudge)
      {max_facts, remaining_max, candidates} =
  let
    val ratio =
      Real.fromInt remaining_max / Real.fromInt max_facts
    val imperfect_limit =
      Real.ceil (Math.pow (#max_imperfect fudge,
        Math.pow (ratio, #max_imperfect_exp fudge)))
    val sorted = Listsort.sort
      (fn ((_, left), (_, right)) => Real.compare (right, left))
      candidates
    fun split_perfect (prefix, []) = (rev prefix, [])
      | split_perfect (prefix, items as (item as (_, weight)) :: rest) =
          if weight > #perfect_threshold fudge then
            split_perfect (item :: prefix, rest)
          else (rev prefix, items)
    val (perfect, imperfect) = split_perfect ([], sorted)
    val (best_imperfect, later_imperfect) =
      split_at imperfect_limit imperfect
    val (accepted, overflow) =
      split_at remaining_max (perfect @ best_imperfect)
  in
    (accepted, overflow @ later_imperfect)
  end

fun purge_hopeless (fudge : fudge) iteration weighted =
  if iteration = #hopeless_iter fudge then
    List.filter
      (fn (_, weight) => weight >= #hopeless_threshold fudge) weighted
  else weighted

val special_set_thmids =
  ["pred_setTheory.SPECIFICATION",
   "pred_setTheory.GSPECIFICATION", "boolTheory.IN_DEF"]
val ext_thmid = "boolTheory.EQ_EXT"

type cached_fact =
  {thmid : string, theory : string, concl : term,
   pconsts : pconst list, stature : hhStature.stature,
   indices : (int * int list) list, score_id : int}

type context =
  {current_theory : string, facts : cached_fact list,
   hopeful : (cached_fact * real option) list,
   special_facts : cached_fact list,
   frequency_table : frequency_table,
   weights : (pconst * real * real) vector,
   weights_by_name : (string, int list) Redblackmap.dict,
   score_count : int}

type captured_fact =
  {thmid : string, theory : string, concl : term,
   stature : hhStature.stature}

fun cache_fact {thmid, theory, concl, stature} =
  (hhReadinessMetrics.checkpoint ();
   {thmid = thmid, theory = theory, concl = concl,
    pconsts = pconsts_in_term theory concl, stature = stature,
    indices = [], score_id = 0})

fun frequency_of_facts facts =
  count_fact_consts (map (fn fact => (#theory fact, #concl fact)) facts)

fun compile current cached frequency_table =
  let
    fun compare ((n, t), (n', t')) =
      case String.compare (n, n') of EQUAL => ptype_compare (t, t')
        | result => result
    (* Repeated typed symbols need not copy persistent tree paths. Retain
       the last EQUAL key just as insert did, then freeze in exact order. *)
    val all = ref (dempty compare)
    fun remember p = case Redblackmap.peek (!all, p) of
        SOME latest => latest := p
      | NONE => all := dadd p (ref p) (!all)
    val _ = app (fn fact => app remember (#pconsts fact)) cached
    val features = Redblackmap.foldr
      (fn (_, latest, result) => !latest :: result) [] (!all)
    fun number [] _ = []
      | number (p :: ps) i = (p, i) :: number ps (i + 1)
    (* The fold above is already sorted, with the last EQUAL key retained.
       Preserve feature IDs without rebuilding persistent insertion paths. *)
    val numbered = Redblackmap.fromOrderedList compare (number features 0)
    (* Ordered feature IDs determine every shadow and summation position.
       Sharing their immutable indices keeps all fact/alias payloads intact. *)
    val profiles = ref (dempty (list_compare Int.compare))
    val profile_count = ref 0
    val scores = ref (dempty (pair_compare (Int.compare,Int.compare)))
    val score_count = ref 0
    fun with_indices
        ({thmid, theory, concl, pconsts, stature, ...} : cached_fact) =
      let
        val ids = map (fn p => (p, dfind p numbered)) pconsts
        fun index (p as (name, ty), i) =
          (i, List.mapPartial (fn ((name', ty'), j) =>
            if i <> j andalso name = name' andalso match_ptype (ty', ty)
            then SOME j else NONE) ids)
        val key = map #2 ids
        val (profile, indices) = case Redblackmap.peek (!profiles, key) of
            SOME saved => saved
          | NONE => let
              val saved = (!profile_count, map index ids)
              val _ = profile_count := !profile_count + 1
              val _ = profiles := dadd key saved (!profiles)
            in saved end
        (* The default scorer observes precisely this stature precedence;
           definition/induction metadata remains on each original fact. *)
        val bonus = if #simp stature then 0
                    else if #local_ stature then 1 else 2
        val score_key = (profile, bonus)
        val score_id = case Redblackmap.peek (!scores, score_key) of
            SOME i => i
          | NONE => let
              val i = !score_count
              val _ = score_count := i + 1
              val _ = scores := dadd score_key i (!scores)
            in i end
      in
        {thmid = thmid, theory = theory, concl = concl, pconsts = pconsts,
         stature = stature, indices = indices, score_id = score_id}
      end
    val weights = Vector.fromList (map (fn p =>
      (p, rel_pconst_weight default_fudge frequency_table p,
       irrel_pconst_weight default_fudge frequency_table
         (empty_pconst_table ()) p)) features)
    val name_indices = Vector.foldli
      (fn (i, ((name, _), _, _), table) =>
        case Redblackmap.peek (table, name) of
            SOME indices => (indices := i :: !indices; table)
          | NONE => dadd name (ref [i]) table)
      (dempty String.compare) weights
    (* Freeze local cells; vector visitation/prepending retains descending
       feature-ID order within each name. No mutable index escapes. *)
    val weights_by_name = Redblackmap.map
      (fn (_, indices) => !indices) name_indices
  in
    let val facts = map with_indices cached
    in {current_theory = current, facts = facts,
     hopeful = List.mapPartial (fn fact =>
       if null (#pconsts fact) then NONE else SOME (fact, NONE)) facts,
     special_facts = List.filter (fn fact =>
       #thmid fact = ext_thmid orelse
       List.exists (equal (#thmid fact)) special_set_thmids) facts,
     frequency_table = frequency_table, weights = weights,
     weights_by_name = weights_by_name, score_count = !score_count} end
  end

fun make_context {current_theory, facts} =
  let
    fun project ({thmid, theory, concl, stature}, (cached, frequency)) =
      let
        val _ = hhReadinessMetrics.checkpoint ()
        val (pconsts, frequency) = project_fact theory concl frequency
        val fact = {thmid = thmid, theory = theory, concl = concl,
          pconsts = pconsts, stature = stature, indices = [], score_id = 0}
      in (fact :: cached, frequency) end
    val (cached, frequency) = foldl project ([],empty_frequency_table ()) facts
  in compile current_theory (rev cached) frequency end

(* Worker-facing constructor.  All theorem values and classification have
   already been captured by the foreground owner; this path never performs a
   DB or namespace lookup. *)
fun make_context_from_captured
      {current_theory, facts : captured_fact list} =
  make_context {current_theory = current_theory, facts = facts}

val create_context_from_captured = make_context_from_captured

fun theory_of_thmid thmid =
  case total (split_string "Theory.") thmid of
      SOME (theory, _) => theory
    | NONE => Theory.current_theory ()

fun create_context_for current (_, thm_features) statures =
  let
    fun fetch (thmid, _) =
      case total mlThmData.thm_of_name thmid of
          SOME (SOME (_, theorem)) =>
            SOME
              {thmid = thmid, theory = theory_of_thmid thmid,
               concl = Thm.concl theorem,
               stature = hhStature.stature_of statures thmid}
        | _ => NONE
  in
    make_context
      {current_theory = current,
       facts = List.mapPartial fetch thm_features}
  end

fun create_context thmdata statures =
  create_context_for (Theory.current_theory ()) thmdata statures

fun context_thmids ({facts, ...} : context) = map #thmid facts

fun restrict_context ({current_theory, facts, ...} : context) thmids =
  let
    val wanted =
      foldl (fn (thmid, set) => dadd thmid () set)
        (dempty String.compare) thmids
    val restricted =
      List.filter (fn fact => dmem (#thmid fact) wanted) facts
  in
    compile current_theory restricted (frequency_of_facts restricted)
  end

fun add_fact_pconsts fact table =
  foldl (fn (pconst, result) => add_pconst_to_table pconst result)
    table (#pconsts fact)

fun table_name_changed old_table new_table name =
  case (Redblackmap.peek (old_table, name),
        Redblackmap.peek (new_table, name)) of
      (NONE, NONE) => false
    | (SOME left, SOME right) =>
        not (length left = length right andalso
          List.all
            (fn entry => List.exists
              (fn entry' => ptype_eq (entry, entry')) right) left)
    | _ => true

fun widely_irrelevant name =
  irrelevant_const name orelse
  List.exists (fn logical => name = logical)
    ["bool$!", "bool$?", "bool$?!", "bool$RES_FORALL",
     "bool$RES_EXISTS"]

fun could_benefit_from_ext facts =
  let
    fun consider term table =
      let
        fun walk tm result =
          case result of
              NONE => NONE
            | SOME arities =>
                let val (head, operands) = strip_comb tm in
                  if is_const head then
                    let
                      val name = #Thy (dest_thy_const head) ^ "$" ^
                        #Name (dest_thy_const head)
                      val arity = length operands
                      val arities' =
                        if widely_irrelevant name then SOME arities
                        else
                          (case Redblackmap.peek (arities, name) of
                               NONE => SOME (dadd name arity arities)
                             | SOME old =>
                                 if old = arity then SOME arities else NONE)
                    in
                      foldl
                        (fn (operand, state) => walk operand state)
                        arities' operands
                    end
                  else
                    foldl
                      (fn (operand, state) => walk operand state)
                      (SOME arities) operands
                end
      in
        walk term table
      end
  in
    case foldl
      (fn (fact, table) => consider (#concl fact) table)
      (SOME (dempty String.compare)) facts of
        NONE => true
      | SOME _ => false
  end

fun term_uses_const wanted term =
  let
    fun uses tm =
      let val (head, arguments) = strip_comb tm in
        (is_const head andalso
         let val {Thy, Name, ...} = dest_thy_const head in
           Thy ^ "$" ^ Name = wanted
         end) orelse List.exists uses arguments orelse
        (is_abs head andalso uses (#2 (dest_abs head)))
      end
  in
    uses term
  end


fun insert_special_facts (fudge : fudge) max_facts all_facts goal_terms
      accepted =
  let
    val uses_set =
      List.exists
        (fn term => term_uses_const "bool$IN" term orelse
                    term_uses_const "pred_set$GSPEC" term)
        (goal_terms @ map #concl accepted)
    val wanted =
      (if could_benefit_from_ext accepted then [ext_thmid] else []) @
      (if uses_set then special_set_thmids else [])
    fun wanted_thmid thmid = List.exists (fn item => item = thmid) wanted
    val add = take max_facts
      (List.filter (wanted_thmid o #thmid) all_facts)
    val without = List.filter (not o wanted_thmid o #thmid) accepted
    val trimmed = take (max_facts - length add) without
    val (prefix, after) = split_at (#special_fact_index fudge) trimmed
  in
    prefix @ add @ after
  end

fun mepo_rank_with_fudge (fudge : fudge)
      ({current_theory, facts, frequency_table, ...} : context)
      (assumptions, conclusion) max_facts =
  if max_facts <= 0 orelse null facts then []
  else
    let
      val chained_table =
        foldl
          (fn (term, table) =>
            add_pconsts_in_term current_theory term table)
          (empty_pconst_table ()) assumptions
      val goal_table0 =
        foldl
          (fn (term, table) =>
            add_pconsts_in_term current_theory term table)
          (empty_pconst_table ()) (assumptions @ [conclusion])
      fun has_significant_pconst table =
        List.exists (not o odd_const_name o fst) (pconsts_of_table table)
      val goal_table =
        if not (has_significant_pconst goal_table0) then
          foldl
            (fn (fact, table) =>
              if #theory fact = current_theory then
                add_fact_pconsts fact table
              else table)
            (empty_pconst_table ()) facts
        else goal_table0
      val hopeful =
        List.mapPartial
          (fn fact =>
            if null (#pconsts fact) then NONE
            else SOME (fact, NONE : real option)) facts
      val decay = Math.pow
        ((1.0 - #fact_threshold1 fudge) /
         (1.0 - #fact_threshold0 fudge),
         1.0 / Real.fromInt (max_facts + 1))

      fun iter iteration remaining threshold rel_table hopeless hopeful =
        let
          val hopeless' =
            purge_hopeless fudge iteration hopeless
          fun scan candidates rejects [] =
                if null candidates then
                  if iteration = 0 andalso
                     threshold >= #ridiculous_threshold fudge
                  then
                    iter 0 max_facts
                      (threshold / #threshold_divisor fudge)
                      rel_table hopeless' hopeful
                  else []
                else
                  let
                    val (accepted_candidates, unaccepted) =
                      take_most_relevant fudge
                        {max_facts = max_facts,
                         remaining_max = remaining,
                         candidates = candidates}
                    val accepted = map (#1 o #1) accepted_candidates
                    val rel_table' =
                      foldl
                        (fn (fact, table) => add_fact_pconsts fact table)
                        rel_table accepted
                    fun dirty fact =
                      List.exists
                        (fn (name, _) =>
                          table_name_changed rel_table rel_table' name)
                        (#pconsts fact)
                    fun reconsider ((fact, weight), (hope, lost)) =
                      if dirty fact then ((fact, NONE) :: hope, lost)
                      else (hope, (fact, weight) :: lost)
                    val (dirty_rejects, clean_rejects) =
                      foldl reconsider ([], []) (rejects @ hopeless')
                    val overflow = map
                      (fn ((fact, _), weight) =>
                        (fact, if dirty fact then NONE else SOME weight))
                      unaccepted
                    val next_hopeful = overflow @ dirty_rejects
                    val threshold' =
                      1.0 - (1.0 - threshold) *
                        Math.pow (decay, Real.fromInt (length accepted))
                    val remaining' = remaining - length accepted
                  in
                    accepted @
                    (if remaining' = 0 then []
                     else iter (iteration + 1) remaining' threshold'
                       rel_table' clean_rejects next_hopeful)
                  end
            | scan candidates rejects ((fact, cached) :: rest) =
                let
                  val weight =
                    case cached of
                        SOME value => value
                      | NONE => fact_weight fudge (#stature fact)
                          frequency_table rel_table chained_table
                          (#pconsts fact)
                in
                  if weight >= threshold then
                    scan (((fact, #pconsts fact), weight) :: candidates)
                      rejects rest
                  else scan candidates ((fact, weight) :: rejects) rest
                end
        in
          scan [] [] hopeful
        end

      val accepted = iter 0 max_facts (#fact_threshold0 fudge)
        goal_table [] hopeful
      val with_specials = insert_special_facts fudge max_facts facts
        (conclusion :: assumptions) accepted
    in
      map #thmid (take max_facts with_specials)
    end

fun rank_with (fudge : fudge) prepare prepare_dirty
      ({current_theory, facts, hopeful, special_facts, ...} : context)
      (assumptions, conclusion) max_facts =
  if max_facts <= 0 orelse null facts then []
  else
    let
      val chained_table =
        foldl
          (fn (term, table) =>
            add_pconsts_in_term current_theory term table)
          (empty_pconst_table ()) assumptions
      val goal_table0 =
        foldl
          (fn (term, table) =>
            add_pconsts_in_term current_theory term table)
          (empty_pconst_table ()) (assumptions @ [conclusion])
      fun has_significant_pconst table =
        List.exists (not o odd_const_name o fst) (pconsts_of_table table)
      val goal_table =
        if not (has_significant_pconst goal_table0) then
          foldl
            (fn (fact, table) =>
              if #theory fact = current_theory then
                add_fact_pconsts fact table
              else table)
            (empty_pconst_table ()) facts
        else goal_table0
      val decay = Math.pow
        ((1.0 - #fact_threshold1 fudge) /
         (1.0 - #fact_threshold0 fudge),
         1.0 / Real.fromInt (max_facts + 1))

      fun iter iteration remaining threshold rel_table hopeless hopeful =
        let
          val hopeless' =
            purge_hopeless fudge iteration hopeless
          val weight_of = prepare rel_table chained_table
          fun scan candidates rejects [] =
                if null candidates then
                  if iteration = 0 andalso
                     threshold >= #ridiculous_threshold fudge
                  then
                    iter 0 max_facts
                      (threshold / #threshold_divisor fudge)
                      rel_table hopeless' hopeful
                  else []
                else
                  let
                    val (accepted_candidates, unaccepted) =
                      take_most_relevant fudge
                        {max_facts = max_facts,
                         remaining_max = remaining,
                         candidates = candidates}
                    val accepted = map (#1 o #1) accepted_candidates
                    val remaining' = remaining - length accepted
                  in if remaining' = 0 then accepted else
                  let
                    val rel_table' =
                      foldl
                        (fn (fact, table) => add_fact_pconsts fact table)
                        rel_table accepted
                    val dirty = prepare_dirty rel_table rel_table'
                    fun reconsider ((fact, weight), (hope, lost)) =
                      if dirty fact then ((fact, NONE) :: hope, lost)
                      else (hope, (fact, weight) :: lost)
                    val (dirty_rejects, clean_rejects) =
                      foldl reconsider ([], []) (rejects @ hopeless')
                    val overflow = map
                      (fn ((fact, _), weight) =>
                        (fact, if dirty fact then NONE else SOME weight))
                      unaccepted
                    val next_hopeful = overflow @ dirty_rejects
                    val threshold' =
                      1.0 - (1.0 - threshold) *
                        Math.pow (decay, Real.fromInt (length accepted))
                  in
                    accepted @ iter (iteration + 1) remaining' threshold'
                      rel_table' clean_rejects next_hopeful
                  end
                  end
            | scan candidates rejects ((fact, cached) :: rest) =
                let
                  val weight =
                    case cached of
                        SOME value => value
                      | NONE => weight_of fact
                in
                  if weight >= threshold then
                    scan (((fact, #pconsts fact), weight) :: candidates)
                      rejects rest
                  else scan candidates ((fact, weight) :: rejects) rest
                end
        in
          scan [] [] hopeful
        end

      val accepted = iter 0 max_facts (#fact_threshold0 fudge)
        goal_table [] hopeful
      val with_specials = insert_special_facts fudge max_facts special_facts
        (conclusion :: assumptions) accepted
    in
      map #thmid (take max_facts with_specials)
    end

(* Each generation owns one mark array. Wrap clears only that array, so a
   score reset cannot erase this iteration's scheduling marks. *)
val test_generation_steps = ref 0

fun advance_generation (generation : Word8.word ref) stamps =
  let
    val reset = !generation = 0w255
    val stamp = if reset then 0w1 else Word8.+ (!generation,0w1)
    val _ = if reset then Word8Array.modify (fn _ => 0w0) stamps else ()
    val _ = generation := stamp
  in stamp end

(* Relevance tables only acquire entries, so both matching predicates are
   monotone. Forward relevance is final; a reverse match stays neutral
   until a forward match appears. *)
fun next_pconst_status rel p (old : Word8.word) =
  if old = 0w1 then old
  else if pconst_hyper_mem match_ptype rel p then 0w1
  else if old = 0w2 orelse pconst_hyper_mem swapped_match rel p then 0w2
  else 0w0

val test_score_misses = ref 0
val test_unchanged_scheduled = ref 0

val test_dirty_updates = ref ([] : (int * bool) list)

fun mepo_rank
    (context as {facts, weights, weights_by_name, score_count, ...} : context)
      goal max_facts =
  if max_facts <= 0 orelse null facts then [] else
  let
    (* Immutable context weights are shared; membership and dirty stamps
       belong to this request. Chaining fixes irrelevant weights once. *)
    val count = Vector.length weights
    (* Without assumptions, chaining cannot change ANY weight. Read the
       immutable context directly instead of copying the entire feature
       vector on every warm request. Keep the existing adjusted vector for
       nonempty chains, including its exact multiplication and matching. *)
    val irrelevant_weight =
      if null (#1 goal) then fn i => #3 (Vector.sub (weights, i))
      else
        let
          val chained = foldl (fn (tm, table) =>
            add_pconsts_in_term (#current_theory context) tm table)
            (empty_pconst_table ()) (#1 goal)
          val adjusted = RealVector.tabulate (count, fn i =>
            let val (p as (name, _), _, w) = Vector.sub (weights, i) in
              if not (odd_const_name name) andalso
                pconst_hyper_mem match_ptype chained p
              then w * #chained_const_irrel_weight default_fudge else w
            end)
        in fn i => RealVector.sub (adjusted, i) end
    (* 1 relevant, 0 irrelevant, 2 neutral (reverse match only). *)
    val status = Word8Array.array (count, 0w0)
    val initialized = ref false
    val dirty_stamps = Word8Array.array (count, 0w0)
    val score_stamps = Word8Array.array (score_count, 0w0)
    val score_values = RealArray.array (score_count, 0.0)
    val generation = ref (0w1 : Word8.word)
    val schedule_generation = ref (0w1 : Word8.word)
    fun update_status rel i =
      let
        val (p, _, _) = Vector.sub (weights, i)
        val old = Word8Array.sub (status, i)
        val next = next_pconst_status rel p old
      in
        if old = next then false
        else (Word8Array.update (status, i, next); true)
      end
    fun score (fact : cached_fact) =
      let
        fun sum [] r ir has_rel significant =
              (r, ir, has_rel, significant)
          | sum ((i, shadows) :: rest) r ir has_rel significant =
              let
                val state = Word8Array.sub (status, i)
                (* Inspect only visited features until significance is
                   known; no request-sized copy of invariant flags. *)
                val significant' = significant orelse
                  (state <> 0w2 andalso
                   not (odd_const_name (#1 (#1 (Vector.sub (weights, i))))))
              in
                if state = 0w1 then
                  sum rest (r + #2 (Vector.sub (weights, i))) ir
                    true significant'
                else if state = 0w2 orelse List.exists
                  (fn j => Word8Array.sub (status, j) = 0w1) shadows
                then sum rest r ir has_rel significant'
                else sum rest r (ir + irrelevant_weight i)
                  has_rel significant'
              end
        val (r, ir, has_rel, significant) = sum (#indices fact) 0.0
          (~ (stature_bonus default_fudge (#stature fact))) false false
      in
        if has_rel andalso significant then
          let val result = r / (r + ir)
          in if Real.isFinite result then result else 0.0 end
        else 0.0
      end
    (* Without a relevant feature the original sum unconditionally returns
       zero. Its reads and arithmetic are pure; avoid summing irrelevant
       weights for these facts. Eligible facts keep the exact old sum. *)
    fun eligible_score (fact : cached_fact) =
      (test_score_misses := !test_score_misses + 1;
      if List.exists (fn (i, _) => Word8Array.sub (status, i) = 0w1)
          (#indices fact)
      then score fact else 0.0)
    fun memo_score (fact : cached_fact) =
      let val i = #score_id fact in
        if Word8Array.sub (score_stamps, i) = !generation then
          RealArray.sub (score_values, i)
        else let
          val value = eligible_score fact
          val _ = RealArray.update (score_values, i, value)
          val _ = Word8Array.update (score_stamps, i, !generation)
        in value end
      end
    fun prepare rel _ =
      (if !initialized then () else
         (dfoldl (fn (name, _, ()) =>
            case Redblackmap.peek (weights_by_name, name) of
                NONE => ()
              | SOME indices => List.app
                  (fn i => ignore (update_status rel i)) indices) () rel;
          initialized := true);
       memo_score)
    fun prepare_dirty old new =
      let
        val schedule_stamp = advance_generation schedule_generation dirty_stamps
        val stamp = ref NONE
        val test_changes = ref 0
        fun mark i =
          (Word8Array.update (dirty_stamps, i, schedule_stamp);
           if update_status new i then let
            val _ = test_changes := !test_changes + 1
            (* Score reuse observes numeric inputs; scheduling also observes
               name growth even when every numeric status stays unchanged. *)
            val _ = case !stamp of
                SOME current => current
              | NONE => let
                  val _ = test_generation_steps :=
                    !test_generation_steps + 1
                  val current = advance_generation generation
                    score_stamps
                  val _ = stamp := SOME current
                in current end
           in () end else
             test_unchanged_scheduled := !test_unchanged_scheduled+1)
        (* add_fact_pconsts only prepends genuinely new entries. Thus equal
           bucket lengths mean unchanged membership in this production path;
           the generic table comparison and legacy scorer stay unchanged. *)
        val _ = dfoldl (fn (name, ptypes, ()) =>
          if (case Redblackmap.peek (old, name) of
                  NONE => true
                | SOME previous => length previous <> length ptypes) then
            (case Redblackmap.peek (weights_by_name, name) of
                 NONE => ()
               | SOME indices => List.app mark indices)
          else ()) () new
        val _ = test_dirty_updates :=
          (!test_changes, Option.isSome (!stamp)) :: !test_dirty_updates
      in fn (fact : cached_fact) => List.exists
          (fn (i, _) => Word8Array.sub (dirty_stamps, i) = schedule_stamp)
          (#indices fact)
      end
  in
    rank_with default_fudge prepare prepare_dirty context goal max_facts
  end


end
