signature hhLearnAssemble =
sig
  datatype cache_access = CacheDisabled | CacheReadOnly | CacheReadWrite
  datatype cache_status =
      AssembledHit
    | AssembledRebuilt of hhLearnCache.rebuild_reason
    | AssembledMemoryOnly of hhLearnCache.rebuild_reason
  type cache_handle
  type store_handle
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

  val cache_handle :
    {state_root : string, access : cache_access} -> cache_handle
  val cache_root : cache_handle -> string
  val store_handle :
    {state_root : string, store_id : string} -> store_handle
  val store_root : store_handle -> string
  val store_identity : store_handle -> {root : string, store_id : string}
  (* A missing journal is the empty initial generation and does not create
     files. Existing unsupported/corrupt journals are rejected. *)
  val read_committed_with_checkpoint :
    (unit -> unit) -> store_handle -> committed_delta
  val read_committed : store_handle -> committed_delta
  (* Both states come from one fully validated journal capture. *)
  val read_committed_at_generation_with_checkpoint : (unit -> unit) ->
    {store : store_handle, generation : IntInf.int} ->
    {latest : committed_delta, prefix : committed_delta}
  val read_committed_at_generation :
    {store : store_handle, generation : IntInf.int} ->
    {latest : committed_delta, prefix : committed_delta}

  val evidence_cursor_with_checkpoint : (unit -> unit) ->
    hhLearnData.evidence_set list -> hhCanonicalStream.cursor

  (* Invocation-local immutable source identities/order/offsets. No models,
     deltas, activation, view, allowed set or cache access are captured. *)
  type prepared_sources
  val prepare_sources_with_checkpoint : (unit -> unit) ->
    hhLearnBase.loaded_source list -> prepared_sources
  val prepare_sources : hhLearnBase.loaded_source list -> prepared_sources
  (* Bounded, success-only component intervals, not semantic identities.
     At most 18 events per call, independent of source/row counts. Nested
     chronological aggregate intervals must not be added to these intervals.
     Observer exceptions and Interrupt propagate unchanged. *)
  type assembly_timing = {phase : string, elapsed_us : IntInf.int}
  (* Exact invocation-local proof bound to immutable prepared sources and
     activation. Each consumer replays its own store and requires epoch,
     generation zero and empty evidence before using the proven canonical. *)
  type initial_canonical
  val prepare_initial_canonical_with_checkpoint : (unit -> unit) ->
    {prepared : prepared_sources, activation : hhLearnData.activation,
     expected : hhLearnData.evidence_set} -> initial_canonical
  val assemble_initial_with_timing : (unit -> unit) ->
    (assembly_timing -> unit) ->
    {cache : cache_handle, initial : initial_canonical, store : store_handle,
     epoch : IntInf.int, view : string,
     allowed : hhLearn.training_allowed list,
     constants : hhLearn.constants} -> result
  val assemble_prepared_with_timing : (unit -> unit) ->
    (assembly_timing -> unit) ->
    {cache : cache_handle, prepared : prepared_sources,
     activation : hhLearnData.activation,
     delta : hhLearnData.evidence_set list,
     expected : hhLearnData.evidence_set, delta_source : string,
     epoch : IntInf.int, generation : IntInf.int, view : string,
     allowed : hhLearn.training_allowed list,
     constants : hhLearn.constants} -> result
  val assemble_prepared_with_checkpoint : (unit -> unit) ->
    {cache : cache_handle, prepared : prepared_sources,
     activation : hhLearnData.activation,
     delta : hhLearnData.evidence_set list,
     expected : hhLearnData.evidence_set, delta_source : string,
     epoch : IntInf.int, generation : IntInf.int, view : string,
     allowed : hhLearn.training_allowed list,
     constants : hhLearn.constants} -> result
  val assemble_prepared :
    {cache : cache_handle, prepared : prepared_sources,
     activation : hhLearnData.activation,
     delta : hhLearnData.evidence_set list,
     expected : hhLearnData.evidence_set, delta_source : string,
     epoch : IntInf.int, generation : IntInf.int, view : string,
     allowed : hhLearn.training_allowed list,
     constants : hhLearn.constants} -> result
  val assemble_loaded_with_checkpoint : (unit -> unit) ->
    {cache : cache_handle, loaded : hhLearnBase.load_result,
     delta_source : string, epoch : IntInf.int, generation : IntInf.int,
     view : string, allowed : hhLearn.training_allowed list,
     constants : hhLearn.constants} -> result
  val assemble_loaded :
    {cache : cache_handle, loaded : hhLearnBase.load_result,
     delta_source : string, epoch : IntInf.int, generation : IntInf.int,
     view : string, allowed : hhLearn.training_allowed list,
     constants : hhLearn.constants} -> result
  val assemble_store :
    {cache : cache_handle, store : store_handle, context : Context.t,
     theories : string list, base_root : string, view : string,
     allowed : hhLearn.training_allowed list,
     constants : hhLearn.constants} -> result
end
