structure hhNBData =
struct
open HolKernel aiLib
val ERR = mk_HOL_ERR "hhNBData"
val test_probe = ref (fn (_ : string) => ())
val test_attachment_probe = ref (fn (_ : string * bool) => ())
val test_attachment_extra = ref 0
fun same_context (left:Context.t,right:Context.t) =
  Context.snapshot_key left=Context.snapshot_key right

(* These immutable getters share preparation's existing winning-binding,
   document-ID and raw feature inputs; they never force canonical emitters. *)
type library_index =
  {resolver:hhNB.identity_resolver,
   fact:string * thm -> int option,
   document:string * thm * string list -> int option}

datatype library = Library of
  {context : hhLearnDelta.context, baseline : hhNB.baseline,
   facts : (string * thm) list, dependencies : string -> string list option,
   index:library_index}
fun context (Library {context, ...}) = context
fun baseline (Library {baseline, ...}) = baseline
fun facts (Library {facts, ...}) = facts
fun dependencies (Library {dependencies, ...}) name = dependencies name
fun empty library = hhNB.empty (baseline library)
(* The receipt exists only inside one admitted temporary workspace. Neither
   its view, translators nor any exact-ID memo may escape the numeric Model. *)
datatype attachment_receipt = AttachmentReceipt of
  {library:library,context:hhLearnDelta.context,environment:Context.t,
   generation:IntInf.int,facts:int,documents:int}

fun attachment_compare (left,right) =
  case (hhLearnDelta.identity_literal left,
        hhLearnDelta.identity_literal right) of
      (SOME s,SOME t) =>
        if PolyML.pointerEq(s,t) then EQUAL else
          (case Int.compare(size s,size t) of
              EQUAL => String.compare(s,t) | order => order)
    | _ => (case Int.compare(hhLearnDelta.identity_size left,
                            hhLearnDelta.identity_size right) of
                EQUAL => hhLearnDelta.identity_compare(left,right)
              | order => order)

fun attachment_height (n:IntInf.int) (power:IntInf.int)
    (height:IntInf.int) =
  if power>=n+1 then height
  else attachment_height n (2*power) (height+1)

