signature hhLearnCache =
sig
  type compatibility_key =
    {canonical_digest : string, canonical_schema : string,
     extractor : string, variant_digest : string,
     hash_algorithm : string, hash_modulus : int,
     kernel_schema : string, raw_schema : string,
     policy : string, constants : string,
     revision : string option, view : string option,
     epoch : IntInf.int option, generation : IntInf.int option}

  (* These are separable, identity-labelled inputs to Task 15 composition.
     A document row is one sparse unit df contribution.  Candidate rows do
     not contain a prior, and observation rows retain complete premises and
     witness-policy inputs rather than a locally projected count. *)
  type document_contribution =
    {document : string, features : int list}
  type candidate_contribution =
    {fact : string, statement : string, aliases : string list,
     ordinal : int, document : string, pure_logic : bool}
  type witness_contribution =
    {identity : string, admitted : bool, eligible : bool,
     definition : bool, intact : bool, original_count : int}
  type observation_contribution =
    {observation : string, document : string, premises : string list,
     witnesses : witness_contribution list}
  type artifact
  type assembled_artifact

  datatype rebuild_reason =
      Missing
    | Rejected of string
  (* Read bytes count returned reader chunks.  Written bytes count only a
     completed validated publication, never an unknown partial write. *)
  type metrics =
    {conversions : int, cache_hits : int, bytes_read : IntInf.int,
     bytes_written : IntInf.int,
     rebuilds : (string * rebuild_reason) list}
  (* Failed publication reports completed conversions and observed reads. *)
  exception CacheFailure of {cause : exn, metrics : metrics}
  type binary_reader =
    {read : int -> Word8Vector.vector, close : unit -> unit}
  type reader_factory = string -> binary_reader

  val cache_schema : int
  val byte_order : string
  val integer_encoding : string
  val hash_algorithm : string
  val empty_metrics : metrics
  val add_metrics : metrics -> metrics -> metrics

  val key_canonical_with_checkpoint : (unit -> unit) ->
    compatibility_key -> string
  val key_canonical : compatibility_key -> string
  val key_digest_with_checkpoint : (unit -> unit) ->
    compatibility_key -> string
  val key_digest : compatibility_key -> string
  val key_mismatch : compatibility_key -> compatibility_key ->
    string option
  val variant_digest_with_checkpoint : (unit -> unit) ->
    hhLearnData.evidence_set list -> string
  val variant_digest : hhLearnData.evidence_set list -> string

  val convert_with_checkpoint : (unit -> unit) ->
    {key : compatibility_key,
     evidence : hhLearnData.evidence_set list} -> artifact * int
  val convert :
    {key : compatibility_key,
     evidence : hhLearnData.evidence_set list} -> artifact * int
  val artifact_key : artifact -> compatibility_key
  val artifact_documents : artifact -> document_contribution list
  val artifact_candidates : artifact -> candidate_contribution list
  val artifact_observations : artifact -> observation_contribution list
  val canonical_candidates : hhLearnData.evidence_set list ->
    candidate_contribution list
  val canonical_observations : hhLearnData.evidence_set list ->
    observation_contribution list
  (* Checks canonical identities and contribution metadata without hashing
     feature strings. *)
  val validate_metadata_against_canonical_with_checkpoint :
    (unit -> unit) -> hhLearnData.evidence_set list -> artifact -> unit
  val validate_metadata_against_canonical :
    hhLearnData.evidence_set list -> artifact -> unit
  val validate_against_canonical :
    hhLearnData.evidence_set list -> artifact -> unit

  val encode_with_checkpoint : (unit -> unit) -> artifact ->
    Word8Vector.vector
  val encode : artifact -> Word8Vector.vector
  val decode_with_checkpoint : (unit -> unit) -> Word8Vector.vector -> artifact
  val decode : Word8Vector.vector -> artifact
  val default_reader : reader_factory
  val read_with : reader_factory -> string -> artifact * IntInf.int
  val read : string -> artifact * IntInf.int
  datatype artifact_probe =
      ArtifactRead of artifact * IntInf.int
    | ArtifactReadFailure of exn * IntInf.int
  val probe_with : reader_factory -> string -> artifact_probe
  val probe_with_checkpoint : (unit -> unit) -> string -> artifact_probe
  val probe : string -> artifact_probe
  val validate_file : string -> unit
  val cache_path_with_checkpoint : (unit -> unit) ->
    {base_path : string, key : compatibility_key} -> string
  val cache_path :
    {base_path : string, key : compatibility_key} -> string
  val ensure_with_checkpoint : (unit -> unit) ->
    {path : string, key : compatibility_key,
     evidence : hhLearnData.evidence_set list,
     reader : reader_factory} -> artifact * metrics
  val ensure :
    {path : string, key : compatibility_key,
     evidence : hhLearnData.evidence_set list,
     reader : reader_factory} -> artifact * metrics

  (* Assembled artifacts contain integer sufficient statistics only.  They
     share this module's framing, fixed-width codec and atomic publisher. *)
  val assembled_schema : int
  val assembled_artifact :
    {key : compatibility_key, counts : hhLearn.integer_model_counts} ->
    assembled_artifact
  val assembled_key : assembled_artifact -> compatibility_key
  val assembled_counts : assembled_artifact -> hhLearn.integer_model_counts
  val encode_assembled_with_checkpoint : (unit -> unit) ->
    assembled_artifact -> Word8Vector.vector
  val encode_assembled : assembled_artifact -> Word8Vector.vector
  val decode_assembled_with_checkpoint : (unit -> unit) ->
    Word8Vector.vector -> assembled_artifact
  val decode_assembled : Word8Vector.vector -> assembled_artifact
  val read_assembled_with : reader_factory -> string ->
    assembled_artifact * IntInf.int
  val read_assembled : string -> assembled_artifact * IntInf.int
  datatype assembled_probe =
      AssembledRead of assembled_artifact * IntInf.int
    | AssembledReadFailure of exn * IntInf.int
  val probe_assembled_with : reader_factory -> string -> assembled_probe
  val probe_assembled_with_checkpoint : (unit -> unit) -> string ->
    assembled_probe
  val probe_assembled : string -> assembled_probe
  val validate_assembled_file : string -> unit
  val assembled_path_with_checkpoint : (unit -> unit) ->
    {cache_root : string, key : compatibility_key} -> string
  val assembled_path :
    {cache_root : string, key : compatibility_key} -> string
  (* Exact complete-file comparison without whole-file decode/materialize. *)
  val validate_assembled_stream_with_checkpoint : (unit -> unit) ->
    {path : string, artifact : assembled_artifact, reader : reader_factory} ->
    unit
  val publish_assembled_with_timing : (unit -> unit) ->
    ({phase : string, elapsed_us : IntInf.int} -> unit) -> string ->
    assembled_artifact -> IntInf.int
  val publish_assembled_with_checkpoint : (unit -> unit) -> string ->
    assembled_artifact -> IntInf.int
  val publish_assembled : string -> assembled_artifact -> IntInf.int
end
