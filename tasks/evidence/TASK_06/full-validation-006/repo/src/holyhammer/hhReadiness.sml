structure hhReadiness :> hhReadiness =
struct

val ERR = Feedback.mk_HOL_ERR "hhReadiness"
datatype condition = BaseEmpty | CachedDelta | RebuiltDelta | BaseFallback
datatype outcome = Ready | Cancelled | Failed of string
type query =
  {identity : string, filter : string, goal : Abbrev.goal, n : int}
type request =
  {condition : condition, base_root : string, state_root : string,
   store_id : string, queries : unit -> query list, cancelled : unit -> bool,
   post_load_clock : unit -> Time.time,
   on_ready : {post_load : Time.time, ready_wall : Time.time} -> unit}
type delta_identity =
  {epoch : IntInf.int, generation : IntInf.int, digest : string,
   evidence_sets : int, facts : int, documents : int,
   observations : int, source_proofs : int}
type sample =
  {outcome : outcome, post_load : Time.time, post_load_valid : bool,
   delta : delta_identity option,
   ready_wall : Time.time option, metrics : hhReadinessMetrics.report,
   cache : string, epoch : IntInf.int option,
   generation : IntInf.int option, canonical : string option,
   model : string option, pool : string list,
   rankings : (string * string list) list,
   candidates : int, documents : int, observations : int,
   source_cache_hits : int, assembled_bytes_read : IntInf.int,
   assembled_bytes_written : IntInf.int, shutdown : string}

fun condition_name BaseEmpty = "base-empty"
  | condition_name CachedDelta = "cached-delta"
  | condition_name RebuiltDelta = "rebuilt-delta"
  | condition_name BaseFallback = "base-fallback"
fun parse_condition "base-empty" = BaseEmpty
  | parse_condition "cached-delta" = CachedDelta
  | parse_condition "rebuilt-delta" = RebuiltDelta
  | parse_condition "base-fallback" = BaseFallback
  | parse_condition _ = raise ERR "parse_condition" "unknown condition"

