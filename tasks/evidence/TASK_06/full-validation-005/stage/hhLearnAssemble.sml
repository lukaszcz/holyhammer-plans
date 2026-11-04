structure hhLearnAssemble :> hhLearnAssemble =
struct

val ERR = Feedback.mk_HOL_ERR "hhLearnAssemble"
exception CallbackFailure of exn

datatype cache_access = CacheDisabled | CacheReadOnly | CacheReadWrite
datatype cache_status =
    AssembledHit
  | AssembledRebuilt of hhLearnCache.rebuild_reason
  | AssembledMemoryOnly of hhLearnCache.rebuild_reason
datatype cache_handle = CacheHandle of
  {cache_root : string, access : cache_access}
datatype store_handle = StoreHandle of
  {state_root : string, store_id : string}
type committed_delta =
  {source : string, epoch : IntInf.int, generation : IntInf.int,
   digest : string, committed_bytes : int,
   evidence : hhLearnData.evidence_set list}
type diagnostics =
  {status : cache_status, cache_path : string,
   key : hhLearnCache.compatibility_key,
   epoch : IntInf.int, generation : IntInf.int,
   source_metrics : hhLearnCache.metrics,
   assembled_bytes_read : IntInf.int,
   assembled_bytes_written : IntInf.int,
   candidates : int, documents : int, observations : int,
   source_proofs : int, witnesses : int}
type result =
  {evidence : hhLearnData.evidence_set,
   history : hhLearnData.evidence_set list,
   views : hhLearn.training_views, model : hhLearn.nb_model,
   diagnostics : diagnostics}

fun cache_handle {state_root, access} = CacheHandle
  {cache_root = OS.Path.concat (state_root, "learning-cache"),
   access = access}
fun cache_root (CacheHandle {cache_root, ...}) = cache_root
fun canonical_root path = OS.Path.mkCanonical
  (if OS.Path.isAbsolute path then path
   else OS.Path.concat (OS.FileSys.getDir (), path))
fun store_handle {state_root, store_id} = StoreHandle
  {state_root = canonical_root state_root, store_id = store_id}
fun store_root (StoreHandle {state_root, ...}) = state_root
fun store_identity (StoreHandle {state_root, store_id}) =
  {root = state_root, store_id = store_id}

fun missing_file error = case error of
    OS.SysErr (_, SOME code) => OS.errorName code = "ENOENT"
  | IO.Io {cause, ...} => missing_file cause
  | _ => false

fun readable_status hhLearnStore.Clean = true
  | readable_status (hhLearnStore.IncompleteTail _) = true
  | readable_status _ = false

fun frame text = Int.toString (size text) ^ ":" ^ text

fun checked_map checkpoint function items =
  (checkpoint ();
   map (fn item =>
     let val result = function item val _ = checkpoint () in result end) items
   before checkpoint ())
fun checked_foldl checkpoint function initial items =
  (checkpoint ();
   foldl (fn (item, state) =>
     let val result = function (item, state) val _ = checkpoint ()
     in result end) initial items
   before checkpoint ())
fun checked_reverse checkpoint items =
  checked_foldl checkpoint op:: [] items
fun checked_concat checkpoint rows = checked_reverse checkpoint
  (checked_foldl checkpoint
    (fn (row, result) => checked_foldl checkpoint op:: result row) [] rows)
fun checked_append checkpoint left right =
  let
    val _ = checkpoint ()
    fun append [] = right
      | append (item :: rest) = (checkpoint (); item :: append rest)
    val result = append left
    val _ = checkpoint ()
  in result end

fun checked_string_concat checkpoint chunks =
  let
    val total = checked_foldl checkpoint (fn (chunk, count) =>
      count + String.size chunk) 0 chunks
    val remaining = ref chunks
    val current = ref ""
    val offset = ref 0
    fun advance () = case !remaining of
        [] => raise ERR "checked_string_concat" "length mismatch"
      | chunk :: rest =>
          (remaining := rest; current := chunk; offset := 0;
           if chunk = "" then (checkpoint (); advance ()) else ())
    fun next index =
      let
        val _ = if !offset = String.size (!current) then advance () else ()
        val character = String.sub (!current, !offset)
        val _ = offset := !offset + 1
        val _ = if index mod 1024 = 0 then checkpoint () else ()
      in character end
    (* A sole immutable chunk already is the result. Retain the original
       checkpoints at output indices 0,1024,... without copying its bytes. *)
    fun visit index =
      if index >= total then () else
        (checkpoint ();
         if total - index > 1024 then visit (index + 1024) else ())
    val result = case chunks of
        [chunk] => (visit 0; chunk)
      | _ => if total = 0 then "" else CharVector.tabulate (total, next)
    val _ = checkpoint ()
  in result end