(* Conservative optional TEMPORARY storage, not semantic output:
   192*(P+D): two full 96B-node sets for all four disjoint exact-ID maps;
   128*D + 192*O + 192*P: document/observation/count view wrappers, borrowed
   key lists, count records and fold closures (including source list peaks);
   2048*(Hp+Hd+1): map traversal/rotation/call frontiers;
   128KiB: receipt/factory/cleanup padding, at most two 512-cell raw-feature
   lists and bounded raw equality frontier. Raw strings themselves are
   borrowed from the checked owner. No new canonical string is created.
   The library's permanent raw-input metadata is not charged/released here. *)
fun attachment_workspace {documents,observations,premises} =
  if documents<0 orelse observations<0 orelse premises<0 then NONE else let
    val d=IntInf.fromInt documents and o1=IntInf.fromInt observations
    val p=IntInf.fromInt premises
    val heights=attachment_height p 1 0+attachment_height d 1 0+1
    val bytes=131072+320*d+192*o1+384*p+2048*heights+IntInf.fromInt (!test_attachment_extra)
  in case Int.maxInt of
      SOME maximum => if bytes>IntInf.fromInt maximum then NONE
        else SOME (IntInf.toInt bytes)
    | NONE => SOME (IntInf.toInt bytes)
  end

fun attachment_ordinary library state =
  hhNB.attach_count_rows (baseline library)
    {documents=hhLearnDelta.document_entries state,
     observations=hhLearnDelta.observation_entries state,
     counts=hhLearnDelta.count_rows state}

fun attachment_indexed library view = let
  val Library {context=ctx,index,...} = library
  val resolver= #resolver index
  val receipt=AttachmentReceipt
    {library=library,context=ctx,environment=Context.snapshot (),
     generation=Context.mutation_serial (),facts= #facts resolver,
     documents= #documents resolver}
  fun current (AttachmentReceipt
      {library=owner,context=captured,environment,generation,
       facts,documents}) =
    ((!test_attachment_probe) ("current",false);
    if PolyML.pointerEq(library,owner) andalso
       PolyML.pointerEq(ctx,captured) andalso
       facts= #facts resolver andalso documents= #documents resolver andalso
       same_context(environment,Context.snapshot ()) andalso
       generation=Context.mutation_serial () andalso
       same_context(environment,Context.snapshot ()) then
      hhLearnDelta.view_current view
    else raise ERR "attach" "indexed attachment scope changed")
  val _ = current receipt
  fun fact key = let
    val _ = (!test_attachment_probe) ("fact",
      Option.isSome (hhLearnDelta.identity_literal key))
  in case hhLearnDelta.identity_literal key of
      SOME text => #fact resolver text
    | NONE => (case hhLearnDelta.view_binding view key of NONE => NONE
        | SOME {name,theorem,...} => #fact index (name,theorem)) end
  fun document key = let
    val _ = (!test_attachment_probe) ("document",
      Option.isSome (hhLearnDelta.identity_literal key))
  in case hhLearnDelta.identity_literal key of
      SOME text => #document resolver text
    | NONE => (case hhLearnDelta.view_saved_document view key of
          NONE => NONE
        | SOME {subject,raw_features} =>
            case hhLearnDelta.view_binding view subject of NONE => NONE
            | SOME {name,theorem,...} =>
                #document index (name,theorem,raw_features)) end
  val ids=hhNB.attachment_ids_by
    {compare=attachment_compare,size=hhLearnDelta.identity_size}
    {facts= #facts resolver,documents= #documents resolver,
     fact=fact,document=document}
  val model=hhNB.attach_identity_count_rows (baseline library)
    {compare=attachment_compare,fact= #fact ids,document= #document ids}
    {documents=hhLearnDelta.view_documents view,
     observations=hhLearnDelta.view_observations view,
     counts=hhLearnDelta.view_counts view}
  val _ = current receipt
in model end

fun attach library state = let
  (* Keep the ordinary recontext policy and its exact-pointer fast path.
     A stale/unsupported initial view returns NONE before any new callback. *)
  val state= #state (hhLearnDelta.recontext (context library) state)
in case hhLearnDelta.projection_view (context library) state of
    NONE => attachment_ordinary library state
  | SOME view => case attachment_workspace (hhLearnDelta.view_sizes view) of
      NONE => attachment_ordinary library state
    | SOME bytes =>
        (case hhLearnDelta.with_view_workspace view bytes
          (fn () => attachment_indexed library view) of
            NONE => attachment_ordinary library state
          | SOME model => model)
end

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
                 dependencies : string -> string list option,
                 index:library_index}
datatype inputs = Supplied of (string * int list) list | Captured

(* This fetch memo belongs only to the initial proof traversal. It stores
   successful live DB reads, never freshness or missing/error outcomes. *)
val test_metadata_fetch_probe = ref (fn (_ : string * string) => ())
val test_metadata_fresh_probe = ref (fn (_ : thm) => ())
fun metadata_fetch thy name =
  ((!test_metadata_fetch_probe) (thy,name);
   total (DB.fetch thy) name)
fun with_metadata_thms bound action = let
  val empty = dempty (pair_compare (String.compare,String.compare))
  val entries = ref empty
  val count = ref 0
  val stamp = ref NONE
  val live = ref true
  fun epoch () = let
    val key = Context.snapshot_key (Context.snapshot ())
    val serial = Context.mutation_serial ()
  in if key=Context.snapshot_key (Context.snapshot ())
     then SOME (key,serial) else NONE end
  fun clear () = (entries:=empty;count:=0;stamp:=NONE)
  fun fetch thy name = if not (!live) then metadata_fetch thy name else let
    val prior_epoch = epoch ()
    val _ = if prior_epoch= !stamp then () else (clear ();stamp:=prior_epoch)
    fun miss () = let
      val result = metadata_fetch thy name
      val next_epoch = epoch ()
      val _ = if prior_epoch<>next_epoch then clear () else
        case (prior_epoch,result) of (SOME _,SOME theorem) =>
          if !count>=bound then () else
            (entries:=dadd (thy,name) theorem (!entries);count:= !count+1)
        | _ => ()
    in result end
  in case (prior_epoch,Redblackmap.peek (!entries,(thy,name))) of
      (SOME _,SOME theorem) => if epoch ()=prior_epoch then SOME theorem
        else (clear ();metadata_fetch thy name)
    | _ => miss ()
  end
  fun run original = let
    val result = Exn.capture (fn () =>
      Thread_Attributes.with_attributes original (fn _ => action fetch)) ()
    val _ = (live:=false;clear ())
  in Exn.release result end
in Thread_Attributes.with_attributes Thread_Attributes.no_interrupts run end

fun preparation_with_named named_input
    {context, inputs, facts, definitions} =
  let
    val entry_environment = Context.snapshot ()
    val entry_generation = Context.mutation_serial ()
    fun check_context () =
      if same_context (entry_environment,Context.snapshot ()) andalso
         entry_generation = Context.mutation_serial () andalso
         same_context (entry_environment,Context.snapshot ()) then ()
      else raise ERR "make" "capture environment changed during preparation"
    val named = case named_input of
        NONE => dnew String.compare facts | SOME named => named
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
           | SOME winner => case hhLearnDelta.captured_binding context
               {name=name,theorem=th} of
                 SOME binding => SOME (name,th,binding,NONE,winner)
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
                  (if PolyML.pointerEq (theorem,th) then SOME pure else NONE),
                  theorem))
    val bindings = Vector.fromList (List.mapPartial capture (dlist named))
    (* bindings preserves the distinct String.compare order of named. *)
    val fact_ids = (case inputs of
        Captured => Redblackmap.fromOrderedList String.compare
      | Supplied _ => dnew String.compare) (Vector.foldri
        (fn (i,(name,_,_,_,_),rest) => (name,i)::rest) [] bindings)
    fun identity name = Redblackmap.peek (fact_ids,name)
    val next_document = ref 0
    fun entry check_entry features (name,supplied) = let
      (* Captured bindings have already checked the winning named theorem.
         Supplied rows retain their original demand and exception order. *)
      val checked = case inputs of Supplied _ => NONE | Captured =>
        Option.map (fn id => (id,Vector.sub (bindings,id))) (identity name)
      val th = case checked of
          SOME (_,(_,th,_,_,_)) => (check_entry (); th)
        | NONE => theorem name
      val (fs,extracted) = features th
      val ints = case supplied of NONE => extracted | SOME ints =>
        if extracted=mk_fast_set Int.compare ints then ints else
          raise ERR "make" ("feature schema/input mismatch: " ^ name)
      val (fact,binding) = case checked of
          SOME (id,(_,_,binding,_,_)) => (id,binding)
        | NONE => let
            val id = case identity name of SOME id => id | NONE =>
              raise ERR "make" ("uncaptured candidate: " ^ name)
            val (_,_,binding,_,_) = Vector.sub (bindings,id)
          in (id,binding) end
      val emit_document =
        ((!test_probe) "document"; #document binding fs)
      val doc = !next_document
      val _ = next_document := doc+1
    in (name,th,fact,doc,ints,emit_document,fs) end
    fun source (name,_) =
      let
        val _ = check_context ()
        val id = valOf (identity name)
        val (_,th,_,_,_) = Vector.sub (bindings,id)
      in (name,th,id,0) end
    (* Assign document IDs in the original requested order, including aliases.
       Used only after the trusted entry has checked every winning pointer. *)
    fun frozen_sources () = let
      fun number _ [] = []
        | number doc ((name,th,fact,_)::rest) =
            (name,th,fact,doc)::number (doc+1) rest
    in number 0 (map source facts) end
    fun sources entries = map (fn (name,th,fact,doc,_,_,_) =>
      (name,th,fact,doc)) entries
    fun candidate_purity fact th =
      case Vector.sub (bindings,fact) of (_,_,_,SOME value,_) => value
        | _ => pure (concl th)
    fun candidates sources = ((!test_probe) "purity"; map (fn (name,th,fact,doc) =>
      {name=name,identity=fact,document=doc,pure=candidate_purity fact th}
        : hhNB.indexed_candidate) sources)
    fun metadata sources candidates = let
      val _ = (!test_probe) "metadata"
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
      val candidate_goals = foldl (fn ((_,th,fact,_),table) =>
        let val key = statement th in
          if dmem key table then table else dadd key fact table end)
        (dempty goal_compare) sources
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
    fun depname fetch (thy, number) =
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
            (case fetch thy name of NONE => NONE
             | SOME theorem => if ((!test_metadata_fresh_probe) theorem;uptodate_thm theorem)
                 then SOME (thy ^ "Theory." ^ name) else NONE)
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
                else SOME (List.mapPartial (depname metadata_fetch)
                  (Dep.depidl_of (Tag.dep_of (tag (DB.fetch thy short)))))
              end
    fun proof fetch (name, th, _, doc) =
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
          val deps = map (depname fetch) raw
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
    val observations = case inputs of
        Supplied _ => List.mapPartial (proof metadata_fetch) sources
      | Captured => with_metadata_thms (length sources)
          (fn fetch => List.mapPartial (proof fetch) sources)
    in {aliases=aliases,observations=observations,
        dependencies=dependencies} end
    fun complete check_complete entries candidates metadata = let
      val rows = map (fn (name,_,_,_,ints,_,_) => (name,ints)) entries
      val documents = map (fn (_,_,_,doc,ints,_,_) =>
        {identity=doc,features=ints} : hhNB.indexed_document) entries
    val document_ids = dnew String.compare
      (map (fn (name,_,_,doc,_,_,_) => (name,doc)) entries)
    val emit_documents = Vector.fromList
      (map (fn (_,_,_,_,_,emit,fs) => (emit,fs)) entries)
    fun resolve_fact external =
      case hhLearnDelta.captured_identity_name external of
        NONE => NONE
      | SOME name => case identity name of NONE => NONE
        | SOME id => let val (_,_,binding,_,_) = Vector.sub(bindings,id)
          in if String.compare(external,#identity binding ())=EQUAL then
               SOME id else NONE end
    fun resolve_document external =
      case hhLearnDelta.captured_document_name external of NONE => NONE
      | SOME name => case Redblackmap.peek(document_ids,name) of NONE => NONE
        | SOME id => if String.compare
            (external,(#1 (Vector.sub(emit_documents,id))) ())=EQUAL
          then SOME id
          else NONE
    val resolver = {facts=Vector.length bindings,documents=length entries,
                    fact=resolve_fact,document=resolve_document}
    fun fact_slot (name,theorem) = case identity name of NONE => NONE
      | SOME id => let val (_,_,_,_,winner) = Vector.sub(bindings,id)
        in if PolyML.pointerEq(winner,theorem) then SOME id else NONE end
    fun document_slot (name,theorem,raw_features) =
      case fact_slot (name,theorem) of NONE => NONE
      | SOME _ => case Redblackmap.peek(document_ids,name) of NONE => NONE
        | SOME id => let val (_,original) = Vector.sub(emit_documents,id)
          (* The shared feature extractor returns sorted unique strings.
             Keep the exact raw strings, not merely their integer hashes. *)
          in if original=raw_features then SOME id else NONE end
    val index = {resolver=resolver,fact=fact_slot,document=document_slot}

      val {aliases,observations,dependencies} = metadata ()
      val _ = check_complete ()
    in {context=context,facts=facts,rows=rows,
        training={resolver=resolver,documents=documents,
          candidates=candidates,observations=observations,aliases=aliases},
        dependencies=dependencies,index=index} : prepared end
    val requests = case inputs of
        Supplied rows => map (fn (name,ints) => (name,SOME ints)) rows
      | Captured => map (fn (name,_) => (name,NONE)) facts
  in {entries=fn check => fn features =>
        map (entry check features) requests,
      sources=sources,frozen_sources=frozen_sources,
      candidates=candidates,metadata=metadata,complete=complete,
      fact_bound=Vector.length bindings,check=check_context} end

fun preparation args = preparation_with_named NONE args

fun ordinary_features th =
  let val fs = ((!test_probe) "feature";
        CapturedSetupFeature.sfea_of_goal true (dest_thm th))
  in (fs,mk_fast_set Int.compare (map hash_string fs)) end

fun prepare_inputs args =
  let
    val plan = preparation args
    val entries = #entries plan (#check plan) ordinary_features
    val sources = #sources plan entries
    val candidates = #candidates plan sources
  in #complete plan (#check plan) entries candidates
    (fn () => #metadata plan sources candidates) end

fun prepare {context, rows, facts, definitions} =
  prepare_inputs {context = context, inputs = Supplied rows, facts = facts,
                  definitions = definitions}

fun finish ({context, facts, dependencies, index, ...} : prepared) baseline =
  Library {context = context, facts = facts, baseline = baseline,
           dependencies = dependencies,index=index}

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
    val _ = if same_context (snapshot,Context.snapshot ()) andalso
      generation = Context.mutation_serial () andalso
      same_context (snapshot,Context.snapshot ()) then () else
        raise ERR "make_full_acquiring" "capture environment changed"
  in ((finish prepared baseline, #rows prepared), acquired) end

(* Only these immutable, function-free values cross to the feature worker.
   Neither captured bindings nor deferred caller exceptions cross over. *)
type frozen_numeric =
  {fact_bound:int,candidates:hhNB.indexed_candidate list,
   observations:hhNB.indexed_observation list,aliases:(int * int) list}
datatype feature_result = FeatureResult of
  {prefix:(string list * int list) list,failure:exn option,
   numeric:hhNB.numeric_core Exn.result option}

fun run_restoring_features (environment,goals,metadata) =
  let
    fun extract [] prefix = (rev prefix,NONE)
      | extract (goal::rest) prefix =
          (case Exn.capture
            (fn goal => ((!test_probe) "feature";
              CapturedSetupFeature.sfea_strings_of_goal_in
                environment true goal)) goal of
              Exn.Exn error => (rev prefix,SOME error)
            | Exn.Res strings =>
                (case Exn.capture (fn () =>
                    (strings,mk_fast_set Int.compare
                      (map hash_string strings))) () of
                    Exn.Exn error => (rev prefix,SOME error)
                  | Exn.Res row => extract rest (row::prefix)))
    val (prefix,failure) = extract goals []
    fun documents _ [] = []
      | documents id ((_,features)::rest) =
          ({identity=id,features=features} : hhNB.indexed_document)::
            documents (id+1) rest
    val numeric = case (failure,metadata) of
        (NONE,SOME ({fact_bound,candidates,observations,aliases}
                    : frozen_numeric)) =>
          SOME (Exn.capture (fn () => hhNB.compile_indexed_core_bounded 6
            {fact_bound=fact_bound,document_bound=length prefix,
             documents=documents 0 prefix,candidates=candidates,
             observations=observations,aliases=aliases}) ())
      | _ => NONE
  in (!test_probe) "worker-finish"; FeatureResult
    {prefix=prefix,failure=failure,numeric=numeric} end

(* Separate from the arbitrary public acquisition contract: these bytes have
   already been read by hh_learning_load. Decode stays on the caller; only
   uncached explicit-environment features and numeric tables run remotely. *)
fun make_full_restoring (args as {context,facts,definitions})
    {bytes,authority} =
  let
    val environment = Context.snapshot ()
    val generation = Context.mutation_serial ()
    fun check () =
      if same_context (environment,Context.snapshot ()) andalso
         generation=Context.mutation_serial () andalso
         same_context (environment,Context.snapshot ()) then () else
        raise ERR "make_full_restoring" "capture environment changed"
    (* Do NOT ask captured_input to compare a mismatched theorem: that
       compatibility fallback can force a shared fact Susp. *)
    fun exact (name,theorem) =
      case hhLearnDelta.captured_theorem context name of
          SOME captured => PolyML.pointerEq (captured,theorem) andalso
            uptodate_thm theorem
        | NONE => false
    val named = dnew String.compare facts
    val eligible = List.all exact (dlist named)
    fun decode () =
      ((!test_probe) "decode"; hhLearnDelta.decode_snapshot
      {context=context,authority=Exn.release authority} bytes)
  in if not eligible then
      make_full_acquiring args (fn _ => decode ())
    else let
      val _ = check ()
      (* Reuse only this call's exact winning-binding map, after the
         eligibility check. Preparation still captures its own live fence. *)
      val plan = preparation_with_named (SOME named)
        {context=context,inputs=Captured,facts=facts,definitions=definitions}
      val sources = #frozen_sources plan ()
      (* Preserve purity-before-proof as deferred caller outcomes. No D
         getter, DB index, document Susp or exception enters worker inputs. *)
      val candidates = Exn.capture (#candidates plan) sources
      val metadata = case candidates of
          Exn.Exn error => Exn.Exn error
        | Exn.Res values => Exn.capture
            (fn () => #metadata plan sources values) ()
      val numeric_metadata = case (candidates,metadata) of
          (Exn.Res values,Exn.Res {observations,aliases,...}) =>
            SOME {fact_bound= #fact_bound plan,candidates=values,
              observations=observations,aliases=aliases}
        | _ => NONE
      val worker = (environment,map (fn (_,th,_,_) => dest_thm th) sources,
        numeric_metadata)
      (* Both outcomes are DATA until the complete join. A decoder failure
         must not outrun document/purity/proof/numeric failure precedence.
         Known metadata failure retains the old decoder nondemand. *)
      val _ = (!test_probe) "fork"
      val _ = check ()
      val (FeatureResult {prefix,failure,numeric},decoded) =
        smlParallel.fork_join
          (fn () => run_restoring_features worker)
          (fn () => case metadata of Exn.Exn _ => NONE
            | Exn.Res _ => SOME (Exn.capture decode ()))
      val _ = (!test_probe) "joined"
      val remaining = ref prefix
      fun features _ = case !remaining of
          row::rest => (remaining := rest; row)
        | [] => (case failure of SOME error => raise error
            | NONE => raise ERR "make_full_restoring" "feature prefix")
      (* Replay document construction for every successful feature prefix
         BEFORE releasing a later feature or metadata failure. These getters
         and resolver closures are exclusively caller-owned. *)
      val entries = #entries plan (fn () => ()) features
      val prepared = #complete plan (fn () => ()) entries
        (Exn.release candidates)
        (fn () => Exn.release metadata)
      val core = Exn.release (valOf numeric)
      val baseline = hhNB.bind_indexed_core
        (#resolver (#training prepared)) core
      val stored = Exn.release (valOf decoded)
      val _ = check ()
    in ((finish prepared baseline,#rows prepared),stored) end
  end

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
   and local DB IDs/namespace theorem values govern revision identity.
   History has weak snapshot keys and bounded strong binding witnesses;
   dead entries are pruned on the next lookup/publication. It never retains
   a Context or model.
   Exact restoration requires retaining the snapshot and namespace bindings. *)
val previous = ref NONE
val reservation = ref NONE
val reservation_version = ref (0 : IntInf.int)
val generation = ref (0 : IntInf.int)
type revision = {key : unit ref option ref,
                 locals : (string * DB.binding_id) list,
                 namespace : (string * thm) list,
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

(* Local DB IDs are captured from the same snapshot as the session key;
   namespace theorem values retain their independent exact fence. *)
fun local_bindings_in snapshot =
  let val thy=Theory.current_theory_in snapshot in
    map (fn ((_,name),_) =>
      case DB.binding_id_in snapshot {Thy=thy,Name=name} of
          SOME id => (name,id)
        | NONE => raise ERR "local_bindings_in" "missing DB binding identity")
      (DB.thy_in snapshot thy)
  end
fun same_local_bindings (left,right) = ListPair.allEq
  (fn ((name,id),(other,old)) => name=other andalso DB.same_binding_id(id,old))
  (left,right)

fun matches snapshot locals namespace compatibility schema
    (old, ls, ns, c, s) =
  same_context (snapshot, old) andalso
  same_local_bindings (locals, ls) andalso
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
      Context.snapshot_key snapshot = old | NONE => false)
  andalso same_local_bindings (locals, ls)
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
    val locals = local_bindings_in snapshot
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
              not (same_context (snapshot, Context.snapshot ())) orelse
              not (same_local_bindings
                (locals, local_bindings_in (Context.snapshot ()))) orelse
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
          if not (same_context (old, prior_context)) orelse
             not (same_context (after, Context.snapshot ())) orelse
             not (equivalent prior_context after) orelse
             not (same_local_bindings
                (locals, local_bindings_in (Context.snapshot ()))) orelse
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
    val _ = if same_context (after, Context.snapshot ()) then ()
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
        in if same_context (prior_context, current) then false
           else rebase_reserved {before = prior_context, after = current,
                                 equivalent = equivalent}
        end

(* The compact baseline is immutable. If a later MaSh reservation extends
   the context, share that superset without recompiling the baseline. *)
fun with_reserved snapshot locals namespace compatibility schema
    (pair as (Library {context = old_context, baseline, facts, dependencies,
                       index},
              resolve)) =
  case !reservation of
      SOME (old, ls, ns, c, s, ctx) =>
        if matches snapshot locals namespace compatibility schema
             (old, ls, ns, c, s) andalso
           not (PolyML.pointerEq (old_context, ctx))
        then (Library {context = ctx, baseline = baseline, facts = facts,
                       dependencies = dependencies,index=index}, resolve)
        else pair
    | NONE => pair

fun capture {compatibility, schema} =
  Thread_Attributes.uninterruptible (fn _ => fn () =>
  let
    val snapshot = Context.snapshot ()
    val locals = local_bindings_in snapshot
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
      val locals = local_bindings_in snapshot
      val namespace = mlThmData.unsafe_namespace_thms ()
      fun unchanged () =
        same_context (snapshot, Context.snapshot ()) andalso
        same_local_bindings
          (locals, local_bindings_in (Context.snapshot ())) andalso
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
          if same_context (snapshot, old) andalso
             same_local_bindings (locals, ls) andalso
             same_bindings (namespace, ns) andalso c = compatibility andalso
             s = schema then use pair else rebuild ()
      | NONE => rebuild ()
    end) ()
end
