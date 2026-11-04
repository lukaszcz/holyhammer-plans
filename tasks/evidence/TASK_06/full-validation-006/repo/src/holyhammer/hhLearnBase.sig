signature hhLearnBase =
sig
  type artifact
  type manifest_entry =
    {theory : string, revision : string, schema : int, extractor : string,
     content : string, file : string, rows : int}
  datatype theory_status =
      Generated of manifest_entry
    | Resumed of manifest_entry
    | Failed of {theory : string, reason : string}
  type generation =
    {statuses : theory_status list, complete : bool,
     canonical_extractions : int,
     integer_metrics : hhLearnCache.metrics}
  datatype miss_reason = Missing | Malformed of string |
    Unsupported of string | Stale of string | Incompatible of string
  type resolver_binding =
    {name : string, id : hhLearnData.fact_id, theorem : Thm.thm}
  type loaded_source
  type load_result =
    {evidence : hhLearnData.evidence_set, resolver : resolver_binding list,
     sources : loaded_source list, delta : hhLearnData.evidence_set list,
     activation : hhLearnData.activation,
     hits : int, misses : (string * miss_reason) list, reextractions : int}

  val artifact_schema : int
  val capture_theory : Context.t -> string -> artifact
  val artifact_theory : artifact -> string
  val artifact_revision : artifact -> string
  val artifact_extractor : artifact -> string
  val artifact_evidence : artifact -> hhLearnData.evidence_set list
  val artifact_digest_with_checkpoint : (unit -> unit) -> artifact -> string
  val artifact_digest : artifact -> string
  val integer_key_with_checkpoint : (unit -> unit) -> artifact ->
    hhLearnCache.compatibility_key
  val integer_key : artifact -> hhLearnCache.compatibility_key
  val integer_cache_path :
    {base_path : string, artifact : artifact} -> string
  val loaded_source_theory : loaded_source -> string
  val loaded_source_evidence : loaded_source -> hhLearnData.evidence_set list
  val loaded_source_artifact : loaded_source -> artifact
  val loaded_source_integer : loaded_source ->
    {path : string, key : hhLearnCache.compatibility_key} option
  (* Exact source key and optional installation locator share one immutable
     artifact encoding; this performs no derived-cache reads or conversions. *)
  val loaded_source_integer_details_with_checkpoint : (unit -> unit) ->
    loaded_source ->
    {key : hhLearnCache.compatibility_key,
     integer : {path : string, key : hhLearnCache.compatibility_key} option}
  val loaded_source_ordinal_offset : loaded_source -> int
  val encode_artifact_with_checkpoint : (unit -> unit) ->
    artifact -> string
  val encode_artifact : artifact -> string
  val decode_artifact_with_checkpoint : (unit -> unit) ->
    string -> artifact
  val decode_artifact : string -> artifact
  val read_artifact_with_checkpoint : (unit -> unit) -> string -> artifact
  val read_artifact : string -> artifact
  val validate_artifact : string -> unit

  val read_manifest_with_checkpoint : (unit -> unit) -> string ->
    manifest_entry list
  val read_manifest : string -> manifest_entry list
  val generate :
    {context : Context.t, theories : string list, output_root : string} ->
    generation
  val load_with_validation_checkpoint : (unit -> unit) ->
    {context : Context.t, theories : string list,
     validation_theories : string list, base_root : string,
     delta : hhLearnData.evidence_set list} -> load_result
  val load_with_checkpoint : (unit -> unit) ->
    {context : Context.t, theories : string list, base_root : string,
     delta : hhLearnData.evidence_set list} -> load_result
  (* Normal load path with coarse diagnostics; no validation is skipped. *)
  val load_with_progress : (string -> unit) ->
    {context : Context.t, theories : string list, base_root : string,
     delta : hhLearnData.evidence_set list} -> load_result
  (* Bounded immutable artifact validation; loading, fallback extraction and
     ordinal rebasing are serial. Preparation resource choices only. *)
  val load_with_preparation : {workers : int, progress : string -> unit} ->
    {context : Context.t, theories : string list, base_root : string,
     delta : hhLearnData.evidence_set list} -> load_result
  val load :
    {context : Context.t, theories : string list, base_root : string,
     delta : hhLearnData.evidence_set list} -> load_result
end
