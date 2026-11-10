(* ===================================================================== *)
(* FILE          : holyHammer.sml                                        *)
(* DESCRIPTION   : Premise selection and external provers                *)
(* AUTHOR        : (c) Thibault Gauthier, University of Innsbruck        *)
(* DATE          : 2015                                                  *)
(* ===================================================================== *)

structure holyHammer =
struct

open HolKernel boolLib Thread aiLib smlRedirect mlFeature mlThmData
  mlNearestNeighbor

val test_deny_fork = ref false
fun test_mepo_fork worker caller =
  if !test_deny_fork then smlParallel.NotStarted (Fail "fixture fork denied")
  else smlParallel.try_fork_join worker caller
val test_inventories = ref 0
val test_statures = ref 0
val test_typed_builds = ref 0
val test_seed_reuses = ref 0
val test_direct_captures = ref 0
val test_use_seed = ref true
val test_typed_probe = ref (fn () => ())
fun test_reset_seed_counts () =
  (test_inventories := 0; test_statures := 0; test_typed_builds := 0;
   test_seed_reuses := 0; test_direct_captures := 0)
fun test_create_statures snapshot args =
  (test_statures := !test_statures+1;
   hhStature.create_statures_from_inventory snapshot args)
fun test_make_mepo args =
  (test_typed_builds := !test_typed_builds+1; (!test_typed_probe) ();
   hhMePo.make_context args)
fun test_direct_capture () =
  (test_direct_captures := !test_direct_captures+1;
   hhDirectKnn.capture_checked ())
val ERR = mk_HOL_ERR "holyHammer"

fun set_timeout n = hhConfig.hh_set ("timeout", Int.toString n)

fun known_atps () = map #name (hhProver.all ())

fun config_of caller name =
  case hhProver.lookup name of
      SOME config => config
    | NONE =>
        raise ERR caller
          ("unknown HolyHammer prover '" ^ name ^ "'; known provers: " ^
           String.concatWith ", " (known_atps ()))

fun configs_of caller names = map (config_of caller) names

fun no_prover caller =
  let
    val message =
      "no prover binary found; run tools/download-provers or put a " ^
      "supported prover binary on PATH"
    val _ = print_endline ("HolyHammer: " ^ message)
  in
    raise ERR caller message
  end

