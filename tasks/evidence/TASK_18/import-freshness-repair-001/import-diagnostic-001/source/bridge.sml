structure Task18DirectKnnDiagnostic :> hhDirectKnn =
struct

open HolKernel boolLib aiLib mlFeature

type rows = (string * fea) list
type counts = (int, int) Redblackmap.dict
type seen = (goal, unit) Redblackmap.dict
type accumulated = rows * counts * seen

type ancestors =
  Context.t * string * (string * (string * thm) list) list * accumulated
val cached_ancestors : ancestors option ref = ref NONE

(* DB and theory state live in the immutable context snapshot.  The Poly/ML
   namespace is separate, so retain its ordered theorem identities as well. *)
type binding_index = (string, (string, thm) Redblackmap.dict) Redblackmap.dict
type cached_view =
  Context.t * (string * thm) list * mlThmData.thmdata * binding_index
val cached_view : cached_view option ref = ref NONE

(* Admission is shared by the scored and names-only captures. Even a stale
   first binding marks its goal seen, exactly as the original collector did. *)
fun admit context theorem seen =
  let
    val goal = dest_thm theorem
    val accepted = not (dmem goal seen) andalso
      Theory.uptodate_thm_in context theorem
  in (goal, accepted, dadd goal () seen) end

fun add context thy ((name, theorem), (rows, counts, seen)) =
  let
    val (goal, accepted, seen) = admit context theorem seen
  in
    if not accepted then
      (rows, counts, seen)
    else
      let
        val features = fea_of_goal_in context true goal
      in
        ((thy ^ "Theory." ^ name, features) :: rows,
         count_dict counts features, seen)
      end
  end

fun collect context sources initial =
  foldl (fn ((thy, bindings), acc) => foldl (add context thy) acc bindings)
    initial sources

(* Preserve List.find's first-theory/first-binding behavior, including
   aliases. *)
fun index_bindings captured =
  let
    fun add_binding ((name, theorem), index) =
      if dmem name index then index else dadd name theorem index
    fun add_theory ((thy, bindings), index) =
      if dmem thy index then index
      else dadd thy (foldl add_binding (dempty String.compare) bindings) index
  in
    foldl add_theory (dempty String.compare) captured : binding_index
  end

fun resolve captured names =
  let
    fun expected name =
      (let val (thy, short) = split_string "Theory." name in
         SOME (dfind short (dfind thy captured))
       end handle Redblackmap.NotFound => NONE)
    fun one name =
      let
        val previous = case expected name of
            SOME theorem => theorem
          | NONE => raise Fail ("HolyHammer: uncaptured premise '" ^ name ^ "'")
        val current = (mlThmData.thm_of_name name
          handle HOL_ERR _ => NONE | Fail _ => NONE)
      in
        case current of
            SOME (pair as (_, theorem)) =>
              if PolyML.pointerEq (previous, theorem) andalso
                 uptodate_thm theorem then pair
              else raise Fail ("HolyHammer: stale or rebound premise '" ^
                               name ^ "'")
          | NONE => raise Fail ("HolyHammer: missing premise '" ^ name ^ "'")
      end
  in
    map one names
  end

fun same_bindings (left, right) = ListPair.allEq
  (fn ((a, x), (b, y)) => a = b andalso PolyML.pointerEq (x, y))
  (left, right)

