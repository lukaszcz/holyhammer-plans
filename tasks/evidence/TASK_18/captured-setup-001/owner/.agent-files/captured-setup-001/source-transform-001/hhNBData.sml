structure hhNBData =
struct
open HolKernel aiLib
val ERR = mk_HOL_ERR "hhNBData"

datatype library = Library of
  {context : hhLearnDelta.context, baseline : hhNB.baseline,
   facts : (string * thm) list, dependencies : string -> string list option}
fun context (Library {context, ...}) = context
fun baseline (Library {baseline, ...}) = baseline
fun facts (Library {facts, ...}) = facts
fun dependencies (Library {dependencies, ...}) name = dependencies name
fun empty library = hhNB.empty (baseline library)
fun attach library state =
  let
    (* The state may have been delivered from a different exact closure.
       Recontext is pure and does not inspect the ambient theory. Never
       trust another state's active bit against this library. *)
    val state = #state (hhLearnDelta.recontext (context library) state)
  in hhNB.attach_count_rows (baseline library)
    {documents = hhLearnDelta.document_entries state,
     observations = hhLearnDelta.observation_entries state,
     counts = hhLearnDelta.count_rows state} end

val test_purity_calls = ref 0
fun pure tm =
  (test_purity_calls := !test_purity_calls+1;
  if is_const tm then
    let val {Thy, ...} = dest_thy_const tm
    in Thy = "min" orelse Thy = "bool" end
  else if is_comb tm then pure (rator tm) andalso pure (rand tm)
  else if is_abs tm then pure (body tm)
  else true)

type training = {resolver:hhNB.identity_resolver,
                 documents:hhNB.indexed_document list,
                 candidates:hhNB.indexed_candidate list,
                 observations:hhNB.indexed_observation list,
                 aliases:(int * int) list}
type prepared = {context : hhLearnDelta.context, facts : (string * thm) list,
                 rows : (string * int list) list, training : training,
                 dependencies : string -> string list option}
datatype inputs = Supplied of (string * int list) list | Captured

fun prepare_inputs {context, inputs, facts, definitions} : prepared =
  let
    val entry_environment = Context.snapshot ()
    val entry_generation = Context.mutation_serial ()
    fun check_context () =
      if PolyML.pointerEq (entry_environment,Context.snapshot ()) andalso
         entry_generation = Context.mutation_serial () andalso
         PolyML.pointerEq (entry_environment,Context.snapshot ()) then ()
      else raise ERR "make" "capture environment changed during preparation"
    val named = dnew String.compare facts
    val defs = dnew String.compare (map (fn n => (n, ())) definitions)
    fun theorem name = case Redblackmap.peek (named, name) of
        SOME th => if uptodate_thm th then th else
          raise ERR "make" ("stale captured theorem: " ^ name)
      | NONE => raise ERR "make" ("missing captured theorem: " ^ name)
    (* Full fact IDs remain distinct even when aliases share a score row.
       Capture metadata without forcing any canonical statement/identity. *)
    fun capture (name,th) = case inputs of
        Supplied _ =>
          (case hhLearnDelta.captured_theorem context name of NONE => NONE
           | SOME _ => case hhLearnDelta.captured_binding context
               {name=name,theorem=th} of
                 SOME binding => SOME (name,th,binding,NONE)
               | NONE => raise ERR "make"
                   ("captured statement differs: " ^ name))
      | Captured =>
          (case hhLearnDelta.captured_input context {name=name,theorem=th} of
              NONE => (case hhLearnDelta.captured_theorem context name of
                  NONE => NONE
                | SOME _ => raise ERR "make"
                    ("captured statement differs: " ^ name))
            | SOME {theorem,pure,identity,document} =>
                SOME (name,th,{identity=identity,document=document},
                  if PolyML.pointerEq (theorem,th) then SOME pure else NONE))
    val bindings = Vector.fromList (List.mapPartial capture (dlist named))
    (* bindings preserves the distinct String.compare order of named. *)
    val fact_ids = (case inputs of
        Captured => Redblackmap.fromOrderedList String.compare
      | Supplied _ => dnew String.compare) (Vector.foldri
        (fn (i,(name,_,_,_),rest) => (name,i)::rest) [] bindings)
    fun identity name = Redblackmap.peek (fact_ids,name)
    val next_document = ref 0
    fun entry (name,supplied) = let
      (* Captured bindings have already checked the winning named theorem.
         Supplied rows retain their original demand and exception order. *)
      val checked = case inputs of Supplied _ => NONE | Captured =>
        Option.map (fn id => (id,Vector.sub (bindings,id))) (identity name)
      val th = case checked of
          SOME (_,(_,th,_,_)) => (check_context (); th)
        | NONE => theorem name
      val fs = mlFeature.sfea_of_goal true (dest_thm th)
      val extracted = mk_fast_set Int.compare (map hash_string fs)
      val ints = case supplied of NONE => extracted | SOME ints =>
        if extracted=mk_fast_set Int.compare ints then ints else
          raise ERR "make" ("feature schema/input mismatch: " ^ name)
      val (fact,binding) = case checked of
          SOME (id,(_,_,binding,_)) => (id,binding)
        | NONE => let
            val id = case identity name of SOME id => id | NONE =>
              raise ERR "make" ("uncaptured candidate: " ^ name)
            val (_,_,binding,_) = Vector.sub (bindings,id)
          in (id,binding) end
      val emit_document = #document binding fs
      val doc = !next_document
      val _ = next_document := doc+1
    in (name,th,fact,doc,ints,emit_document) end
    val entries = map entry (case inputs of
        Supplied rows => map (fn (name,ints) => (name,SOME ints)) rows
      | Captured => map (fn (name,_) => (name,NONE)) facts)
    val rows = map (fn (name,_,_,_,ints,_) => (name,ints)) entries
    val documents = map (fn (_,_,_,doc,ints,_) =>
      {identity=doc,features=ints} : hhNB.indexed_document) entries
    fun candidate_purity fact th =
      case Vector.sub (bindings,fact) of (_,_,_,SOME value) => value
        | _ => pure (concl th)
    val candidates = map (fn (name,th,fact,doc,_,_) =>
      {name=name,identity=fact,document=doc,pure=candidate_purity fact th}
        : hhNB.indexed_candidate) entries
    val document_ids = dnew String.compare
      (map (fn (name,_,_,doc,_,_) => (name,doc)) entries)
    val emit_documents = Vector.fromList
      (map (fn (_,_,_,_,_,emit) => emit) entries)
    fun resolve_fact external =
      case hhLearnDelta.captured_identity_name external of
        NONE => NONE
      | SOME name => case identity name of NONE => NONE
        | SOME id => let val (_,_,binding,_) = Vector.sub(bindings,id)
          in if String.compare(external,#identity binding ())=EQUAL then
               SOME id else NONE end
    fun resolve_document external =
      case hhLearnDelta.captured_document_name external of NONE => NONE
      | SOME name => case Redblackmap.peek(document_ids,name) of NONE => NONE
        | SOME id => if String.compare
            (external,Vector.sub(emit_documents,id) ())=EQUAL then SOME id
          else NONE
    val resolver = {facts=Vector.length bindings,documents=length entries,
                    fact=resolve_fact,document=resolve_document}
    (* Normalized captured goals have the same equality as goal_text in this
       validated symbol context. Map order is private; FIRST candidate wins. *)
    fun statement th = let val (hs,c) = dest_thm th
      in (mk_fast_set Term.compare hs,c) end
    val goal_compare = pair_compare (list_compare Term.compare,Term.compare)
    (* Full captured input admitted every fact before reaching this point.
       Its existing exact name index is the same membership set. Supplied
       populations retain their independent admission and alias scan. *)
    val admitted = case inputs of Captured => NONE | Supplied _ => SOME
      (dnew String.compare
        (map (fn c : hhNB.indexed_candidate => (#name c,())) candidates))
    fun admitted_name name = case admitted of NONE => dmem name fact_ids
      | SOME names => dmem name names
    val nonadmitted = case inputs of Captured => [] | Supplied _ =>
      List.filter (fn (name,_) =>
        Option.isSome (identity name) andalso not (admitted_name name)) facts
    val aliases = if null nonadmitted then [] else let
      val candidate_goals = foldl (fn ((_,th,fact,_,_,_),table) =>
        let val key = statement th in
          if dmem key table then table else dadd key fact table end)
        (dempty goal_compare) entries
      fun alias (name,th) = let
        val _ = if uptodate_thm th then () else
          raise ERR "make" ("stale captured theorem: " ^ name)
      in case (identity name,Redblackmap.peek(candidate_goals,statement th)) of
          (SOME source,SOME target) => SOME (source,target) | _ => NONE end
    in List.mapPartial alias nonadmitted end
    (* A proof used to scan DB.thms for every dependency. Index each
       requested theory once, for this make only. Keep the FIRST binding
       even if stale: falling through to a later alias changes intactness.
       Resolve that binding through DB.fetch, just as thmid_of_depid does;
       the captured-fact table is not the authority for source metadata. *)
    val depindices = ref (dempty String.compare)
    fun depname (thy, number) =
      let
        val index = case Redblackmap.peek (!depindices, thy) of
            SOME index => index
          | NONE =>
              let
                (* An unsaved DB binding can make the old scan raise.
                   Preserve its position: earlier matches still succeed. *)
                fun build [] index = (index, NONE)
                  | build ((name, th) :: rest) index =
                      (case (Exn.Res (mlThmData.depnumber_of_thm th)
                         handle e as HOL_ERR _ => Exn.Exn e) of
                          Exn.Exn e => (index, SOME e)
                        | Exn.Res n => build rest
                            (if dmem n index then index
                             else dadd n name index))
                val index = build (DB.thms thy) (dempty Int.compare)
                val _ = depindices := dadd thy index (!depindices)
              in index end
        val (bindings, failure) = index
      in case Redblackmap.peek (bindings, number) of
          NONE => (case failure of NONE => NONE | SOME e => raise e)
        | SOME name =>
            if can (DB.fetch thy) name andalso
              uptodate_thm (DB.fetch thy name)
            then SOME (thy ^ "Theory." ^ name) else NONE
      end
    (* The same first-binding index is used for baseline eligibility and
       public dependency expansion. Expansion retains the complete resolved
       subset regardless of baseline proof eligibility or raw count. *)
    val expanded = ref (dempty String.compare)
    fun dependencies name =
      case Redblackmap.peek (!expanded, name) of
          SOME resolved => SOME resolved
        | NONE => case Redblackmap.peek (named, name) of
            NONE => NONE
          | SOME _ =>
              let val (thy, short) = split_string "Theory." name in
                if thy = mlThmData.namespace_tag then SOME []
                else SOME (List.mapPartial depname
                  (Dep.depidl_of (Tag.dep_of (tag (DB.fetch thy short)))))
              end
    fun proof (name, th, _, doc, _, _) =
      if dmem name defs then NONE else
      let
        (* Namespace theorems have no ordinary source proof metadata.
           Count the raw list BEFORE resolution or premise deduplication.
           A complete empty proof, unlike broken evidence, is eligible. *)
        val namespace = String.isPrefix
          (mlThmData.namespace_tag ^ "Theory.") name
        val raw = if namespace then [] else
          Dep.depidl_of (Tag.dep_of (tag th))
      in if length raw > 20 then NONE else
        let
          val deps = map depname raw
          val resolved = map (Option.mapPartial identity) deps
          (* The full captured row and live binding must be the identical
             theorem before reusing this exact unfiltered expansion. Partial
             resolutions and other baseline-ineligible cases keep fallback. *)
          val complete = List.all Option.isSome resolved andalso
            List.all (fn SOME name => admitted_name name | NONE => false) deps
          val live_same = if namespace orelse not complete then false else
            case total mlThmData.thm_of_name name of
                SOME (SOME (_, live)) => PolyML.pointerEq (live, th)
              | _ => false
          val _ = if complete andalso live_same then
            expanded := dadd name (map valOf deps) (!expanded) else ()
        in if complete then SOME
          ({document = doc, premises = mk_fast_set Int.compare
              (map valOf resolved), effective = [], active = true}
            : hhNB.indexed_observation) else NONE end
      end
    val observations = List.mapPartial proof entries
    val _ = check_context ()
  in {context = context, facts = facts, rows = rows,
      training = {resolver = resolver, documents = documents,
                  candidates = candidates,
                  observations = observations, aliases = aliases},
      dependencies = dependencies} end

fun prepare {context, rows, facts, definitions} =
  prepare_inputs {context = context, inputs = Supplied rows, facts = facts,
                  definitions = definitions}

fun finish ({context, facts, dependencies, ...} : prepared) baseline =
  Library {context = context, facts = facts, baseline = baseline,
           dependencies = dependencies}

fun make args =
  let val prepared = prepare args
  in finish prepared (hhNB.compile_indexed_bounded 7 (#training prepared)) end

(* The caller supplies the complete ordered, current binding capture. Its
   features are extracted once here and shared with the public kNN leg. *)
fun prepare_full {context, facts, definitions} = prepare_inputs
  {context = context, inputs = Captured, facts = facts,
   definitions = definitions}
fun make_full args =
  let val prepared = prepare_full args
      val baseline = hhNB.compile_indexed_bounded 7 (#training prepared)
  in (finish prepared baseline, #rows prepared) end

fun make_full_acquiring args acquire =
  let
    val snapshot = Context.snapshot ()
    val generation = Context.mutation_serial ()
    val prepared = prepare_full args
    (* Resolver closures belong to the caller. Indexed compilation only
       consumes the frozen numeric inputs and never invokes those closures. *)
    val training = #training prepared
    val (baseline, acquired) = smlParallel.fork_join
      (fn () => hhNB.compile_indexed_bounded 6 training)
      (fn () => acquire (#context prepared))
    val _ = if PolyML.pointerEq (snapshot,Context.snapshot ()) andalso
      generation = Context.mutation_serial () andalso
      PolyML.pointerEq (snapshot,Context.snapshot ()) then () else
        raise ERR "make_full_acquiring" "capture environment changed"
  in ((finish prepared baseline, #rows prepared), acquired) end

fun prepare_current_with {compatibility, schema, rows, existing_context} =
  let
    val theories = ancestry (current_theory ()) @ [current_theory ()]
    fun qualify thy (name, th) = (thy ^ "Theory." ^ name, th)
    val facts = List.concat (map (fn thy =>
      map (qualify thy) (DB.thms thy)) theories) @
      map (qualify mlThmData.namespace_tag)
        (mlThmData.unsafe_namespace_thms ())
    val facts = List.filter (uptodate_thm o #2) facts
    val definitions = List.concat (map (fn thy =>
      map (fn (name, _) => thy ^ "Theory." ^ name) (DB.definitions thy) @
      map (fn {thmname = {Thy, Name}, ...} => Thy ^ "Theory." ^ Name)
        (DefnBaseCore.thy_userdefs {thyname = thy})) theories)
    val context = case existing_context of
        NONE => hhLearnDelta.context
          {environment = Context.snapshot (), compatibility = compatibility,
           schema = schema, facts = facts}
      | SOME captured => hhLearnDelta.extend_context captured facts
  in prepare {context = context, rows = rows, facts = facts,
              definitions = definitions} end

fun make_current_with args =
  let val prepared = prepare_current_with args
  in finish prepared (hhNB.compile_indexed_bounded 7 (#training prepared)) end

fun make_current rows = make_current_with
  {compatibility = "holyHammer.nb/explicit",
   schema = "mlFeature.sfea_of_goal/true",
   rows = rows, existing_context = NONE}

fun capture_fresh {compatibility, schema, existing_context} =
  let
    val ((_, rows), resolve, freshness) = hhDirectKnn.capture ()
    val library = make_current_with
      {compatibility = compatibility, schema = schema, rows = rows,
       existing_context = existing_context}
    fun checked names = (freshness (); resolve names)
  in (library, checked) end

(* Only a requested NB call captures this one library. Exact saved snapshots
   and local/namespace theorem pointers govern revision identity. History has
   weak snapshot keys and bounded strong binding witnesses; dead entries are
   pruned on the next lookup/publication. It never retains a Context or model.
   Exact restoration requires retaining the snapshot and namespace bindings. *)
val previous = ref NONE
val reservation = ref NONE
val reservation_version = ref (0 : IntInf.int)
val generation = ref (0 : IntInf.int)
type revision = {key : unit ref option ref,
                 locals : (string * thm) list, namespace : (string * thm) list,
                 compatibility : string, schema : string, serial : IntInf.int,
                 bindings : int, name_bytes : int}
val revisions : revision list ref = ref []
val revision_limits = {views = 8192, bindings = 1048576,
                       name_bytes = 67108864}
fun revision_capacity {views, bindings, name_bytes} =
  views >= 0 andalso views <= #views revision_limits andalso
  bindings >= 0 andalso bindings <= #bindings revision_limits andalso
  name_bytes >= 0 andalso name_bytes <= #name_bytes revision_limits
fun capture_count () = !generation
fun same_bindings ([], []) = true
  | same_bindings ((n,t)::xs, (m,u)::ys) = n = m andalso
      PolyML.pointerEq (t,u) andalso same_bindings (xs,ys)
  | same_bindings _ = false

fun matches snapshot locals namespace compatibility schema
    (old, ls, ns, c, s) =
  PolyML.pointerEq (snapshot, old) andalso same_bindings (locals, ls) andalso
  same_bindings (namespace, ns) andalso c = compatibility andalso s = schema

fun live_revision ({key, ...} : revision) = Option.isSome (!key)
fun revision_usage () =
  let
    val live = List.filter live_revision (!revisions)
    val _ = revisions := live
    val (views, bindings, name_bytes) = foldl
      (fn (entry : revision, (v, b, n)) =>
        (v + 1, b + #bindings entry, n + #name_bytes entry)) (0, 0, 0) live
  in {views = views, bindings = bindings, name_bytes = name_bytes} end
fun same_revision snapshot locals namespace compatibility schema
    ({key = weak, locals = ls, namespace = ns,
      compatibility = c, schema = s, ...} : revision) =
  (case !weak of SOME old =>
      PolyML.pointerEq (Context.snapshot_key snapshot, old) | NONE => false)
  andalso same_bindings (locals, ls)
  andalso same_bindings (namespace, ns)
  andalso c = compatibility andalso s = schema
fun find_revision snapshot locals namespace compatibility schema =
  let
    val live = List.filter live_revision (!revisions)
    val _ = revisions := live
  in Option.map #serial (List.find
      (same_revision snapshot locals namespace compatibility schema) live)
  end
fun remember_revision snapshot locals namespace compatibility schema serial =
  let
    val live = List.filter live_revision (!revisions)
    val matching = same_revision snapshot locals namespace compatibility schema
    val other = List.filter (not o matching) live
    val bindings = length locals + length namespace
    val name_bytes = size compatibility + size schema +
      foldl (fn ((name, _), n) => size name + n) 0 locals +
      foldl (fn ((name, _), n) => size name + n) 0 namespace
    val totals = foldl (fn (entry : revision, (v, b, n)) =>
      (v + 1, b + #bindings entry, n + #name_bytes entry))
      (1, bindings, name_bytes) other
    val (views, binding_count, bytes) = totals
    val _ = if revision_capacity {views = views, bindings = binding_count,
                                  name_bytes = bytes} then () else
      raise ERR "remember_revision" "revision history limit exceeded"
    val key = Context.snapshot_key snapshot
    val entry : revision = {key = Weak.weak (SOME key),
      locals = locals, namespace = namespace, compatibility = compatibility,
      schema = schema, serial = serial, bindings = bindings,
      name_bytes = name_bytes}
    val _ = Weak.touch key
  in entry :: other end

(* A reservation names the session independently of whether the compact NB
   baseline has been compiled. A failed acquisition or model build leaves it
   unpublished; method switches can subsequently reuse the exact descriptor. *)
fun reserve_context {compatibility, schema, facts} =
  let
    val snapshot = Context.snapshot ()
    val locals = DB.thms (current_theory ())
    val namespace = mlThmData.unsafe_namespace_thms ()
    val start = !generation
    val version = !reservation_version
    fun matches_key key' =
      matches snapshot locals namespace compatibility schema key'
    val existing = case !reservation of
        SOME (old, ls, ns, c, s, ctx) =>
          if matches_key (old, ls, ns, c, s) then SOME ctx else NONE
      | NONE => NONE
    val existing = case existing of SOME ctx => SOME ctx | NONE =>
      (case !previous of
          SOME (old, ls, ns, c, s, (library, _)) =>
            if matches_key (old, ls, ns, c, s) then SOME (context library)
            else NONE
        | NONE => NONE)
    val saved = find_revision snapshot locals namespace compatibility schema
    val existing = case (existing, saved) of
        (SOME ctx, SOME _) => SOME ctx | _ => NONE
    val serial = case saved of SOME n => n | NONE => start + 1
    val captured = case existing of
        SOME ctx => hhLearnDelta.extend_context ctx facts
      | NONE => hhLearnDelta.context
          {environment = snapshot,
           compatibility = compatibility ^ ":session:" ^ IntInf.toString serial,
           schema = schema, facts = facts}
    val used = ref false
    fun commit () = Thread_Attributes.uninterruptible (fn _ => fn () =>
      if !used then raise ERR "reserve_context" "reservation already committed"
      else if !generation <> start orelse !reservation_version <> version orelse
              not (PolyML.pointerEq (snapshot, Context.snapshot ())) orelse
              not (same_bindings (locals, DB.thms (current_theory ()))) orelse
              not (same_bindings
                (namespace, mlThmData.unsafe_namespace_thms ()))
      then raise ERR "reserve_context" "captured theorem inventory changed"
      else let
        val history = remember_revision snapshot locals namespace
          compatibility schema serial
      in (reservation := SOME (snapshot, locals, namespace, compatibility,
                               schema, captured);
            generation := IntInf.max (start, serial);
            revisions := history;
            reservation_version := !reservation_version + 1; used := true)
      end) ()
  in (captured, commit) end

(* Called only across an immediately observed, caller-attested benign
   context transition. All other session data and namespace bindings must
   remain exact; old resolver closures cannot be retained. *)
fun rebase_reserved {before = prior_context, after, equivalent} =
  Thread_Attributes.uninterruptible (fn _ => fn () =>
    case !reservation of
        NONE => false
      | SOME (old, locals, namespace, compatibility, schema, ctx) =>
          if not (PolyML.pointerEq (old, prior_context)) orelse
             not (PolyML.pointerEq (after, Context.snapshot ())) orelse
             not (equivalent prior_context after) orelse
             not (same_bindings (locals, DB.thms (current_theory ()))) orelse
             not (same_bindings (namespace, mlThmData.unsafe_namespace_thms ()))
          then false
          else case find_revision old locals namespace compatibility schema of
              NONE => false
            | SOME serial => let
                val destination = find_revision after locals namespace
                  compatibility schema
              in case destination of
                  SOME other => if other <> serial then false else
                    rebase_matched after locals namespace compatibility
                      schema ctx equivalent serial
                | NONE => rebase_matched after locals namespace
                    compatibility schema ctx equivalent serial
              end) ()

and rebase_matched after locals namespace compatibility schema ctx
    equivalent serial =
  let
    val rebound = hhLearnDelta.rebase_context ctx
      {environment = after, equivalent = equivalent}
    val _ = if PolyML.pointerEq (after, Context.snapshot ()) then ()
      else raise ERR "rebase_reserved" "capture changed"
    val history = remember_revision after locals namespace
      compatibility schema serial
    val _ = reservation := SOME
      (after, locals, namespace, compatibility, schema, rebound)
    val _ = previous := NONE
    val _ = revisions := history
    val _ = reservation_version := !reservation_version + 1
  in true end

fun rebase_current equivalent =
  case !reservation of
      NONE => false
    | SOME (prior_context, _, _, _, _, _) =>
        let val current = Context.snapshot ()
        in if PolyML.pointerEq (prior_context, current) then false
           else rebase_reserved {before = prior_context, after = current,
                                 equivalent = equivalent}
        end

(* The compact baseline is immutable. If a later MaSh reservation extends
   the context, share that superset without recompiling the baseline. *)
fun with_reserved snapshot locals namespace compatibility schema
    (pair as (Library {context = old_context, baseline, facts, dependencies},
              resolve)) =
  case !reservation of
      SOME (old, ls, ns, c, s, ctx) =>
        if matches snapshot locals namespace compatibility schema
             (old, ls, ns, c, s) andalso
           not (PolyML.pointerEq (old_context, ctx))
        then (Library {context = ctx, baseline = baseline, facts = facts,
                       dependencies = dependencies}, resolve)
        else pair
    | NONE => pair

fun capture {compatibility, schema} =
  Thread_Attributes.uninterruptible (fn _ => fn () =>
  let
    val snapshot = Context.snapshot ()
    val locals = DB.thms (current_theory ())
    val namespace = mlThmData.unsafe_namespace_thms ()
    fun matches_key key =
      matches snapshot locals namespace compatibility schema key
    fun rebuild () =
      let
        val existing = case !reservation of
            SOME (old, ls, ns, c, s, ctx) =>
              if matches_key (old, ls, ns, c, s) then SOME ctx else NONE
          | NONE => NONE
        val saved = find_revision snapshot locals namespace compatibility schema
        val existing = case (existing, saved) of
            (SOME ctx, SOME _) => SOME ctx | _ => NONE
        val serial = case saved of SOME n => n | NONE => !generation + 1
        val pair = capture_fresh
          {compatibility = compatibility ^ ":session:" ^ IntInf.toString serial,
           schema = schema, existing_context = existing}
        val _ = #2 pair []
        val history = remember_revision snapshot locals namespace
          compatibility schema serial
        val _ = previous := SOME
          (snapshot, locals, namespace, compatibility, schema, pair)
        val _ = reservation := SOME
          (snapshot, locals, namespace, compatibility, schema,
           context (#1 pair))
        val _ = generation := IntInf.max (!generation, serial)
        val _ = revisions := history
        val _ = reservation_version := !reservation_version + 1
      in pair end
  in case !previous of
      SOME (old, ls, ns, c, s, pair) =>
        if matches_key (old, ls, ns, c, s) then
          let
            val pair = with_reserved snapshot locals namespace
              compatibility schema pair
            val _ = #2 pair []
            val _ = previous := SOME
              (snapshot, locals, namespace, compatibility, schema, pair)
          in pair end
        else rebuild ()
    | NONE => rebuild ()
  end) ()

fun initialize {compatibility, schema} acquire complete =
  Thread_Attributes.uninterruptible (fn _ => fn () =>
    let
      val snapshot = Context.snapshot ()
      val locals = DB.thms (current_theory ())
      val namespace = mlThmData.unsafe_namespace_thms ()
      fun unchanged () =
        PolyML.pointerEq (snapshot, Context.snapshot ()) andalso
        same_bindings (locals, DB.thms (current_theory ())) andalso
        same_bindings (namespace, mlThmData.unsafe_namespace_thms ())
      fun check () = if unchanged () then () else
        raise ERR "initialize" "captured theorem inventory changed"
      fun use old_pair =
        let
          val pair as (library, resolve) = with_reserved snapshot locals
            namespace compatibility schema old_pair
          val state = acquire (context library)
          val _ = check ()
          val _ = resolve []
          val result = complete library state
          val _ = check ()
          val _ = resolve []
          val _ = previous := SOME
            (snapshot, locals, namespace, compatibility, schema, pair)
        in (pair, state, result) end
      fun rebuild () =
        let
          val existing = case !reservation of
              SOME (old, ls, ns, c, s, ctx) =>
                if matches snapshot locals namespace compatibility schema
                    (old, ls, ns, c, s) then SOME ctx else NONE
            | NONE => NONE
          val saved = find_revision snapshot locals namespace
            compatibility schema
          val existing = case (existing, saved) of
              (SOME ctx, SOME _) => SOME ctx | _ => NONE
          val serial = case saved of SOME n => n | NONE => !generation + 1
          val ((_, rows), resolve, freshness) = hhDirectKnn.capture ()
          val prepared = prepare_current_with
            {compatibility = compatibility ^ ":session:" ^
               IntInf.toString serial, schema = schema, rows = rows,
             existing_context = existing}
          (* Resolver closures travel with training but numeric compilation
             never invokes them. Identity resolution is serial before numeric
             shards; context-owned memo completion is observationally pure. *)
          val training = #training prepared
          val (baseline, state) = smlParallel.fork_join
            (fn () => hhNB.compile_indexed_bounded 6 training)
            (fn () => acquire (#context prepared))
          val _ = check ()
          val _ = freshness ()
          val library = finish prepared baseline
          val result = complete library state
          val _ = check ()
          val _ = freshness ()
          fun checked names = (freshness (); resolve names)
          val pair = (library, checked)
          val history = remember_revision snapshot locals namespace
            compatibility schema serial
          val _ = previous := SOME
            (snapshot, locals, namespace, compatibility, schema, pair)
          val _ = reservation := SOME
            (snapshot, locals, namespace, compatibility, schema,
             context library)
          val _ = generation := IntInf.max (!generation, serial)
          val _ = revisions := history
          val _ = reservation_version := !reservation_version + 1
        in (pair, state, result) end
    in case !previous of
        SOME (old, ls, ns, c, s, pair) =>
          if PolyML.pointerEq (snapshot, old) andalso
             same_bindings (locals, ls) andalso
             same_bindings (namespace, ns) andalso c = compatibility andalso
             s = schema then use pair else rebuild ()
      | NONE => rebuild ()
    end) ()
end