fun available_configs caller configs =
  let
    fun available (config : hhProver.prover_config) =
      case hhProver.find_exec config of
          SOME _ => true
        | NONE =>
            (print_endline ("no binary for " ^ #name config); false)
    val available = filter available configs
  in
    if null available then no_prover caller else available
  end

(* Deliberately a function: state_dir needs HOME and creates directories,
   so binding it at structure-initialisation time would make merely loading
   holyHammer fail wherever HOME is unset or the home is read-only. *)
fun workdir () = hhConfig.state_dir ()

val attrib =
  [Thread.InterruptState Thread.InterruptAsynch,
   Thread.EnableBroadcastInterrupt true]

fun interactive_options provers (options : hhConfig.hh_options) :
    hhConfig.hh_options =
  {timeout = #timeout options, max_proofs = 1, provers = provers,
   slices = #slices options, cores = #cores options,
   filter = #filter options, max_facts = #max_facts options,
   format = #format options, type_enc = #type_enc options,
   lam_trans = #lam_trans options, mono_iters = #mono_iters options,
   mono_instances = #mono_instances options, minimize = #minimize options,
   preplay_timeout = #preplay_timeout options,
   minimize_timeout = #minimize_timeout options,
   cache = #cache options, cache_dir = #cache_dir options,
   cache_max_entries = #cache_max_entries options,
   debug_dir = #debug_dir options}

type unverified = hhProver.slice * string list

(* The schedule's own reporting, plus a record of the proofs it announced. *)
fun progress found event =
  (case event of
       hhSchedule.ProofFound pair => found := pair :: !found
     | _ => ();
   hhSchedule.default_progress event)

val problem_path = hhSchedule.problem_path

fun output_paths directory prover =
  let
    val prefix = prover ^ "-"
    fun is_output name =
      String.isPrefix prefix name andalso String.isSuffix ".out" name
  in
    map (fn name => OS.Path.concat (directory, name))
      (List.filter is_output (hhConfig.directory_names directory))
  end

fun unverified_line root debug_dir (slice, lemmas) =
  let
    val heading =
      "  " ^ #prover slice ^ ": [" ^ String.concatWith ", " lemmas ^ "]"
  in
    case debug_dir of
        NONE => heading
      | SOME directory =>
          let
            val outputs = output_paths directory (#prover slice)
            val output_text =
              if null outputs then OS.Path.concat (directory, #prover slice ^
                "-*.out")
              else String.concatWith ", " outputs
          in
            heading ^ "\n    problem: " ^ problem_path root slice ^
            "\n    output: " ^ output_text
          end
  end

fun failed caller root options found =
  if null found then
    (print_endline "  ATPs could not find a proof";
     raise ERR caller "ATPs could not find a proof")
  else
    let
      val message =
        "ATPs found proofs, but reconstruction failed for:\n" ^
        String.concatWith "\n"
          (map (unverified_line root (#debug_dir options)) (List.rev found))
    in
      print_endline ("  " ^ message);
      raise ERR caller message
    end

fun run_schedule_using caller parent options rankings goal freshness execute =
  let
    val _ = freshness ()
    val rankings = rankings ()
    val root = hhSchedule.new_problem_dir parent
    val found = ref ([] : unverified list)
    val _ = freshness ()
    val result = execute root options goal rankings (SOME (progress found))
  in
    case #suggestions result of
        suggestion :: _ => suggestion
      | [] => failed caller root options (!found)
  end

fun run_schedule caller parent options rankings goal freshness resolver =
  let
    fun execute root options goal rankings progress = case resolver of
        NONE => hhSchedule.run_in root
          {options = options, goal = goal, rankings = rankings,
           progress = progress}
      | SOME resolve =>
          let
            val result = hhSchedule.run_in_resolved root
              {options = options, goal = goal, rankings = rankings,
               resolve = resolve, progress = progress}
            val _ = freshness ()
          in result end
  in
    run_schedule_using caller parent options rankings goal freshness execute
  end

fun run_counted_schedule caller parent options rankings goal freshness
    resolver =
  let
    fun execute root options goal rankings progress = case resolver of
        NONE => hhSchedule.run_in_counted root
          {options = options, goal = goal, rankings = rankings,
           progress = progress}
      | SOME resolve =>
          let
            val result = hhSchedule.run_in_counted_resolved root
              {options = options, goal = goal, rankings = rankings,
               resolve = resolve, progress = progress}
            val _ = freshness ()
          in result end
  in
    run_schedule_using caller parent options rankings goal freshness execute
  end

(* Explicit callers provide names rather than theorem values.  Resolve them
   once, then retain those exact values through export and reconstruction. *)
fun capture_names caller names =
  let
    val captured = mlThmData.thml_of_namel names
    val _ = if map #1 captured = names then () else
      raise ERR caller "a captured theorem is no longer resolvable"
    fun add ((name, theorem), table) =
      case Redblackmap.peek (table, name) of
          NONE => dadd name theorem table
        | SOME previous =>
            if PolyML.pointerEq (previous, theorem) then table
            else raise ERR caller ("inconsistent premise binding: " ^ name)
    val table = foldl add (dempty String.compare) captured
    fun one name =
      let
        val previous = case Redblackmap.peek (table, name) of
            SOME theorem => theorem
          | NONE => raise ERR caller ("uncaptured premise: " ^ name)
        val current = (mlThmData.thm_of_name name
          handle HOL_ERR _ => NONE | Fail _ => NONE)
      in
        case current of
            SOME (_, theorem) =>
              if PolyML.pointerEq (previous, theorem) andalso
                 Theory.uptodate_thm theorem then (name, previous)
              else raise ERR caller ("stale or rebound premise: " ^ name)
          | NONE => raise ERR caller ("missing premise: " ^ name)
      end
    fun resolve requested = map one requested
    fun freshness () = List.app (ignore o one) names
    val _ = freshness ()
  in (freshness, resolve) end

fun distinct_filter_maxima schedule =
  let
    fun add slice [] = [(#filter slice, #nfacts slice)]
      | add slice ((filter, maximum) :: rest) =
          if #filter slice = filter then
            (filter, Int.max (maximum, #nfacts slice)) :: rest
          else
            (filter, maximum) :: add slice rest
  in
    foldl (fn ((_, slice), maxima) => add slice maxima) [] schedule
  end

fun explicit_rankings schedule premises =
  map (fn (filter, _) => (filter, premises))
    (distinct_filter_maxima schedule)

fun direct_filters maxima =
  List.all (fn (filter, _) => filter = "knn" orelse filter = "none") maxima

fun direct_ranking data goal (filter, maximum) =
  if filter = "none" then (filter, map #1 (#2 data))
  else (filter, hhDirectKnn.rank data goal maximum)

fun counted_filters schedule =
  foldl (fn ((_, slice), values) =>
    let val pair = (#filter slice, #nfacts slice) in
      if List.exists (fn old => old = pair) values then values
      else values @ [pair]
    end) [] schedule

fun with_count (filter, n) (_, names) = (filter, n, names)

fun has_boolty x = type_of x = bool
fun has_boolty_goal goal = all has_boolty (snd goal :: fst goal)

(* The resolver remains lazy: the scheduler uses it at the existing export
   boundary, while selection-only callers may validate a chosen slice. *)
type selection =
  {rankings : unit -> (string * int * string list) list,
   freshness : unit -> unit, resolver : hhSchedule.name_resolver}

fun select_knn goal counts =
  let
    val _ = if has_boolty_goal goal then () else
      raise ERR "select_knn" "a term is not of type bool"
    val _ = if direct_filters counts then () else
      raise ERR "select_knn" "only knn and none filters are supported"
    val (data, checked, freshness) = test_direct_capture ()
    fun rankings () =
      (freshness ();
       map (fn spec => with_count spec (direct_ranking data goal spec)) counts)
    val resolver = hhSchedule.new_direct_name_resolver checked
  in {rankings = rankings, freshness = freshness, resolver = resolver} end

(* MePo retains only its typed fact context and statures. The key is the
   exact logical context and ordered namespace bindings. All mutation remains
   serialized across selection. *)
type mepo_view =
  {context : hhMePo.context, statures : hhStature.statures,
   pool : string list, resolve : string list -> (string * thm) list}
type mepo_cache = Context.t * (string * thm) list * mepo_view
val previous_mepo : mepo_cache option ref = ref NONE

fun same_mash_bindings ([], []) = true
  | same_mash_bindings ((a, x) :: xs, (b, y) :: ys) =
      a = b andalso PolyML.pointerEq (x, y) andalso
      same_mash_bindings (xs, ys)
  | same_mash_bindings _ = false

(* Checked capture reuses only exact theorem-name classification. Every
   call enumerates/fences the current SML values and resolves theorem names. *)
fun current_namespace_thms () =
  mlThmData.namespace_thms (mlThmData.capture_namespace_checked ())

(* Synthetic namespace names cannot be distinguished from a real theory or
   DB-only binding using the same prefix. Reject both before capturing. *)
fun check_reserved_namespace snapshot =
  let
    val reserved = mlThmData.namespace_tag
    val loaded =
      ((Theory.parents_in snapshot reserved; true) handle HOL_ERR _ => false)
  in
    if loaded orelse not (null (DB.thy_in snapshot reserved)) then
      raise Fail "HolyHammer: reserved namespace theory name"
    else ()
  end

(* Shared alias-preserving public binding order, with no selector setup. *)
fun public_inventory snapshot current =
  let
    val _ = test_inventories := !test_inventories+1
    val _ = check_reserved_namespace snapshot
    (* Match the public selector's full ordered binding inventory, rather
       than the kNN view's distinct-goal representatives. *)
    val names = mk_fast_set String.compare
      (Theory.ancestry_in snapshot "-" @ [current])
    val known = foldl (fn (name, set) => dadd name () set)
      (dempty String.compare) names
    fun visit active name (done, order) =
      if dmem name done then (done, order)
      else if dmem name active then
        raise ERR "select_mepo" ("cyclic theory inventory: " ^ name)
      else
        let
          val active = dadd name () active
          val parents = mk_fast_set String.compare
            (List.filter (fn parent => dmem parent known)
              (Theory.parents_in snapshot name))
          val (done, order) = foldl
            (fn (parent, result) => visit active parent result)
            (done, order) parents
        in (dadd name () done, name :: order) end
    val (_, reverse_order) = foldl
      (fn (name, result) => visit (dempty String.compare) name result)
      (dempty String.compare, []) names
    val theories = rev reverse_order
    val database = List.concat (map (fn thy =>
      map (fn ((_, name), (thm, info)) => (thy, name, thm, info))
        (DB.thy_in snapshot thy)) theories)
  in (theories, database) end

fun public_pool snapshot =
  let
    val current = Theory.current_theory_in snapshot
    val (_, database) = public_inventory snapshot current
    val saved = List.mapPartial (fn (thy, name, theorem, _) =>
      if Theory.uptodate_thm_in snapshot theorem then
        SOME (thy ^ "Theory." ^ name) else NONE) database
    val namespace = map (fn (name, _) =>
      mlThmData.namespace_tag ^ "Theory." ^ name)
      (current_namespace_thms ())
  in saved @ namespace end

(* Speculative MePo work owns no live resolver or publication. Its term
   generic-scheme lookups still read Context, so both ends fence the exact
   snapshot and process mutation serial. Never set a worker's IEEE mode. *)
type prepared_mepo =
  {key : unit ref, generation : IntInf.int,
   mode : IEEEReal.rounding_mode, context : hhMePo.context}
fun mepo_environment snapshot generation =
  Context.snapshot_key snapshot =
    Context.snapshot_key (Context.snapshot ()) andalso
  generation = Context.mutation_serial () andalso
  Context.snapshot_key snapshot =
    Context.snapshot_key (Context.snapshot ())
fun mepo_rounding_mode () = SOME (IEEEReal.getRoundingMode ())
  handle Interrupt => raise Interrupt | _ => NONE
fun mepo_bindings snapshot namespace database =
  List.mapPartial (fn (thy,name,theorem,_) =>
    if Theory.uptodate_thm_in snapshot theorem then
      SOME (thy ^ "Theory." ^ name,thy,theorem) else NONE) database @
  map (fn (name,theorem) =>
    (mlThmData.namespace_tag ^ "Theory." ^ name,
     mlThmData.namespace_tag,theorem)) namespace
fun mepo_facts statures bindings =
  map (fn (thmid,theory,theorem) =>
    {thmid=thmid,theory=theory,concl=Thm.concl theorem,
     stature=hhStature.stature_of statures thmid}) bindings
fun make_mepo_context current facts =
  test_make_mepo {current_theory=current,facts=facts}
fun prepare_mepo snapshot generation current namespace database statures =
  if not (mepo_environment snapshot generation) then NONE else
  case mepo_rounding_mode () of NONE => NONE
    | SOME mode => let
        val facts = mepo_facts statures
          (mepo_bindings snapshot namespace database)
        val context = make_mepo_context current facts
      in if mepo_rounding_mode () = SOME mode andalso
            mepo_environment snapshot generation then
          SOME {key=Context.snapshot_key snapshot,generation=generation,
            mode=mode,context=context} : prepared_mepo option
        else NONE end
fun take_prepared_mepo snapshot generation pending =
  let val saved = !pending
      val _ = pending := NONE
  in if hhReadinessMetrics.has_scope () then NONE else
    case saved of NONE => NONE
      | SOME ({key,generation=serial,mode,context} : prepared_mepo) =>
          if key=Context.snapshot_key snapshot andalso serial=generation
             andalso mepo_environment snapshot generation andalso
             mepo_rounding_mode ()=SOME mode andalso
             mepo_environment snapshot generation then SOME context else NONE
  end
(* Both closures return exception DATA so fork_join cannot release a worker
   error before the original acquisition failure. Fork denial runs only the
   original caller path. No speculative error is demanded by a later query. *)
fun restore_with_mepo enabled worker restore =
  let
    val (candidate,restored) = if enabled then
        case test_mepo_fork
          (fn () => Exn.capture worker ())
          (fn () => Exn.capture restore ()) of
            smlParallel.Started values => values
          | smlParallel.NotStarted _ =>
              (Exn.Res NONE,Exn.capture restore ())
      else (Exn.Res NONE,Exn.capture restore ())
    val value = Exn.release restored
  in (value,case candidate of Exn.Res saved => saved | Exn.Exn _ => NONE) end
fun need_prepared_mepo requested snapshot namespace =
  requested andalso not (hhReadinessMetrics.has_scope ()) andalso
  (case !previous_mepo of NONE => true
    | SOME (old,names,_) =>
        not (PolyML.pointerEq (snapshot,old) andalso
             same_mash_bindings (namespace,names)))

(* This inventory belongs to one existing MaSh view. It retains the original
   DB rows and shares statures, with the same owner lifetime. *)
type inventory_seed =
  {snapshot : Context.t, generation : IntInf.int, current : string,
   namespace : (string * thm) list, theories : string list,
   database : (string * string * thm * DB.thminfo) list,
   statures : hhStature.statures,
   pending_mepo : prepared_mepo option ref}

fun mepo_view_with seed =
  let
    val snapshot = Context.snapshot ()
    val generation = Context.mutation_serial ()
    val _ = check_reserved_namespace snapshot
    val namespace = current_namespace_thms ()
    val current = Theory.current_theory_in snapshot
    fun freshness_against current_namespace =
      if PolyML.pointerEq (snapshot, Context.snapshot ()) andalso
         same_mash_bindings (namespace, current_namespace)
         andalso PolyML.pointerEq (snapshot, Context.snapshot ()) then ()
      else raise ERR "select_mepo" "captured theorem inventory is stale"
    fun freshness () =
      if PolyML.pointerEq (snapshot, Context.snapshot ()) then
        freshness_against (current_namespace_thms ())
      else raise ERR "select_mepo" "captured theorem inventory is stale"
    fun build () =
      let
        fun original () = let
          val (theories, database) = public_inventory snapshot current
          fun metadata (thy, name, thm, info : DB.thminfo) =
            {thmid = thy ^ "Theory." ^ name, conclusion = Thm.concl thm,
             definition = #class info = DB.Def} : hhStature.captured_fact
          val statures = test_create_statures snapshot
            {current_theory = SOME current, theories = theories,
             facts = map metadata database}
        in (database,statures) end
        fun matches ({snapshot=old,generation=serial,current=theory,
                      namespace=saved,...} : inventory_seed) =
          PolyML.pointerEq (snapshot,old) andalso serial=generation andalso
          theory=current andalso same_mash_bindings (saved,namespace) andalso
          PolyML.pointerEq (snapshot,Context.snapshot ()) andalso
          generation=Context.mutation_serial ()
        val (database,statures) = case seed of NONE => original ()
          | SOME captured =>
              (freshness ();
               if matches captured then
                 (test_seed_reuses := !test_seed_reuses+1;
                  (#database captured,#statures captured))
               else original ())
        val bindings = mepo_bindings snapshot namespace database
        val facts = mepo_facts statures bindings
        fun add_binding ((name, _, theorem), table) =
          if dmem name table then table else dadd name theorem table
        val table = foldl add_binding (dempty String.compare) bindings
        fun resolve names =
          let
            val _ = freshness ()
            val result = map (fn name =>
              let val old = case Redblackmap.peek (table, name) of
                    SOME theorem => theorem
                  | NONE =>
                      raise ERR "select_mepo" ("uncaptured premise: " ^ name)
              in case mlThmData.thm_of_name name of
                  SOME (_, now) =>
                    if PolyML.pointerEq (old, now) andalso uptodate_thm now
                    then (name, old)
                    else raise ERR "select_mepo" ("stale premise: " ^ name)
                | NONE => raise ERR "select_mepo" ("missing premise: " ^ name)
              end) names
            val _ = freshness ()
          in result end
        val prepared = case seed of NONE => NONE
          | SOME captured => if matches captured then
              take_prepared_mepo snapshot generation (#pending_mepo captured)
            else (#pending_mepo captured := NONE; NONE)
        val value = {context = case prepared of SOME context => context
              | NONE => make_mepo_context current facts,
            statures = statures, pool = map #1 bindings, resolve = resolve}
        val _ = freshness ()
        val _ = previous_mepo := SOME (snapshot, namespace, value)
      in value end
    val value = case !previous_mepo of
        SOME (old, old_namespace, saved) =>
          if PolyML.pointerEq (snapshot, old) andalso
             same_mash_bindings (namespace, old_namespace)
          then (case seed of NONE => ()
                  | SOME captured => #pending_mepo captured := NONE;
                saved) else build ()
      | NONE => build ()
    val _ = freshness ()
  in (value, freshness, freshness_against) end

fun mepo_view () = mepo_view_with NONE

fun selection_rankings ({rankings, ...} : selection) = rankings ()

fun selection_check ({freshness, ...} : selection) = freshness ()

fun selection_resolve ({resolver, ...} : selection) names =
  hhSchedule.resolve_selected resolver names

(* Publish state and model together only after successful projection. *)
val nb_publication = ref NONE
val published_delta = ref NONE
(* Retain inactive original owners alongside the active projection. *)
type durable_learning =
  {stored : hhLearnDelta.stored, context : hhLearnDelta.context,
   recorder : hhAuthority.recorder option}
val retained_learning : durable_learning option ref = ref NONE
val learning_dirty = ref false
val replacing_learning = ref false
fun note_publication state =
  if !replacing_learning then () else
  case !published_delta of
      NONE => if #observations (hhLearnDelta.usage state) = 0 then ()
              else learning_dirty := true
    | SOME prior => if PolyML.pointerEq (prior, state) then ()
                    else learning_dirty := true
fun guard_retained state =
  case !retained_learning of NONE => ()
  | SOME {stored,...} =>
      if !replacing_learning orelse
         PolyML.pointerEq (state, hhLearnDelta.snapshot_projection stored)
      then () else raise ERR "learning publication"
        "reset retained evidence before replacing its projection"
(* A successful reset publication fences older branches of the SAME delta
   lineage. Independent empty states have distinct tokens. Weak keys ensure
   this guard does not retain discarded states or their captured contexts. *)
val lineage_epochs = ref ([] :
  (hhLearnDelta.weak_lineage * IntInf.int) list)
val delta_lineage_limit = 8192
fun publication_epochs state =
  let
    val owner = hhLearnDelta.lineage state
    val epoch = hhLearnDelta.epoch state
    fun collect [] found kept =
          if found then rev kept
          else if length kept >= delta_lineage_limit then
            raise ERR "learning publication" "lineage history limit exceeded"
          else rev ((hhLearnDelta.weak_lineage owner, epoch) :: kept)
      | collect ((weak, high) :: rest) found kept =
          (case hhLearnDelta.get_lineage weak of
              NONE => collect rest found kept
            | SOME old => if PolyML.pointerEq (owner, old) then
                if epoch < high then raise ERR "learning publication"
                  "stale pre-reset delta state"
                else collect rest true ((weak, epoch) :: kept)
              else collect rest found ((weak, high) :: kept))
    val marks = collect (!lineage_epochs) false []
    val _ = hhLearnDelta.touch_lineage owner
  in marks end
val nb_stature_cache = ref NONE
fun rebase_live_context () =
  ignore (hhNBData.rebase_current hhLearnSession.same_except_view_token)
fun nb_capture () =
  (rebase_live_context ();
   hhNBData.capture {compatibility = "holyHammer.nb/session-v1",
                     schema = "mlFeature.sfea_of_goal/true"})
fun nb_library () = #1 (nb_capture ())
fun nb_model_for library =
  let
    fun rebuild state =
      let
        val model = case state of NONE => hhNBData.empty library
          | SOME delta => hhNBData.attach library delta
        val _ = nb_publication := SOME (library, state, model)
      in model end
  in case !nb_publication of
      NONE => rebuild (!published_delta)
    | SOME (old, state, model) =>
        if PolyML.pointerEq (old, library) andalso
           PolyML.pointerEq (state, !published_delta) then model
        else rebuild (!published_delta)
  end
fun nb_model () = nb_model_for (nb_library ())
fun nb_set_delta state =
  let val _ = guard_retained state
      val _ = publication_epochs state
      val library = nb_library ()
      val model = hhNBData.attach library state
  in Thread_Attributes.uninterruptible (fn _ => fn () =>
       let val marks = publication_epochs state
           val published = SOME state in
         note_publication state;
         nb_publication := SOME (library, published, model);
         published_delta := published;
         lineage_epochs := marks
       end) () end
fun nb_initialize acquire =
  Thread_Attributes.uninterruptible (fn _ => fn () =>
    let
      val _ = rebase_live_context ()
      val ((library, _), state, model) = hhNBData.initialize
        {compatibility = "holyHammer.nb/session-v1",
         schema = "mlFeature.sfea_of_goal/true"}
        (fn context => let val state = acquire context
                       in guard_retained state; state end)
        (fn library => fn state =>
          (ignore (publication_epochs state); hhNBData.attach library state))
      val marks = publication_epochs state
      val published = SOME state
      val _ = note_publication state
      val _ = nb_publication := SOME (library, published, model)
      val _ = published_delta := published
      val _ = lineage_epochs := marks
    in () end) ()
fun nb_statures library =
  case !nb_stature_cache of
      SOME (old, statures) =>
        if PolyML.pointerEq (old, library) then statures else
          let val statures = hhStature.create_statures ()
              val _ = nb_stature_cache := SOME (library, statures)
          in statures end
    | NONE =>
        let val statures = hhStature.create_statures ()
            val _ = nb_stature_cache := SOME (library, statures)
        in statures end
fun rank_nb statures model pool n goal =
  hhLearn.exclude_and_take
    (fn name => #induction (hhStature.stature_of statures name)) n
    (hhNB.rank model
      {pool = pool, goal_features = map (fn f => (f, 1.0))
         (fea_of_goal true goal), n = hhLearn.over_request n})
fun nb n goal =
  let
    val _ = if n >= 0 then () else raise ERR "nb" "negative premise count"
    val _ = if has_boolty_goal goal then () else
      raise ERR "nb" "a term is not of type bool"
    val (library, resolve) = nb_capture ()
    val model = nb_model_for library
    val statures = nb_statures library
    val names = rank_nb statures model (hhNB.names (hhNBData.baseline library))
      n goal
    val _ = resolve names
  in names end

(* Public MaSh owns its full binding population and immutable NB baseline.
   Freshness observes the exact logical context and ordered namespace binding
   identities. Ordinary kNN is captured separately only when requested. *)
type mash_view =
  {snapshot : Context.t, namespace : (string * thm) list,
   pool : string list, context : hhMash.context, library : hhNBData.library,
   state : hhLearnDelta.state option, model : hhNB.model,
   inventory : inventory_seed,
   resolve : string list -> (string * thm) list}
val previous_mash : mash_view option ref = ref NONE

fun mash_current ({snapshot, namespace, ...} : mash_view) =
  PolyML.pointerEq (snapshot, Context.snapshot ()) andalso
  same_mash_bindings (namespace, current_namespace_thms ()) andalso
  PolyML.pointerEq (snapshot, Context.snapshot ())
fun mash_fresh view = if mash_current view then () else
  raise ERR "mash" "captured theorem inventory is stale"

fun authority_for recorder context = case recorder of
    NONE => NONE
  | SOME owner => let
      fun promote captured = hhLearnDelta.persistence_context_of captured
      val certified = case promote context of SOME value => SOME value
        | NONE => let
            val current = Context.snapshot ()
            val restored = hhLearnDelta.rebase_context context
              {environment = current,
               equivalent = fn old => fn current =>
                 PolyML.pointerEq (old,current)}
          in promote restored end
    in case certified of NONE => NONE
         | SOME value => hhLearnDelta.capture_authority owner value end
    handle Interrupt => raise Interrupt | _ => NONE


(* Caller-only FILE request. The worker is given neither this record nor its
   authority outcome/loaded cell; NBData accepts only bytes and a deferred
   authority result at its concrete decoder entry. *)
type file_restore =
  {bytes:string,recorder:hhAuthority.recorder option,mesh:bool,
   loaded:(hhLearnDelta.context * hhLearnDelta.stored) option ref}
fun mash_initialize_fresh (file : file_restore option) acquire =
  Thread_Attributes.uninterruptible (fn _ => fn () =>
    let
      val snapshot = Context.snapshot ()
      val generation = Context.mutation_serial ()
      val namespace = current_namespace_thms ()
      fun check () =
        if PolyML.pointerEq (snapshot, Context.snapshot ()) andalso
           same_mash_bindings (namespace, current_namespace_thms ())
           andalso PolyML.pointerEq (snapshot, Context.snapshot ()) then ()
        else raise ERR "mash_initialize" "captured theorem inventory is stale"
      val current = Theory.current_theory_in snapshot
      val (theories, database) = public_inventory snapshot current
      fun binding (thy, name, theorem, _) =
        if Theory.uptodate_thm_in snapshot theorem then
          SOME (thy ^ "Theory." ^ name, theorem) else NONE
      val facts = List.mapPartial binding database @
        map (fn (name, theorem) =>
          (mlThmData.namespace_tag ^ "Theory." ^ name, theorem)) namespace
      fun metadata (thy, name, theorem, info : DB.thminfo) =
        {thmid = thy ^ "Theory." ^ name, conclusion = Thm.concl theorem,
         definition = #class info = DB.Def} : hhStature.captured_fact
      val statures = test_create_statures snapshot
        {current_theory = SOME current, theories = theories,
         facts = map metadata database}
      val definitions = List.mapPartial (fn (thy, name, _, info : DB.thminfo) =>
        if #class info = DB.Def then SOME (thy ^ "Theory." ^ name)
        else NONE) database @
        List.concat (map (fn thy => map
          (fn {thmname = {Thy, Name}, ...} => Thy ^ "Theory." ^ Name)
          (DefnBaseCore.thy_userdefs {thyname = thy})) theories)
      val (delta_context, commit) = hhNBData.reserve_context
        {compatibility = "holyHammer.nb/session-v1",
         schema = "mlFeature.sfea_of_goal/true", facts = facts}
      val inputs =
        {context = delta_context, facts = facts, definitions = definitions}
      (* Only the private file decoder may run before numeric setup finishes.
         Public acquisition callbacks retain their sequential demand order. *)
      val ((library,rows,restored),prepared) =
        restore_with_mepo
          (need_prepared_mepo
            (case file of SOME {mesh,...} => mesh | NONE => false)
            snapshot namespace)
          (fn () => prepare_mepo snapshot generation current namespace
            database statures)
          (fn () => case file of
          SOME {bytes,recorder,loaded,...} => let
            val authority = Exn.capture (authority_for recorder) delta_context
            val ((library,rows),stored) =
              hhNBData.make_full_restoring inputs
                {bytes=bytes,authority=authority}
            val _ = loaded := SOME (delta_context,stored)
          in (library,rows,SOME (hhLearnDelta.snapshot_projection stored)) end
        | NONE => let val (library,rows) = hhNBData.make_full inputs
          in (library,rows,NONE) end)
      val prepared = if mepo_environment snapshot generation then prepared
        else NONE
      (* make_full has one row per distinct qualified saved-document name.
         Reuse the NB baseline's identical document frequencies; retain the
         general calculation if that invariant ever stops holding. *)
      val {population,frequencies} = hhNB.baseline_statistics
        (hhNBData.baseline library)
      val weights = if population = length rows then
          mlFeature.learn_tfidf_symfreq_nofilter population frequencies
        else mlFeature.learn_tfidf rows
      val data = (weights, rows)
      val state = case restored of NONE => acquire delta_context
        | SOME state => state
      val _ = guard_retained state
      val _ = check ()
      val _ = publication_epochs state
      val model = hhNBData.attach library state
      val _ = check ()
      val fact_table = dnew String.compare facts
      fun resolve names = map (fn name =>
        let val old = case Redblackmap.peek (fact_table, name) of
              SOME theorem => theorem
            | NONE => raise ERR "mash" ("uncaptured premise: " ^ name)
        in case mlThmData.thm_of_name name of
            SOME (_, current) =>
              if PolyML.pointerEq (old, current) andalso uptodate_thm current
              then (name, old) else raise ERR "mash" ("stale premise: " ^ name)
          | NONE => raise ERR "mash" ("missing premise: " ^ name) end) names
      val memo = ref (dempty String.compare)
      fun dependencies name = case Redblackmap.peek (!memo, name) of
          SOME value => value
        | NONE => let val value = hhNBData.dependencies library name
              val _ = memo := dadd name value (!memo)
              in value end
      val context = hhMash.make
        {data = data, facts = facts,
         known = hhNB.names (hhNBData.baseline library),
         statures = statures, dependencies = dependencies}
      val published = SOME state
      val inventory = {snapshot=snapshot,generation=generation,
        current=current,namespace=namespace,theories=theories,
        database=database,statures=statures,
        pending_mepo=ref prepared} : inventory_seed
      val view = {snapshot = snapshot, namespace = namespace,
        pool = map #1 rows, context = context, library = library,
        state = published, model = model, inventory = inventory,
        resolve = resolve} : mash_view
      val _ = check ()
      val marks = publication_epochs state
      val _ = commit ()
      val _ = previous_mash := SOME view
      val _ = note_publication state
      val _ = published_delta := published
      val _ = lineage_epochs := marks
    in () end) ()

fun mash_initialize_with file acquire =
  Thread_Attributes.uninterruptible (fn _ => fn () =>
    (rebase_live_context ();
     case !previous_mash of
        SOME (view as {snapshot, namespace, pool, context, library,
                       state = _, model = _, inventory, resolve}) =>
          if not (mash_current view) then
            mash_initialize_fresh file acquire
          else let
            val {generation,current,database,statures,pending_mepo,...} =
              inventory
            val (state,prepared) = restore_with_mepo
              (need_prepared_mepo
                (case file of SOME {mesh,...} => mesh | NONE => false)
                snapshot namespace andalso not (Option.isSome (!pending_mepo)))
              (fn () => prepare_mepo snapshot generation current namespace
                database statures)
              (fn () => acquire (hhNBData.context library))
            val prepared = if mepo_environment snapshot generation
              then prepared else NONE
            val _ = guard_retained state
            val _ = mash_fresh view
            val _ = publication_epochs state
            val model = hhNBData.attach library state
            val _ = mash_fresh view
            val marks = publication_epochs state
            val published = SOME state
            val updated = {snapshot = snapshot, namespace = namespace,
              pool = pool, context = context, library = library,
              state = published, model = model, inventory = inventory,
              resolve = resolve}
            val _ = case prepared of NONE => ()
              | SOME value => pending_mepo := SOME value
            val _ = previous_mash := SOME updated
            val _ = note_publication state
            val _ = published_delta := published
            val _ = lineage_epochs := marks
          in () end
      | NONE => mash_initialize_fresh file acquire)) ()

fun mash_initialize acquire = mash_initialize_with NONE acquire

fun mash_view () =
  let
    val _ = check_reserved_namespace (Context.snapshot ())
    fun initialize () =
      (mash_initialize (fn context => case !published_delta of
          NONE => hhLearnDelta.empty context | SOME state => state);
       valOf (!previous_mash))
  in case !previous_mash of
      NONE => initialize ()
    | SOME (view as {snapshot, namespace, pool, context, library,
                     state, model, inventory, resolve}) =>
        if not (mash_current view) then initialize ()
        else if PolyML.pointerEq (state, !published_delta) then view
        else let
          val new_model = case !published_delta of
              NONE => hhNBData.empty library
            | SOME delta => hhNBData.attach library delta
          val _ = mash_fresh view
          val updated = {snapshot = snapshot, namespace = namespace,
            pool = pool, context = context, library = library,
            state = !published_delta, model = new_model,
            inventory = inventory, resolve = resolve}
          val _ = previous_mash := SOME updated
        in updated end
  end

fun mash n goal =
  let
    val _ = if n >= 0 then () else raise ERR "mash" "negative premise count"
    val _ = if has_boolty_goal goal then () else
      raise ERR "mash" "a term is not of type bool"
    val view = mash_view ()
    val names = hhMash.rank (#context view) (#model view) {goal = goal, n = n}
    val _ = mash_fresh view
    val _ = #resolve view names
  in names end

(* Explicit caller data keeps its supplied population. *)
fun explicit_mash_context library data =
  let
    val memo = ref (dempty String.compare)
    fun dependencies name = case Redblackmap.peek (!memo, name) of
        SOME value => value
      | NONE => let val value = hhNBData.dependencies library name
            val _ = memo := dadd name value (!memo)
            in value end
  in hhMash.make {data = data, facts = hhNBData.facts library,
       known = hhNB.names (hhNBData.baseline library),
       statures = nb_statures library, dependencies = dependencies} end

(* A mixed selection captures only requested selector contexts. The ordinary
   public pool retains aliases when a learned method is part of the request. *)
(* Capture only requested libraries. Each evaluation owns its completed-leg
   memo table; the captured selection itself keeps no ranking cache. *)
fun prepare_current full_none goal counts =
  let
    val _ = if has_boolty_goal goal then () else
      raise ERR "select_current" "a term is not of type bool"
    val _ = hhSelection.check counts
    val _ = check_reserved_namespace (Context.snapshot ())
    fun requested name = List.exists (fn (filter, _) => filter = name) counts
    fun positive name = List.exists (fn (filter, n) =>
      filter = name andalso n > 0) counts
    val need_mash = positive "mash" orelse positive "mesh"
    val need_mepo = positive "mepo" orelse positive "mesh"
    val view = if need_mash then SOME (mash_view ()) else NONE
    val direct = if positive "knn" then
        SOME (test_direct_capture ()) else NONE
    val mepo = if need_mepo then SOME (case view of
        NONE => mepo_view ()
      | SOME value => mepo_view_with
          (if !test_use_seed then SOME (#inventory value)
           else NONE)) else NONE
    val names_view = if requested "none" andalso not need_mash andalso
        not need_mepo andalso not (Option.isSome direct) then
        SOME (hhDirectKnn.capture_names_checked ()) else NONE
    val empty_snapshot = if Option.isSome view orelse
        Option.isSome direct orelse Option.isSome mepo orelse
        Option.isSome names_view then NONE else
        SOME (Context.snapshot (), current_namespace_thms ())
    fun shared_freshness ({snapshot,namespace,...} : mash_view) mepo_against =
      let
        val _ = if PolyML.pointerEq (snapshot,Context.snapshot ()) then ()
          else raise ERR "mash" "captured theorem inventory is stale"
        val current_namespace = current_namespace_thms ()
        val _ = if same_mash_bindings (namespace,current_namespace) andalso
                   PolyML.pointerEq (snapshot,Context.snapshot ()) then ()
          else raise ERR "mash" "captured theorem inventory is stale"
        val _ = mepo_against current_namespace
        val _ = if PolyML.pointerEq (snapshot,Context.snapshot ()) then ()
          else raise ERR "select_current" "captured context is stale"
      in () end
    fun freshness () =
      (case (view,mepo,direct) of
         (SOME value,SOME (_,_,mepo_against),NONE) =>
           shared_freshness value mepo_against
       | _ => (case view of NONE => () | SOME value => mash_fresh value;
               case direct of NONE => () | SOME (_,_,fresh) => fresh ();
               case mepo of NONE => () | SOME (_,fresh,_) => fresh ());
       case names_view of NONE => () | SOME (_, _, fresh) => fresh ();
       case empty_snapshot of NONE => () | SOME (snapshot, namespace) =>
         if PolyML.pointerEq (snapshot, Context.snapshot ()) andalso
            same_mash_bindings (namespace, current_namespace_thms ())
         then () else raise ERR "select_current" "captured context is stale")
    fun pool () = case view of
        SOME value => #pool value
      | NONE => (case mepo of SOME (value, _, _) => #pool value
                 | NONE =>
                     if full_none orelse requested "mepo" orelse
                        requested "mash" orelse
                        requested "mesh" then public_pool (Context.snapshot ())
                     else case direct of
                         SOME (data, _, _) => map #1 (#2 data)
                       | NONE => let val (names, _, _) = valOf names_view
                                 in names end)
    fun knn features n =
      let val (data, _, _) = valOf direct
      in if n = 0 then [] else mlNearestNeighbor.thmknn_wdep data n features end
    fun mepo_rank n =
      let val (value, _, _) = valOf mepo in
        hhLearn.exclude_and_take
          (fn name => #induction
            (hhStature.stature_of (#statures value) name)) n
          (hhMePo.mepo_rank (#context value) goal (hhLearn.over_request n))
      end
    fun mash_rank weight features n =
      let val value = valOf view in
        hhMash.details_with weight (#context value) (#model value)
          {features = features, n = n} end
    fun mesh_rank weight args =
      hhMash.mesh_with weight (#context (valOf view)) args
    (* This opt-in applies only to these production providers. Feature
       extraction and all theorem/dependency work stay on the caller; the
       worker computes only MaSh's numeric legs. *)
    fun paired weight n mepo features =
      let
        val value = valOf view
        val (started, left, right) =
          hhSelection.overlap_using smlParallel.try_fork_join features mepo
            (fn fs => hhMash.numeric_paired (#context value) (#model value)
              {features = fs, n = n})
            (hhMash.finish_with weight (#context value))
        val _ = if started then
          hhReadinessMetrics.count "selection.paired" 1 else ()
      in (left, right) end
    val processors = case Thread.numPhysicalProcessors () of
        SOME n => n | NONE => Thread.numProcessors ()
    fun evaluate () =
      let
        val _ = freshness ()
        val weight = if need_mash then hhMesh.new_steep_weights ()
                     else hhMesh.steep_weight
        val pair = if need_mash andalso need_mepo andalso processors >= 4
          then SOME (paired weight) else NONE
        val result = hhSelection.run_with_pair pair
          {features = fn () => mlFeature.fea_of_goal true goal,
           knn = knn, mepo = mepo_rank, mash = mash_rank weight,
           mesh = mesh_rank weight, pool = pool} counts
        val _ = freshness ()
      in result end
    val resolver = case (view, direct) of
        (SOME value, SOME (_, checked, _)) =>
          let
            fun resolve names =
              let
                val _ = freshness ()
                val present = hhDirectKnn.checked_present checked names
                val tagged = ListPair.zip (names, present)
                val mash_names = List.filter
                  (hhMash.admitted (#context value)) names
                val knn_names = map #1 (List.filter #2 tagged)
                val mash_bindings = dnew String.compare
                  (#resolve value mash_names)
                val knn_bindings = dnew String.compare
                  (hhDirectKnn.checked_resolve checked knn_names)
                fun one name =
                  case (Redblackmap.peek (mash_bindings, name),
                        Redblackmap.peek (knn_bindings, name)) of
                      (SOME left, SOME right) =>
                        if PolyML.pointerEq (left, right) then (name, left)
                        else raise ERR "select_current"
                          ("conflicting captured premise: " ^ name)
                    | (SOME theorem, NONE) => (name, theorem)
                    | (NONE, SOME theorem) => (name, theorem)
                    | (NONE, NONE) => raise ERR "select_current"
                        ("uncaptured premise: " ^ name)
                val result = map one names
                val _ = freshness ()
              in result end
          in hhSchedule.new_name_resolver freshness resolve end
      | (SOME value, NONE) =>
          hhSchedule.new_name_resolver freshness (#resolve value)
      | (NONE, SOME (_, checked, _)) =>
          hhSchedule.new_direct_name_resolver checked
      | (NONE, NONE) => (case mepo of
          SOME (value, _, _) =>
            hhSchedule.new_name_resolver freshness (#resolve value)
        | NONE => (case names_view of
            SOME (_, checked, _) => hhSchedule.new_direct_name_resolver checked
          | NONE => hhSchedule.new_name_resolver freshness (fn names =>
              if null names then [] else
                raise ERR "select_current" "uncaptured premise")))
    val _ = freshness ()
    val selection = {rankings = fn () => #rankings (evaluate ()),
                     freshness = freshness, resolver = resolver}
  in (selection, evaluate) end

fun select_current goal counts = #1 (prepare_current false goal counts)
fun select_current_with_work goal counts =
  #2 (prepare_current false goal counts) ()
fun select_mash goal counts = select_current goal counts
fun select_mepo goal counts =
  if List.all (fn (filter, _) =>
       filter = "mepo" orelse filter = "knn" orelse filter = "none") counts
  then #1 (prepare_current true goal counts)
  else raise ERR "select_mepo" "only mepo, knn and none are supported"

fun mesh n goal =
  let
    val selection = select_current goal [("mesh", n)]
    val names = #3 (hd (selection_rankings selection))
    val _ = selection_check selection
    val _ = selection_resolve selection names
  in names end

fun options_for caller wanted_atps =
  let
    val configs = available_configs caller (configs_of caller wanted_atps)
    val captured = hhConfig.snapshot ()
  in
    interactive_options (map #name configs) captured
  end

fun hh_pb directory wanted_atps premises goal =
  let
    val options = options_for "hh_pb" wanted_atps
    val schedule = hhSlice.mk_schedule options
    val (freshness, resolve) = capture_names "hh_pb" premises
  in
    #tac (run_schedule "hh_pb" directory options
      (fn () => explicit_rankings schedule premises) goal
      freshness (SOME resolve))
  end

(* Explicit calls preserve the caller's exact theorem-data population. *)
fun explicit_request thmdata counts goal =
  let
    val _ = if has_boolty_goal goal then () else
      raise ERR "select" "a term is not of type bool"
    val _ = hhSelection.check counts
    fun positive name = List.exists (fn (filter, n) =>
      filter = name andalso n > 0) counts
    val need_mepo = positive "mepo" orelse positive "mesh"
    val need_mash = positive "mash" orelse positive "mesh"
    val names = map #1 (#2 thmdata)
    val mepo = if need_mepo then
      let val statures = hhStature.create_statures () in
        SOME (hhMePo.create_context thmdata statures, statures) end
      else NONE
    val mash = if need_mash then
      let val library = hhNBData.make_current (#2 thmdata) in
        SOME (explicit_mash_context library thmdata, hhNBData.empty library) end
      else NONE
    fun knn features n =
      if n = 0 then [] else
        List.filter (fn name => List.exists (fn item => name = item) names)
          (mlNearestNeighbor.thmknn_wdep thmdata n features)
    fun mepo_rank n =
      let val (context, statures) = valOf mepo in
        hhLearn.exclude_and_take
          (fn name => #induction (hhStature.stature_of statures name)) n
          (hhMePo.mepo_rank context goal (hhLearn.over_request n))
      end
    fun mash_rank features n =
      let val (context, model) = valOf mash
      in hhMash.details context model {features = features, n = n} end
    fun mesh_rank args = hhMash.mesh (#1 (valOf mash)) args
  in
    hhSelection.run
      {features = fn () => mlFeature.fea_of_goal true goal,
       knn = knn, mepo = mepo_rank, mash = mash_rank,
       mesh = mesh_rank, pool = fn () => names} counts
  end

fun select thmdata counts goal =
  let
    val _ = hhSelection.check counts
    val (freshness, resolve) = capture_names "select" (map #1 (#2 thmdata))
    val result = #rankings (explicit_request thmdata counts goal)
    val _ = freshness ()
    val _ = List.app (fn (_, _, names) => ignore (resolve names)) result
  in result end

fun main_hh_result caller directory thmdata goal =
  let
    val snapshot = hhConfig.snapshot ()
    val configs = available_configs caller
      (configs_of caller (#provers snapshot))
    val options = interactive_options (map #name configs) snapshot
    val schedule = hhSlice.mk_schedule options
    val counts = counted_filters schedule
    val _ = hhSelection.check counts
    val (freshness, resolve) = capture_names caller (map #1 (#2 thmdata))
    val rankings = #rankings (explicit_request thmdata counts goal)
    val _ = freshness ()
  in
    run_counted_schedule caller directory options
      (fn () => rankings) goal freshness (SOME resolve)
  end

fun main_hh directory thmdata goal =
  #tac (main_hh_result "main_hh" directory thmdata goal)

fun main_hh_lemmas directory thmdata goal =
  let
    val lemmas = #lemmas
      (main_hh_result "main_hh_lemmas" directory thmdata goal)
    val resolved = mlThmData.thml_of_namel lemmas
  in SOME (map #1 resolved) end
  handle HOL_ERR _ => NONE

fun hh_goal goal =
  if not (has_boolty_goal goal) then
    raise ERR "hh_goal" "a term is not of type bool"
  else
    let
      val snapshot = hhConfig.snapshot ()
      val configs = available_configs "hh_goal"
        (configs_of "hh_goal" (#provers snapshot))
      val options = interactive_options (map #name configs) snapshot
      val schedule = hhSlice.mk_schedule options
      val maxima = distinct_filter_maxima schedule
      val counts = counted_filters schedule
      val suggestion =
        if List.all (fn (filter, _) => filter = "mash" orelse
          filter = "mepo" orelse filter = "knn" orelse filter = "none" orelse
          filter = "mesh") maxima then
          let
            val selected = select_current goal counts
            val {rankings, freshness, resolver} = selected
            fun execute root options goal rankings progress =
              let
                val result = hhSchedule.run_in_counted_prepared root
                  {options = options, goal = goal, rankings = rankings,
                   resolver = resolver, progress = progress}
                val _ = freshness ()
              in result end
            val root = workdir ()
            val rankings = rankings ()
            val problem = hhSchedule.new_problem_dir root
            val found = ref ([] : unverified list)
            val _ = selection_check selected
            val result = execute problem options goal rankings
              (SOME (progress found))
          in
            case #suggestions result of
                suggestion :: _ => suggestion
              | [] => failed "hh_goal" problem options (!found)
          end
        else
          let
            val service = hhLearnSession.public_service ()
            val captured = hhLearnSession.capture_hammer_context service
            val direct =
              if List.exists (fn (filter, _) => filter = "knn") maxima
              then SOME (hhDirectKnn.capture ()) else NONE
            val others = map (fn (filter, maximum) =>
              (filter, hhLearnSession.hammer_context_rank captured
                {filter = filter, goal = goal, n = maximum}))
              (List.filter (fn (filter, _) => filter <> "knn") maxima)
            fun rank (spec as (filter, _)) =
              case (filter, direct) of
                  ("knn", SOME (data, _, _)) => direct_ranking data goal spec
                | _ => (filter, #2 (valOf (List.find
                    (fn (name, _) => name = filter) others)))
            fun freshness () =
              (if hhLearnSession.hammer_context_current captured then ()
               else raise ERR "hh_goal" "captured theorem inventory is stale";
               case direct of NONE => () | SOME (_, _, check) => check ())
            val resolver = Option.map (fn (_, resolve, _) => resolve) direct
          in
            run_counted_schedule "hh_goal" (workdir ()) options
              (fn () => map (fn spec => with_count spec (rank spec)) counts)
              goal freshness resolver
          end
    in #tac suggestion
    end

fun hh_fork goal = Thread.fork (fn () => ignore (hh_goal goal), attrib)
fun hh goal = let val tac = hh_goal goal in hidef tac goal end
fun holyhammer tm = hidef TAC_PROOF (([], tm), hh_goal ([], tm))

type learning_update =
  {outcome : hhLearnDelta.outcome, work : hhLearnDelta.work}
datatype learning_capture = LearningCapture of
  {epoch : IntInf.int, owner : hhLearnDelta.lineage,
   context : hhLearnDelta.context,
   human : hhLearnDelta.subject -> thm -> hhLearnDelta.verified}
val no_learning_work : hhLearnDelta.work =
  {observations = 0, premises = 0, cells = 0, features = 0, library = 0}

(* Reprojection is explicit learning work, never a ranking-time file read.
   Build a private candidate before changing either live reference. *)
fun learning_state_for library =
  let val context = hhNBData.context library
  in case !retained_learning of
      SOME {stored, context = old, recorder} =>
        if PolyML.pointerEq (old, context) then
          hhLearnDelta.snapshot_projection stored
        else let
          val candidate = hhLearnDelta.stored_recontext context stored
          val state = hhLearnDelta.snapshot_projection candidate
          val _ = Thread_Attributes.uninterruptible (fn _ => fn () =>
            let val marks = publication_epochs state in
              retained_learning := SOME {stored = candidate,
                context = context, recorder = recorder};
              published_delta := SOME state;
              lineage_epochs := marks
            end) ()
        in state end
    | NONE => (case !published_delta of
        NONE => hhLearnDelta.empty context
      | SOME state => #state (hhLearnDelta.recontext context state))
  end
fun hh_learning_state () = learning_state_for (nb_library ())
fun hh_learning_refresh () =
  let val context = hhNBData.context (nb_library ())
  in case !retained_learning of
     NONE => ignore (learning_state_for (nb_library ()))
   | SOME {stored,recorder,...} => let
       val authority = authority_for recorder context
       val candidate = hhLearnDelta.stored_refresh
         {context=context,authority=authority} stored
       val state = hhLearnDelta.snapshot_projection candidate
       val _ = Thread_Attributes.uninterruptible (fn _ => fn () =>
         let val marks = publication_epochs state in
           retained_learning := SOME {stored=candidate,context=context,
                                      recorder=recorder};
           published_delta := SOME state;
           lineage_epochs := marks
         end) ()
     in () end
  end
fun hh_learning_dirty () = !learning_dirty

val learning_recorder : hhAuthority.recorder option ref = ref NONE
val learning_start_failure : string option ref = ref NONE
fun hh_learning_recorder () = !learning_recorder
fun hh_learning_start_error () = !learning_start_failure
val hh_learning_after_command = hhAuthority.after_control
fun start_failure message = (learning_start_failure := SOME message; false)
fun install_learning_observer () =
  Thread_Attributes.uninterruptible (fn _ => fn () =>
  if Option.isSome (!learning_recorder) then
    start_failure "learning observation is already installed"
  else let
    val receipt = TheoryReader.bootstrap_from_heap ()
    fun install boot = let
      val _ = hhAuthority.observe boot
    in case hhAuthority.start boot of
        NONE => start_failure "learning authority is unavailable"
      | SOME recorder => let
          (* Source input only updates private transcript bookkeeping;
             namespace lookup/all operations are the global query aliases. *)
          val _ = QUse.install_observer
            {policy = QUse.DeferPureQueries, hooks = SOME
              {namespace = hhGlobalObserver.namespace,
               command_open = hhGlobalObserver.command_open,
               begin_command = hhGlobalObserver.begin_command,
               end_command = hhGlobalObserver.end_command,
               boundary = hhGlobalObserver.boundary,
               read_chunk = hhGlobalObserver.read_chunk,
               violation = hhGlobalObserver.note_unobserved}}
          val _ = HOL_REPL.observer := SOME
            {namespace = hhGlobalObserver.namespace,
             begin_command = hhGlobalObserver.begin_command,
             read_char = hhGlobalObserver.read_char,
             end_command = hhGlobalObserver.end_command}
          val _ = learning_recorder := SOME recorder
          val _ = learning_start_failure := NONE
        in true end
    end
  in case receipt of NONE => start_failure
       ("trusted heap checkpoint unavailable: " ^
        TheoryReader.bootstrap_heap_status ())
     | SOME boot => install boot end
  handle Interrupt => raise Interrupt
       | error => start_failure (General.exnMessage error)) ()
fun hh_learning_begin () =
  let val passive = QUse.passiveState ()
  in if Option.isSome (#command_writes passive) orelse
        (#initialized passive andalso
         (#commands passive <> 0 orelse #writes passive <> 0)) then
       start_failure "cannot start after an unobserved command"
     else install_learning_observer ()
  end
fun hh_learning_start () =
  let
    fun finish clean =
      if clean then ignore (install_learning_observer ())
      else ignore (start_failure "startup command was not clean")
    val _ = learning_start_failure := NONE
    val accepted = HOL_REPL.afterFirstCleanCommand finish
  in if accepted then true else
       start_failure "start must be the first clean REPL command" end

datatype learning_load_result = LearningSkipped | LearningMissing
  | LearningLoaded of {observations : int, active : int, inactive : int}
  | LearningLoadError of string
fun persistence_error error =
  General.exnMessage error
fun codec_cause error = case error of
    hhLearnDelta.Malformed why => hhDeltaIO.Format why
  | hhLearnDelta.Unsupported why => hhDeltaIO.Unsupported why
  | hhLearnDelta.Resource why => hhDeltaIO.Limit why
  | hhLearnDelta.Io why => hhDeltaIO.Io why
  | hhLearnDelta.Unauthorized why => hhDeltaIO.Format why
  | hhLearnDelta.Internal why => hhDeltaIO.Format why
fun methods_need_learning methods =
  List.exists (fn method => method = "nb" orelse method = "mash" orelse
                            method = "mesh") methods
fun hh_learning_load {path, recorder, methods} =
  case List.find (fn method => not (List.exists (fn known => known = method)
    ["", "none", "knn", "mepo", "nb", "mash", "mesh"])) methods of
      SOME method =>
        LearningLoadError ("unsupported selection method: " ^ method)
    | NONE => if not (methods_need_learning methods) then LearningSkipped else
  case hhDeltaIO.load {path = path, max_bytes = hhDeltaIO.wire_limit} of
      hhDeltaIO.Missing => LearningMissing
    | hhDeltaIO.LoadError {stage, ...} => LearningLoadError stage
    | hhDeltaIO.Loaded bytes =>
        Thread_Attributes.uninterruptible (fn _ => fn () => let
          val loaded = ref NONE
          fun acquire context =
            let val witness = authority_for recorder context
                val candidate = hhLearnDelta.decode_snapshot
                  {context = context, authority = witness} bytes
                val _ = loaded := SOME (context, candidate)
            in hhLearnDelta.snapshot_projection candidate end
          fun install () = let
            val _ = replacing_learning := true
            val outcome = Exn.capture (fn () =>
              if List.exists (fn x => x = "mash" orelse x = "mesh") methods
              then mash_initialize_with
                (SOME {bytes=bytes,recorder=recorder,loaded=loaded,
                  mesh=List.exists (fn method => method="mesh") methods})
                acquire
              else nb_initialize acquire) ()
            val _ = replacing_learning := false
            val _ = Exn.release outcome
            val (context, stored) = valOf (!loaded)
            val usage = hhLearnDelta.snapshot_retained_usage stored
            val _ = retained_learning := SOME
              {stored = stored, context = context, recorder = recorder}
            val _ = learning_dirty := false
          in LearningLoaded {observations = #observations usage,
               active = #active usage,
               inactive = hhLearnDelta.snapshot_inactive_count stored} end
        in install () handle Interrupt => raise Interrupt
          | error => LearningLoadError (persistence_error error) end) ()

fun hh_learning_save {path, recorder} =
  let
    fun prepare () = let
      val library = nb_library ()
      val context = hhNBData.context library
      val state = learning_state_for library
      val witness = authority_for recorder context
      val bytes = case !retained_learning of
          NONE =>
            if Option.isSome recorder andalso not (Option.isSome witness) then
              raise ERR "learning persistence" "authority unavailable"
            else hhLearnDelta.encode_snapshot witness state
        | SOME {stored,...} => hhLearnDelta.encode_retained stored
      fun validate candidate =
        (ignore (hhLearnDelta.decode_snapshot
          {context = context, authority = witness} candidate); NONE)
        handle hhLearnDelta.CodecFailure error => SOME (codec_cause error)
    in #outcome (hhDeltaIO.save_with_completion
      {path = path, bytes = bytes, validate = validate}
      (fn result => case result of hhDeltaIO.Saved _ =>
          learning_dirty := false | _ => ())) end
    fun failure cause = hhDeltaIO.NotPublished
      {stage = "encode", cause = cause, owned_temporary = NONE,
       cleanup_error = NONE}
  in prepare () handle Interrupt => raise Interrupt
    | hhLearnDelta.CodecFailure error => failure (codec_cause error)
    | error => failure (hhDeltaIO.Format (persistence_error error)) end
fun hh_learning_capture () =
  let val library = nb_library ()
      val context = hhNBData.context library
      val state = learning_state_for library
      val human = hhObservation.human_acquirer context
      val _ = if Option.isSome (!published_delta) then ()
        else published_delta := SOME state
  in LearningCapture {epoch = hhLearnDelta.epoch state,
       owner = hhLearnDelta.lineage state, context = context,
       human = human} end
fun learning_apply epoch owner verify state retained =
  if epoch <> hhLearnDelta.epoch state orelse
     not (PolyML.pointerEq (owner, hhLearnDelta.lineage state)) then
    ({state = state, outcome = hhLearnDelta.Rejected hhLearnDelta.StaleEpoch,
      work = no_learning_work}, retained)
  else case verify () of
      hhLearnDelta.Unverified reason =>
        ({state = state, outcome = hhLearnDelta.Rejected reason,
          work = no_learning_work}, retained)
    | hhLearnDelta.Verified observation =>
        (case retained of
           NONE => (hhLearnDelta.add {epoch = epoch, observation = observation}
                      state, NONE)
         | SOME {stored, context, recorder} =>
             let val witness = authority_for recorder context
                 val result = hhLearnDelta.stored_add
                   {epoch = epoch, observation = observation,
                    authority = witness} stored
                 val updated = #stored result
             in ({state = hhLearnDelta.snapshot_projection updated,
                  outcome = #outcome result, work = #work result},
                 SOME {stored = updated, context = context,
                       recorder = recorder}) end)
fun learning_publish (tr : hhLearnDelta.transition) retained =
  Thread_Attributes.uninterruptible (fn _ => fn () =>
    let val state = #state tr
        val marks = publication_epochs state
        val _ = published_delta := SOME state
        val _ = retained_learning := retained
        val _ = lineage_epochs := marks
        val _ = learning_dirty := true
    in {outcome = #outcome tr, work = #work tr} : learning_update end) ()
fun learning_deliver epoch owner verify =
  let val state = hh_learning_state ()
      val (tr, retained) = learning_apply epoch owner verify state
        (!retained_learning)
  in case #outcome tr of
      hhLearnDelta.Rejected _ => {outcome = #outcome tr, work = #work tr}
    | hhLearnDelta.Duplicate =>
        let val old = !published_delta
            val cached = !nb_publication
            val result = learning_publish tr retained
            val _ = case cached of
                SOME (library, state, model) =>
                  if PolyML.pointerEq (state, old) then
                    nb_publication := SOME (library, !published_delta, model)
                  else ()
              | NONE => ()
        in result end
    | _ => learning_publish tr retained
  end
fun hh_observe_human (LearningCapture {epoch, owner, human, ...}) theorem =
  learning_deliver epoch owner (fn () => human hhLearnDelta.Anonymous theorem)
fun hh_observe_saved
    (LearningCapture {epoch, owner, human, ...}) name theorem =
  learning_deliver epoch owner
    (fn () => human (hhLearnDelta.Saved name) theorem)
fun hh_observe_checked
    (LearningCapture {epoch, owner, context, ...}) result =
  learning_deliver epoch owner (fn () => hhObservation.checked context result)
fun hh_unlearn () =
  let val state = hh_learning_state ()
  in case !retained_learning of
      NONE => learning_publish (hhLearnDelta.reset state) NONE
    | SOME {stored, ...} => let
        val reset = hhLearnDelta.stored_reset stored
        val tr = {state = hhLearnDelta.snapshot_projection reset,
          outcome = hhLearnDelta.Reset, work = no_learning_work}
      in learning_publish tr NONE end
  end
fun hh_learn () =
  let val library = nb_library ()
      val context = hhNBData.context library
      val state = learning_state_for library
      val epoch = hhLearnDelta.epoch state
      val owner = hhLearnDelta.lineage state
      val human = hhObservation.human_acquirer context
      val current = current_theory ()
      fun qualify thy = map (fn (name, th) => (thy ^ "Theory." ^ name, th))
      val source = List.concat (map (fn thy => qualify thy (DB.thms thy))
        (ancestry current @ [current])) @
        qualify mlThmData.namespace_tag (mlThmData.unsafe_namespace_thms ())
      fun scan ((name, theorem), (state, retained, outcomes)) =
        let val (tr, next) = learning_apply epoch owner
          (fn () => human (hhLearnDelta.Saved name) theorem) state retained
        in (#state tr, next, (name, #outcome tr) :: outcomes) end
      val (completed, retained, outcomes) =
        foldl scan (state, !retained_learning, []) source
      val _ = Thread_Attributes.uninterruptible (fn _ => fn () =>
        let val marks = publication_epochs completed
        in published_delta := SOME completed; retained_learning := retained;
           lineage_epochs := marks; learning_dirty := true end) ()
  in rev outcomes end
fun hh_relearn () = (ignore (hh_unlearn ()); hh_learn ())

end
