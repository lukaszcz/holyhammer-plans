signature hhEvalView =
sig
  datatype access = NoAccess | ReadOnly | ReadWrite

  type isolation
  val isolation :
    {store_root : string, store_id : string, store_access : access,
     cache_root : string, cache_access : access} -> isolation
  val isolation_store_root : isolation -> string
  val isolation_store_id : isolation -> string
  val isolation_store_access : isolation -> access
  val isolation_cache_root : isolation -> string
  val isolation_cache_access : isolation -> access
  type isolation_provenance =
    {store_root : string, store_id : string, store_access : string,
     cache_root : string, cache_access : string}
  val isolation_provenance : isolation -> isolation_provenance
  val cache_handle : isolation -> hhLearnAssemble.cache_handle
  type store_read_handle
  type store_write_handle
  val store_read_handle : isolation -> store_read_handle option
  val assemble_store_handle : store_read_handle ->
    hhLearnAssemble.store_handle
  val store_write_handle : isolation -> store_write_handle option
  val open_store_writer : store_write_handle ->
    {reset_epoch : IntInf.int, snapshot_generation : IntInf.int} ->
    hhLearnStore.writer

  type environment
  val environment :
    {revisions : hhLearnData.revision_scope, extractor : string,
     mode : bool, witness : (string * bool) list,
     selection_metadata : (string * string) list} -> environment
  val environment_fields : environment ->
    {revisions : hhLearnData.revision_scope, extractor : string,
     mode : bool, witness : (string * bool) list,
     selection_metadata : (string * string) list}
  val environment_digest : environment -> string
  val environment_replay_scope : environment -> string
  val environment_activation : environment -> hhLearnData.activation
  val environment_valid_in : Context.t -> environment -> bool
  val environment_compatible : environment -> hhLearnData.compatibility ->
    bool

  type cutoff = {ordinal : IntInf.int, identity : string}
  type input
  val input :
    {manifest : hhTheoryInventory.manifest,
     evidence : hhLearnData.evidence_set list,
     candidate_inventory : hhLearn.training_candidate list,
     available_facts : hhLearnData.fact_id list,
     available_documents : hhLearnData.document_id list,
     permitted_observations : hhLearnData.observation_id list,
     target_future_observations : hhLearnData.observation_id list,
     allowed : hhLearn.training_allowed list,
     environment : environment, cutoff : cutoff,
     target : hhLearnData.fact_id option,
     future : hhLearnData.fact_id list,
     source_order : string list, episode : string, condition : string,
     isolation : isolation} -> input
  val input_manifest : input -> hhTheoryInventory.manifest
  val input_isolation : input -> isolation

  type view_digests =
    {source_view : string, candidate_pool : string,
     feature_documents : string, observations : string}
  type projection
  val project : input -> projection
  val projection_views : projection -> hhLearn.training_views
  val projection_evidence : projection -> hhLearnData.evidence_set
  val projection_digests : projection -> view_digests
  val projection_cutoff : projection -> cutoff
  val projection_episode : projection -> string
  val projection_condition : projection -> string
  val projection_source_order : projection -> string list
  val projection_source_order_digest : projection -> string
  val projection_manifest_digest : projection -> string
  val projection_environment_digest : projection -> string
  val projection_isolation : projection -> isolation
  val projection_candidate_ids : projection -> string list
  val projection_candidate_names : projection -> string list
  val projection_document_ids : projection -> string list
  val projection_observation_ids : projection -> string list
  val projection_excluded_fact_ids : projection -> string list
  val projection_withheld_observation_ids : projection -> string list
  val query_features : projection -> mlFeature.captured -> mlFeature.fea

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
  val provenance : projection -> dynamic_provenance -> provenance
  val validate_provenance : provenance -> unit
  val resume_identity_equal : provenance * provenance -> bool
end
