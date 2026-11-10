structure hhDirectKnn :> hhDirectKnn =
struct

open HolKernel boolLib aiLib mlFeature

type rows = (string * fea) list
type counts = (int, int) Redblackmap.dict
type seen = (goal, unit) Redblackmap.dict
type accumulated = rows * counts * seen

type db_bindings = (string * thm * DB.binding_id) list
type ancestors =
  Context.t * string * (string * db_bindings) list * accumulated
val cached_ancestors : ancestors option ref = ref NONE

(* DB and theory state live in the immutable context snapshot.  The Poly/ML
   namespace is separate, so retain its ordered theorem identities as well. *)
datatype binding = DbBinding of thm * DB.binding_id
                 | NamespaceBinding of thm
datatype source = DbSource of string * db_bindings
                | NamespaceSource of (string * thm) list
type binding_index =
  (string, (string, binding) Redblackmap.dict) Redblackmap.dict
type cached_view =
  Context.t * (string * thm) list * mlThmData.thmdata * binding_index
val cached_view : cached_view option ref = ref NONE

(* Use the documented identity of the exact snapshot, independent of its
   immutable record representation and preserved across restoration. *)
fun same_context (left : Context.t, right : Context.t) =
  Context.snapshot_key left = Context.snapshot_key right

fun require_fresh reason condition =
  if condition then () else
    raise Fail ("HolyHammer: captured theorem inventory is stale: " ^ reason)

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

(* DB payloads and authority IDs come from the SAME immutable snapshot. *)
fun db_bindings context thy =
  map (fn ((_, name), (theorem, _)) =>
    case DB.binding_id_in context {Thy=thy,Name=name} of
        SOME id => (name,theorem,id)
      | NONE => raise Fail "HolyHammer: missing DB binding identity")
    (DB.thy_in context thy)
fun same_db_bindings (left,right) = ListPair.allEq
  (fn ((a,_,x),(b,_,y)) => a=b andalso DB.same_binding_id(x,y))
  (left,right)
fun collect_db context sources initial =
  foldl (fn ((thy,bindings),acc) => foldl
    (fn ((name,theorem,_),state) => add context thy ((name,theorem),state))
    acc bindings) initial sources

(* Preserve List.find's first-theory/first-binding behavior, including
   aliases. *)