fun capture_parts () =
  let
    val _ = hhReadinessMetrics.count "direct_knn.capture" 1
    fun guard label answer =
      (if answer then () else print ("HH18_DIAG:guard:" ^ label ^ "\n");
       answer)
    val context = Context.snapshot ()
    val _ = current_theory ()
    val current = Theory.current_theory_in context
    fun thms_in thy =
      map (fn ((_, name), (theorem, _)) => (name, theorem))
        (DB.thy_in context thy)
    (* Real theories and DB-only bindings with this synthetic prefix cannot
       be distinguished from Poly/ML namespace premises during resolution. *)
    val reserved = mlThmData.namespace_tag
    val reserved_loaded =
      ((Theory.parents_in context reserved; true) handle HOL_ERR _ => false)
    val _ = if reserved_loaded orelse not (null (thms_in reserved))
      then raise Fail "HolyHammer: reserved namespace theory name" else ()
    fun fresh_for namespace () =
      (print "HH18_DIAG:fresh-for\n";
      if guard "context" (PolyML.pointerEq (context, Context.snapshot ())) andalso
         guard "namespace" (same_bindings
           (namespace, mlThmData.unsafe_namespace_thms ())) andalso
         guard "context" (PolyML.pointerEq (context, Context.snapshot ())) then ()
      else raise Fail "HolyHammer: captured theorem inventory is stale")
    fun rebuild () =
      let
        val source = map (fn thy => (thy, thms_in thy))
          (Theory.ancestry_in context current)
        val _ = if current = mlThmData.namespace_tag orelse
          List.exists (fn (thy, _) => thy = mlThmData.namespace_tag) source
          then raise Fail "HolyHammer: reserved namespace theory name" else ()
        val data = collect context source
          ([], dempty Int.compare, dempty goal_compare)
        val _ = cached_ancestors := SOME (context, current, source, data)
      in (source, data) end
    fun rebuild_view previous_namespace = let
    val (source, inherited) = case !cached_ancestors of
        SOME (old, thy, source, data) =>
          if thy = current andalso PolyML.pointerEq (old, context) andalso
             map #1 source = Theory.ancestry_in context current andalso
             List.all (fn (name, bindings) =>
               same_bindings (bindings, thms_in name)) source
          then (source, data) else rebuild ()
      | NONE => rebuild ()
    val locals = thms_in current
    val namespace = case previous_namespace of
        SOME names => names | NONE => mlThmData.unsafe_namespace_thms ()
    val (rows, counts, _) = collect context
      [(current, locals), (mlThmData.namespace_tag, namespace)] inherited
    val raw =
      (current, locals) :: (mlThmData.namespace_tag, namespace) :: source
    (* Dependency expansion may refer to a loaded nonancestor theory.  Freeze
       its full ordered DB inventory too, including aliases and missing deps. *)
    fun dependency_theories (id, _) =
      let val (thy, name) = split_string "Theory." id in
        if thy = mlThmData.namespace_tag then [] else
          map #1 ((Dep.depidl_of o Tag.dep_of o Thm.tag)
            (DB.fetch_in context thy name)
            handle HOL_ERR _ => [])
      end
    val depnames = mk_sameorder_set String.compare
      (List.concat (map dependency_theories rows))
    val deps = map (fn thy => (thy, thms_in thy)) depnames
    fun check (thy, bindings) =
      guard ("bindings:" ^ thy) (same_bindings (bindings, DB.thms thy))
    fun check_built () =
      if guard "context" (PolyML.pointerEq (context, Context.snapshot ())) andalso
         guard "current-theory" (current = current_theory ()) andalso
         guard "ancestry" (map #1 source = ancestry current) andalso
         List.all check source andalso check (current, locals) andalso
         guard "namespace" (same_bindings
           (namespace, mlThmData.unsafe_namespace_thms ())) andalso
         List.all check deps then ()
      else raise Fail "HolyHammer: captured theorem inventory is stale"
    val _ = (print "HH18_DIAG:check-built\n"; check_built ())
    val weights = learn_tfidf_symfreq_nofilter (length rows) counts
    val _ = (print "HH18_DIAG:check-built\n"; check_built ())
    val index = index_bindings (raw @ deps)
    val _ = (print "HH18_DIAG:check-built\n"; check_built ())
    val data = (weights, rows)
    val _ = cached_view := SOME (context, namespace, data, index)
    in (namespace, data, index) end
    val (namespace, data, index) = case !cached_view of
        SOME (old, names, data, index) =>
          if PolyML.pointerEq (context, old) then
            let val namespace = mlThmData.unsafe_namespace_thms () in
              if same_bindings (namespace, names) andalso
                 guard "context" (PolyML.pointerEq (context, Context.snapshot ()))
              then (namespace, data, index)
              else rebuild_view (SOME namespace)
            end
          else rebuild_view NONE
      | NONE => rebuild_view NONE
    val fresh = fresh_for namespace
    fun resolve_current names =
      let val _ = fresh ()
          val result = resolve index names
          val _ = fresh ()
      in result end
  in
    (data, resolve_current, fresh, index)
  end

fun capture () =
  let val (data, resolve, fresh, _) = capture_parts ()
  in (data, resolve, fresh) end

datatype checked_resolver = CheckedResolver of
  {resolve : string list -> (string * thm) list, fresh : unit -> unit,
   index : binding_index}

fun capture_checked () =
  let val (data, resolve, fresh, index) = capture_parts ()
  in (data, CheckedResolver {resolve = resolve, fresh = fresh, index = index},
      fresh) end

fun capture_names_checked () =
  let
    val _ = hhReadinessMetrics.count "direct_knn.names" 1
    val context = Context.snapshot ()
    val _ = current_theory ()
    val current = Theory.current_theory_in context
    fun thms_in thy =
      map (fn ((_, name), (theorem, _)) => (name, theorem))
        (DB.thy_in context thy)
    val reserved = mlThmData.namespace_tag
    val reserved_loaded =
      ((Theory.parents_in context reserved; true) handle HOL_ERR _ => false)
    val _ = if reserved_loaded orelse not (null (thms_in reserved))
      then raise Fail "HolyHammer: reserved namespace theory name" else ()
    val source = map (fn thy => (thy, thms_in thy))
      (Theory.ancestry_in context current)
    val _ = if current = reserved orelse
      List.exists (fn (thy, _) => thy = reserved) source
      then raise Fail "HolyHammer: reserved namespace theory name" else ()
    val locals = thms_in current
    val namespace = mlThmData.unsafe_namespace_thms ()
    fun add_name thy ((name, theorem), (names, seen)) =
      let val (_, accepted, seen) = admit context theorem seen
      in (if accepted then (thy ^ "Theory." ^ name) :: names else names,
          seen) end
    fun collect_names sources initial =
      foldl (fn ((thy, bindings), state) =>
        foldl (add_name thy) state bindings) initial sources
    val inherited = collect_names source ([], dempty goal_compare)
    val (names, _) = collect_names
      [(current, locals), (reserved, namespace)] inherited
    val raw = (current, locals) :: (reserved, namespace) :: source
    fun dependency_theories id =
      let val (thy, name) = split_string "Theory." id in
        if thy = reserved then [] else
          map #1 ((Dep.depidl_of o Tag.dep_of o Thm.tag)
            (DB.fetch_in context thy name) handle HOL_ERR _ => [])
      end
    val depnames = mk_sameorder_set String.compare
      (List.concat (map dependency_theories names))
    val deps = map (fn thy => (thy, thms_in thy)) depnames
    fun check (thy, bindings) = same_bindings (bindings, DB.thms thy)
    fun fresh () =
      if PolyML.pointerEq (context, Context.snapshot ()) andalso
         same_bindings (namespace, mlThmData.unsafe_namespace_thms ()) andalso
         PolyML.pointerEq (context, Context.snapshot ()) then ()
      else raise Fail "HolyHammer: captured theorem inventory is stale"
    val _ = fresh ()
    val _ = if current = current_theory () andalso
       map #1 source = ancestry current andalso List.all check source andalso
       check (current, locals) andalso List.all check deps then ()
      else raise Fail "HolyHammer: captured theorem inventory is stale"
    val index = index_bindings (raw @ deps)
    fun resolve_current selected =
      let val _ = fresh ()
          val result = resolve index selected
          val _ = fresh ()
      in result end
    val _ = fresh ()
  in (names, CheckedResolver {resolve = resolve_current, fresh = fresh,
                              index = index}, fresh) end

