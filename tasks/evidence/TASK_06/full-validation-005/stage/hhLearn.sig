signature hhLearn =
sig
  type constants =
    {init_val : real,
     pos_weight : real,
     def_val : real,
     tau : real,
     def_prior_weight : int,
     max_dependencies : int,
     log_base : real,
     unit_weight : real,
     steep_base : real,
     smooth_base : real,
     smooth_exponent : real,
     smooth_rank_factor : real,
     smooth_offset : real,
     scaled_avg_factor : real,
     nb_mesh_weight : real,
     knn_mesh_weight : real,
     chained_weight : real,
     proximity_weight : real,
     learner_weight : real,
     final_mepo_weight : real,
     final_mash_weight : real,
     max_proximity_facts : int,
     over_request_numerator : int,
     over_request_denominator : int,
     max_suggestions_factor : int,
     max_suggestions_extra : int}

  val default_constants : constants
  val training_policy_schema : string
  val constants_identity : constants -> string

  type idf_table
  val create_idf_table :
    (mlThmData.thmid * mlFeature.fea) list -> idf_table
  val idf_nfacts : idf_table -> int
  val document_frequency : idf_table -> int -> int option
  val idf_of : idf_table -> int -> real option
  val idf_entries : idf_table -> (int * real) list

  type dep_table
  (* Explicit dependency lists are assumed complete. *)
  val dep_table_of : (mlThmData.thmid * mlThmData.thmid list) list ->
    dep_table
  val build_dep_table :
    (mlThmData.thmid -> mlThmData.thmid list) ->
    (mlThmData.thmid * mlFeature.fea) list -> dep_table
  val create_dep_table : mlThmData.thmdata -> dep_table
  (* Ranking sees fetchable names; the table also retains proof completeness
     and the original dependency count for NB training. *)
  val dependencies_of : dep_table -> mlThmData.thmid ->
    mlThmData.thmid list option
  val dependency_entries : dep_table ->
    (mlThmData.thmid * mlThmData.thmid list) list

  val pure_logic_concl_with_checkpoint : (unit -> unit) -> Term.term -> bool
  val pure_logic_concl : Term.term -> bool

  type fact_info =
    {thmid : mlThmData.thmid,
     features : mlFeature.fea,
     def : bool,
     concl : Term.term option}

  type nb_model
  type model_identity =
    {generation : int, source : string, schema : string, policy : string}
  type model_metadata =
    {source : string, schema : string, policy : string}
  type integer_document = {document : string, features : int list}
  type integer_candidate_counts =
    {fact : string, name : string, total : int,
     frequencies : (int * int) list}
  type integer_observation_state =
    {observation : string, active : bool, effective : string list,
     features : int list}
  type integer_model_counts =
    {documents : integer_document list,
     references : (string * int) list,
     candidates : integer_candidate_counts list,
     observations : integer_observation_state list}
  type training_views
  type training_candidate =
    {fact : hhLearnData.fact_record, name : mlThmData.thmid}
  type training_allowed =
    {id : hhLearnData.fact_id, name : mlThmData.thmid}
  type score_parts =
    {prior : real,
     positive : real,
     absent : real,
     negative : real,
     total : real}

  datatype model_change =
      AddCandidate of training_candidate
    | RemoveCandidate of hhLearnData.fact_id
    | AddDocument of hhLearnData.document_record
    | RemoveDocument of hhLearnData.document_id
    | AddSourceProof of hhLearnData.source_proof
    | RemoveSourceProof of hhLearnData.source_proof
    | AddObservation of hhLearnData.proof_observation
    | RemoveObservation of hhLearnData.observation_id
    | SetAllowed of training_allowed list
  type model_delta
  (* Changes form one atomic final-state transition.  Observation changes
     address direct O; source-derived O changes only through source changes.
     Adding an equal source merges witnesses by hhLearnData's union contract;
     explicit remove-plus-add performs a source replacement or retraction. *)
  val model_delta : model_metadata -> model_change list -> model_delta
  val apply_delta : model_delta -> nb_model -> nb_model
  val validate_model_with_checkpoint :
    (unit -> unit) -> nb_model -> unit
  val validate_model : nb_model -> unit
  val nb_model_identity : nb_model -> model_identity option

  val train_nb :
    constants -> idf_table -> dep_table -> fact_info list -> nb_model
  val train_nb_from_thmdata :
    constants -> idf_table -> dep_table -> hhStature.statures ->
    mlThmData.thmdata -> nb_model
  (* The durable learner keeps exact identities until this materialization
     boundary.  [allowed] is the current visible pool and may contain facts
     which have no learned candidate row yet. *)
  val training_views :
    {candidates : training_candidate list,
     documents : hhLearnData.document_record list,
     source_proofs : hhLearnData.source_proof list,
     observations : hhLearnData.proof_observation list,
     allowed : training_allowed list} -> training_views
  val training_views_with_checkpoint : (unit -> unit) ->
    {candidates : training_candidate list,
     documents : hhLearnData.document_record list,
     source_proofs : hhLearnData.source_proof list,
     observations : hhLearnData.proof_observation list,
     allowed : training_allowed list} -> training_views
  val training_views_of_evidence_with_checkpoint : (unit -> unit) ->
    {evidence : hhLearnData.evidence_set,
     allowed : training_allowed list} -> training_views
  val training_views_of_evidence :
    {evidence : hhLearnData.evidence_set,
     allowed : training_allowed list} -> training_views
  val training_candidate_count : training_views -> int
  val training_document_count : training_views -> int
  val training_observation_count : training_views -> int
  val training_source_proof_count : training_views -> int
  val training_source_witness_count : training_views -> int
  val training_counts_with_checkpoint : (unit -> unit) -> training_views ->
    {candidates : int, documents : int, observations : int,
     source_proofs : int, witnesses : int}
  (* Candidate-only inputs for the unchanged kNN path; anonymous documents
     and additional observations never enter these rows. *)
  val training_candidate_thmdata : training_views -> mlThmData.thmdata
  val training_human_dependency_order : training_views ->
    (mlThmData.thmid * (string * int) list) list
  val train_nb_from_views : constants -> training_views -> nb_model
  (* Integer documents are identity-labelled, sorted sparse contributions.
     This is the cache composition boundary: it performs no string hashing. *)
  val train_nb_from_integer_views_with_checkpoint :
    (unit -> unit) -> constants -> model_metadata -> training_views ->
    integer_document list -> nb_model
  val train_nb_from_integer_views :
    constants -> model_metadata -> training_views ->
    integer_document list -> nb_model
  val nb_integer_model_counts_with_checkpoint :
    (unit -> unit) -> nb_model -> integer_model_counts
  val nb_integer_model_counts : nb_model -> integer_model_counts
  (* Restored sufficient statistics retain the exact canonical view.  Real
     IDF weights are always reconstructed and the result is validated. *)
  val restore_nb_from_integer_counts_with_checkpoint :
    (unit -> unit) -> constants -> model_metadata -> training_views ->
    integer_model_counts -> nb_model
  val restore_nb_from_integer_counts :
    constants -> model_metadata -> training_views ->
    integer_model_counts -> nb_model
  (* The convenience rebuild is an independent oracle and has no publication
     identity.  Incremental seeds use caller-owned exact source/schema/policy
     metadata; apply_delta increments their immutable generation. *)
  val train_nb_from_identified_views :
    constants -> model_metadata -> training_views -> nb_model
  val nb_allowed_thmids : nb_model -> mlThmData.thmid list
  val nb_training_views : nb_model -> training_views option
  val nb_document_count : nb_model -> int
  val nb_document_frequency : nb_model -> int -> int option
  val nb_idf : nb_model -> int -> real option
  val nb_rank_allowed :
    nb_model -> {goal_features : (int * real) list, n : int} ->
    mlThmData.thmid list
  val nb_thmids : nb_model -> mlThmData.thmid list
  val nb_tfreq : nb_model -> mlThmData.thmid -> int option
  val nb_sfreq : nb_model -> mlThmData.thmid -> int -> int option
  val nb_knows_feature : nb_model -> int -> bool

  (* Goal-feature weights multiply the positive and absent-feature terms.
     Features unknown to the model are discarded before scoring. *)
  val nb_score_parts :
    nb_model -> (int * real) list -> mlThmData.thmid ->
    score_parts option
  val nb_scores :
    nb_model -> {pool : mlThmData.thmid list,
                 goal_features : (int * real) list} ->
    (mlThmData.thmid * real) list
  val nb_rank :
    nb_model -> {pool : mlThmData.thmid list,
                 goal_features : (int * real) list,
                 n : int} -> mlThmData.thmid list

  type scored_facts = (mlThmData.thmid * real) list
  type mesh_channel = real * (scored_facts * mlThmData.thmid list)

  val steep_weight : int -> real
  val smooth_weight : int -> real
  val weight_facts_steeply : mlThmData.thmid list -> scored_facts
  val weight_facts_smoothly : mlThmData.thmid list -> scored_facts

  (* Each channel is (global weight, (ranked facts, unknown facts)). *)
  val mesh_facts_by :
    (mlThmData.thmid * mlThmData.thmid -> bool) -> int ->
    mesh_channel list -> mlThmData.thmid list
  val mesh_facts : int -> mesh_channel list -> mlThmData.thmid list
  val merge_mash_channels :
    {max_facts : int, suggestions : mlThmData.thmid list,
     facts : mlThmData.thmid list, chained : mlThmData.thmid list,
     unknown : mlThmData.thmid list} ->
    mlThmData.thmid list * mlThmData.thmid list

  val over_request : int -> int
  val exclude_and_take : (mlThmData.thmid -> bool) -> int ->
    mlThmData.thmid list -> mlThmData.thmid list

  type context
  type mash_result =
    {ranking : mlThmData.thmid list,
     unknown : mlThmData.thmid list,
     learner : mlThmData.thmid list,
     max_suggestions : int}
  val clean_context_cache : unit -> unit
  val target_thmdata_cache_size : unit -> int
  val target_thmdata_cache_builds : unit -> int
  val structural_goal_digest_schema : string
  val structural_goal_sha1 : Abbrev.goal -> string
  type context_metadata =
    {model_generation : IntInf.int,
     source_view : string,
     feature_schema : string,
     policy : string,
     selection : string}
  val default_context_metadata : context_metadata
  val context_metadata : context -> context_metadata
  val mepo_context_builds : unit -> int
  (* The explicit constructor supports a lagging persistent model and is also
     useful for checking partial-model behavior hermetically. *)
  val make_context :
    {thmdata : mlThmData.thmdata,
     model_thmdata : mlThmData.thmdata,
     dependencies : dep_table} -> context
  val make_context_with_metadata :
    {current_theory : string,
     thmdata : mlThmData.thmdata,
     model_thmdata : mlThmData.thmdata,
     dependencies : dep_table,
     statures : hhStature.statures,
     captured_facts : hhMePo.captured_fact list,
     mepo_facts : hhMePo.captured_fact list,
     metadata : context_metadata} -> context
  val make_context_from_captured :
    {current_theory : string,
     thmdata : mlThmData.thmdata,
     model_thmdata : mlThmData.thmdata,
     dependencies : dep_table,
     statures : hhStature.statures,
     captured_facts : hhMePo.captured_fact list,
     mepo_facts : hhMePo.captured_fact list,
     metadata : context_metadata} -> context
  (* Build a captured selector around an already materialized persistent
     model.  The candidate and MePo inputs remain captured foreground data;
     callers can therefore retain an immutable model without re-extracting
     theorem features. *)
  val make_context_from_captured_model :
    {current_theory : string,
     thmdata : mlThmData.thmdata,
     model : nb_model,
     dependencies : dep_table,
     statures : hhStature.statures,
     captured_facts : hhMePo.captured_fact list,
     mepo_facts : hhMePo.captured_fact list,
     metadata : context_metadata} -> context
  val create_context_from_captured :
    {current_theory : string,
     thmdata : mlThmData.thmdata,
     model_thmdata : mlThmData.thmdata,
     dependencies : dep_table,
     statures : hhStature.statures,
     captured_facts : hhMePo.captured_fact list,
     mepo_facts : hhMePo.captured_fact list,
     metadata : context_metadata} -> context
  val create_context_for : string -> mlThmData.thmdata -> context
  val create_context_for_with_metadata :
    string -> mlThmData.thmdata -> context_metadata -> context
  val create_thmdata_for : string -> mlThmData.thmdata
  val create_context : mlThmData.thmdata -> context
  val context_thmids : context -> mlThmData.thmid list
  val mash_details : context ->
    {pool : mlThmData.thmid list option, goal : Abbrev.goal,
     max_facts : int} -> mash_result
  val rank : context ->
    {filter : string, pool : mlThmData.thmid list option,
     goal : Abbrev.goal, n : int} -> mlThmData.thmid list
  (* Ranking over an explicit projected training view.  Goal features are
     supplied by the same captured environment that certified the view. *)
  type training_ranker
  val training_ranker :
    {current_theory : string, views : training_views} -> training_ranker
  type training_binding =
    {name : mlThmData.thmid, theorem : Thm.thm}
  (* Immutable theorem identities checked once in their captured context.
     A projected ranker still checks every candidate against this inventory
     and constructs its complete model and dependency state for that view. *)
  type captured_training_bindings
  val capture_training_bindings :
    {context : Context.t,
     bindings :
       {name : mlThmData.thmid, id : hhLearnData.fact_id,
        theorem : Thm.thm} list} -> captured_training_bindings
  val training_ranker_from_captured_bindings :
    {current_theory : string, views : training_views,
     bindings : captured_training_bindings} -> training_ranker
  val training_ranker_captured :
    {context : Context.t, current_theory : string, views : training_views,
     bindings : training_binding list} -> training_ranker
  val rank_training : training_ranker ->
    {goal : Abbrev.goal, goal_features : mlFeature.fea,
     filter : string, n : int} -> mlThmData.thmid list
  val rank_training_views :
    {current_theory : string, views : training_views, goal : Abbrev.goal,
     goal_features : mlFeature.fea, filter : string, n : int} ->
    mlThmData.thmid list
end
