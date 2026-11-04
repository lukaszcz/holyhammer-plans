structure hhEvalView :> hhEvalView =
struct

open HolKernel

datatype access = NoAccess | ReadOnly | ReadWrite

fun canonical_absolute caller path =
  if path = "" orelse not (OS.Path.isAbsolute path) then
    raise Fail (caller ^ " requires an absolute path")
  else OS.Path.mkCanonical path

datatype isolation = Isolation of
  {store_root : string, store_id : string, store_access : access,
   cache_root : string, cache_access : access}

fun isolation
    (fields :
      {store_root : string, store_id : string, store_access : access,
       cache_root : string, cache_access : access}) =
  let
    val store_root = canonical_absolute "evaluation store root"
      (#store_root fields)
    val cache_root = canonical_absolute "evaluation cache root"
      (#cache_root fields)
    val _ = if #store_id fields = "" then
        raise Fail "evaluation store identity must not be empty"
      else ()
    val _ = if store_root = cache_root then
        raise Fail "evaluation store and cache roots must be isolated"
      else ()
  in
    Isolation
      {store_root = store_root, store_id = #store_id fields,
       store_access = #store_access fields, cache_root = cache_root,
       cache_access = #cache_access fields}
  end

fun isolation_store_root (Isolation {store_root, ...}) = store_root
fun isolation_store_id (Isolation {store_id, ...}) = store_id
fun isolation_store_access (Isolation {store_access, ...}) = store_access
fun isolation_cache_root (Isolation {cache_root, ...}) = cache_root
fun isolation_cache_access (Isolation {cache_access, ...}) = cache_access

type isolation_provenance =
  {store_root : string, store_id : string, store_access : string,
   cache_root : string, cache_access : string}

fun access_name NoAccess = "none"
  | access_name ReadOnly = "read-only"
  | access_name ReadWrite = "read-write"

fun isolation_provenance isolated : isolation_provenance =
  {store_root = isolation_store_root isolated,
   store_id = isolation_store_id isolated,
   store_access = access_name (isolation_store_access isolated),
   cache_root = isolation_cache_root isolated,
   cache_access = access_name (isolation_cache_access isolated)}

fun cache_handle isolated =
  let
    val access = case isolation_cache_access isolated of
        NoAccess => hhLearnAssemble.CacheDisabled
      | ReadOnly => hhLearnAssemble.CacheReadOnly
      | ReadWrite => hhLearnAssemble.CacheReadWrite
  in
    hhLearnAssemble.cache_handle
      {state_root = isolation_cache_root isolated, access = access}
  end

datatype store_read_handle = StoreReadHandle of
  {root : string, store_id : string}
datatype store_write_handle = StoreWriteHandle of
  {root : string, store_id : string}

fun store_read_handle isolated =
  case isolation_store_access isolated of
      NoAccess => NONE
    | _ => SOME (StoreReadHandle
        {root = isolation_store_root isolated,
         store_id = isolation_store_id isolated})

fun assemble_store_handle (StoreReadHandle {root, store_id}) =
  hhLearnAssemble.store_handle {state_root = root, store_id = store_id}

fun store_write_handle isolated =
  case isolation_store_access isolated of
      ReadWrite => SOME (StoreWriteHandle
        {root = isolation_store_root isolated,
         store_id = isolation_store_id isolated})
    | _ => NONE

fun open_store_writer (StoreWriteHandle {root, store_id})
    {reset_epoch, snapshot_generation} =
  hhLearnStore.open_writer
    {state_dir = root, store_id = store_id, reset_epoch = reset_epoch,
     snapshot_generation = snapshot_generation}

fun sha1_text text =
  let
    val bytes = Byte.stringToBytes text
    val length = Word8Vector.length bytes
    fun input (offset, wanted) =
      let
        val count = Int.min (wanted, length - offset)
        val result = Word8Vector.tabulate
          (count, fn index => Word8Vector.sub (bytes, offset + index))
      in
        (result, offset + count)
      end
  in
    SHA1.sha1String input 0
  end

fun frame text = Int.toString (String.size text) ^ ":" ^ text

fun digest label values =
  sha1_text (String.concat (frame label :: map frame values))

fun canonical_pairs pairs =
  let
    val sorted = Listsort.sort (fn ((left, _), (right, _)) =>
      String.compare (left, right)) pairs
    fun check [] = ()
      | check [_] = ()
      | check ((left, _) :: (right, value) :: rest) =
          if left = right then
            raise Fail ("duplicate evaluation metadata key " ^ left)
          else check ((right, value) :: rest)
    val _ = check sorted
  in
    sorted
  end

fun canonical_witness witness =
  canonical_pairs (map (fn (name, answer) =>
    (name, if answer then "true" else "false")) witness)

val compiled_replay_scope = "compiled-corpus-v1"

datatype environment = Environment of
  {revisions : hhLearnData.revision_scope, extractor : string,
   mode : bool, witness : (string * bool) list,
   selection_metadata : (string * string) list, digest : string}

fun environment {revisions, extractor, mode, witness,
                 selection_metadata} =
  let
    val _ = if extractor = "" then
        raise Fail "evaluation extractor identity must not be empty"
      else ()
    val witness' = canonical_witness witness
    val metadata' = canonical_pairs selection_metadata
    val canonical =
      [hhLearnData.revision_scope_canonical revisions, extractor,
       if mode then "true" else "false", compiled_replay_scope] @
      map (fn (name, answer) => frame name ^ frame answer) witness' @
      map (fn (name, value) => frame name ^ frame value) metadata'
  in
    Environment
      {revisions = revisions, extractor = extractor, mode = mode,
       witness = map (fn (name, answer) => (name, answer = "true")) witness',
       selection_metadata = metadata',
       digest = digest "hh-eval-environment-v1" canonical}
  end

fun environment_digest (Environment {digest, ...}) = digest
fun environment_fields (Environment
    {revisions, extractor, mode, witness, selection_metadata, ...}) =
  {revisions = revisions, extractor = extractor, mode = mode,
   witness = witness, selection_metadata = selection_metadata}
fun environment_replay_scope _ = compiled_replay_scope
fun environment_activation
    (Environment {revisions, extractor, mode, witness, ...}) =
  hhLearnData.activation
    {scope = revisions, extractor = extractor, mode = mode,
     witness = witness}
fun environment_valid_in context (Environment {witness, ...}) =
  mlFeature.witness_valid_in context witness
fun environment_compatible environment compatibility =
  hhLearnData.compatibility_applies
    (environment_activation environment) compatibility

type cutoff = {ordinal : IntInf.int, identity : string}

datatype input = Input of
  {manifest : hhTheoryInventory.manifest,
   evidence : hhLearnData.evidence_set list,
   candidate_inventory : hhLearn.training_candidate list,
   available_facts : hhLearnData.fact_id list,
   available_documents : hhLearnData.document_id list,
   permitted_observations : hhLearnData.observation_id list,
   target_future_observations : hhLearnData.observation_id list,
   allowed : hhLearn.training_allowed list,
   environment : environment, cutoff : cutoff,
   target : hhLearnData.fact_id option, future : hhLearnData.fact_id list,
   source_order : string list, episode : string, condition : string,
   isolation : isolation}

type input_fields =
  {manifest : hhTheoryInventory.manifest,
   evidence : hhLearnData.evidence_set list,
   candidate_inventory : hhLearn.training_candidate list,
   available_facts : hhLearnData.fact_id list,
   available_documents : hhLearnData.document_id list,
   permitted_observations : hhLearnData.observation_id list,
   target_future_observations : hhLearnData.observation_id list,
   allowed : hhLearn.training_allowed list,
   environment : environment, cutoff : cutoff,
   target : hhLearnData.fact_id option, future : hhLearnData.fact_id list,
   source_order : string list, episode : string, condition : string,
   isolation : isolation}

fun input (fields : input_fields) =
  let
    val _ = if #ordinal (#cutoff fields) < 0 then
        raise Fail "evaluation cutoff must be nonnegative"
      else if #identity (#cutoff fields) = "" then
        raise Fail "evaluation cutoff identity must not be empty"
      else if #episode fields = "" orelse #condition fields = "" then
        raise Fail "evaluation episode and condition must not be empty"
      else ()
  in
    Input fields
  end

fun input_manifest (Input {manifest, ...}) = manifest
fun input_isolation (Input {isolation, ...}) = isolation

type view_digests =
  {source_view : string, candidate_pool : string,
   feature_documents : string, observations : string}

datatype projection = Projection of
  {views : hhLearn.training_views, evidence : hhLearnData.evidence_set,
   digests : view_digests, cutoff : cutoff, episode : string,
   condition : string, source_order : string list,
   source_order_digest : string, manifest_digest : string,
   environment : environment, isolation : isolation,
   candidate_ids : string list, candidate_names : string list,
   document_ids : string list, observation_ids : string list,
   excluded_ids : string list, withheld_observation_ids : string list}

fun unique_strings caller values =
  let
    val sorted = Listsort.sort String.compare values
    fun check [] = ()
      | check [_] = ()
      | check (left :: right :: rest) =
          if left = right then raise Fail (caller ^ " contains a duplicate")
          else check (right :: rest)
    val _ = check sorted
  in
    sorted
  end

fun distinct_strings values =
  let
    fun collect [] result = rev result
      | collect [value] result = rev (value :: result)
      | collect (left :: (rest as right :: _)) result =
          if left = right then collect rest result
          else collect rest (left :: result)
  in
    collect (Listsort.sort String.compare values) []
  end

fun fact_key fact = hhLearnData.fact_id_canonical fact
fun document_key document = hhLearnData.document_canonical document
fun observation_key observation =
  hhLearnData.observation_id_canonical observation

fun string_set values = Binaryset.addList
  (Binaryset.empty String.compare, values)

fun fact_record_key record =
  frame (fact_key (hhLearnData.fact_record_id record)) ^
  frame (hhLearnData.feature_variant_canonical
    (hhLearnData.fact_record_variant record))

fun document_subject document =
  hhLearnData.subject_fact_id (hhLearnData.feature_variant_subject
    (hhLearnData.document_variant document))

fun project (Input fields) =
  let
    val Environment {revisions, extractor, mode, witness, ...} =
      #environment fields
    val activation = hhLearnData.activation
      {scope = revisions, extractor = extractor, mode = mode,
       witness = witness}
    val active = hhLearnData.merged_active (hhLearnData.merge_evidence
      activation {base = #evidence fields, delta = []})
    val available_facts = unique_strings "available fact inventory"
      (map fact_key (#available_facts fields))
    val available_fact_set = string_set available_facts
    val available_documents = unique_strings "available document inventory"
      (map document_key (#available_documents fields))
    val available_document_set = string_set available_documents
    val permitted_observations = unique_strings
      "permitted observation inventory"
      (map hhLearnData.observation_id_canonical
        (#permitted_observations fields))
    val permitted_observation_set = string_set permitted_observations
    val target_future_observations = unique_strings
      "target/future observation inventory"
      (map hhLearnData.observation_id_canonical
        (#target_future_observations fields))
    val target_future_observation_set =
      string_set target_future_observations
    val excluded = unique_strings "target/future inventory"
      (map fact_key (#future fields) @
       (case #target fields of NONE => [] | SOME fact => [fact_key fact]))
    val excluded_set = string_set excluded
    fun fact_visible fact =
      Binaryset.member (available_fact_set, fact_key fact) andalso
      not (Binaryset.member (excluded_set, fact_key fact))
    val facts = List.filter
      (fact_visible o hhLearnData.fact_record_id)
      (hhLearnData.evidence_facts active)
    val fact_records = string_set (map fact_record_key facts)
    fun candidate_visible ({fact, ...} : hhLearn.training_candidate) =
      Binaryset.member (fact_records, fact_record_key fact)
    val candidates = List.filter candidate_visible
      (#candidate_inventory fields)
    val candidate_ids = map
      (fn ({fact, ...} : hhLearn.training_candidate) =>
        fact_key (hhLearnData.fact_record_id fact)) candidates
    val candidate_names = map
      (fn ({name, ...} : hhLearn.training_candidate) => name) candidates
    val candidate_id_set = string_set candidate_ids
    fun document_visible document =
      Binaryset.member (available_document_set, document_key document) andalso
      (case document_subject document of
           NONE => true
         | SOME fact => fact_visible fact)
    val documents = List.filter
      (document_visible o hhLearnData.document_record_id)
      (hhLearnData.evidence_documents active)
    val document_ids = map
      (document_key o hhLearnData.document_record_id) documents
    val document_id_set = string_set document_ids
    fun observation_subject_visible observation =
      case document_subject (hhLearnData.observation_document observation) of
          NONE => true
        | SOME fact => fact_visible fact
    fun observation_visible observation =
      Binaryset.member (permitted_observation_set,
        observation_key (hhLearnData.observation_id observation)) andalso
      not (Binaryset.member (target_future_observation_set,
        observation_key (hhLearnData.observation_id observation))) andalso
      observation_subject_visible observation andalso
      Binaryset.member (document_id_set,
        document_key (hhLearnData.observation_document observation)) andalso
      List.all (fn premise => Binaryset.member
        (candidate_id_set, fact_key premise))
        (hhLearnData.observation_premises observation)
    fun source_visible proof =
      fact_visible (hhLearnData.source_proof_owner proof) andalso
      Binaryset.member (document_id_set,
        document_key (hhLearnData.source_proof_document proof)) andalso
      (case hhLearnData.source_proof_projection proof of
           NONE => false
         | SOME observation => observation_visible observation)
    val source_proofs = List.filter source_visible
      (hhLearnData.evidence_source_proofs active)
    val direct_observations = List.filter observation_visible
      (hhLearnData.evidence_observations active)
    val projected = hhLearnData.evidence_set
      {compatibility = hhLearnData.evidence_compatibility active,
       facts = facts, documents = documents, source_proofs = source_proofs,
       observations = direct_observations}
    val allowed = List.filter
      (fn ({id, ...} : hhLearn.training_allowed) =>
        Binaryset.member (candidate_id_set, fact_key id))
      (#allowed fields)
    val views = hhLearn.training_views
      {candidates = candidates, documents = documents,
       source_proofs = source_proofs, observations = direct_observations,
       allowed = allowed}
    val projected_observations =
      List.mapPartial hhLearnData.source_proof_projection source_proofs @
      direct_observations
    val observation_ids = distinct_strings
      (map (observation_key o hhLearnData.observation_id)
        projected_observations)
    val candidate_rows = map
      (fn ({fact, name} : hhLearn.training_candidate) =>
        fact_record_key fact ^ frame name) candidates
    val allowed_rows = map
      (fn ({id, name} : hhLearn.training_allowed) =>
        frame (fact_key id) ^ frame name) allowed
    val source_order_digest = digest "hh-eval-source-order-v1"
      (#source_order fields)
    val manifest_digest = digest "hh-eval-manifest-v1"
      [hhTheoryInventory.encode_manifest (#manifest fields)]
    val digests : view_digests =
      {source_view = digest "hh-eval-source-view-v1"
         [hhLearnData.encode_evidence projected,
          IntInf.toString (#ordinal (#cutoff fields)),
          #identity (#cutoff fields), source_order_digest,
          environment_digest (#environment fields),
          digest "hh-eval-available-facts-v1" available_facts,
          digest "hh-eval-available-documents-v1" available_documents,
          digest "hh-eval-permitted-observations-v1"
            permitted_observations,
          digest "hh-eval-target-future-observations-v1"
            target_future_observations,
          digest "hh-eval-excluded-facts-v1" excluded],
       candidate_pool = digest "hh-eval-candidates-v1"
         (map (fn row => "C" ^ row) candidate_rows @
          map (fn row => "V" ^ row) allowed_rows),
       feature_documents = digest "hh-eval-documents-v1"
         (distinct_strings document_ids),
       observations = digest "hh-eval-observations-v1" observation_ids}
  in
    Projection
      {views = views, evidence = projected, digests = digests,
       cutoff = #cutoff fields, episode = #episode fields,
       condition = #condition fields, source_order = #source_order fields,
       source_order_digest = source_order_digest,
       manifest_digest = manifest_digest, environment = #environment fields,
       isolation = #isolation fields,
       candidate_ids = candidate_ids, candidate_names = candidate_names,
       document_ids = distinct_strings document_ids,
       observation_ids = observation_ids, excluded_ids = excluded,
       withheld_observation_ids = target_future_observations}
  end

fun projection_views (Projection {views, ...}) = views
fun projection_evidence (Projection {evidence, ...}) = evidence
fun projection_digests (Projection {digests, ...}) = digests
fun projection_cutoff (Projection {cutoff, ...}) = cutoff
fun projection_episode (Projection {episode, ...}) = episode
fun projection_condition (Projection {condition, ...}) = condition
fun projection_source_order (Projection {source_order, ...}) = source_order
fun projection_source_order_digest
    (Projection {source_order_digest, ...}) = source_order_digest
fun projection_manifest_digest (Projection {manifest_digest, ...}) =
  manifest_digest
fun projection_environment_digest (Projection {environment, ...}) =
  environment_digest environment
fun projection_isolation (Projection {isolation, ...}) = isolation
fun projection_candidate_ids (Projection {candidate_ids, ...}) = candidate_ids
fun projection_candidate_names (Projection {candidate_names, ...}) =
  candidate_names
fun projection_document_ids (Projection {document_ids, ...}) = document_ids
fun projection_observation_ids (Projection {observation_ids, ...}) =
  observation_ids
fun projection_excluded_fact_ids (Projection {excluded_ids, ...}) =
  excluded_ids
fun projection_withheld_observation_ids
    (Projection {withheld_observation_ids, ...}) =
  withheld_observation_ids

fun query_features (Projection {environment = Environment fields, ...})
    captured =
  let
    fun witnessed (name, answer) = List.exists
      (fn (known, value) => known = name andalso value = answer)
      (#witness fields)
    val compatible = mlFeature.captured_extractor captured =
        #extractor fields andalso
      mlFeature.captured_mode captured = #mode fields andalso
      List.all witnessed (mlFeature.captured_witness captured)
  in
    if compatible then aiLib.mk_fast_set Int.compare
      (map aiLib.hash_string (mlFeature.captured_sfea captured))
    else raise Fail "query extraction is incompatible with evaluation view"
  end

type timing =
  {extraction_us : IntInf.int, cache_read_us : IntInf.int,
   cache_write_us : IntInf.int, queue_us : IntInf.int,
   ready_us : IntInf.int, commit_us : IntInf.int,
   cache_hits : int, conversions : int,
   bytes_read : IntInf.int, bytes_written : IntInf.int}

type provenance =
  {view : view_digests, cutoff : cutoff, episode : string,
   condition : string, source_order : string list,
   source_order_digest : string, reset_epoch : IntInf.int,
   model_generation : IntInf.int, committed_generation : IntInf.int,
   committed_digest : string, base_manifest : string,
   evidence_schema : string, extractor : string, hash_regime : string,
   model_policy : string, requested_filter : string,
   selected_premise_digest : string, environment : string,
   replay_scope : string, storage : isolation_provenance,
   prover : string, reconstruction : string,
   queue_status : string, ready_status : string, commit_status : string,
   timing : timing}

type dynamic_provenance =
  {reset_epoch : IntInf.int, model_generation : IntInf.int,
   committed_generation : IntInf.int, committed_digest : string,
   evidence_schema : string, extractor : string, hash_regime : string,
   model_policy : string, requested_filter : string,
   selected_premise_digest : string, prover : string,
   reconstruction : string, queue_status : string,
   ready_status : string, commit_status : string, timing : timing}

fun provenance (projection as Projection fields)
    (dynamic : dynamic_provenance) : provenance =
  let
    val Environment environment_fields = #environment fields
    val _ = if #extractor dynamic = #extractor environment_fields then ()
      else raise Fail
        "evaluation provenance extractor disagrees with its environment"
    val result =
      {view = projection_digests projection, cutoff = #cutoff fields,
       episode = #episode fields, condition = #condition fields,
       source_order = #source_order fields,
       source_order_digest = #source_order_digest fields,
       reset_epoch = #reset_epoch dynamic,
       model_generation = #model_generation dynamic,
       committed_generation = #committed_generation dynamic,
       committed_digest = #committed_digest dynamic,
       base_manifest = #manifest_digest fields,
       evidence_schema = #evidence_schema dynamic,
       extractor = #extractor dynamic,
       hash_regime = #hash_regime dynamic,
       model_policy = #model_policy dynamic,
       requested_filter = #requested_filter dynamic,
       selected_premise_digest = #selected_premise_digest dynamic,
       environment = #digest environment_fields,
       replay_scope = compiled_replay_scope,
       storage = isolation_provenance (#isolation fields),
       prover = #prover dynamic,
       reconstruction = #reconstruction dynamic,
       queue_status = #queue_status dynamic,
       ready_status = #ready_status dynamic,
       commit_status = #commit_status dynamic, timing = #timing dynamic}
    val _ = validate_provenance result
  in
    result
  end

and validate_provenance (record : provenance) =
  let
    val timing = #timing record
    val nonnegative =
      [#reset_epoch record, #model_generation record,
       #committed_generation record, #extraction_us timing,
       #cache_read_us timing, #cache_write_us timing, #queue_us timing,
       #ready_us timing, #commit_us timing, #bytes_read timing,
       #bytes_written timing]
    val _ = if List.all (fn value => value >= 0) nonnegative andalso
      #cache_hits timing >= 0 andalso #conversions timing >= 0 then ()
      else raise Fail "evaluation provenance contains a negative counter"
    val identities =
      [#episode record, #condition record, #source_order_digest record,
       #committed_digest record, #base_manifest record,
       #evidence_schema record, #extractor record, #hash_regime record,
       #model_policy record, #requested_filter record,
       #selected_premise_digest record, #environment record,
       #replay_scope record, #prover record, #reconstruction record,
       #queue_status record, #ready_status record, #commit_status record]
    val storage = #storage record
    val storage_identities =
      [#store_root storage, #store_id storage, #store_access storage,
       #cache_root storage, #cache_access storage]
    fun valid_access name =
      name = "none" orelse name = "read-only" orelse name = "read-write"
    fun is_hex character =
      (#"0" <= character andalso character <= #"9") orelse
      (#"a" <= character andalso character <= #"f")
    fun is_sha1 text =
      String.size text = 40 andalso
      let
        fun check index = index = String.size text orelse
          (is_hex (String.sub (text, index)) andalso check (index + 1))
      in
        check 0
      end
    val view = #view record
    val cutoff = #cutoff record
    val view_digests =
      [#source_view view, #candidate_pool view,
       #feature_documents view, #observations view]
    val _ = if List.all (fn text => text <> "") identities then ()
      else raise Fail "evaluation provenance contains an empty identity"
    val _ = if #ordinal cutoff >= 0 andalso #identity cutoff <> "" then ()
      else raise Fail "evaluation provenance has an invalid cutoff"
    val _ = if List.all is_sha1
      (view_digests @ [#source_order_digest record,
        #base_manifest record, #environment record]) then ()
      else raise Fail "evaluation provenance has an invalid digest"
    val _ = if List.all (fn text => text <> "") storage_identities andalso
      OS.Path.isAbsolute (#store_root storage) andalso
      OS.Path.isAbsolute (#cache_root storage) andalso
      OS.Path.mkCanonical (#store_root storage) = #store_root storage andalso
      OS.Path.mkCanonical (#cache_root storage) = #cache_root storage andalso
      #store_root storage <> #cache_root storage andalso
      valid_access (#store_access storage) andalso
      valid_access (#cache_access storage) then ()
      else raise Fail "evaluation provenance has invalid isolated storage"
    val _ = if #source_order_digest record =
      digest "hh-eval-source-order-v1" (#source_order record) then ()
      else raise Fail "evaluation provenance source order digest mismatch"
    val _ = if #replay_scope record = compiled_replay_scope then ()
      else raise Fail "evaluation provenance overclaims replay scope"
  in
    ()
  end

fun resume_identity_equal (left : provenance, right : provenance) =
  #view left = #view right andalso #cutoff left = #cutoff right andalso
  #episode left = #episode right andalso
  #condition left = #condition right andalso
  #source_order left = #source_order right andalso
  #source_order_digest left = #source_order_digest right andalso
  #reset_epoch left = #reset_epoch right andalso
  #model_generation left = #model_generation right andalso
  #committed_generation left = #committed_generation right andalso
  #committed_digest left = #committed_digest right andalso
  #base_manifest left = #base_manifest right andalso
  #evidence_schema left = #evidence_schema right andalso
  #extractor left = #extractor right andalso
  #hash_regime left = #hash_regime right andalso
  #model_policy left = #model_policy right andalso
  #requested_filter left = #requested_filter right andalso
  #selected_premise_digest left = #selected_premise_digest right andalso
  #environment left = #environment right andalso
  #replay_scope left = #replay_scope right andalso
  #storage left = #storage right andalso
  #prover left = #prover right andalso
  #reconstruction left = #reconstruction right

end