fun checked_fresh (CheckedResolver {fresh, ...}) = fresh ()
fun checked_resolve (CheckedResolver {resolve, ...}) names = resolve names
fun checked_present (CheckedResolver {fresh, index, ...}) names =
  let
    val _ = fresh ()
    fun present name =
      (let val (thy, short) = split_string "Theory." name
       in dmem short (dfind thy index) end
       handle Redblackmap.NotFound => false | HOL_ERR _ => false)
    val result = map present names
    val _ = fresh ()
  in result end

fun rank data goal n =
  if n < 0 then raise Fail "HolyHammer: negative premise count"
  else if n = 0 then []
  else mlNearestNeighbor.thmknn_wdep data n (fea_of_goal true goal)

end

(* This fixture is loaded only after the public observer has started.  The
   structure keeps test values out of the theorem-valued ML namespace. *)
structure Task18PublicBridge =
struct
open HolKernel boolLib
structure H = holyHammer
structure D = hhLearnDelta
structure IO = hhDeltaIO
fun check label okay =
  if okay then print ("HH18_OK:" ^ label ^ "\n")
  else raise Fail ("HH18_FAIL:" ^ label)
fun required name = case OS.Process.getEnv name of
    SOME value => value | NONE => raise Fail (name ^ " missing")
val path = required "HH18_PUBLIC_STATE"
fun read file = let
  val input = BinIO.openIn file
  val result = Exn.capture BinIO.inputAll input
  val _ = BinIO.closeIn input
  in Byte.bytesToString (Exn.release result) end