fun captured_selection source =
  let
    val inventory = hhLearnSession.source_inventory source
    fun sealed name = List.exists (fn {name = old, revision} =>
      old = name andalso (case revision of
          hhTheoryInventory.Sealed _ => true
        | _ => false)) (#entries inventory)
    val theories = List.filter sealed (#order inventory)
    fun add (binding, (seen, result)) =
      (hhReadinessMetrics.checkpoint ();
       case hhLearnSession.binding_fact_id binding of
           NONE => (seen, result)
         | SOME id =>
             let val key = hhLearnData.fact_id_canonical id in
               if Binaryset.member (seen, key) then (seen, result)
               else (Binaryset.add (seen, key),
                 {id = id, name = hhLearnSession.binding_name binding} ::
                   result)
             end)
    val (_, allowed) = List.foldl add
      (Binaryset.empty String.compare, [])
      (hhLearnSession.source_database source)
  in {theories = theories, allowed = rev allowed} end

fun status_name hhLearnAssemble.AssembledHit = "assembled-hit"
  | status_name (hhLearnAssemble.AssembledRebuilt _) = "assembled-rebuilt"
  | status_name (hhLearnAssemble.AssembledMemoryOnly _) = "memory-rebuilt"

fun retire_service stopped service =
  let
    val _ = stopped := "pending"
    fun record (Exn.Exn error) =
          (stopped := "failed";
           stopped := "failed: " ^ General.exnMessage error)
      | record (Exn.Res receipt) =
          let
            val complete = case receipt of
                hhLearnSession.LearningFlushed _ => true
              | hhLearnSession.LearningFlushFailed
                  hhLearnSession.LearningNotRunning =>
                  #phase (hhLearnSession.worker_diagnostics service) =
                    hhLearnSession.WorkerNotStarted andalso
                  #active_threads
                    (hhLearnSession.heap_diagnostics service) = 0
              | _ => false
            val _ = if complete then stopped := "complete" else ()
          in if complete then () else
            raise ERR "retire_service" "learning retirement incomplete"
          end
  in ignore (hhReadinessMetrics.retire
    {operation = fn () => hhLearnSession.learning_shutdown service
       {deadline = Time.+ (Time.now (), Time.fromSeconds 30)},
     record = record}) end

fun options base_root state_root derived_cache : hhConfig.learning_options =
  {automatic = false, state_dir = state_root, base_dir = base_root,
   derived_cache = derived_cache, commit_interval = Time.fromSeconds 30,
   compaction_journal_bytes = 64 * 1024 * 1024,
   compaction_snapshot_factor = 4}

fun check_setup condition {state_root, store_id} =
  let
    val committed = hhLearnAssemble.read_committed_with_checkpoint
      hhReadinessMetrics.checkpoint (hhLearnAssemble.store_handle
        {state_root = state_root, store_id = store_id})
    val _ = case condition of
        BaseEmpty => if #epoch committed = 0 andalso
            #generation committed = 0 andalso null (#evidence committed)
          then ()
          else raise ERR "measure"
            "condition 1 requires the empty initial delta"
      | _ => if #generation committed > 0 andalso
          not (null (#evidence committed)) then () else
          raise ERR "measure"
            "condition requires nonempty committed user evidence"
    fun count getter = List.foldl (fn (set, total) =>
      total + length (getter set)) 0 (#evidence committed)
  in
    {epoch = #epoch committed, generation = #generation committed,
     digest = #digest committed, evidence_sets = length (#evidence committed),
     facts = count hhLearnData.evidence_facts,
     documents = count hhLearnData.evidence_documents,
     observations = count hhLearnData.evidence_observations,
     source_proofs = count hhLearnData.evidence_source_proofs} : delta_identity
  end

fun model_certificate (result : hhLearnAssemble.result) =
  let
    val original = #key (#diagnostics result)
    val key : hhLearnCache.compatibility_key =
      {canonical_digest = #canonical_digest original,
       canonical_schema = #canonical_schema original,
       extractor = #extractor original,
       variant_digest = #variant_digest original,
       hash_algorithm = #hash_algorithm original,
       hash_modulus = #hash_modulus original,
       kernel_schema = #kernel_schema original,
       raw_schema = #raw_schema original,
       policy = #policy original, constants = #constants original,
       revision = #revision original, view = NONE, epoch = NONE,
       generation = NONE}
    val bytes = hhLearnCache.encode_assembled
      (hhLearnCache.assembled_artifact
        {key = key, counts = hhLearn.nb_integer_model_counts (#model result)})
    fun input (offset, count) =
      let val length = Int.min (count, Word8Vector.length bytes - offset)
      in (Word8VectorSlice.vector
            (Word8VectorSlice.slice (bytes, offset, SOME length)),
          offset + length) end
  in SHA1.sha1String input 0 end

fun measure
    {condition, base_root, state_root, store_id,
     queries, cancelled, post_load_clock, on_ready} =
  let
    val stopped = ref "not-started"
    val clock = post_load_clock
    val delta = ref NONE
    val elapsed = ref Time.zeroTime
    val elapsed_valid = ref false
    val boundary = ref NONE
    val retained = ref NONE
    val pool = ref []
    val rankings = ref []
    val metrics_ref = ref
      ({timings = [], counters = [], validity = hhReadinessMetrics.Invalid []}
       : hhReadinessMetrics.report)
    val certified_ref = ref
      (NONE : (hhLearnAssemble.diagnostics * string) option)
    fun selection register () =
      let
        val queries = queries ()
        val _ = if null queries then
            raise ERR "measure" "a nonempty requested goal batch is required"
          else List.app (fn ({filter, n, ...} : query) =>
            if hhConfig.valid_filter filter andalso n > 0 then () else
              raise ERR "measure" "invalid requested filter or size") queries
        (* initialize uses the same service/captured selector implementation
           as the public entry point. Its identity owns this isolated store. *)
        val _ = delta := SOME (check_setup condition
          {state_root = state_root, store_id = store_id})
        val initialized = register (fn () =>
          hhLearnSession.initialize {identity = store_id})
        val service = hhLearnSession.public_service ()
        val _ = if hhLearnSession.service_instance initialized =
            hhLearnSession.service_instance service then () else
          raise ERR "measure" "public service does not own the sealed store"
        val source = case hhLearnSession.current_source service of
            SOME value => value
          | NONE => hhLearnSession.rescan service
        val {theories, allowed} = captured_selection source
        val _ = hhLearnSession.start_learning_captured service
          {options = options base_root state_root
             (condition <> RebuiltDelta),
           view = "public", constants = hhLearn.default_constants,
           limits = hhLearnSession.default_worker_limits,
           graceful_timeout = Time.fromSeconds 30,
           source = source, theories = theories, allowed = allowed}
        val context = hhReadinessMetrics.measure
          hhReadinessMetrics.Selector (fn () =>
            hhLearnSession.capture_hammer_context service)
        val generation = case
            hhLearnSession.hammer_context_generation context of
            SOME value => value
          | NONE => raise ERR "measure"
              "temporary captured fallback is not full learner readiness"
        val expected = valOf (!delta)
        val _ = case hhLearnSession.generation_durability generation of
            hhLearnSession.DurableGeneration {epoch, generation, digest} =>
              if epoch = #epoch expected andalso
                 generation = #generation expected andalso
                 digest = #digest expected then () else
                raise ERR "measure"
                  "retained generation differs from sealed delta"
          | hhLearnSession.MemoryGeneration =>
              raise ERR "measure" "read-only setup produced a pending model"
        val _ = retained := SOME (hhLearnSession.generation_result generation)
        val _ = pool := hhLearnSession.hammer_context_pool context
        fun rank ({identity, filter, goal, n} : query) =
          (identity, hhReadinessMetrics.measure hhReadinessMetrics.Ranking
            (fn () => hhLearnSession.hammer_context_rank context
              {filter = filter, goal = goal, n = n}))
        val _ = rankings := map rank queries
        val _ = if hhLearnSession.hammer_context_current context then () else
          raise ERR "measure" "selector became stale before readiness"
        val _ = hhReadinessMetrics.checkpoint ()
        val _ = if hhReadinessMetrics.measurements_valid () then () else
          raise ERR "measure" "component measurement is incomplete"
        val _ = elapsed := clock ()
        val _ = elapsed_valid := true
        val _ = boundary := SOME (Time.now ())
      in () end
    fun execute (register, close) =
    let
    val (result, metrics) = hhReadinessMetrics.capture
      {clock = clock, cancelled = cancelled} (selection register)
    val _ = metrics_ref := metrics
    val diagnostic = case result of Exn.Res _ => Exn.Res ()
      | Exn.Exn _ => Exn.capture (fn () =>
          (elapsed := clock (); elapsed_valid := true)) ()
    (* Certification and shutdown are outside the readiness interval and
       outside component instrumentation. Their failures still invalidate
       the observation; a readiness timestamp alone cannot prove success. *)
    val certificate = case result of Exn.Exn error => Exn.Exn error
      | Exn.Res () => Exn.capture (fn () =>
      if not (hhReadinessMetrics.valid_report metrics) then
        raise ERR "measure" "component measurement is incomplete"
      else case !retained of NONE => NONE | SOME value =>
        let
          val diag = #diagnostics value
          val expected = valOf (!delta)
          val _ = if #epoch diag = #epoch expected andalso
              #generation diag = #generation expected then () else
            raise ERR "measure" "assembled model differs from committed setup"
          val reextractions = hhReadinessMetrics.counter metrics
            "base_reextractions"
          val _ = if condition = BaseFallback orelse reextractions = 0 then ()
            else raise ERR "measure" "matching base was re-extracted"
          val _ = if condition <> CachedDelta orelse
              #status diag = hhLearnAssemble.AssembledHit then () else
            raise ERR "measure" "condition 2 lacks a compatible assembled hit"
          val _ = if condition <> RebuiltDelta orelse
              (#cache_hits (#source_metrics diag) = 0 andalso
               #assembled_bytes_read diag = 0) then () else
            raise ERR "measure" "condition 3 consumed a derived integer cache"
        in SOME (diag, model_certificate value) end) ()
    val notification = Exn.capture (fn () =>
      case (result, certificate, !boundary) of
          (Exn.Res (), Exn.Res (SOME _), SOME ready_wall) =>
            if hhReadinessMetrics.valid_report metrics andalso
                !elapsed_valid then
              on_ready {post_load = !elapsed, ready_wall = ready_wall}
            else raise ERR "measure" "readiness timing is unavailable"
        | _ => ()) ()
    val retired = Exn.capture close ()
    val _ = certified_ref := (case certificate of
        Exn.Res value => value | _ => NONE)
    (* Re-raise the selected cause inside the owner. A returned Failed sample
       would conceal that selection from its final restoration boundary. *)
    val first = case
        (result, diagnostic, certificate, notification, retired) of
        (Exn.Exn error, _, _, _, _) => Exn.Exn error
      | (_, Exn.Exn error, _, _, _) => Exn.Exn error
      | (_, _, Exn.Exn error, _, _) => Exn.Exn error
      | (_, _, _, Exn.Exn error, _) => Exn.Exn error
      | (_, _, _, _, Exn.Exn error) => Exn.Exn error
      | _ => Exn.Res ()
    val _ = Exn.release first
    val _ = case !certified_ref of SOME _ => ()
      | NONE => raise ERR "measure" "no retained learner model"
    val _ = if !stopped = "complete" then () else
      raise ERR "measure" ("learning shutdown " ^ !stopped)
    in () end
    val completed = Exn.capture (fn () => hhReadinessMetrics.with_owner
      (retire_service stopped) execute) ()
    val outcome = case completed of
        Exn.Res () => Ready
      | Exn.Exn hhReadinessMetrics.Cancelled => Cancelled
      | Exn.Exn error => Failed (General.exnMessage error)
    val certified = !certified_ref
    val metrics = !metrics_ref
    val diag = Option.map #1 certified
  in
    {outcome = outcome, post_load = !elapsed,
     post_load_valid = !elapsed_valid, delta = !delta,
     ready_wall = !boundary,
     metrics = metrics,
     cache = case diag of NONE => "unavailable"
       | SOME d => status_name (#status d),
     epoch = Option.map #epoch diag, generation = Option.map #generation diag,
     canonical = Option.map (#canonical_digest o #key) diag,
     model = Option.map #2 certified, pool = !pool, rankings = !rankings,
     candidates = case diag of NONE => 0 | SOME d => #candidates d,
     documents = case diag of NONE => 0 | SOME d => #documents d,
     observations = case diag of NONE => 0 | SOME d => #observations d,
     source_cache_hits = case diag of NONE => 0 | SOME d =>
       #cache_hits (#source_metrics d),
     assembled_bytes_read = case diag of NONE => 0 | SOME d =>
       #assembled_bytes_read d,
     assembled_bytes_written = case diag of NONE => 0 | SOME d =>
       #assembled_bytes_written d, shutdown = !stopped} : sample
   end

fun prepare_cache {base_root, state_root, store_id} =
  let val stopped = ref "not-started" in
  hhReadinessMetrics.with_owner (retire_service stopped)
    (fn (register, _) => let
    val _ = ignore (check_setup CachedDelta
      {state_root = state_root, store_id = store_id})
    val service = register (fn () =>
      hhLearnSession.initialize {identity = store_id})
    val source = case hhLearnSession.current_source service of
        SOME value => value | NONE => hhLearnSession.rescan service
    val {theories, allowed} = captured_selection source
    val _ = ignore (hhLearnSession.assemble_captured source
      {cache = hhLearnAssemble.cache_handle
         {state_root = state_root, access = hhLearnAssemble.CacheReadWrite},
       store = hhLearnAssemble.store_handle
         {state_root = state_root, store_id = store_id},
       theories = theories, base_root = base_root, view = "public",
       allowed = allowed, constants = hhLearn.default_constants})
  in () end) end

fun prepare_fixture {base_root, state_root, store_id} =
  let val stopped = ref "not-started" in
  hhReadinessMetrics.with_owner
    (retire_service stopped)
    (fn (register, close) => let
    val service = register (fn () =>
      hhLearnSession.initialize {identity = store_id})
    val source = valOf (hhLearnSession.current_source service)
    val {theories, allowed} = captured_selection source
    val generated = hhLearnBase.generate
      {context = hhLearnSession.source_context source, theories = theories,
       output_root = base_root}
    val _ = if #complete generated then () else
      raise ERR "prepare_fixture" "native fixture base generation failed"
    val binding = valOf (List.find (fn value =>
        hhLearnSession.binding_name value = "boolTheory.TRUTH")
      (hhLearnSession.source_database source))
    (* The theorem itself is the kernel-checked proof of its full goal.
       Referencing that exact sealed theorem supplies a complete premise. *)
    val capture = hhLearnSession.capture_anonymous
      {source = source,
       goal = Thm.dest_thm (hhLearnSession.binding_theorem binding),
       premises = [binding], unresolved = []}
    val _ = hhLearnSession.start_learning_captured service
      {options = options base_root state_root true, view = "public",
       constants = hhLearn.default_constants,
       limits = hhLearnSession.default_worker_limits,
       graceful_timeout = Time.fromSeconds 30, source = source,
       theories = theories, allowed = allowed}
    val submitted = Exn.capture (fn () =>
      let
        val job = hhLearnSession.hh_learn_captured service
          {source = source, theories = theories, allowed = allowed,
           input = hhLearnSession.CapturedHuman
             {bindings = [binding], proofs = [capture]}}
        val flushed = hhLearnSession.learning_flush service
          {deadline = Time.+ (Time.now (), Time.fromSeconds 120)}
        val _ = case flushed of
            hhLearnSession.LearningFlushed {committed_generation, ...} =>
              if committed_generation > 0 then () else
                raise ERR "prepare_fixture" "fixture proof was not committed"
          | _ => raise ERR "prepare_fixture" "fixture flush did not complete"
        val _ = case hhLearnSession.hh_learning_status job of
            hhLearnSession.Completed => ()
          | _ => raise ERR "prepare_fixture"
              "fixture learning did not complete"
      in () end) ()
    val retired = Exn.capture close ()
    val _ = Exn.release submitted
    val _ = Exn.release retired
    val _ = if !stopped = "complete" then () else
      raise ERR "prepare_fixture" "fixture worker did not retire"
  in theories end) end

fun ordered values =
  let fun insert (time, []) = [time]
        | insert (time, head :: rest) =
            if Time.<= (time, head) then time :: head :: rest
            else head :: insert (time, rest)
  in List.foldl insert [] values end
fun nearest_rank {percent, values} =
  if percent <= 0 orelse percent > 100 orelse null values then
    raise ERR "nearest_rank"
      "nonempty observations and percent 1..100 required"
  else List.nth (ordered values, (percent * length values + 99) div 100 - 1)
fun median values =
  if null values then raise ERR "median" "no observations"
  else
    let val sorted = ordered values val n = length sorted in
      if n mod 2 = 1 then List.nth (sorted, n div 2)
      else Time.fromNanoseconds
        ((Time.toNanoseconds (List.nth (sorted, n div 2 - 1)) +
          Time.toNanoseconds (List.nth (sorted, n div 2))) div 2)
    end

end
