signature hhLearnData =
sig
  type theory_revision
  type revision_scope
  type fact_id
  type prepared_saved_fact_owner
  type goal_id
  type subject_id
  type feature_variant
  type document_id
  type dependency_evidence
  type source_witness
  type fact_record
  type document_record
  type source_proof
  type observation_id
  type proof_observation
  type compatibility
  type activation
  type merged_evidence
  type evidence_set

  datatype digest_algorithm = SHA1_V1
  datatype subject_kind = SavedSubject | LocalSubject
  datatype db_class = AxiomClass | DefinitionClass | TheoremClass
  datatype provenance = HumanProof | HammerSuccess
  datatype dependency_source = KernelDependencies | SuppliedPremises
  type revision_descriptor =
    {name : string, hash : string, parents : string list}

  (* Exact canonical byte ordering with at most 1024-character native work
     between cancellation checkpoints; no hash equality substitution. *)
  val compare_canonical_strings_with_checkpoint : (unit -> unit) ->
    string * string -> order
  val structural_goal_digest_schema : string
  val canonical_string_equal_with_checkpoint : (unit -> unit) ->
    string * string -> bool
  val structural_goal_text_with_checkpoint : (unit -> unit) ->
    Abbrev.goal -> string
  val structural_goal_text : Abbrev.goal -> string
  val structural_goal_sha1_with_checkpoint : (unit -> unit) ->
    Abbrev.goal -> string
  val structural_goal_sha1 : Abbrev.goal -> string
  val goal_inventory_sha1_with_checkpoint : (unit -> unit) ->
    (string * Abbrev.goal) list -> string
  val goal_inventory_sha1 : (string * Abbrev.goal) list -> string

  (* The supplied context must contain a sealed graph revision for [name].
     Missing/open revisions fail; an empty hash is accepted only for [min]. *)
  val theory_revision_with_checkpoint : (unit -> unit) ->
    {owner : string, closure : revision_descriptor list} -> theory_revision
  val theory_revision :
    {owner : string, closure : revision_descriptor list} -> theory_revision
  val theory_revision_in_with_checkpoint : (unit -> unit) -> Context.t ->
    string -> theory_revision
  val theory_revision_in : Context.t -> string -> theory_revision
  val theory_revision_descriptors :
    theory_revision -> revision_descriptor list
  val theory_revision_name : theory_revision -> string
  val theory_revision_hash : theory_revision -> string
  val theory_revision_canonical : theory_revision -> string
  val theory_revision_index : theory_revision -> string
  val theory_revision_compare_with_checkpoint : (unit -> unit) ->
    theory_revision * theory_revision -> order
  val theory_revision_compare : theory_revision * theory_revision -> order
  val theory_revision_equal_with_checkpoint : (unit -> unit) ->
    theory_revision * theory_revision -> bool
  val theory_revision_equal : theory_revision * theory_revision -> bool

  val empty_revision_scope : revision_scope
  val revision_scope_of_revisions_with_checkpoint : (unit -> unit) ->
    theory_revision list -> revision_scope
  val revision_scope_of_revisions : theory_revision list -> revision_scope
  val revision_scope_of_goal_with_checkpoint : (unit -> unit) -> Context.t ->
    Abbrev.goal -> revision_scope
  val revision_scope_of_goal : Context.t -> Abbrev.goal -> revision_scope
  val revision_scope_entries_with_checkpoint : (unit -> unit) ->
    revision_scope -> (string * string) list
  val revision_scope_entries : revision_scope -> (string * string) list
  val revision_scope_canonical : revision_scope -> string
  val revision_scope_index : revision_scope -> string
  val revision_scope_compare_with_checkpoint : (unit -> unit) ->
    revision_scope * revision_scope -> order
  val revision_scope_compare : revision_scope * revision_scope -> order
  val revision_scope_equal_with_checkpoint : (unit -> unit) ->
    revision_scope * revision_scope -> bool
  val revision_scope_equal : revision_scope * revision_scope -> bool

  (* Preparation retains only immutable context/revision/scope, never its
     checkpoint. Each construction uses the caller's separate checkpoint. *)
  val prepare_saved_fact_owner_in_with_checkpoint : (unit -> unit) ->
    Context.t -> string -> prepared_saved_fact_owner
  val prepare_saved_fact_owner_in : Context.t -> string ->
    prepared_saved_fact_owner
  val saved_fact_id_from_prepared_with_checkpoint : (unit -> unit) ->
    prepared_saved_fact_owner ->
    {name : string, statement : Abbrev.goal} -> fact_id
  val saved_fact_id_from_prepared : prepared_saved_fact_owner ->
    {name : string, statement : Abbrev.goal} -> fact_id

  (* These constructors read only the supplied immutable logical context. *)
  val saved_fact_id_in_with_checkpoint : (unit -> unit) -> Context.t ->
    {owner : string, name : string, statement : Abbrev.goal} -> fact_id
  val saved_fact_id_in : Context.t ->
    {owner : string, name : string, statement : Abbrev.goal} -> fact_id
  val local_fact_id_in_with_checkpoint : (unit -> unit) -> Context.t ->
    Abbrev.goal -> fact_id
  val local_fact_id_in : Context.t -> Abbrev.goal -> fact_id
  val fact_id_kind : fact_id -> subject_kind
  val fact_id_name : fact_id -> string option
  val fact_id_statement : fact_id -> string
  val fact_id_scope : fact_id -> revision_scope
  val fact_id_canonical : fact_id -> string
  val fact_id_index : fact_id -> string
  val fact_id_compare_with_checkpoint : (unit -> unit) ->
    fact_id * fact_id -> order
  val fact_id_compare : fact_id * fact_id -> order
  val fact_id_equal_with_checkpoint : (unit -> unit) ->
    fact_id * fact_id -> bool
  val fact_id_equal : fact_id * fact_id -> bool
  val fact_id_consistent_with_checkpoint : (unit -> unit) ->
    fact_id * fact_id -> bool
  val fact_id_consistent : fact_id * fact_id -> bool

  val goal_id_in_with_checkpoint : (unit -> unit) -> Context.t ->
    Abbrev.goal -> goal_id
  val goal_id_in : Context.t -> Abbrev.goal -> goal_id
  val goal_id_statement : goal_id -> string
  val goal_id_scope : goal_id -> revision_scope
  val goal_id_canonical : goal_id -> string
  val goal_id_index : goal_id -> string
  val goal_id_compare_with_checkpoint : (unit -> unit) ->
    goal_id * goal_id -> order
  val goal_id_compare : goal_id * goal_id -> order
  val goal_id_equal_with_checkpoint : (unit -> unit) ->
    goal_id * goal_id -> bool
  val goal_id_equal : goal_id * goal_id -> bool

  val fact_subject : fact_id -> subject_id
  val goal_subject : goal_id -> subject_id
  val subject_kind : subject_id -> subject_kind
  val subject_fact_id : subject_id -> fact_id option
  val subject_scope : subject_id -> revision_scope
  val subject_canonical_with_checkpoint : (unit -> unit) -> subject_id ->
    string
  val subject_canonical : subject_id -> string
  val subject_compare_with_checkpoint : (unit -> unit) ->
    subject_id * subject_id -> order
  val subject_compare : subject_id * subject_id -> order
  val subject_equal_with_checkpoint : (unit -> unit) ->
    subject_id * subject_id -> bool
  val subject_equal : subject_id * subject_id -> bool
  val subject_consistent_with_checkpoint : (unit -> unit) ->
    subject_id * subject_id -> bool

  val feature_variant_with_checkpoint : (unit -> unit) ->
    {subject : subject_id, extractor : string, mode : bool,
     input : string, witness : (string * bool) list} -> feature_variant
  val feature_variant :
    {subject : subject_id, extractor : string, mode : bool,
     input : string, witness : (string * bool) list} -> feature_variant
  val feature_variant_of_captured_with_checkpoint : (unit -> unit) ->
    subject_id -> mlFeature.captured -> feature_variant
  val feature_variant_of_captured :
    subject_id -> mlFeature.captured -> feature_variant
  val feature_variant_subject : feature_variant -> subject_id
  val feature_variant_extractor : feature_variant -> string
  val feature_variant_mode : feature_variant -> bool
  val feature_variant_input : feature_variant -> string
  val feature_variant_witness : feature_variant -> (string * bool) list
  val feature_variant_canonical : feature_variant -> string
  val feature_variant_index : feature_variant -> string
  val feature_variant_compare_with_checkpoint : (unit -> unit) ->
    feature_variant * feature_variant -> order
  val feature_variant_compare : feature_variant * feature_variant -> order
  val feature_variant_equal : feature_variant * feature_variant -> bool

  val document_id_with_checkpoint : (unit -> unit) ->
    {variant : feature_variant, features : string list} -> document_id
  val document_id :
    {variant : feature_variant, features : string list} -> document_id
  val document_of_captured_with_checkpoint : (unit -> unit) ->
    subject_id -> mlFeature.captured -> document_id
  val document_of_captured :
    subject_id -> mlFeature.captured -> document_id
  val document_variant : document_id -> feature_variant
  val document_features : document_id -> string list
  val document_scope : document_id -> revision_scope
  val document_canonical : document_id -> string
  val document_index : document_id -> string
  val document_compare_with_checkpoint : (unit -> unit) ->
    document_id * document_id -> order
  val document_compare : document_id * document_id -> order
  val document_equal : document_id * document_id -> bool

  val dependency_evidence_with_checkpoint : (unit -> unit) ->
    {source : dependency_source, raw_ids : (string * int) list,
     original_count : int, intact : bool,
     resolved : fact_id list, unresolved : (string * int) list} ->
    dependency_evidence
  val dependency_evidence :
    {source : dependency_source, raw_ids : (string * int) list,
     original_count : int, intact : bool,
     resolved : fact_id list, unresolved : (string * int) list} ->
    dependency_evidence
  val dependency_source : dependency_evidence -> dependency_source
  val dependency_raw_ids : dependency_evidence -> (string * int) list
  val dependency_original_count : dependency_evidence -> int
  val dependency_intact : dependency_evidence -> bool
  val dependency_resolved : dependency_evidence -> fact_id list
  val dependency_unresolved : dependency_evidence -> (string * int) list

  (* [source] is the stable identity of one captured proof source.  Admission
     and eligibility are retained independently, so a policy change can be
     materialized without inventing another statistical observation. *)
  val source_witness_with_checkpoint : (unit -> unit) ->
    {source : string, evidence : dependency_evidence,
     db_class : db_class, definition : bool, pure_logic : bool,
     admitted : bool, eligible : bool, provenance : provenance,
     audit : string list} -> source_witness
  val source_witness :
    {source : string, evidence : dependency_evidence,
     db_class : db_class, definition : bool, pure_logic : bool,
     admitted : bool, eligible : bool, provenance : provenance,
     audit : string list} -> source_witness
  val source_witness_source : source_witness -> string
  val source_witness_evidence : source_witness -> dependency_evidence
  val source_witness_db_class : source_witness -> db_class
  val source_witness_definition : source_witness -> bool
  val source_witness_pure_logic : source_witness -> bool
  val source_witness_admitted : source_witness -> bool
  val source_witness_eligible : source_witness -> bool
  val source_witness_provenance : source_witness -> provenance
  val source_witness_audit : source_witness -> string list
  val source_witness_canonical : source_witness -> string
  val source_witness_compare : source_witness * source_witness -> order

  val fact_record_with_checkpoint : (unit -> unit) ->
    {id : fact_id, aliases : string list, variant : feature_variant,
     db_class : db_class, definition : bool, pure_logic : bool,
     inventory_ordinal : int,
     human_dependency_order : (string * int) list} -> fact_record
  val fact_record :
    {id : fact_id, aliases : string list, variant : feature_variant,
     db_class : db_class, definition : bool, pure_logic : bool,
     inventory_ordinal : int,
     human_dependency_order : (string * int) list} -> fact_record
  val fact_record_id : fact_record -> fact_id
  val fact_record_aliases : fact_record -> string list
  val fact_record_variant : fact_record -> feature_variant
  val fact_record_db_class : fact_record -> db_class
  val fact_record_definition : fact_record -> bool
  val fact_record_pure_logic : fact_record -> bool
  val fact_record_inventory_ordinal : fact_record -> int
  (* Consumers recover captured first-seen order by sorting on the ordinal,
     with exact identity as a deterministic tie breaker. Per-theory base
     assembly must rebase ordinals into the captured theory order. *)
  val fact_record_compare_with_checkpoint : (unit -> unit) ->
    fact_record * fact_record -> order
  val fact_record_inventory_compare_with_checkpoint : (unit -> unit) ->
    fact_record * fact_record -> order
  val fact_record_inventory_compare : fact_record * fact_record -> order
  val fact_record_human_dependency_order :
    fact_record -> (string * int) list

  val document_record : document_id -> document_record
  val document_record_id : document_record -> document_id

  val source_proof_with_checkpoint : (unit -> unit) ->
    {owner : fact_id, document : document_id,
     witness : source_witness} -> source_proof
  val source_proof :
    {owner : fact_id, document : document_id,
     witness : source_witness} -> source_proof
  val source_proof_owner : source_proof -> fact_id
  val source_proof_document : source_proof -> document_id
  val source_proof_witnesses : source_proof -> source_witness list
  val source_proof_complete_with_checkpoint : (unit -> unit) ->
    source_proof -> bool
  val source_proof_complete : source_proof -> bool
  val source_proof_projection_with_checkpoint : (unit -> unit) ->
    source_proof -> proof_observation option
  val source_proof_projection : source_proof -> proof_observation option
  val source_proof_compare_with_checkpoint : (unit -> unit) ->
    source_proof * source_proof -> order
  val source_proof_compare : source_proof * source_proof -> order
  (* Equal source identities replace their projection atomically.  A complete
     proof cannot be replaced by an incomplete or contradictory proof. *)
  val replace_source_proof_with_checkpoint : (unit -> unit) ->
    source_proof -> source_proof -> source_proof
  val replace_source_proof : source_proof -> source_proof -> source_proof

  val proof_observation_with_checkpoint : (unit -> unit) ->
    {document : document_id, premises : fact_id list,
     witnesses : source_witness list} -> proof_observation
  val proof_observation :
    {document : document_id, premises : fact_id list,
     witnesses : source_witness list} -> proof_observation
  val observation_id : proof_observation -> observation_id
  val observation_id_canonical : observation_id -> string
  val observation_id_index : observation_id -> string
  val observation_document : proof_observation -> document_id
  val observation_premises : proof_observation -> fact_id list
  val observation_witnesses : proof_observation -> source_witness list
  val observation_provenance : proof_observation -> provenance list
  val observation_compare_with_checkpoint : (unit -> unit) ->
    proof_observation * proof_observation -> order
  val observation_compare : proof_observation * proof_observation -> order
  val merge_observation_with_checkpoint : (unit -> unit) ->
    proof_observation -> proof_observation -> proof_observation
  val merge_observation : proof_observation -> proof_observation ->
    proof_observation

  val compatibility_with_checkpoint : (unit -> unit) ->
    {scope : revision_scope, extractor : string, mode : bool,
     witness : (string * bool) list} -> compatibility
  val compatibility :
    {scope : revision_scope, extractor : string, mode : bool,
     witness : (string * bool) list} ->
    compatibility
  val compatibility_scope : compatibility -> revision_scope
  val compatibility_extractor : compatibility -> string
  val compatibility_mode : compatibility -> bool
  val compatibility_witness : compatibility -> (string * bool) list
  val activation_with_checkpoint : (unit -> unit) ->
    {scope : revision_scope, extractor : string, mode : bool,
     witness : (string * bool) list} -> activation
  val activation :
    {scope : revision_scope, extractor : string, mode : bool,
     witness : (string * bool) list} -> activation
  val compatibility_applies_with_checkpoint : (unit -> unit) ->
    activation -> compatibility -> bool
  val compatibility_applies : activation -> compatibility -> bool

  val evidence_set_with_checkpoint : (unit -> unit) ->
    {compatibility : compatibility, facts : fact_record list,
     documents : document_record list, source_proofs : source_proof list,
     observations : proof_observation list} -> evidence_set
  val evidence_set :
    {compatibility : compatibility, facts : fact_record list,
     documents : document_record list, source_proofs : source_proof list,
     observations : proof_observation list} -> evidence_set
  val evidence_compatibility : evidence_set -> compatibility
  val evidence_facts : evidence_set -> fact_record list
  val evidence_documents : evidence_set -> document_record list
  val evidence_source_proofs : evidence_set -> source_proof list
  val evidence_observations : evidence_set -> proof_observation list
  (* Pure exact merge.  Compatible delta records shadow matching base facts;
     incompatible history remains, and equal observations union witnesses. *)
  val merge_evidence_with_checkpoint : (unit -> unit) -> activation ->
    {base : evidence_set list, delta : evidence_set list} -> merged_evidence
  val merge_evidence : activation ->
    {base : evidence_set list, delta : evidence_set list} -> merged_evidence
  val merged_active : merged_evidence -> evidence_set
  val merged_history : merged_evidence -> evidence_set list
  (* Exact durable union without activation filtering.  Equal compatibility
     buckets merge records; incompatible historical buckets remain. *)
  val merge_retained_with_checkpoint : (unit -> unit) ->
    evidence_set list -> evidence_set -> evidence_set list
  val merge_retained : evidence_set list -> evidence_set -> evidence_set list

  val codec_version : int
  val encode_evidence_with_checkpoint : (unit -> unit) ->
    evidence_set -> string
  val encode_evidence : evidence_set -> string
  (* Repeatable lazy canonical encoding, with bounded chunks and no complete
     JSON AST/string retained. Exact bytes match encode_evidence. *)
  val evidence_cursor_with_checkpoint : (unit -> unit) ->
    evidence_set -> JSONPrinter.cursor
  val evidence_encoded_size_with_checkpoint : (unit -> unit) ->
    evidence_set -> IntInf.int

  (* One serial operation-local decoder reuses equal validated components
     across rows. Whole-row canonical byte verification remains mandatory. *)
  val prepare_evidence_decoder_with_checkpoint : (unit -> unit) ->
    string -> evidence_set
  val decode_evidence_with_checkpoint : (unit -> unit) ->
    string -> evidence_set
  val decode_evidence : string -> evidence_set

  (* Private journal-snapshot codec.  Compatibility buckets are retained
     once, while canonical document definitions are shared by reference. *)
  val retained_snapshot_codec_version : int
  val encode_retained_snapshot_with_checkpoint : (unit -> unit) ->
    evidence_set list -> string
  val encode_retained_snapshot : evidence_set list -> string
  val decode_retained_snapshot_with_checkpoint : (unit -> unit) ->
    string -> evidence_set list
  val decode_retained_snapshot : string -> evidence_set list

  (* All identity indexes above use SHA1_V1.  Digest matches only select an
     index bucket; exact canonical equality is required inside that bucket. *)
  val indexed_exact_match :
    {digest : string, canonical : string} *
    {digest : string, canonical : string} -> bool
  val valid_index :
    digest_algorithm -> {digest : string, canonical : string} -> bool
end
