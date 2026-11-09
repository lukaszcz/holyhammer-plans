open HolKernel boolLib

local
  open aiLib testutils

  fun old_const_string tm =
    let val {Thy,Name,...} = dest_thy_const tm in
      Name ^ "." ^ Thy ^ ".c"
    end
  fun old_consts tm =
    map old_const_string (mk_term_set (find_terms is_const tm))
  fun old_vars tm =
    map (fn t => fst (dest_var t) ^ ".v")
      (mk_term_set (find_terms is_var tm))
  fun old_type ty =
    if is_vartype ty then "T"
    else
      let
        val {Args,Thy,Tyop} = dest_thy_type ty
        val name = Tyop ^ "." ^ Thy ^ ".t"
      in
        if null Args then name
        else "(" ^ name ^ String.concatWith " " (map old_type Args) ^ ")"
      end
  fun old_types tm =
    map old_type (mk_fast_set Type.compare
      (map type_of (find_terms (fn t => is_const t orelse is_var t) tm)))
  fun old_atoms tm =
    if is_eq tm andalso type_of (lhs tm) = bool then
      old_atoms (lhs tm) @ old_atoms (rhs tm)
    else if is_conj tm orelse is_disj tm orelse is_imp_only tm then
      old_atoms (lhand tm) @ old_atoms (rand tm)
    else if is_neg tm then old_atoms (rand tm)
    else if is_forall tm then old_atoms (snd (dest_forall tm))
    else if is_exists tm then old_atoms (snd (dest_exists tm))
    else [tm]
  fun old_zero tm =
    if is_var tm then "A"
    else if is_const tm then old_const_string tm
    else if is_comb tm then
      "(" ^ old_zero (rator tm) ^ " " ^ old_zero (rand tm) ^ ")"
    else if is_abs tm then "(Abs " ^ old_zero (snd (dest_abs tm)) ^ ")"
    else raise Fail "old_zero"
  fun old_subterms tm =
    map old_zero (mk_term_set (List.concat
      (map (find_terms (fn _ => true)) (old_atoms tm))))
  fun old_term b tm =
    if not b orelse term_size tm > 2000 then old_consts tm
    else old_subterms tm @ old_consts tm @ old_vars tm @ old_types tm
  fun old_goal b (asl,w) =
    let
      val hs = map (fn s => s ^ ".h")
        (List.concat (map (old_term b) asl))
      val ws = map (fn s => s ^ ".w") (old_term b w)
    in
      mk_string_set (ws @ hs)
    end
  fun expect label p = if p then () else die label
  fun iter_app 0 _ t = t
    | iter_app n f t = iter_app (n - 1) f (mk_comb (f,t))
  fun shared_conjunction 0 tm = tm
    | shared_conjunction n tm =
        shared_conjunction (n - 1) (mk_conj (tm,tm))