fun write file text = let
  val output = BinIO.openOut file
  val result = Exn.capture (fn () =>
    BinIO.output (output,Byte.stringToBytes text)) ()
  val _ = BinIO.closeOut output
  in Exn.release result end
fun frame text = Int.toString (size text) ^ ":" ^ text
fun sequence encode values = frame (String.concat (map (frame o encode) values))
fun frames text = let
  val length = size text
  fun loop at acc = if at=length then rev acc else let
    fun colon i = if i>=length then raise Fail "invalid identity"
      else if String.sub (text,i)= #":" then i else colon (i+1)
    val stop=colon at
    val count=case Int.fromString (String.substring (text,at,stop-at)) of
        SOME n => n | NONE => raise Fail "invalid identity length"
    val start=stop+1
    val _ = if count>=0 andalso count<=length-start then ()
      else raise Fail "truncated identity"
    in loop (start+count) (String.substring (text,start,count)::acc) end
  in loop 0 [] end
fun premise text = case frames text of
    ["saved-premise",_,name,statement] =>
      sequence frame ["saved-premise",name,statement]
  | _ => raise Fail "unexpected saved identity"
fun subject text = case frames text of
    ["saved",saved] => sequence frame ["saved",premise saved]
  | ["anonymous",g] => sequence frame ["anonymous",g]
  | _ => raise Fail "unexpected subject identity"
fun document text = case frames text of
    ["document",_,schema,subj,features] =>
      sequence frame ["document",schema,subject subj,features]
  | _ => raise Fail "unexpected document identity"
fun frequencies rows = sequence
  (fn (k,v) => frame (Int.toString k) ^ frame (Int.toString v)) rows
fun state () = H.hh_learning_state ()
fun goal () = dest_thm arithmeticTheory.ADD1
val requests = [("mash",32),("mesh",32),("knn",32),("mepo",32)]
fun rankings () = let
  val selected = H.select_current (goal ()) requests
  val result = H.selection_rankings selected
  val _ = H.selection_check selected
  val _ = app (fn (_,_,names) => ignore (H.selection_resolve selected names))
    result
  in result end