fun frame_with_checkpoint checkpoint text = checked_string_concat checkpoint
  [Int.toString (String.size text), ":", text]

val checked_string_compare =
  hhLearnData.compare_canonical_strings_with_checkpoint

fun checked_sort_unique checkpoint compare values =
  let
    fun split ([], left, right) =
          (checked_reverse checkpoint left,
           checked_reverse checkpoint right)
      | split ([item], left, right) =
          (checkpoint ();
           (checked_reverse checkpoint (item :: left),
            checked_reverse checkpoint right))
      | split (left_item :: right_item :: rest, left, right) =
          (checkpoint ();
           split (rest, left_item :: left, right_item :: right))
    fun merge ([], right) = right
      | merge (left, []) = left
      | merge (left as left_item :: left_rest,
               right as right_item :: right_rest) =
          (checkpoint ();
           case compare (left_item, right_item) of
               GREATER => right_item :: merge (left, right_rest)
             | _ => left_item :: merge (left_rest, right))
    fun sort [] = []
      | sort [item] = (checkpoint (); [item])
      | sort items =
          let val (left, right) = split (items, [], [])
          in merge (sort left, sort right) end
    fun unique [] = []
      | unique [item] = (checkpoint (); [item])
      | unique (left :: right :: rest) =
          (checkpoint ();
           if compare (left, right) = EQUAL then unique (right :: rest)
           else left :: unique (right :: rest))
    val _ = checkpoint ()
    val result = unique (sort values)
    val _ = checkpoint ()
  in result end

fun sha1_text_with_checkpoint checkpoint text =
  let
    val bytes = Byte.stringToBytes text
    val length = Word8Vector.length bytes
    fun input (offset, wanted) =
      let val count = Int.min (wanted, length - offset)
      in
        (Word8Vector.tabulate (count, fn index =>
           let
             val absolute = offset + index
             val _ = if absolute mod 1024 = 0 then checkpoint () else ()
           in Word8Vector.sub (bytes, absolute) end), offset + count)
      end
    val _ = checkpoint ()
    val result = SHA1.sha1String input 0
    val _ = checkpoint ()
  in result end
fun sha1_text text = sha1_text_with_checkpoint (fn () => ()) text