fun index_bindings captured =
  let
    fun add_binding ((name, value), index) =
      if dmem name index then index else dadd name value index
    fun add_theory (DbSource (thy, bindings), index) =
          if dmem thy index then index else
          let val entries=foldl (fn ((name,theorem,id),saved) =>
                add_binding ((name,DbBinding(theorem,id)),saved))
                (dempty String.compare) bindings
          in dadd thy entries index end
      | add_theory (NamespaceSource bindings, index) =
          if dmem mlThmData.namespace_tag index then index else
          let val entries=foldl (fn ((name,theorem),saved) =>
                add_binding ((name,NamespaceBinding theorem),saved))
                (dempty String.compare) bindings
          in dadd mlThmData.namespace_tag entries index end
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
            SOME binding => binding
          | NONE => raise Fail ("HolyHammer: uncaptured premise '" ^ name ^ "'")
        val current = ((case previous of
            NamespaceBinding _ => Option.map (fn pair => (pair,NONE))
              (mlThmData.thm_of_name name)
          | DbBinding _ =>
              let
                val snapshot=Context.snapshot()
                val (thy,short)=split_string "Theory." name
                val theorem=DB.fetch_in snapshot thy short
                val id=DB.binding_id_in snapshot {Thy=thy,Name=short}
              in SOME((name,theorem),id) end)
          handle HOL_ERR _ => NONE | Fail _ => NONE)
      in
        case current of
            SOME ((pair as (_, theorem)), id) =>
              if (case (previous,id) of
                      (NamespaceBinding old,_) =>
                        PolyML.pointerEq(old,theorem)
                    | (DbBinding (_,old),SOME now) =>
                        DB.same_binding_id(old,now)
                    | _ => false) andalso uptodate_thm theorem then pair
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
    val context = Context.snapshot ()
    val _ = current_theory ()
    val current = Theory.current_theory_in context
    fun thms_in thy = db_bindings context thy
    (* Real theories and DB-only bindings with this synthetic prefix cannot
       be distinguished from Poly/ML namespace premises during resolution. *)
    val reserved = mlThmData.namespace_tag
    val reserved_loaded =
      ((Theory.parents_in context reserved; true) handle HOL_ERR _ => false)
    val _ = if reserved_loaded orelse not (null (thms_in reserved))
      then raise Fail "HolyHammer: reserved namespace theory name" else ()
    fun fresh_for namespace () =
      (require_fresh "snapshot before namespace"
         (same_context (context, Context.snapshot ()));
       require_fresh "namespace bindings"
         (same_bindings (namespace, mlThmData.unsafe_namespace_thms ()));
       require_fresh "snapshot after namespace"
         (same_context (context, Context.snapshot ())))
    fun rebuild () =
      let
        val source = map (fn thy => (thy, thms_in thy))
          (Theory.ancestry_in context current)
        val _ = if current = mlThmData.namespace_tag orelse
          List.exists (fn (thy, _) => thy = mlThmData.namespace_tag) source
          then raise Fail "HolyHammer: reserved namespace theory name" else ()
        val data = collect_db context source
          ([], dempty Int.compare, dempty goal_compare)
        val _ = cached_ancestors := SOME (context, current, source, data)
      in (source, data) end
    fun rebuild_view previous_namespace = let
    val (source, inherited) = case !cached_ancestors of
        SOME (old, thy, source, data) =>
          if thy = current andalso same_context (old, context) andalso
             map #1 source = Theory.ancestry_in context current andalso
             List.all (fn (name, bindings) =>
               same_db_bindings (bindings, thms_in name)) source
          then (source, data) else rebuild ()
      | NONE => rebuild ()
    val locals = thms_in current
    val namespace = case previous_namespace of
        SOME names => names | NONE => mlThmData.unsafe_namespace_thms ()
    val local_data = collect_db context [(current,locals)] inherited
    val (rows, counts, _) = collect context
      [(mlThmData.namespace_tag, namespace)] local_data
    val raw = DbSource(current,locals) :: NamespaceSource namespace ::
      map DbSource source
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
      same_db_bindings (bindings, db_bindings (Context.snapshot()) thy)
    fun check_built () =
      (require_fresh "snapshot"
         (same_context (context, Context.snapshot ()));
       require_fresh "current theory" (current = current_theory ());
       require_fresh "ancestry" (map #1 source = ancestry current);
       require_fresh "ancestor theorem bindings" (List.all check source);
       require_fresh "local theorem bindings" (check (current, locals));
       require_fresh "namespace bindings"
         (same_bindings (namespace, mlThmData.unsafe_namespace_thms ()));
       require_fresh "dependency theorem bindings" (List.all check deps))
    val _ = check_built ()
    val weights = learn_tfidf_symfreq_nofilter (length rows) counts
    val _ = check_built ()
    val index = index_bindings (raw @ map DbSource deps)
    val _ = check_built ()
    val data = (weights, rows)
    val _ = cached_view := SOME (context, namespace, data, index)
    in (namespace, data, index) end
    val (namespace, data, index) = case !cached_view of
        SOME (old, names, data, index) =>
          if same_context (context, old) then
            let val namespace = mlThmData.unsafe_namespace_thms () in
              if same_bindings (namespace, names) andalso
                 same_context (context, Context.snapshot ())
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
    fun thms_in thy = db_bindings context thy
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
      foldl (fn ((thy, bindings), state) => foldl
        (fn ((name,theorem,_),acc) => add_name thy ((name,theorem),acc))
        state bindings) initial sources
    val inherited = collect_names source ([], dempty goal_compare)
    val local_names = collect_names [(current,locals)] inherited
    val (names, _) = foldl (add_name reserved) local_names namespace
    val raw = DbSource(current,locals) :: NamespaceSource namespace ::
      map DbSource source
    fun dependency_theories id =
      let val (thy, name) = split_string "Theory." id in
        if thy = reserved then [] else
          map #1 ((Dep.depidl_of o Tag.dep_of o Thm.tag)
            (DB.fetch_in context thy name) handle HOL_ERR _ => [])
      end
    val depnames = mk_sameorder_set String.compare
      (List.concat (map dependency_theories names))
    val deps = map (fn thy => (thy, thms_in thy)) depnames
    fun check (thy, bindings) =
      same_db_bindings (bindings, db_bindings (Context.snapshot()) thy)
    fun fresh () =
      (require_fresh "snapshot before namespace"
         (same_context (context, Context.snapshot ()));
       require_fresh "namespace bindings"
         (same_bindings (namespace, mlThmData.unsafe_namespace_thms ()));
       require_fresh "snapshot after namespace"
         (same_context (context, Context.snapshot ())))
    val _ = fresh ()
    val _ = require_fresh "current theory" (current = current_theory ())
    val _ = require_fresh "ancestry" (map #1 source = ancestry current)
    val _ = require_fresh "ancestor theorem bindings" (List.all check source)
    val _ = require_fresh "local theorem bindings" (check (current, locals))
    val _ = require_fresh "dependency theorem bindings" (List.all check deps)
    val index = index_bindings (raw @ map DbSource deps)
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