fun snapshot () = let
  val current = state ()
  val usage = D.usage current
  val df = D.document_counts current
  fun count (name,{total,frequencies=fs}) =
    frame (premise name) ^ frame (Int.toString total) ^ frequencies fs
  fun observation {document=key,premises,effective,active} =
    frame (document key) ^ sequence (frame o premise) premises ^
    sequence (frame o premise) effective ^ (if active then "1" else "0")
  fun rank (name,n,names) =
    frame name ^ frame (Int.toString n) ^ sequence frame names
  in sequence Int.toString [#observations usage,#documents usage,#active usage,
       #incidences usage] ^ frame (Int.toString (#total df)) ^
     frequencies (#frequencies df) ^ sequence count (D.premise_counts current) ^
     sequence observation (D.observation_entries current) ^
     sequence rank (rankings ()) ^ sequence frame (H.nb 32 (goal ())) end
fun memory () = let val current = state () in
  (D.epoch current,D.usage current,D.premise_counts current,
   D.document_counts current,D.observation_entries current,
   D.inactive_reasons current) end
fun recorder () = case H.hh_learning_recorder () of
    SOME value => SOME value | NONE => raise Fail "observer unavailable"
fun load file methods = H.hh_learning_load
  {path=file,recorder=recorder (),methods=methods}
fun save file = H.hh_learning_save {path=file,recorder=recorder ()}
fun saved file = case save file of IO.Saved {bytes} =>
      check "durable-save" (bytes>0 andalso not (H.hh_learning_dirty ()))
  | _ => raise Fail "expected durable save"
fun loaded file count active = case load file ["mash","mesh"] of
    H.LearningLoaded {observations,active=actual,inactive} =>
      check "load-counts"
        (observations=count andalso actual=active andalso inactive=count-active)
  | _ => raise Fail "expected loaded state"
val saved_name = "Task18PublicTheory.saved"
fun saved_theorem () = DB.fetch "Task18Public" "saved"
fun human_proof () = LIST_CONJ [arithmeticTheory.ADD1,arithmeticTheory.ADD_COMM]
fun seed () = let
  val token = H.hh_learning_capture ()
  val named = H.hh_observe_saved token saved_name (saved_theorem ())
  val human = H.hh_observe_human token (human_proof ())
  val usage = D.usage (state ())
  in check "accepted-is-memory-only"
      (#outcome named=D.Accepted andalso #outcome human=D.Accepted andalso
       #observations usage=2 andalso #active usage=2 andalso
       #incidences usage>0 andalso H.hh_learning_dirty () andalso
       not (OS.FileSys.access (path,[]))) end
fun record_writer () = (saved path; write (path ^ ".expected") (snapshot ()))
fun read_writer () =
  (loaded path 2 2;
   check "fresh-restart-parity" (snapshot ()=read (path ^ ".expected")))
fun duplicate () = let
  val prior = memory ()
  val token = H.hh_learning_capture ()
  val named = H.hh_observe_saved token saved_name (saved_theorem ())
  val human = H.hh_observe_human token (human_proof ())
  in check "duplicate-after-restart"
    (#outcome named=D.Duplicate andalso #outcome human=D.Duplicate andalso
     memory ()=prior) end
fun reload () = let
  val before_state=snapshot ()
  val token=H.hh_learning_capture ()
  val _=loaded path 2 2
  val stale=H.hh_observe_saved token saved_name (saved_theorem ())
  in check "serialized-reload-fences-prior-capture"
    (#outcome stale=D.Rejected D.StaleEpoch andalso snapshot ()=before_state)
  end
fun reset durable = let
  val token = H.hh_learning_capture ()
  val change = H.hh_unlearn ()
  val old = H.hh_observe_saved token saved_name (saved_theorem ())
  val _ = check "volatile-reset-and-epoch-fence"
    (#outcome change=D.Reset andalso
     #outcome old=D.Rejected D.StaleEpoch andalso
     #observations (D.usage (state ()))=0 andalso H.hh_learning_dirty ())
  in if durable then saved path else () end
fun empty () = case load path ["nb"] of
    H.LearningLoaded {observations=0,active=0,inactive=0} =>
      check "durable-empty-restart" (#observations (D.usage (state ()))=0)
  | _ => raise Fail "expected durable empty state"
fun malformed () = let
  val prior = memory ()
  val bytes = read (path ^ ".bad")
  val result = load (path ^ ".bad") ["nb"]
  in check "malformed-preserves-memory-and-file"
    ((case result of H.LearningLoadError _ => true | _ => false) andalso
     memory ()=prior andalso read (path ^ ".bad")=bytes) end
fun missing () = let
  val prior = memory ()
  val result = load (path ^ ".missing") ["nb"]
  in check "missing-preserves-memory"
    ((case result of H.LearningMissing => true | _ => false) andalso
     memory ()=prior) end
fun changed () =
  (loaded path 2 0;
   check "changed-lineage-inactive" (null (D.premise_counts (state ())));
   saved (path ^ ".foreign"))
val remembered_context : Context.t option ref = ref NONE
fun remember_context () =
  (remembered_context:=SOME (Context.snapshot ());
   check "context-remembered" true)
fun inactive_context () =
  (H.hh_learning_refresh ();
   check "changed-context-is-inactive"
     (let val usage=D.usage (state ()) in
        #observations usage=2 andalso #active usage=0 end))
fun restore_context () = Context.restore (valOf (!remembered_context))
fun restored_context () =
  (H.hh_learning_refresh ();
   check "exact-context-restores-learning"
     (snapshot ()=read (path ^ ".expected")))
val remembered_witness : hhAuthority.witness option ref = ref NONE
fun remember_witness () = let
  val context = hhNBData.context (H.nb_library ())
  val promoted = valOf (D.persistence_context_of context)
  val witness = valOf (D.capture_authority (valOf (recorder ())) promoted)
  in remembered_witness := SOME witness;
     check "pre-import-authority" true end
fun diagnostic () = let
  val _ = print "HH18_DIAG:phase:post-original-failure\n"
  val result = Exn.capture (fn () => let
    val ((_,rows),_,fresh) = Task18DirectKnnDiagnostic.capture ()
    val _ = fresh ()
    val _ = ignore (hhNBData.make_current_with
      {compatibility="task18-import-diagnostic",
       schema="mlFeature.sfea_of_goal/true",rows=rows,
       existing_context=NONE})
    val _ = print "HH18_DIAG:model-built\n"
    val _ = fresh ()
    in print "HH18_DIAG:probe-passed\n" end) ()
  val _ = case result of Exn.Res _ => () | Exn.Exn error =>
    print ("HH18_DIAG:probe-error:" ^ General.exnMessage error ^ "\n")
  in () end
fun same_namespace (left,right) = ListPair.allEq
  (fn ((a,x),(b,y)) => a=b andalso PolyML.pointerEq(x,y)) (left,right)
fun original_refresh () = let
  val prior_context = Context.snapshot ()
  val prior_namespace = mlThmData.unsafe_namespace_thms ()
  val (result,report) = hhReadinessMetrics.capture
    {clock=Time.now,cancelled=fn () => false} H.hh_learning_refresh
  val after_context = Context.snapshot ()
  val after_namespace = mlThmData.unsafe_namespace_thms ()
  val _ = print ("HH18_DIAG:original-context-same:" ^
    Bool.toString (PolyML.pointerEq(prior_context,after_context)) ^ "\n")
  val _ = print ("HH18_DIAG:original-namespace-same:" ^
    Bool.toString (same_namespace(prior_namespace,after_namespace)) ^ "\n")
  val _ = print ("HH18_DIAG:original-direct-captures:" ^ IntInf.toString
    (hhReadinessMetrics.counter report "direct_knn.capture") ^ "\n")
  val _ = case result of Exn.Res _ =>
      print "HH18_DIAG:original-unreproduced\n"
    | Exn.Exn error =>
      (print ("HH18_DIAG:original-error:" ^ General.exnMessage error ^ "\n");
       diagnostic ())
  in Exn.release result end
fun after_import () = let
  val old = valOf (!remembered_witness)
  val _ = original_refresh ()
  val context = hhNBData.context (H.nb_library ())
  val promoted = valOf (D.persistence_context_of context)
  val fresh = D.capture_authority (valOf (recorder ())) promoted
  val usage = D.usage (state ())
  in check "import-revokes-and-recaptures-authority"
    (not (Option.isSome (hhAuthority.descriptor old)) andalso
     Option.isSome fresh
     andalso #observations usage=2 andalso #active usage=0) end
fun recreated_binding () =
  (H.hh_learning_refresh ();
   check "recreated-binding-remains-inactive"
     (let val usage=D.usage (state ()) in
        #observations usage=2 andalso #active usage=0 end))
fun initial_inactive () = loaded path 2 0
fun seed_alternate () = let
  val token = H.hh_learning_capture ()
  val named = H.hh_observe_saved token saved_name (saved_theorem ())
  val human = H.hh_observe_human token (human_proof ())
  val usage = D.usage (state ())
  val _ = print ("HH18_ALT: observations=" ^
                 Int.toString (#observations usage) ^
                 " active=" ^ Int.toString (#active usage) ^
                 " named-accepted=" ^
                 Bool.toString (#outcome named=D.Accepted) ^
                 " human-accepted=" ^
                 Bool.toString (#outcome human=D.Accepted) ^
                 " named-duplicate=" ^
                 Bool.toString (#outcome named=D.Duplicate) ^
                 " human-duplicate=" ^
                 Bool.toString (#outcome human=D.Duplicate) ^
                 "\n")
  in check "alternate-group-authorized"
    (#outcome named=D.Accepted andalso #outcome human=D.Accepted andalso
     #observations usage=2 andalso #active usage=2) end
fun initially_inactive_restored () = let
  val _ = H.hh_learning_refresh ()
  val usage = D.usage (state ())
  val _ = check "initially-inactive-restores" (#active usage=2)
  val merged = path ^ ".merged"
  val _ = saved merged
  val _ = loaded merged 4 2
  in check "both-groups-retained" true end
fun wait_after_reset () = let
  val change=H.hh_unlearn ()
  val _ = check "kill-fixture-reset-accepted" (#outcome change=D.Reset)
  val _ = print "HH18_READY:volatile-reset\n"
  val _ = TextIO.flushOut TextIO.stdOut
  fun wait () = (OS.Process.sleep (Time.fromSeconds 1); wait ())
  in wait () end
fun readonly () = let
  val original=read path
  val _=reset false
  in check "read-only-save-rejected"
       ((case save path of IO.NotPublished _ => true | _ => false) andalso
        H.hh_learning_dirty () andalso read path=original) end
val prover_receipt : hhReconstruct.checked_result option ref = ref NONE
fun prover () = let
  val _ = check "runtime-scratch"
    (aiLib.scratch_dir_of () = required "HOL4_SCRATCH")
  val config = case hhProver.lookup "e" of SOME c => c
    | NONE => raise Fail "e prover is not registered"
  val _ = check "real-e-available" (Option.isSome (hhProver.find_exec config))
  val _ = app hhConfig.hh_set
    [("provers","e"),("slices","1"),("cores","1"),("timeout","20"),
     ("filter","mash"),("cache","false")]
  val before_state=memory ()
  val target=goal ()
  val problem=hhSchedule.new_problem_dir (OS.Path.dir path)
  val result=hhSchedule.run_in problem
    {options=hhConfig.snapshot (),goal=target,
     rankings=[("mash",["arithmeticTheory.ADD1"])],progress=NONE}
  val _ = check "real-uncached-e-theorem"
    (not (null (#suggestions result)) andalso
     List.exists (fn (_,status,_,cached) =>
       status=hhProver.SzsTheorem andalso not cached) (#slices_run result))
  val suggestion=hd (#suggestions result)
  val theorem=Tactical.TAC_PROOF (target,#tac suggestion)
  val checked=hhReconstruct.checked_reconstruct
    (hhReconstruct.minimize (#lemmas suggestion) target)
  val allowed=hhReconstruct.checked_result_background_oracles checked
  fun safe th=List.all (fn tag => tag="DISK_THM" orelse
    List.exists (fn prior => prior=tag) allowed)
      (#1 (Tag.dest_tag (Thm.tag th)))
  val _ = check "kernel-replay-without-implicit-learning"
    (memory ()=before_state andalso uptodate_thm theorem andalso
     null (hyp theorem) andalso
     aconv (concl theorem) (concl arithmeticTheory.ADD1) andalso safe theorem
     andalso safe (hhReconstruct.checked_result_theorem checked))
  in prover_receipt := SOME checked end
fun learn_prover () = let
  val token=H.hh_learning_capture ()
  val learned=H.hh_observe_checked token (valOf (!prover_receipt))
  in check "explicit-checked-proof-learned" (#outcome learned=D.Accepted) end
fun prover_save () =
  (saved path; write (path ^ ".prover.expected") (snapshot ()))
fun prover_read () =
  (loaded path 3 3;
   check "checked-proof-restart" (snapshot ()=read (path ^ ".prover.expected")))
end