fun committed_of_replay checkpoint store_id (replay : hhLearnStore.replay) =
  let
    val header = case #header replay of
        SOME value => value
      | NONE => raise ERR "read_committed" "journal has no usable header"
    val _ = if hhLearnStore.header_store_id header = store_id then () else
      raise ERR "read_committed" "journal store identity mismatch"
    val _ = if readable_status (#status replay) then () else
      raise ERR "read_committed" "journal has no usable committed prefix"
    val source = checked_string_concat checkpoint
      [frame_with_checkpoint checkpoint "hhLearnAssemble.store.v1",
       frame_with_checkpoint checkpoint store_id,
       frame_with_checkpoint checkpoint (IntInf.toString
         (hhLearnStore.header_snapshot_generation header)),
       frame_with_checkpoint checkpoint (#committed_digest replay),
       frame_with_checkpoint checkpoint
         (Int.toString (#committed_bytes replay))]
    val result =
      {source = source, epoch = #current_epoch replay,
       generation = #sequence replay,
       digest = #committed_digest replay,
       committed_bytes = #committed_bytes replay,
       evidence = #evidence replay}
    val _ = checkpoint ()
  in result
  end

fun empty_committed checkpoint store_id =
  let
    val source = checked_string_concat checkpoint
      (checked_map checkpoint (frame_with_checkpoint checkpoint)
        ["hhLearnAssemble.store.v1", store_id, "0",
         hhLearnStore.initial_digest, "0"])
    val _ = checkpoint ()
  in
    {source = source, epoch = 0, generation = 0,
     digest = hhLearnStore.initial_digest, committed_bytes = 0,
     evidence = []} : committed_delta
  end

fun read_committed_with_checkpoint checkpoint
      (StoreHandle {state_root, store_id}) =
  (checkpoint ();
   committed_of_replay checkpoint store_id
     (hhLearnStore.replay_file_with_checkpoint checkpoint
       (OS.Path.concat (state_root, "state"))))
  handle error =>
    if (Exn.is_interrupt error orelse
                   hhReadinessMetrics.is_cancelled error) then
              Exn.reraise error
    else if missing_file error then empty_committed checkpoint store_id
    else raise error

fun read_committed store =
  read_committed_with_checkpoint hhReadinessMetrics.checkpoint store

fun read_committed_at_generation_with_checkpoint checkpoint
    {store = StoreHandle {state_root, store_id}, generation} =
  let
    val captured = hhLearnStore.replay_file_at_sequence_with_checkpoint
      checkpoint generation (OS.Path.concat (state_root, "state"))
  in
    {latest = committed_of_replay checkpoint store_id (#latest captured),
     prefix = committed_of_replay checkpoint store_id (#prefix captured)}
  end
  handle error =>
    if (Exn.is_interrupt error orelse
                   hhReadinessMetrics.is_cancelled error) then
              Exn.reraise error
    else if generation = 0 andalso missing_file error then
      let val empty = empty_committed checkpoint store_id
      in {latest = empty, prefix = empty} end
    else raise error

fun read_committed_at_generation arguments =
  read_committed_at_generation_with_checkpoint (fn () => ()) arguments

fun evidence_identity_with_checkpoint checkpoint evidence =
  let
    val _ = checkpoint ()
    val result = checked_string_concat checkpoint
      (checked_map checkpoint (fn item => frame_with_checkpoint checkpoint
        (hhLearnData.encode_evidence_with_checkpoint checkpoint item))
        evidence)
    val _ = checkpoint ()
  in result end
fun evidence_identity evidence =
  evidence_identity_with_checkpoint (fn () => ()) evidence
fun evidence_digest_with_checkpoint checkpoint evidence =
  sha1_text_with_checkpoint checkpoint
    (evidence_identity_with_checkpoint checkpoint evidence)
fun evidence_digest evidence =
  evidence_digest_with_checkpoint (fn () => ()) evidence

(* The legacy identity frames each complete JSON record with its decimal byte
   length. Count one record, then emit it; retain only one bounded cursor. *)
fun evidence_cursor_with_checkpoint checkpoint evidence :
    hhCanonicalStream.cursor =
  let
    val remaining = ref evidence
    val active = ref (NONE : JSONPrinter.cursor option)
    val closed = ref false
    fun next () =
      if !closed then NONE else case !active of
          SOME cursor =>
            (case #next cursor () of
                 SOME piece => SOME piece
               | NONE => (#close cursor (); active := NONE; next ()))
        | NONE => case !remaining of
            [] => NONE
          | item :: rest =>
              let
                val bytes = hhLearnData.evidence_encoded_size_with_checkpoint
                  checkpoint item
                val cursor = hhLearnData.evidence_cursor_with_checkpoint
                  checkpoint item
                val _ = active := SOME cursor
                val _ = remaining := rest
              in SOME (IntInf.toString bytes ^ ":") end
    fun close () =
      let val previous = !active
          val _ = active := NONE
          val _ = remaining := []
          val _ = closed := true
      in case previous of NONE => () | SOME cursor => #close cursor () end
  in {next = next, close = close} end

fun canonical_proof checkpoint current expected =
  case hhCanonicalStream.same_digest_with_checkpoint checkpoint
    {current = fn () => evidence_cursor_with_checkpoint checkpoint current,
     expected = fn () => evidence_cursor_with_checkpoint checkpoint expected} of
      SOME proof => proof
    | NONE => raise ERR "assemble_loaded"
    "base loader and composer views disagree"

fun evidence_extractor checkpoint evidence = case evidence of
    [] => mlFeature.feature_extractor_schema
  | first :: rest =>
      let val extractor = hhLearnData.compatibility_extractor
        (hhLearnData.evidence_compatibility first)
      in
        if List.all (fn item =>
          let val result = hhLearnData.compatibility_extractor
                (hhLearnData.evidence_compatibility item) = extractor
              val _ = checkpoint ()
          in result end) rest
        then extractor else raise ERR "evidence_extractor"
          "active evidence has mixed extractor schemas"
      end

fun revision_identity checkpoint evidence = checked_string_concat checkpoint
  (checked_map checkpoint (frame_with_checkpoint checkpoint)
    (checked_sort_unique checkpoint
      (checked_string_compare checkpoint)
      (checked_map checkpoint
        (hhLearnData.revision_scope_canonical o
         hhLearnData.compatibility_scope o hhLearnData.evidence_compatibility)
        evidence)))

fun allowed_identity checkpoint allowed = checked_string_concat checkpoint
  (checked_map checkpoint (fn ({id, name} : hhLearn.training_allowed) =>
    checked_string_concat checkpoint
      [frame_with_checkpoint checkpoint (hhLearnData.fact_id_canonical id),
       frame_with_checkpoint checkpoint name]) allowed)

type prepared_source =
  {source : hhLearnBase.loaded_source,
   key : hhLearnCache.compatibility_key, identity : string,
   integer : {path : string, key : hhLearnCache.compatibility_key} option}
datatype prepared_sources = PreparedSources of
  {sources : prepared_source list, base : hhLearnData.evidence_set list}

(* Source artifacts and ordinal offsets are opaque immutable load results.
   Preparation retains exact identities, never a view or trained model. *)
fun prepare_sources_with_checkpoint checkpoint sources =
  hhReadinessMetrics.measure hhReadinessMetrics.Conversion (fn () =>
  let
    val supplied = checkpoint
    fun checkpoint () = (hhReadinessMetrics.checkpoint (); supplied ())
    fun prepare source : prepared_source =
      let
        val details = hhLearnBase.loaded_source_integer_details_with_checkpoint
          checkpoint source
        val key = #key details
        val identity = checked_string_concat checkpoint
          [frame_with_checkpoint checkpoint
             (hhLearnBase.loaded_source_theory source),
           frame_with_checkpoint checkpoint
             (hhLearnCache.key_canonical_with_checkpoint checkpoint key),
           frame_with_checkpoint checkpoint (Int.toString
             (hhLearnBase.loaded_source_ordinal_offset source))]
        val integer = #integer details
        val _ = checkpoint ()
      in {source = source, key = key, identity = identity,
          integer = integer} end
    fun add (source, (seen, rows)) =
      let val prepared = prepare source
          val identity = #identity prepared
      in if List.exists (fn previous =>
          checked_string_compare checkpoint (previous, identity) = EQUAL) seen
        then (seen, rows) else (identity :: seen, prepared :: rows) end
    val selected = checked_reverse checkpoint
      (#2 (checked_foldl checkpoint add ([], []) sources))
    (* Preserve the legacy composer's source/row precedence exactly. *)
    val base = checked_reverse checkpoint
      (checked_foldl checkpoint (fn (row : prepared_source, rows) =>
        checked_foldl checkpoint op:: rows
          (hhLearnBase.loaded_source_evidence (#source row))) []
          (checked_reverse checkpoint selected))
    val _ = checkpoint ()
  in PreparedSources {sources = selected, base = base} end)
fun prepare_sources sources =
  prepare_sources_with_checkpoint (fn () => ()) sources

(* The constructor alone establishes exact canonical equality. Consumers get
   neither replacement sources/activation nor an unchecked committed record. *)
datatype initial_canonical = InitialCanonical of
  {prepared : prepared_sources, activation : hhLearnData.activation,
   merged : hhLearnData.merged_evidence, digest : string, bytes : IntInf.int}

fun prepare_initial_canonical_with_checkpoint checkpoint
    {prepared = prepared as PreparedSources {base, ...}, activation, expected} =
  let
    val merged = hhLearnData.merge_evidence_with_checkpoint checkpoint
      activation {base = base, delta = []}
    val evidence = hhLearnData.merged_active merged
    val proof = canonical_proof checkpoint [evidence] [expected]
    val _ = checkpoint ()
  in InitialCanonical
    {prepared = prepared, activation = activation, merged = merged,
     digest = #digest proof, bytes = #bytes proof} end

fun assembled_key checkpoint
    {active, canonical_digest, sources, delta_source, delta,
     epoch, generation, view, allowed, constants} :
      hhLearnCache.compatibility_key =
  let
    val source_view = checked_string_concat checkpoint
      (checked_append checkpoint
        (checked_map checkpoint (frame_with_checkpoint checkpoint)
          ["hhLearnAssemble.view.v1", view, delta_source,
           allowed_identity checkpoint allowed])
        (checked_append checkpoint (checked_map checkpoint
          (fn (source : prepared_source) => frame_with_checkpoint checkpoint
            (#identity source)) sources)
         [frame_with_checkpoint checkpoint
            (evidence_digest_with_checkpoint checkpoint delta)]))
  in
    {canonical_digest = canonical_digest,
     canonical_schema = "hhLearnAssemble.canonical.v1/evidence." ^
       Int.toString hhLearnData.codec_version,
     extractor = evidence_extractor checkpoint active,
     variant_digest = hhLearnCache.variant_digest_with_checkpoint checkpoint
       active,
     hash_algorithm = hhLearnCache.hash_algorithm,
     hash_modulus = aiLib.hash_modulo,
     kernel_schema = Thm.kernelid,
     raw_schema = mlFeature.raw_format_schema,
     policy = hhLearn.training_policy_schema,
     constants = hhLearn.constants_identity constants,
     revision = SOME (revision_identity checkpoint active),
     view = SOME source_view, epoch = SOME epoch,
     generation = SOME generation}
  end

fun source_user_path checkpoint cache (source : prepared_source) =
  let val base = OS.Path.concat (cache_root cache,
        "source-" ^ sha1_text_with_checkpoint checkpoint (#identity source))
  in hhLearnCache.cache_path_with_checkpoint checkpoint
    {base_path = base, key = #key source} before checkpoint () end

fun metrics_hit bytes : hhLearnCache.metrics =
  {conversions = 0, cache_hits = 1, bytes_read = bytes,
   bytes_written = 0, rebuilds = []}

fun metrics_rejection path reason bytes : hhLearnCache.metrics =
  {conversions = 0, cache_hits = 0, bytes_read = bytes,
   bytes_written = 0, rebuilds = [(path, reason)]}

datatype cache_attempt =
    CacheRead of hhLearnCache.artifact * hhLearnCache.metrics
  | CacheRejected of hhLearnCache.rebuild_reason * IntInf.int

fun callback_or_interrupt error =
  case error of
      CallbackFailure cause => Exn.reraise cause
    | _ => if (Exn.is_interrupt error orelse
                   hhReadinessMetrics.is_cancelled error) then
              Exn.reraise error else ()

fun probe_source checkpoint path key canonical =
  case hhLearnCache.probe_with_checkpoint checkpoint path of
      hhLearnCache.ArtifactRead (artifact, bytes) =>
        ((case hhLearnCache.key_mismatch key
            (hhLearnCache.artifact_key artifact) of
              NONE => ()
            | SOME field => raise ERR "probe_source" (field ^ " mismatch");
          hhLearnCache.validate_metadata_against_canonical_with_checkpoint
            checkpoint canonical artifact;
          CacheRead (artifact, metrics_hit bytes))
         handle error =>
           (callback_or_interrupt error;
            CacheRejected
              (hhLearnCache.Rejected (General.exnMessage error), bytes)))
    | hhLearnCache.ArtifactReadFailure (error, bytes) =>
        (callback_or_interrupt error;
         CacheRejected
           (if missing_file error then hhLearnCache.Missing
            else hhLearnCache.Rejected (General.exnMessage error), bytes))

fun read_user checkpoint cache prefix {path, key, canonical} =
  let
    fun add_prefix (artifact, metrics) =
      (artifact, hhLearnCache.add_metrics prefix metrics)
    fun converted reason bytes =
      let
        val (artifact, count) = hhLearnCache.convert_with_checkpoint
          checkpoint {key = key, evidence = canonical}
        val metrics : hhLearnCache.metrics =
          {conversions = count, cache_hits = 0, bytes_read = bytes,
           bytes_written = 0, rebuilds = [(path, reason)]}
      in (artifact, hhLearnCache.add_metrics prefix metrics) end
  in
    case cache of CacheHandle {access = CacheReadWrite, ...} =>
      (add_prefix (hhLearnCache.ensure_with_checkpoint checkpoint
         {path = path, key = key, evidence = canonical,
          reader = hhLearnCache.default_reader})
       handle hhLearnCache.CacheFailure {cause, metrics} =>
         raise hhLearnCache.CacheFailure
           {cause = cause, metrics = hhLearnCache.add_metrics prefix metrics})
    | CacheHandle {access = CacheReadOnly, ...} =>
      (case probe_source checkpoint path key canonical of
           CacheRead result => add_prefix result
         | CacheRejected (reason, bytes) => converted reason bytes)
    | CacheHandle {access = CacheDisabled, ...} =>
        converted hhLearnCache.Missing 0
  end

fun read_source checkpoint cache (prepared : prepared_source) =
  let
    val source = #source prepared
    val canonical = hhLearnBase.artifact_evidence
      (hhLearnBase.loaded_source_artifact source)
    val key = #key prepared
    val user_path = source_user_path checkpoint cache prepared
    val (artifact, metrics) = case cache of
        CacheHandle {access = CacheDisabled, ...} =>
          let
            val (value, count) = hhLearnCache.convert_with_checkpoint
              checkpoint {key = key, evidence = canonical}
          in
            (value,
             {conversions = count, cache_hits = 0, bytes_read = 0,
              bytes_written = 0,
              rebuilds = [(user_path, hhLearnCache.Missing)]})
          end
      | _ =>
          (case #integer prepared of
               NONE => read_user checkpoint cache hhLearnCache.empty_metrics
                 {path = user_path, key = key, canonical = canonical}
             | SOME {path, key = expected} =>
                 (case probe_source checkpoint path expected canonical of
                      CacheRead result => result
                    | CacheRejected (reason, bytes) =>
                        read_user checkpoint cache
                          (metrics_rejection path reason bytes)
                          {path = user_path, key = key,
                           canonical = canonical}))
  in
    (hhLearnCache.artifact_documents artifact, metrics)
  end

fun delta_key checkpoint
    {evidence, source, epoch, generation, constants} :
      hhLearnCache.compatibility_key =
  {canonical_digest = evidence_digest_with_checkpoint checkpoint evidence,
   canonical_schema = "hhLearnAssemble.delta.v1/evidence." ^
     Int.toString hhLearnData.codec_version,
   extractor = evidence_extractor checkpoint evidence,
   variant_digest = hhLearnCache.variant_digest_with_checkpoint checkpoint
     evidence,
   hash_algorithm = hhLearnCache.hash_algorithm,
   hash_modulus = aiLib.hash_modulo, kernel_schema = Thm.kernelid,
   raw_schema = mlFeature.raw_format_schema,
   policy = hhLearn.training_policy_schema,
   constants = hhLearn.constants_identity constants,
   revision = SOME (revision_identity checkpoint evidence),
   view = SOME ("committed-delta:" ^ source),
   epoch = SOME epoch, generation = SOME generation}

fun read_delta checkpoint cache fields =
  let
    val evidence = #evidence fields
  in
    if null evidence then ([], hhLearnCache.empty_metrics)
    else
      let
        val key = delta_key checkpoint fields
        val path = hhLearnCache.cache_path_with_checkpoint checkpoint
          {base_path = OS.Path.concat (cache_root cache,
             "delta-" ^ hhLearnCache.key_digest_with_checkpoint checkpoint
               key), key = key}
        val (artifact, metrics) = read_user checkpoint cache
          hhLearnCache.empty_metrics
          {path = path, key = key, canonical = evidence}
      in
        (hhLearnCache.artifact_documents artifact, metrics)
      end
  end

fun evidence_nonempty evidence =
  not (null (hhLearnData.evidence_facts evidence)) orelse
  not (null (hhLearnData.evidence_documents evidence)) orelse
  not (null (hhLearnData.evidence_source_proofs evidence)) orelse
  not (null (hhLearnData.evidence_observations evidence))

fun compose_documents checkpoint expected rows =
  let
    val _ = checkpoint ()
    val result = map (fn record =>
  let
    val document = hhLearnData.document_canonical
      (hhLearnData.document_record_id record)
    val features = case Redblackmap.peek (rows, document) of
        NONE => raise ERR "compose_documents"
          "active document has no integer contribution"
      | SOME features => features
    val result =
      {document = document, features = features} : hhLearn.integer_document
    val _ = checkpoint ()
  in result end) expected
    val _ = checkpoint ()
  in result end

fun integer_list_equal checkpoint (left, right) =
  let
    fun loop ([], []) = true
      | loop (left_item :: left_rest, right_item :: right_rest) =
          (checkpoint ();
           left_item = right_item andalso loop (left_rest, right_rest))
      | loop _ = false
    val result = loop (left, right)
    val _ = checkpoint ()
  in result end

fun index_documents checkpoint rows =
  let
    val _ = checkpoint ()
    val result = foldl (fn (row, table) =>
  let
    val next = case Redblackmap.peek (table, #document row) of
        NONE => Redblackmap.insert (table, #document row, #features row)
      | SOME features => if integer_list_equal checkpoint
          (features, #features row) then table else
          raise ERR "index_documents"
            "duplicate document contributions disagree"
    val _ = checkpoint ()
  in next end) (Redblackmap.mkDict String.compare) rows
    val _ = checkpoint ()
  in result end

fun build_from_sources {cache, activation, delta, sources, delta_source, epoch,
                        generation, constants, metadata, views, active,
                        checkpoint, timing} =
  let
    fun measure phase operation =
      let
        val _ = checkpoint ()
        val started = Time.now ()
        val result = operation ()
        val elapsed = Time.toMicroseconds (Time.- (Time.now (), started))
        val _ = checkpoint ()
        val _ = timing {phase = phase, elapsed_us = elapsed}
      in result end
    fun completed prefix read =
      let
        val (rows, metrics) = read ()
      in (rows, hhLearnCache.add_metrics prefix metrics) end
      handle hhLearnCache.CacheFailure {cause, metrics} =>
        raise hhLearnCache.CacheFailure
          {cause = cause, metrics = hhLearnCache.add_metrics prefix metrics}
    fun read_sources [] rows metrics =
          (checked_reverse checkpoint rows, metrics)
      | read_sources (source :: rest) rows metrics =
          let
            val (source_rows, next_metrics) = completed metrics
              (fn () => read_source checkpoint cache source)
            val _ = checkpoint ()
          in read_sources rest (source_rows :: rows) next_metrics end
    val (source_rows, source_metrics) = measure "source-integer-cache"
      (fn () => read_sources sources [] hhLearnCache.empty_metrics)
    val applicable_delta = measure "delta-projection" (fn () =>
      hhLearnData.merged_active
        (hhLearnData.merge_evidence_with_checkpoint checkpoint
          activation {base = [], delta = delta}))
    val (delta_rows, metrics) = measure "delta-integer-cache" (fn () =>
      completed source_metrics (fn () => read_delta checkpoint cache
        {evidence = if evidence_nonempty applicable_delta
            then [applicable_delta] else [],
         source = delta_source, epoch = epoch,
         generation = generation, constants = constants}))
    val documents = measure "integer-composition" (fn () =>
      let
        val document_rows = checked_append checkpoint
          (checked_concat checkpoint source_rows) delta_rows
        val document_index = index_documents checkpoint document_rows
      in compose_documents checkpoint
        (hhLearnData.evidence_documents (hd active)) document_index end)
    val model = measure "model-construction" (fn () =>
      hhLearn.train_nb_from_integer_views_with_checkpoint checkpoint
        constants metadata views documents)
    val _ = measure "model-validation" (fn () =>
      hhLearn.validate_model_with_checkpoint checkpoint model)
    val counts = measure "model-counts" (fn () =>
      hhLearn.nb_integer_model_counts_with_checkpoint checkpoint model)
    val _ = checkpoint ()
  in (model, counts, metrics) end

type assembly_timing = {phase : string, elapsed_us : IntInf.int}

fun assemble_core_with_timing initial checkpoint timing
    {cache, prepared = PreparedSources {sources, base}, activation, delta,
     expected, delta_source, epoch, generation, view, allowed, constants} =
  let
    fun checked () = (hhReadinessMetrics.checkpoint (); checkpoint ())
      handle error => raise CallbackFailure error
    fun report event = timing event
      handle error => raise CallbackFailure error
    fun measure phase operation =
      let
        val _ = checked ()
        val started = Time.now ()
        val result = operation ()
        val elapsed = Time.toMicroseconds (Time.- (Time.now (), started))
        val _ = checked ()
        val _ = report {phase = phase, elapsed_us = elapsed}
      in result end
    val (merged, canonical_digest) = case initial of
        SOME (merged, digest) => measure "initial-canonical-reuse"
          (fn () => (merged, digest))
      | NONE =>
          let
            val merged = measure "evidence-merge" (fn () =>
              hhLearnData.merge_evidence_with_checkpoint checked
                activation {base = base, delta = delta})
            val proof = measure "canonical-verification" (fn () =>
              canonical_proof checked
                [hhLearnData.merged_active merged] [expected])
          in (merged, #digest proof) end
    val evidence = hhLearnData.merged_active merged
    val _ = checked ()
    val active = [evidence]
    val views = measure "training-views" (fn () =>
      hhLearn.training_views_of_evidence_with_checkpoint checked
        {evidence = evidence, allowed = allowed})
    val key = measure "assembled-identity" (fn () => assembled_key checked
      {active = active,
       canonical_digest = canonical_digest,
       sources = sources,
       delta_source = delta_source, delta = delta,
       epoch = epoch, generation = generation, view = view,
       allowed = allowed, constants = constants})
    val path = measure "assembled-path" (fn () =>
      hhLearnCache.assembled_path_with_checkpoint checked
        {cache_root = cache_root cache, key = key})
    val metadata = measure "model-metadata" (fn () =>
      {source = hhLearnCache.key_digest_with_checkpoint checked key,
       schema = "hhLearnAssemble.model.v1",
       policy = hhLearn.training_policy_schema})
    datatype attempt = Restored of hhLearn.nb_model * IntInf.int
      | Rebuild of hhLearnCache.rebuild_reason * IntInf.int
    fun rejected error bytes =
      case error of
          CallbackFailure cause => Exn.reraise cause
        | _ => if (Exn.is_interrupt error orelse
                   hhReadinessMetrics.is_cancelled error) then
              Exn.reraise error
      else Rebuild
        (if missing_file error then hhLearnCache.Missing
         else hhLearnCache.Rejected (General.exnMessage error), bytes)
    val _ = checked ()
    val attempt = measure "assembled-probe-restore" (fn () => case cache of
        CacheHandle {access = CacheDisabled, ...} =>
          Rebuild (hhLearnCache.Missing, 0)
      | _ =>
          (case hhLearnCache.probe_assembled_with_checkpoint
              checked path of
               hhLearnCache.AssembledReadFailure (error, bytes) =>
                 rejected error bytes
             | hhLearnCache.AssembledRead (artifact, bytes) =>
                 ((let
                     val _ = case hhLearnCache.key_mismatch key
                         (hhLearnCache.assembled_key artifact) of
                           NONE => ()
                         | SOME field => raise ERR "assemble_loaded"
                             (field ^ " mismatch")
                     val model =
                       hhLearn.restore_nb_from_integer_counts_with_checkpoint
                         checked constants metadata views
                         (hhLearnCache.assembled_counts artifact)
                   in Restored (model, bytes) end)
                  handle error => rejected error bytes)))
    val (model, status, source_metrics, bytes_read, bytes_written) =
      case attempt of
          Restored (model, bytes) =>
            (model, AssembledHit, hhLearnCache.empty_metrics, bytes, 0)
        | Rebuild (reason, bytes) =>
            let
              val assembled_metrics : hhLearnCache.metrics =
                {conversions = 0, cache_hits = 0, bytes_read = bytes,
                 bytes_written = 0, rebuilds = [(path, reason)]}
              val (model, counts, metrics) = build_from_sources
                {cache = cache, activation = activation, delta = delta,
                 sources = sources,
                 delta_source = delta_source, epoch = epoch,
                 generation = generation,
                 constants = constants, metadata = metadata,
                 views = views, active = active, checkpoint = checked,
                 timing = report}
                handle hhLearnCache.CacheFailure {cause, metrics} =>
                  raise hhLearnCache.CacheFailure
                    {cause = cause,
                     metrics = hhLearnCache.add_metrics assembled_metrics
                       metrics}
              val failure_metrics = hhLearnCache.add_metrics
                assembled_metrics metrics
              val artifact = measure "assembled-artifact" (fn () =>
                hhLearnCache.assembled_artifact {key = key, counts = counts})
              val (status, written) = case cache of
                  CacheHandle {access = CacheDisabled, ...} =>
                    (AssembledMemoryOnly reason, 0)
                | CacheHandle {access = CacheReadOnly, ...} =>
                    (AssembledMemoryOnly reason, 0)
                | CacheHandle {access = CacheReadWrite, ...} =>
                    let
                      val written =
                        measure "assembled-publication" (fn () =>
                          hhLearnCache.publish_assembled_with_timing
                            checked report path artifact)
                        handle CallbackFailure cause => Exn.reraise cause
                             | error =>
                          if (Exn.is_interrupt error orelse
                   hhReadinessMetrics.is_cancelled error) then
              Exn.reraise error
                          else raise hhLearnCache.CacheFailure
                            {cause = error,
                             metrics = failure_metrics}
                    in (AssembledRebuilt reason, written) end
            in (model, status, metrics, bytes, written) end
    val counts = measure "training-counts" (fn () =>
      hhLearn.training_counts_with_checkpoint checked views)
    val diagnostics : diagnostics =
      {status = status, cache_path = path, key = key,
       epoch = epoch, generation = generation,
       source_metrics = source_metrics,
       assembled_bytes_read = bytes_read,
       assembled_bytes_written = bytes_written,
       candidates = #candidates counts,
       documents = #documents counts,
       observations = #observations counts,
       source_proofs = #source_proofs counts,
       witnesses = #witnesses counts}
    val result =
      {evidence = evidence, history = hhLearnData.merged_history merged,
       views = views, model = model, diagnostics = diagnostics}
    val _ = checked ()
  in result end
  handle CallbackFailure error => Exn.reraise error

fun assemble_prepared_with_timing checkpoint timing fields =
  assemble_core_with_timing NONE checkpoint timing fields

fun assemble_initial_with_timing checkpoint timing
    {cache, initial = InitialCanonical
       {prepared, activation, merged, digest, ...},
     store, epoch, view, allowed, constants} =
  let
    (* Replay the actual consumer's own journal. Empty evidence, epoch and
       generation are checked independently of any caller's recovery result. *)
    val committed = read_committed_with_checkpoint checkpoint store
    val _ = if #epoch committed = epoch andalso
      #generation committed = 0 andalso null (#evidence committed)
      then () else raise ERR "assemble_initial"
        "initial canonical proof requires the actual empty initial store"
  in assemble_core_with_timing (SOME (merged, digest)) checkpoint timing
    {cache = cache, prepared = prepared, activation = activation, delta = [],
     expected = hhLearnData.merged_active merged,
     delta_source = #source committed, epoch = #epoch committed,
     generation = #generation committed, view = view, allowed = allowed,
     constants = constants} end

fun assemble_prepared_with_checkpoint checkpoint fields =
  assemble_prepared_with_timing checkpoint (fn _ => ()) fields

fun assemble_loaded_with_checkpoint checkpoint
    {cache, loaded : hhLearnBase.load_result, delta_source, epoch, generation,
     view, allowed, constants} =
  let val prepared = prepare_sources_with_checkpoint checkpoint
        (#sources loaded)
  in assemble_prepared_with_checkpoint checkpoint
    {cache = cache, prepared = prepared, activation = #activation loaded,
     delta = #delta loaded, expected = #evidence loaded,
     delta_source = delta_source, epoch = epoch, generation = generation,
     view = view, allowed = allowed, constants = constants} end
fun assemble_prepared fields =
  assemble_prepared_with_checkpoint (fn () => ()) fields

fun assemble_loaded fields =
  assemble_loaded_with_checkpoint (fn () => ()) fields

fun assemble_store {cache, store, context, theories, base_root, view,
                    allowed, constants} =
  let
    val committed = read_committed store
    val loaded = hhLearnBase.load
      {context = context, theories = theories, base_root = base_root,
       delta = #evidence committed}
  in
    assemble_loaded
      {cache = cache, loaded = loaded, delta_source = #source committed,
       epoch = #epoch committed, generation = #generation committed,
       view = view, allowed = allowed, constants = constants}
  end

end