in
  val _ = let
    val _ = tprint "Testing captured mlFeature extraction"
    val original = Context.snapshot ()
    val _ = new_theory "mlFeature_capture_selftest"
    val xa = mk_var ("capture_x", alpha)
    val xb = mk_var ("capture_x", bool)
    val ya = mk_var ("capture_y", alpha)
    val predicate = mk_var
      ("capture_predicate", mk_type ("fun", [alpha, bool]))
    val clash_body = mk_conj (mk_comb (predicate, xa), xb)
    val clash = mk_abs (xa, clash_body)
    val nested_body = mk_conj (mk_eq (xa, ya), xb)
    val nested = mk_abs (xa, mk_abs (ya, nested_body))
    val closure = rhs
      (concl (Thm.Beta (REFL (mk_comb (nested, ya)))))
    val quantified = mk_forall (xa, clash_body)
    val typed = mk_var ("typed", mk_type ("fun", [alpha, bool]))
    val fixture = ([clash, closure, typed], quantified)
    val boolfun = mk_var
      ("cutoff_f", mk_type ("fun", [bool, bool]))
    val shared = shared_conjunction 9 (mk_comb (predicate,xa))
    fun balanced 1 = T
      | balanced n =
          if n mod 2 = 0 then mk_comb (boolfun, balanced (n - 1))
          else let val half = balanced ((n - 1) div 2)
               in mk_conj (half,half) end
    val cutoff_below = mk_conj (shared, balanced 463)
    val cutoff_at = mk_conj (shared, balanced 464)
    val cutoff_above = mk_conj (shared, balanced 465)
    val typed_shared = mk_abs (xa, shared)
    val _ = expect "shared cutoff fixtures match HolKernel sizes"
      (term_size cutoff_below = 1999 andalso term_size cutoff_at = 2000
       andalso term_size cutoff_above = 2001 andalso
       term_size typed_shared = 1536)
    fun check_cutoff tm = let
      val goal = ([],tm)
      val expected = old_goal true goal
      val actual = mlFeature.sfea_of_goal true goal
      val captured = mlFeature.sfea_of_goal_in (Context.snapshot ()) true goal
    in actual = expected andalso mlFeature.captured_sfea captured = expected end
    val _ = expect "shared and typed cutoff features match legacy extractor"
      (List.all check_cutoff
        [cutoff_below,cutoff_at,cutoff_above,typed_shared] andalso
       mlFeature.sfea_of_goal true ([],cutoff_at) <>
         mlFeature.sfea_of_goal false ([],cutoff_at) andalso
       mlFeature.sfea_of_goal true ([],cutoff_above) =
         mlFeature.sfea_of_goal false ([],cutoff_above))
    exception CutoffCancelled
    val visited = ref 0
    fun cancel () =
      (visited := !visited + 1;
       if !visited = 300 then raise CutoffCancelled else ())
    val cancelled =
      ((mlFeature.sfea_of_goal_in_with_checkpoint cancel (Context.snapshot ())
          true ([],cutoff_above); false)
       handle CutoffCancelled => true)
    val _ = expect "large cutoff traversal remains cancellable"
      (cancelled andalso !visited = 300)
    val cutoff_goal = ([], iter_app 2001 boolfun T)
    val cutoff_abs_goal = ([], mk_abs (xa, iter_app 1998 boolfun clash_body))
    val initial = Context.snapshot ()
    val captured = mlFeature.sfea_of_goal_in initial true fixture
    val captured_cutoff =
      mlFeature.sfea_of_goal_in initial true cutoff_goal
    val captured_cutoff_abs =
      mlFeature.sfea_of_goal_in initial true cutoff_abs_goal
    val (_, cutoff_body) = dest_abs (#2 cutoff_abs_goal)
    val _ = expect "binder cutoff fixture exceeds 2000 term nodes"
      (term_size cutoff_body > 2000)
    val _ = expect "captured feature traversal changed"
      (mlFeature.captured_sfea captured = old_goal true fixture andalso
       mlFeature.captured_sfea captured =
         mlFeature.sfea_of_goal true fixture andalso
       mlFeature.captured_sfea captured_cutoff =
         old_goal true cutoff_goal andalso
       mlFeature.captured_sfea captured_cutoff_abs =
         old_goal true cutoff_abs_goal)
    val _ = expect "constant-only canonical feature changed"
      (mlFeature.sfea_of_goal false ([], T) = ["T.bool.c.w"])
    val _ = mlFeature.clean_goalsubfea_cache ()
    val cached_before = mlFeature.fea_of_goal_cached true fixture
    val _ = expect "initial cached features differ"
      (cached_before = mlFeature.fea_of_goal true fixture)
    val witness0 = mlFeature.captured_witness captured
    val _ = if Thm.kernelid = "stdknl" then
        expect "false fresh-name answer was not recorded"
          (List.exists
            (fn (s,b) => s = "capture_x'" andalso not b) witness0)
      else expect "experimental kernel queried fresh names" (null witness0)
    val _ = Theory.new_constant ("capture_x'", bool)
    val with_queried = Context.snapshot ()
    val cached_after = mlFeature.fea_of_goal_cached true fixture
    val _ = expect "cached features survived changed fresh-name answers"
      (cached_after = mlFeature.fea_of_goal true fixture andalso
       (Thm.kernelid <> "stdknl" orelse cached_before <> cached_after))
    val _ = Theory.new_constant ("capture_unrelated", bool)
    val with_unrelated = Context.snapshot ()
    val captured1 =
      mlFeature.sfea_of_goal_in with_queried true fixture
    val witness1 = mlFeature.captured_witness captured1
    fun direct_matches context mode =
      mlFeature.fea_of_goal_in context mode fixture =
        mk_fast_set Int.compare (map hash_string (mlFeature.captured_sfea
          (mlFeature.sfea_of_goal_in context mode fixture)))
    val _ = expect "direct binder features differ from captured context"
      (List.all (direct_matches initial) [true, false] andalso
       List.all (direct_matches with_queried) [true, false])
    val _ = if Thm.kernelid = "stdknl" then
        expect "fresh-name witness invalidation is incomplete"
          (not (mlFeature.witness_valid_in with_queried witness0) andalso
           not (mlFeature.witness_valid_in initial witness1) andalso
           mlFeature.witness_valid_in with_unrelated witness1 andalso
           mlFeature.captured_sfea captured <>
             mlFeature.captured_sfea captured1)
      else ()
    val _ = expect "captured extraction observed a live mutation"
      (mlFeature.captured_sfea
         (mlFeature.sfea_of_goal_in initial true fixture) =
       mlFeature.captured_sfea captured andalso
       mlFeature.captured_sfea
         (mlFeature.sfea_of_goal_in initial true cutoff_abs_goal) =
       mlFeature.captured_sfea captured_cutoff_abs)
    val xidentity = mk_abs (xa, xa)
    val yidentity = mk_abs (ya, ya)
    val _ = expect "exact fingerprint collapsed binder spelling"
      (aconv xidentity yidentity andalso
       mlFeature.feature_input_fingerprint ([], xidentity) <>
       mlFeature.feature_input_fingerprint ([], yidentity))
    val _ = mlFeature.clean_goalsubfea_cache ()
    val xgoal = ([], xidentity)
    val ygoal = ([], yidentity)
    val xfeatures = mlFeature.fea_of_goal_cached true xgoal
    val yfeatures = mlFeature.fea_of_goal_cached true ygoal
    val _ = expect "alpha-equivalent syntax poisoned feature cache"
      (aconv xidentity yidentity andalso xfeatures <> yfeatures andalso
       xfeatures = mlFeature.fea_of_goal true xgoal andalso
       yfeatures = mlFeature.fea_of_goal true ygoal)
    val _ = mlFeature.clean_goalcfea_cache ()
    val _ = expect "constant feature cache returned another goal's features"
      (mlFeature.fea_of_goal_cached false ([], T) =
         mlFeature.fea_of_goal false ([], T) andalso
       mlFeature.fea_of_goal_cached false ([], F) =
         mlFeature.fea_of_goal false ([], F))
    val prefix = String.implode (List.tabulate (1024, fn _ => #"x"))
    val names = ["a", "b", String.str (Char.chr 127),
                 String.str (Char.chr 128), String.str (Char.chr 255)]
    val long_vars = map (fn suffix => mk_var (prefix ^ suffix, bool)) names
    val long_goal = (long_vars @ long_vars, list_mk_conj long_vars)
    val long_consts = map (fn suffix => let
      val name = "TASK18_feature_" ^ prefix ^ suffix
      val _ = Theory.new_constant (name, bool)
    in mk_const (name, bool) end) names
    val constant_goal =
      (long_consts @ long_consts, list_mk_conj long_consts)
    val long_context = Context.snapshot ()
    fun exact_strings goal mode = let
      val expected = old_goal mode goal
      val bounded = mlFeature.sfea_of_goal_in long_context mode goal
    in mlFeature.sfea_of_goal mode goal = expected andalso
       mlFeature.captured_sfea bounded = expected andalso
       mlFeature.fea_of_goal_in long_context mode goal =
         mk_fast_set Int.compare (map hash_string expected)
    end
    val _ = expect "native feature sets changed common-prefix/byte ordering"
      (List.all (exact_strings long_goal) [true, false] andalso
       List.all (exact_strings constant_goal) [true, false])
    val constants = mlFeature.sfea_of_goal_in initial false fixture
    val _ = expect "mode is absent from captured variant identity"
      (mlFeature.captured_mode captured andalso
       not (mlFeature.captured_mode constants) andalso
       mlFeature.captured_extractor captured <>
         mlFeature.captured_extractor constants andalso
       mlFeature.captured_fingerprint captured <>
         mlFeature.captured_fingerprint constants)
  in
    Context.restore original;
    OK ()
  end
end

local
  open aiLib testutils
  fun require label condition = if condition then () else die label
  val saved_context = Context.snapshot ()
  fun run () = let
    val _ = tprint "Testing ancestor theorem-data cache freshness"
    val _ = new_theory "mlThmData_cache_selftest"
    val theory = hd (ancestry (current_theory ()))
    val first = ASSUME (mk_var ("TASK07_ancestor_feature_a", bool))
    val second = ASSUME (mk_var ("TASK07_ancestor_feature_b", bool))
    val replacement = ASSUME (mk_var ("TASK07_ancestor_feature_c", bool))
    val info : DB.thminfo = {private = false, loc = DB.Unknown, class = DB.Thm}
    fun bind name thm = DB.bindl theory [(name, thm, info)]
    fun rows () = #2 (mlThmData.create_thmdata ())
    fun lookup name data =
      List.find (fn (key,_) => key = theory ^ "Theory." ^ name) data
    val _ = mlThmData.clean_create_thmdata_cache ()
    val _ = bind "TASK07_ancestor_a" first
    val baseline = rows ()
    val original = DB.thms theory
    val _ = require "DB.thms did not preserve theorem identity"
      (ListPair.allEq (fn ((a,x),(b,y)) =>
         a = b andalso PolyML.pointerEq (x,y)) (original,DB.thms theory))
    val _ = require "first ancestor binding not admitted"
      (Option.isSome (lookup "TASK07_ancestor_a" baseline))
    val _ = bind "TASK07_ancestor_b" second
    val added = rows ()
    val _ = require "ancestor cache missed added binding"
      (Option.isSome (lookup "TASK07_ancestor_b" added))
    val _ = bind "TASK07_ancestor_b" replacement
    val rebound = rows ()
    val _ = require "ancestor cache reused rebound theorem features"
      (case lookup "TASK07_ancestor_b" rebound of
         SOME (_,features) => features = mlFeature.fea_of_goal true
           (dest_thm replacement) andalso
           features <> mlFeature.fea_of_goal true (dest_thm second)
       | NONE => false)
    val _ = bind "TASK07_ancestor_alias" first
    val aliased = rows ()
    val equal_names = List.filter (fn (name,_) =>
      name = theory ^ "Theory.TASK07_ancestor_a" orelse
      name = theory ^ "Theory.TASK07_ancestor_alias") aliased
    val _ = require "ancestor duplicate selection changed"
      (length equal_names = 1)
    val stale_var = mk_var ("TASK07_ancestor_stale_var", bool)
    val stale = Theory.new_axiom
      ("TASK07_ancestor_stale_axiom", mk_eq (stale_var, stale_var))
    val live = REFL stale_var
    val _ = Theory.delete_binding "TASK07_ancestor_stale_axiom"
    val _ = require "stale test axiom remained current"
      (not (uptodate_thm stale) andalso uptodate_thm live)
    val _ = bind "TASK07_stale_first_a" stale
    val _ = bind "TASK07_stale_first_b" live
    val pair_order = List.mapPartial (fn (name,_) =>
      if name = "TASK07_stale_first_a" orelse name = "TASK07_stale_first_b"
      then SOME name else NONE) (DB.thms theory)
    val _ = (case pair_order of
      ["TASK07_stale_first_a", "TASK07_stale_first_b"] => ()
    | ["TASK07_stale_first_b", "TASK07_stale_first_a"] =>
        (bind "TASK07_stale_first_b" stale;
         bind "TASK07_stale_first_a" live)
    | _ => die "stale test bindings missing")
    val stale_result = rows ()
    val _ = require "stale first row did not suppress duplicate"
      (not (Option.isSome (lookup "TASK07_stale_first_a" stale_result)) andalso
       not (Option.isSome (lookup "TASK07_stale_first_b" stale_result)))
  in OK () end
  val outcome = Exn.capture run ()
  val _ = Context.restore saved_context
  val _ = mlThmData.clean_create_thmdata_cache ()
  val _ = mlFeature.clean_goalsubfea_cache ()
  val _ = Exn.release outcome
in end

local open mlFeature mlMatrix mlNearestNeighbor mlNeuralNetwork
  mlTacticData mlThmData mlTreeNeuralNetwork mlReinforce in end

open aiLib psTermGen mlTreeNeuralNetwork;

(* operators *)
val vx = mk_var ("x",alpha);
val vy = mk_var ("y",alpha);
val vz = mk_var ("z",alpha);
val vf = mk_var  ("f", rpt_fun_type 3 alpha);
val vg = mk_var  ("g", rpt_fun_type 2 alpha);
val vhead = mk_var ("head_", rpt_fun_type 2 alpha);
val varl = [vx,vy,vz,vf,vg];

(* examples *)
val terml = gen_term varl (8,alpha);
fun test tm = can (find_term (fn x => term_eq x vx)) tm;
val (pos,neg) = partition test terml;
val (pos',neg') = (map_assoc (fn x => 1.0) pos, map_assoc (fn x => 0.0) neg);
val ex = map (fn (a,b) => [(mk_comb (vhead,a),[b])]) (pos' @ neg');
val (trainex,testex) = part_pct 0.9 (shuffle ex);

(* TNN *)
val nlayer = 1;
val dim = 16;
val randtnn = random_tnn_std (nlayer,dim) (vhead :: varl);

(* training *)
val trainparam =
  {ncore = 1, verbose = true, learning_rate = 0.02, batch_size = 16, nepoch = 2};
val schedule = [trainparam];
val tnn = train_tnn schedule randtnn (trainex,testex);

val trainparam =
  {ncore = 2, verbose = true, learning_rate = 0.02, batch_size = 16, nepoch = 2};
val schedule = [trainparam];
val tnn = train_tnn schedule randtnn (trainex,testex);

(* The malformed namespace binding is installed only at the end of this
   selftest process, so the forced fallback cannot affect other tests. *)
local
  open aiLib smlExecute
  fun old_namespace () =
    let
      val values = #allVal PolyML.globalNameSpace ()
      val names = filter (fn name => is_thm_value values name andalso
                                     name <> "it") (map fst values)
    in
      case thml_of_sml names of
        SOME thms => combine (names, thms)
      | NONE => List.mapPartial thm_of_sml names
    end
  fun same_thms (left, right) = ListPair.allEq
    (fn ((a, x), (b, y)) => a = b andalso PolyML.pointerEq (x, y))
    (left, right)
  fun same_list (left, right) = ListPair.allEq PolyML.pointerEq (left, right)
  fun check label =
    let
      val prior = !sml_thm_glob
      val prior_many = !sml_thml_glob
      fun restore () = (sml_thm_glob := prior; sml_thml_glob := prior_many)
      fun compare () =
        let
          val _ = sml_thml_glob := []
          val expected = old_namespace ()
          val expected_one = !sml_thm_glob
          val expected_many = !sml_thml_glob
          val _ = sml_thm_glob := prior
          val _ = sml_thml_glob := []
          val actual = mlThmData.unsafe_namespace_thms ()
          val checked = mlThmData.namespace_thms
            (mlThmData.capture_namespace_checked ())
        in
          if same_thms (expected, actual) andalso
             same_thms (expected, checked) andalso
             PolyML.pointerEq (expected_one, !sml_thm_glob) andalso
             same_list (expected_many, !sml_thml_glob)
          then () else raise Fail label
        end
    in
      (compare () before restore ()) handle e => (restore (); raise e)
    end
  val _ = check "batched namespace extraction differs"
  val _ = if quse_string "infix 4 task09_extract_fixity" then ()
          else raise Fail "could not install extraction fixity"
  val _ = check "namespace extraction after fixity differs"
  val _ = if quse_string "nonfix task09_extract_fixity" then ()
          else raise Fail "could not restore extraction fixity"
  val _ = if quse_string "val task09_fallback_theorem = boolTheory.TRUTH"
          then () else raise Fail "fallback theorem fixture failed"
  val _ = check "checked namespace before theorem fixity differs"
  val _ = if quse_string "infix 4 task09_fallback_theorem" then ()
          else raise Fail "could not install theorem fixity"
  val _ = check "checked namespace after theorem fixity differs"
  val _ = if quse_string "nonfix task09_fallback_theorem" then ()
          else raise Fail "could not restore theorem fixity"
  val _ = check "checked namespace after restored theorem fixity differs"
  val theorem = case #lookupVal PolyML.globalNameSpace
                       "task09_fallback_theorem" of
      SOME value => value
    | NONE => raise Fail "fallback theorem fixture missing"
  val _ = #enterVal PolyML.globalNameSpace ("task09 invalid name", theorem)
  val values = #allVal PolyML.globalNameSpace ()
  val names = filter (fn name => is_thm_value values name andalso name <> "it")
    (map fst values)
  val _ = if List.exists (fn name => name = "task09 invalid name") names
          then () else raise Fail "fallback fixture name not classified"
  val saved_one = !sml_thm_glob
  val saved_many = !sml_thml_glob
  val batch = Exn.capture thml_of_sml names
  val _ = sml_thm_glob := saved_one
  val _ = sml_thml_glob := saved_many
  val _ = if Option.isSome (Exn.release batch)
          then raise Fail "namespace fallback batch unexpectedly compiled"
          else ()
  val _ = check "batched namespace fallback differs"
  val _ = print "TASK09 batched namespace extraction and fallback OK\n"
in end
