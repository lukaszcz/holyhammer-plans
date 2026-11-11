fun test_hhEval_training_views () =
  let
    val context = Context.snapshot ()
    fun goal name = ([], boolSyntax.mk_eq
      (Term.mk_var (name, Type.bool), Term.mk_var (name, Type.bool)))
    fun fact name = hhLearnData.saved_fact_id_in context
      {owner = "bool", name = name, statement = goal name}
    val prior = fact "hh_eval_prior"
    val target = fact "hh_eval_target"
    val future = fact "hh_eval_future"
    val scope = hhLearnData.fact_id_scope prior
    val extractor = #extractor
      (mlFeature.feature_variant_input true (goal "extractor"))
    fun variant id input extractor' = hhLearnData.feature_variant
      {subject = hhLearnData.fact_subject id, extractor = extractor',
       mode = true, input = input, witness = []}
    fun document id input feature = hhLearnData.document_id
      {variant = variant id input extractor, features = [feature]}
    val prior_document = document prior "prior-input" "prior-only"
    val target_document = document target "target-input" "target-only"
    val future_document = document future "future-input" "future-only"
    val ambient_goal = hhLearnData.goal_id_in context (goal "hh_eval_ambient")
    val ambient_variant = hhLearnData.feature_variant
      {subject = hhLearnData.goal_subject ambient_goal,
       extractor = extractor, mode = true, input = "ambient-input",
       witness = []}
    val ambient_document = hhLearnData.document_id
      {variant = ambient_variant, features = ["ambient-only"]}
    val inactive_document = hhLearnData.document_id
      {variant = variant prior "inactive-input" (extractor ^ "-inactive"),
       features = ["inactive-only"]}
    fun record id document ordinal = hhLearnData.fact_record
      {id = id, aliases = [], variant = hhLearnData.document_variant document,
       db_class = hhLearnData.TheoremClass, definition = false,
       pure_logic = false, inventory_ordinal = ordinal,
       human_dependency_order = []}
    val prior_record = record prior prior_document 0
    val target_record = record target target_document 1
    val future_record = record future future_document 2
    val inactive_record = record prior inactive_document 3
    fun witness name premises = hhLearnData.source_witness
      {source = name,
       evidence = hhLearnData.dependency_evidence
         {source = hhLearnData.SuppliedPremises, raw_ids = [],
          original_count = length premises, intact = true,
          resolved = premises, unresolved = []},
       db_class = hhLearnData.TheoremClass, definition = false,
       pure_logic = false, admitted = true, eligible = true,
       provenance = hhLearnData.HumanProof, audit = [name]}
    fun observation name document premises = hhLearnData.proof_observation
      {document = document, premises = premises,
       witnesses = [witness name premises]}
    val prior_observation = observation "prior-proof" prior_document []
    val target_observation = observation "target-proof" target_document
      [prior]
    val future_observation = observation "future-proof" future_document
      [prior]
    val ambient_observation = observation "ambient-proof"
      ambient_document []
    (* Its owner and document remain visible at the cutoff.  Only the
       explicit target/future O guard can withhold this source proof. *)
    val withheld_target_source = hhLearnData.source_proof
      {owner = prior, document = prior_document,
       witness = witness "withheld-target-source" [prior]}
    val withheld_target_observation = valOf
      (hhLearnData.source_proof_projection withheld_target_source)
    val compatibility = hhLearnData.compatibility
      {scope = scope, extractor = extractor, mode = true, witness = []}
    val active_evidence = hhLearnData.evidence_set
      {compatibility = compatibility,
       facts = [prior_record, target_record, future_record],
       documents = map hhLearnData.document_record
         [prior_document, target_document, future_document,
          ambient_document],
       source_proofs = [withheld_target_source], observations =
         [prior_observation, target_observation, future_observation,
          ambient_observation]}
    val inactive_evidence = hhLearnData.evidence_set
      {compatibility = hhLearnData.compatibility
         {scope = scope, extractor = extractor ^ "-inactive", mode = true,
          witness = []},
       facts = [inactive_record],
       documents = [hhLearnData.document_record inactive_document],
       source_proofs = [], observations = []}
    val candidates : hhLearn.training_candidate list =
      [{fact = prior_record, name = "boolTheory.hh_eval_prior"},
       {fact = target_record, name = "boolTheory.hh_eval_target"},
       {fact = future_record, name = "boolTheory.hh_eval_future"},
       {fact = inactive_record, name = "boolTheory.hh_eval_prior"}]
    val allowed : hhLearn.training_allowed list =
      [{id = prior, name = "boolTheory.hh_eval_prior"},
       {id = target, name = "boolTheory.hh_eval_target"},
       {id = future, name = "boolTheory.hh_eval_future"}]
    val manifest : hhTheoryInventory.manifest =
      {entries =
         [{name = "bool", source = NONE,
           object_stem = "/compiled corpus/boolTheory",
           data = "/compiled corpus/boolTheory.dat",
           hash = Theory.hash "bool", parents = [], parent_closure = [],
           loadability = hhTheoryInventory.Certified}],
       coverage = {srcfiles = ["bool"], dat_theories = ["bool"],
         certified = ["bool"], excluded = [], partial = true}}
    val reservation = OS.FileSys.tmpName ()
    val _ = remove_tree reservation
    val store_root = reservation ^ "-task26-store"
    val cache_root = reservation ^ "-task26-cache"
    val journal_path = reservation ^ "-task26-journal.jsonl"
    fun cleanup () = app remove_tree
      [reservation, reservation ^ "-prepared", store_root, cache_root,
       journal_path,
       store_root ^ "-chronology-parent-static",
       store_root ^ "-chronology-parent-incremental",
       store_root ^ "-chronology-child-static",
       store_root ^ "-chronology-child-incremental",
       cache_root ^ "-chronology-parent-static",
       cache_root ^ "-chronology-parent-incremental",
       cache_root ^ "-chronology-child-static",
       cache_root ^ "-chronology-child-incremental",
       store_root ^ "-production-static",
       store_root ^ "-production-incremental",
       cache_root ^ "-production-static",
       cache_root ^ "-production-incremental",
       journal_path ^ "-production", reservation ^ "-task27-exp",
       store_root ^ "-restart-static",
       store_root ^ "-restart-incremental",
       cache_root ^ "-restart-static",
       cache_root ^ "-restart-incremental",
       journal_path ^ "-restart", reservation ^ "-task28-exp",
       reservation ^ "-task28-checkpoints",
       store_root ^ "-preflight-bool-static",
       store_root ^ "-preflight-bool-incremental",
       store_root ^ "-preflight-list-static",
       store_root ^ "-preflight-list-incremental",
       cache_root ^ "-preflight-bool-static",
       cache_root ^ "-preflight-bool-incremental",
       cache_root ^ "-preflight-list-static",
       cache_root ^ "-preflight-list-incremental",
       store_root ^ "-preflight-policy-static",
       cache_root ^ "-preflight-policy-static",
       journal_path ^ "-preflight-bool",
       journal_path ^ "-preflight-list",
       reservation ^ "-task27-preflight-exp",
       reservation ^ "-task27-policy-exp"]
    val isolated = hhEvalView.isolation
      {store_root = store_root, store_id = "task26-episode",
       store_access = hhEvalView.ReadOnly, cache_root = cache_root,
       cache_access = hhEvalView.ReadWrite}
    val static_isolated = hhEvalView.isolation
      {store_root = store_root ^ "-static", store_id = "task26-static",
       store_access = hhEvalView.ReadOnly,
       cache_root = cache_root ^ "-static",
       cache_access = hhEvalView.ReadWrite}
    val environment = hhEvalView.environment
      {revisions = scope, extractor = extractor, mode = true, witness = [],
       selection_metadata =
         [("filter", "mash\n128"), ("policy", "phase4:\"fixed\"")]}
    val changed_environment = hhEvalView.environment
      {revisions = scope, extractor = extractor, mode = true, witness = [],
       selection_metadata =
         [("filter", "mash\n128"), ("policy", "phase4:changed")]}
    val reordered_environment = hhEvalView.environment
      {revisions = scope, extractor = extractor, mode = true, witness = [],
       selection_metadata =
         [("policy", "phase4:\"fixed\""), ("filter", "mash\n128")]}
    val withheld_target_id =
      hhLearnData.observation_id withheld_target_observation
    val target_future_ids = map hhLearnData.observation_id
      [target_observation, future_observation,
       withheld_target_observation]
    val permitted = map hhLearnData.observation_id
      [prior_observation, target_observation, future_observation,
       withheld_target_observation]
    fun make_input_with selected_environment isolation
        condition permitted_observations target_future_observations =
      hhEvalView.input
      {manifest = manifest, evidence = [active_evidence, inactive_evidence],
       candidate_inventory = candidates,
       available_facts = [prior, target, future],
       available_documents =
         [prior_document, target_document, future_document,
          ambient_document, inactive_document],
       permitted_observations = permitted_observations,
       target_future_observations = target_future_observations,
       allowed = allowed,
       environment = selected_environment,
       cutoff = {ordinal = 1, identity = "cutoff:\n1"},
       target = SOME target, future = [future],
       source_order = ["boolTheory.hh_eval_prior",
         "boolTheory.hh_eval_target", "boolTheory.hh_eval_future"],
       episode = "bool-heldout", condition = condition,
       isolation = isolation}
    fun make_input permitted_observations =
      make_input_with environment isolated "incremental"
        permitted_observations target_future_ids
    val input = make_input permitted
    val projection = hhEvalView.project input
    val projection_digests = hhEvalView.projection_digests projection
    val durable_digest = #source_view projection_digests
    val different_digest = #candidate_pool projection_digests
    val views = hhEvalView.projection_views projection
    val model = hhLearn.train_nb_from_views hhLearn.default_constants views
    val candidates_after = hhEvalView.projection_candidate_ids projection
    val documents_after = hhEvalView.projection_document_ids projection
    val observations_after = hhEvalView.projection_observation_ids projection
    val projection_without_o_guard = hhEvalView.project
      (make_input_with environment isolated "incremental" permitted [])
    val observations_without_o_guard =
      hhEvalView.projection_observation_ids projection_without_o_guard
    val views_without_o_guard =
      hhEvalView.projection_views projection_without_o_guard
    val ambient_id = hhLearnData.observation_id ambient_observation
    val observations_with_ambient_permission =
      hhEvalView.projection_observation_ids
        (hhEvalView.project (make_input_with environment isolated
          "incremental" (ambient_id :: permitted) target_future_ids))
    val target_id = hhLearnData.fact_id_canonical target
    val future_id = hhLearnData.fact_id_canonical future
    val prior_document_id = hhLearnData.document_canonical prior_document
    val target_document_id = hhLearnData.document_canonical target_document
    val inactive_document_id =
      hhLearnData.document_canonical inactive_document
    val ambient_document_id =
      hhLearnData.document_canonical ambient_document
    val prior_observation_id = hhLearnData.observation_id_canonical
      (hhLearnData.observation_id prior_observation)
    val withheld_target_canonical =
      hhLearnData.observation_id_canonical withheld_target_id
    val ambient_canonical =
      hhLearnData.observation_id_canonical ambient_id
    fun action () =
      let
    val _ = expect "evaluation C excludes target and future facts"
      (length candidates_after = 1 andalso
       not (List.exists (fn id => id = target_id orelse id = future_id)
         candidates_after) andalso
       hhLearn.nb_allowed_thmids model = ["boolTheory.hh_eval_prior"])
    val _ = expect "evaluation D and IDF exclude target and inactive variants"
      (length documents_after = 2 andalso
       List.exists (fn id => id = prior_document_id) documents_after andalso
       List.exists (fn id => id = ambient_document_id) documents_after andalso
       not (List.exists (fn id => id = target_document_id orelse
         id = inactive_document_id) documents_after) andalso
       hhLearn.nb_document_count model = 2 andalso
       not (hhLearn.nb_knows_feature model
         (aiLib.hash_string "target-only")) andalso
       not (hhLearn.nb_knows_feature model
         (aiLib.hash_string "inactive-only")))
    val _ = expect "evaluation O independently excludes withheld proofs"
      (observations_after = [prior_observation_id] andalso
       hhLearnData.document_canonical
         (hhLearnData.observation_document withheld_target_observation) =
         prior_document_id andalso
       hhLearnData.fact_id_canonical
         (hhLearnData.source_proof_owner withheld_target_source) =
         hhLearnData.fact_id_canonical prior andalso
       not (List.exists (fn id => id = withheld_target_canonical)
         observations_after) andalso
       List.exists (fn id => id = withheld_target_canonical)
         observations_without_o_guard andalso
       not (List.exists (fn id => id = ambient_canonical)
         observations_after) andalso
       not (List.exists (fn id => id = ambient_canonical)
         observations_without_o_guard) andalso
       List.exists (fn id => id = ambient_canonical)
         observations_with_ambient_permission andalso
       hhLearn.training_observation_count views = 1 andalso
       hhLearn.training_source_proof_count views = 0 andalso
       hhLearn.training_source_proof_count views_without_o_guard = 1)
    val query = mlFeature.sfea_of_goal_in context true (goal "query")
    val documents_before = hhLearn.training_document_count views
    val query_features = hhEvalView.query_features projection query
    val incompatible_query = Exn.capture (fn () =>
      hhEvalView.query_features projection
        (mlFeature.sfea_of_goal_in context false (goal "query"))) ()
    val _ = expect "evaluation query extraction inserts no IDF document"
      (not (null query_features) andalso
       hhLearn.training_document_count
         (hhEvalView.projection_views projection) = documents_before andalso
       (case incompatible_query of Exn.Exn _ => true | _ => false))
    val _ = expect "evaluation environment hashes selection metadata"
      (hhEvalView.environment_digest environment <>
       hhEvalView.environment_digest changed_environment andalso
       hhEvalView.environment_digest environment =
         hhEvalView.environment_digest reordered_environment andalso
       hhEvalView.environment_replay_scope environment =
         "compiled-corpus-v1")
    val explicit_store = hhEvalView.assemble_store_handle
      (valOf (hhEvalView.store_read_handle isolated))
    val no_store = hhEvalView.isolation
      {store_root = store_root ^ "-none", store_id = "task26-none",
       store_access = hhEvalView.NoAccess,
       cache_root = cache_root ^ "-none",
       cache_access = hhEvalView.NoAccess}
    val writable_store = hhEvalView.isolation
      {store_root = store_root ^ "-write", store_id = "task26-write",
       store_access = hhEvalView.ReadWrite,
       cache_root = cache_root ^ "-write",
       cache_access = hhEvalView.ReadWrite}
    val _ = expect "evaluation handles use only explicit isolated roots"
      (#root (hhLearnAssemble.store_identity explicit_store) = store_root
       andalso #store_id (hhLearnAssemble.store_identity explicit_store) =
         "task26-episode" andalso
       hhEvalView.isolation_store_access isolated = hhEvalView.ReadOnly
       andalso hhEvalView.isolation_cache_access isolated =
         hhEvalView.ReadWrite andalso
       hhLearnAssemble.cache_root (hhEvalView.cache_handle isolated) =
         join cache_root "learning-cache" andalso
       not (isSome (hhEvalView.store_write_handle isolated)) andalso
       not (isSome (hhEvalView.store_read_handle no_store)) andalso
       not (isSome (hhEvalView.store_write_handle no_store)) andalso
       isSome (hhEvalView.store_read_handle writable_store) andalso
       isSome (hhEvalView.store_write_handle writable_store))
    val same_root_rejected = Exn.capture (fn () => hhEvalView.isolation
      {store_root = store_root, store_id = "bad",
       store_access = hhEvalView.ReadOnly, cache_root = store_root,
       cache_access = hhEvalView.ReadOnly}) ()
    val _ = expect "evaluation rejects a shared store/cache root"
      (case same_root_rejected of Exn.Exn _ => true | _ => false)

    val timing : hhEvalView.timing =
      {extraction_us = 11, cache_read_us = 12, cache_write_us = 13,
       queue_us = 14, ready_us = 15, commit_us = 16, cache_hits = 2,
       conversions = 3, bytes_read = 17, bytes_written = 18}
    fun dynamic_with_prover prover committed :
        hhEvalView.dynamic_provenance =
      {reset_epoch = 4, model_generation = 5,
       committed_generation = 6, committed_digest = committed,
       evidence_schema = "hh-evidence-v" ^
         Int.toString hhLearnData.codec_version,
       extractor = extractor, hash_regime = "mlFeature-int-v1",
       model_policy = hhLearn.training_policy_schema,
       requested_filter = "mash",
       selected_premise_digest = #candidate_pool projection_digests,
       prover = prover, reconstruction = "metis-checked",
       queue_status = "dequeued", ready_status = "ready",
       commit_status = "durable", timing = timing}
    fun dynamic committed = dynamic_with_prover "e-identity" committed
    val incremental_provenance = hhEvalView.provenance projection
      (dynamic durable_digest)
    val static_projection = hhEvalView.project
      (make_input_with environment static_isolated "static" permitted
        target_future_ids)
    val static_provenance = hhEvalView.provenance static_projection
      (dynamic durable_digest)
    fun cell condition szs recon_ok : hhEval.journal_entry =
      {run = "task26", thy = "bool", thm = "hh_eval_prior",
       goal_id = "bool.hh_eval_prior", cond = condition,
       regime = hhEval.Chainy, selector = hhEval.Mash 128,
       engine = hhEval.Prover "e", ho = SOME false, fresh = SOME false,
       prover = "e", prover_version = SOME "fixture", nfacts = 1,
       timeout = 30, szs = szs, t_prover = 1.5,
       axioms_used = if recon_ok then SOME ["boolTheory.TRUTH"] else NONE,
       recon_ok = SOME recon_ok,
       recon_method = if recon_ok then SOME "metis" else NONE,
       t_recon = if recon_ok then SOME 0.25 else NONE,
       stac = if recon_ok then SOME "metis_tac []" else NONE,
       error = NONE, stop = NONE, t_total = NONE, winner = NONE, slices = []}
    val static_cell = cell "static" "GaveUp" false
    val incremental_cell = cell "incremental" "Theorem" true
    val first_query : hhEval.training_query =
      {cell = static_cell, provenance = static_provenance}
    val second_query : hhEval.training_query =
      {cell = incremental_cell, provenance = incremental_provenance}
    fun transition_fields complete : hhEval.transition_fields =
      {goal_id = "bool.hh_eval_prior", condition = "incremental",
       reset_epoch = 4, previous_model_generation = 5,
       model_generation = 6, committed_generation = 6,
       committed_digest = durable_digest,
       transition_digest = #feature_documents projection_digests,
       checkpoint_digest = #observations projection_digests,
       queue_status = "dequeued", ready_status = "ready",
       commit_status = if complete then "durable" else "pending",
       timing = timing, complete = complete}
    datatype shared_change =
        CandidatePoolChange
      | FeatureDocumentsChange
      | EnvironmentChange
      | ReplayScopeChange
      | ManifestChange
      | EvidenceSchemaChange
      | ExtractorChange
      | HashRegimeChange
      | ModelPolicyChange
      | RequestedFilterChange
      | ProverChange
      | ReconstructionChange
    fun changed_shared change
        (provenance : hhEvalView.provenance) : hhEvalView.provenance =
      let
        val view = #view provenance
        val changed_view : hhEvalView.view_digests =
          {source_view = #source_view view,
           candidate_pool =
             (case change of CandidatePoolChange => #source_view view
                | _ => #candidate_pool view),
           feature_documents =
             (case change of FeatureDocumentsChange => #observations view
                | _ => #feature_documents view),
           observations = #observations view}
      in
        {view = changed_view, cutoff = #cutoff provenance,
         episode = #episode provenance, condition = #condition provenance,
         source_order = #source_order provenance,
         source_order_digest = #source_order_digest provenance,
         reset_epoch = #reset_epoch provenance,
         model_generation = #model_generation provenance,
         committed_generation = #committed_generation provenance,
         committed_digest = #committed_digest provenance,
         base_manifest =
           (case change of ManifestChange => #candidate_pool view
              | _ => #base_manifest provenance),
         evidence_schema =
           (case change of EvidenceSchemaChange => "different-evidence"
              | _ => #evidence_schema provenance),
         extractor =
           (case change of ExtractorChange => extractor ^ "-different"
              | _ => #extractor provenance),
         hash_regime =
           (case change of HashRegimeChange => "different-hash"
              | _ => #hash_regime provenance),
         model_policy =
           (case change of ModelPolicyChange => "different-policy"
              | _ => #model_policy provenance),
         requested_filter =
           (case change of RequestedFilterChange => "different-filter"
              | _ => #requested_filter provenance),
         selected_premise_digest = #selected_premise_digest provenance,
         environment =
           (case change of EnvironmentChange =>
              hhEvalView.environment_digest changed_environment
              | _ => #environment provenance),
         replay_scope =
           (case change of ReplayScopeChange => "different-scope"
              | _ => #replay_scope provenance),
         storage = #storage provenance,
         prover =
           (case change of ProverChange => "different-prover"
              | _ => #prover provenance),
         reconstruction =
           (case change of ReconstructionChange => "different-reconstruction"
              | _ => #reconstruction provenance),
         queue_status = #queue_status provenance,
         ready_status = #ready_status provenance,
         commit_status = #commit_status provenance,
         timing = #timing provenance}
      end
    fun shared_setup_rejected change =
      case Exn.capture (fn () => hhEval.paired_transition
          {first = {cell = static_cell,
             provenance = changed_shared change static_provenance},
           second = second_query}
          (transition_fields true)) () of
          Exn.Exn _ => true
        | _ => false
    val _ = expect "paired evaluation requires identical shared setup"
      (List.all shared_setup_rejected
        [CandidatePoolChange, FeatureDocumentsChange, EnvironmentChange,
         ReplayScopeChange, ManifestChange, EvidenceSchemaChange,
         ExtractorChange, HashRegimeChange, ModelPolicyChange,
         RequestedFilterChange, ProverChange, ReconstructionChange])
    val transition = hhEval.paired_transition
      {first = first_query, second = second_query}
      (transition_fields true)
    val training_entry : hhEval.training_journal_entry =
      {first = first_query, second = second_query, transition = transition}
    val encoded = hhEval.encode_training_journal_line training_entry
    fun replace_once old new text =
      let
        val old_size = String.size old
        fun seek index =
          if index + old_size > String.size text then NONE
          else if String.substring (text, index, old_size) = old then
            SOME (String.substring (text, 0, index) ^ new ^
              String.extract (text, index + old_size, NONE))
          else seek (index + 1)
      in
        valOf (seek 0)
      end
    val parsed = hhEval.parse_journal_record encoded
    val changed_outcome_rejected = Exn.capture (fn () =>
      hhEval.parse_journal_record
        (replace_once "GaveUp" "Timeout" encoded)) ()
    val exact_roundtrip = case parsed of
        hhEval.TrainingRecord (entry as {first, second, transition}) =>
          hhEval.encode_training_journal_line entry = encoded andalso
          same_journal_entry static_cell (#cell first) andalso
          same_journal_entry incremental_cell (#cell second) andalso
          #timing (#provenance first) = timing andalso
          #timing (#provenance second) = timing andalso
          hhEval.paired_transition_identity transition =
            hhEval.paired_transition_identity (#transition training_entry)
          andalso
          #condition (hhEval.paired_transition_fields transition) =
            "incremental" andalso
          #model_generation (hhEval.paired_transition_fields transition) =
            6 andalso
          #committed_generation
            (hhEval.paired_transition_fields transition) = 6 andalso
          #complete (hhEval.paired_transition_fields transition)
      | _ => false
    val _ = expect "evaluation v5 journal round-trips a certified pair"
      (exact_roundtrip andalso hhEval.training_record_complete parsed andalso
       length (hhEval.journal_record_entries parsed) = 2 andalso
       (case changed_outcome_rejected of Exn.Exn _ => true | _ => false)
       andalso
       hhEval.journal_record_semantics parsed =
         hhEval.ExplicitTrainingViewSemantics)
    val transition_identity =
      hhEval.paired_transition_resume_identity transition
    val expected_pair =
      {first = static_provenance, second = incremental_provenance,
       transition = transition_identity}
    val _ = hhEval.validate_training_resume expected_pair parsed
    val changed_view = hhEvalView.project (make_input [])
    val changed_provenance = hhEvalView.provenance changed_view
      (dynamic durable_digest)
    val changed_digest = hhEvalView.provenance projection
      (dynamic different_digest)
    val changed_prover = hhEvalView.provenance projection
      (dynamic_with_prover "different-e" durable_digest)
    val changed_environment_provenance = hhEvalView.provenance
      (hhEvalView.project
        (make_input_with changed_environment isolated "incremental"
          permitted target_future_ids))
      (dynamic durable_digest)
    val changed_isolation = hhEvalView.isolation
      {store_root = store_root ^ "-other", store_id = "task26-episode",
       store_access = hhEvalView.ReadOnly,
       cache_root = cache_root ^ "-other",
       cache_access = hhEvalView.ReadWrite}
    val changed_storage = hhEvalView.provenance
      (hhEvalView.project
        (make_input_with environment changed_isolation "incremental"
          permitted target_future_ids))
      (dynamic durable_digest)
    fun resume_rejected second =
      (hhEval.validate_training_resume
        {first = static_provenance, second = second,
         transition = transition_identity} parsed; false)
      handle Fail _ => true
    val swapped_rejected =
      (hhEval.validate_training_resume
        {first = incremental_provenance, second = static_provenance,
         transition = transition_identity} parsed;
       false) handle Fail _ => true
    val changed_transition_identity : hhEval.transition_identity =
      {goal_id = #goal_id transition_identity,
       condition = #condition transition_identity,
       reset_epoch = #reset_epoch transition_identity,
       previous_model_generation =
         #previous_model_generation transition_identity,
       model_generation = #model_generation transition_identity,
       committed_generation = #committed_generation transition_identity,
       committed_digest = #committed_digest transition_identity,
       transition_digest = #transition_digest transition_identity,
       checkpoint_digest = different_digest}
    val changed_transition_rejected =
      (hhEval.validate_training_resume
        {first = static_provenance, second = incremental_provenance,
         transition = changed_transition_identity} parsed;
       false) handle Fail _ => true
    val _ = expect
      "evaluation resume rejects view state environment and runtime changes"
      (resume_rejected changed_provenance andalso
       resume_rejected changed_digest andalso
       resume_rejected changed_prover andalso
       resume_rejected changed_environment_provenance andalso
       resume_rejected changed_storage andalso swapped_rejected)
    val _ = expect "evaluation resume binds the following transition state"
      changed_transition_rejected
    val incomplete_transition = hhEval.paired_transition
      {first = first_query, second = second_query}
      (transition_fields false)
    val incomplete = hhEval.parse_journal_record
      (hhEval.encode_training_journal_line
        {first = first_query, second = second_query,
         transition = incomplete_transition})
    val duplicate_condition_rejected = Exn.capture (fn () =>
      hhEval.paired_transition {first = first_query, second = first_query}
        (transition_fields true)) ()
    val _ = expect "evaluation resume rejects an incomplete paired unit"
      (not (hhEval.training_record_complete incomplete) andalso
       ((hhEval.validate_training_resume expected_pair incomplete; false)
         handle Fail _ => true) andalso
       (case duplicate_condition_rejected of Exn.Exn _ => true | _ => false))
    val historical = hhEval.parse_journal_record
      (hhEval.encode_journal_line incremental_cell)
    val _ = expect "historical journals retain labeled ambient semantics"
      (hhEval.journal_record_semantics historical =
         hhEval.HistoricalAmbientTrainingSemantics andalso
       (case hhEval.journal_record_entries historical of
            [cell] => same_journal_entry incremental_cell cell
          | _ => false) andalso
       not (hhEval.training_record_complete historical) andalso
       ((hhEval.validate_training_resume expected_pair historical; false)
        handle Fail _ => true))
    val _ = cleanup ()
    val _ = hhEval.append_journal journal_path incremental_cell
    val _ = hhEval.append_training_journal journal_path training_entry
    val mixed = hhEval.read_journal_records journal_path
    val _ = expect "evaluation journal reader labels mixed legacy and v5 rows"
      (length mixed = 2 andalso
       map hhEval.journal_record_semantics mixed =
         [hhEval.HistoricalAmbientTrainingSemantics,
          hhEval.ExplicitTrainingViewSemantics] andalso
       length (hhEval.read_journal journal_path) = 1)
    val unsupported = Exn.capture (fn () =>
      (write_file journal_path
         "{\"schema\":\"hh-eval-training-journal-v999\"}\n";
       hhEval.read_journal_records journal_path)) ()
    val malformed_complete = Exn.capture (fn () =>
      (write_file journal_path (encoded ^ "\n{}");
       hhEval.read_journal_records journal_path)) ()
    val malformed_interior = Exn.capture (fn () =>
      (write_file journal_path
         (encoded ^ "\n{\"schema\":" ^ "\n" ^ encoded ^ "\n");
       hhEval.read_journal_records journal_path)) ()
    val terminated_torn = Exn.capture (fn () =>
      (write_file journal_path (encoded ^ "\n{\"schema\":\n");
       hhEval.read_journal_records journal_path)) ()
    val _ = write_file journal_path
      (encoded ^ "\n{\"schema\":\"hh-eval-training-journal-v5\"")
    val torn_final = hhEval.read_journal_records journal_path
    val _ = expect "evaluation reader rejects corruption but tolerates a tear"
      ((case unsupported of Exn.Exn _ => true | _ => false) andalso
       (case malformed_complete of Exn.Exn _ => true | _ => false) andalso
       (case malformed_interior of Exn.Exn _ => true | _ => false) andalso
       (case terminated_torn of Exn.Exn _ => true | _ => false) andalso
       length torn_final = 1 andalso
       hhEval.training_record_complete (hd torn_final))
    val _ = expect "evaluation view retains its exact generation manifest"
      (hhTheoryInventory.encode_manifest (hhEvalView.input_manifest input) =
       hhTheoryInventory.encode_manifest manifest andalso
       #base_manifest incremental_provenance =
         hhEvalView.projection_manifest_digest projection andalso
       #environment incremental_provenance =
         hhEvalView.environment_digest environment andalso
       #replay_scope incremental_provenance = "compiled-corpus-v1" andalso
       #storage incremental_provenance =
         hhEvalView.isolation_provenance isolated)
    fun chronology_sha1 text =
      let
        val bytes = Byte.stringToBytes text
        val size = Word8Vector.length bytes
        fun read (offset, wanted) =
          let
            val count = Int.min (wanted, size - offset)
            val chunk = Word8Vector.tabulate
              (count, fn index => Word8Vector.sub (bytes, offset + index))
          in
            (chunk, offset + count)
          end
      in
        SHA1.sha1String read 0
      end
    fun chronology_frame text =
      Int.toString (String.size text) ^ ":" ^ text
    fun chronology_digest label values = chronology_sha1
      (String.concat (map chronology_frame (label :: values)))
    fun chronology_goal theory_name index eligible =
      let
        val suffix = theory_name ^ "_" ^ Int.toString index
        (* Synthetic chronology theories are not present in the captured HOL
           context.  Use a local identity so their sealed resolver names are
           authoritative instead of conflicting with a saved bool name. *)
        val id = hhLearnData.local_fact_id_in context
          (goal ("chronology_" ^ suffix))
        val document = document id ("chronology-input-" ^ suffix)
          ("chronology-feature-" ^ suffix)
        val fact_record = record id document index
        val observations = if eligible then
            [observation ("chronology-proof-" ^ suffix) document []]
          else []
      in
        hhEvalChronology.goal
          {theory = theory_name,
           journal_id = theory_name ^ ".goal_" ^ Int.toString index,
           dep_number = index,
           qualified_name = theory_name ^ "Theory.goal_" ^
             Int.toString index,
           fact = fact_record, document = document,
           observations = observations}
      end
    val truth_theorem = DB.fetch "bool" "TRUTH"
    val truth_id = hhLearnData.saved_fact_id_in context
      {owner = "bool", name = "TRUTH", statement = Thm.dest_thm truth_theorem}
    val truth_document = document truth_id "chronology-truth-input"
      "chronology-truth-feature"
    val truth_record = record truth_id truth_document 0
    val truth_observation = observation "chronology-truth-proof"
      truth_document []
    val truth_evidence = hhLearnData.evidence_set
      {compatibility = compatibility, facts = [truth_record],
       documents = [hhLearnData.document_record truth_document],
       source_proofs = [], observations = [truth_observation]}
    val inventory_theory = hhEvalChronology.theory_from_inventory
      (hd (#entries manifest))
      {evidence = truth_evidence,
       resolver = [{name = "boolTheory.TRUTH", id = truth_id,
         theorem = truth_theorem}]}
    val duplicate_resolver = Exn.capture (fn () =>
      hhEvalChronology.theory_from_inventory (hd (#entries manifest))
        {evidence = truth_evidence,
         resolver = List.tabulate (2, fn _ =>
           {name = "boolTheory.TRUTH", id = truth_id,
            theorem = truth_theorem})}) ()
    val _ = expect "chronology exact index retains duplicate resolver rejection"
      (case duplicate_resolver of
          Exn.Exn (Fail "duplicate chronological resolver binding") => true
        | _ => false)
    val alternative = observation "chronology-alternative-proof"
      truth_document [truth_id]
    val ordered_evidence = hhLearnData.evidence_set
      {compatibility = compatibility, facts = [truth_record],
       documents = [hhLearnData.document_record truth_document],
       source_proofs = [], observations = [alternative, truth_observation]}
    val ordered_theory = hhEvalChronology.theory_from_inventory
      (hd (#entries manifest))
      {evidence = ordered_evidence,
       resolver = [{name = "boolTheory.TRUTH", id = truth_id,
         theorem = truth_theorem}]}
    val _ = expect "chronology observation buckets preserve exact proof order"
      (map (hhLearnData.observation_id_canonical o hhLearnData.observation_id)
         (hhEvalChronology.goal_observations
           (hd (hhEvalChronology.theory_goals ordered_theory))) =
       map (hhLearnData.observation_id_canonical o hhLearnData.observation_id)
         (hhLearnData.evidence_observations ordered_evidence))
    val min_root_entry : hhTheoryInventory.entry =
      {name = "bool", source = NONE,
       object_stem = "/compiled corpus/boolTheory",
       data = "/compiled corpus/boolTheory.dat", hash = Theory.hash "bool",
       parents = [{name = "min", hash = ""}], parent_closure = [],
       loadability = hhTheoryInventory.Certified}
    val min_root_theory = hhEvalChronology.theory_from_inventory
      min_root_entry
      {evidence = truth_evidence,
       resolver = [{name = "boolTheory.TRUTH", id = truth_id,
         theorem = truth_theorem}]}
    val inventory_goal = hd
      (hhEvalChronology.theory_goals inventory_theory)
    val full_inventory : hhTheoryInventory.manifest =
      {entries = #entries manifest,
       coverage = {srcfiles = ["bool"], dat_theories = ["bool"],
         certified = ["bool"], excluded = [], partial = false}}
    val sealed_inventory = hhEvalChronology.seal_inventory
      {inventory = full_inventory,
       sources = [("bool", {evidence = truth_evidence,
         resolver = [{name = "boolTheory.TRUTH", id = truth_id,
           theorem = truth_theorem}]})]}
    val partial_inventory_rejected = Exn.capture (fn () =>
      hhEvalChronology.seal_inventory
        {inventory = manifest,
         sources = [("bool", {evidence = truth_evidence,
           resolver = [{name = "boolTheory.TRUTH", id = truth_id,
             theorem = truth_theorem}]})]}) ()
    val _ = expect "held-out manifest consumes certified inventory evidence"
      (hhEvalChronology.theory_name inventory_theory = "bool" andalso
       hhEvalChronology.goal_qualified_name inventory_goal =
         "boolTheory.TRUTH" andalso
       hhEvalChronology.goal_journal_id inventory_goal = "bool.TRUTH"
       andalso
       hhEvalChronology.goal_dep_number inventory_goal =
         Dep.depnumber_of (Dep.depid_of
           (Tag.dep_of (Thm.tag truth_theorem))) andalso
       hhEvalChronology.manifest_order sealed_inventory = ["bool"] andalso
       null (hhEvalChronology.theory_parents min_root_theory) andalso
       (case partial_inventory_rejected of
            Exn.Exn _ => true
          | _ => false))
    fun selection_theory index =
      let
        val name = "selection_" ^ Int.toString index
        val goals = List.rev (List.tabulate (32, fn goal_index =>
          chronology_goal name goal_index true))
      in
        hhEvalChronology.theory
          {name = name, identity = "revision-" ^ name,
           parents = [], goals = goals}
      end
    val selection_theories = List.tabulate (9, selection_theory)
    val selection_manifest = hhEvalChronology.seal_manifest
      selection_theories
    val reordered_manifest = hhEvalChronology.seal_manifest
      (List.rev selection_theories)
    val selection_suite = hhEvalChronology.select_suite selection_manifest
    val reordered_suite = hhEvalChronology.select_suite reordered_manifest
    fun suite_names suite = map
      (hhEvalChronology.theory_name o hhEvalChronology.episode_theory)
      (hhEvalChronology.suite_episodes suite)
    val selection_report = hhEvalChronology.suite_report selection_suite
    val first_selection_theory = hd
      (hhEvalChronology.manifest_theories selection_manifest)
    val tie_theory = hhEvalChronology.theory
      {name = "tie", identity = "revision-tie", parents = [],
       goals =
         [let
            val base = chronology_goal "tie" 1 true
          in
            hhEvalChronology.goal
              {theory = "tie", journal_id = "tie.z", dep_number = 7,
               qualified_name = "tieTheory.z",
               fact = hhEvalChronology.goal_fact base,
               document = hhEvalChronology.goal_document base,
               observations = hhEvalChronology.goal_observations base}
          end,
          let
            val base = chronology_goal "tie" 0 true
          in
            hhEvalChronology.goal
              {theory = "tie", journal_id = "tie.a", dep_number = 7,
               qualified_name = "tieTheory.a",
               fact = hhEvalChronology.goal_fact base,
               document = hhEvalChronology.goal_document base,
               observations = hhEvalChronology.goal_observations base}
          end]}
    fun observation_order_goal observations = hhEvalChronology.goal
      {theory = "observation_order", journal_id = "observation_order.g",
       dep_number = 0, qualified_name = "boolTheory.hh_eval_prior",
       fact = prior_record, document = prior_document,
       observations = observations}
    fun observation_order_manifest observations =
      hhEvalChronology.seal_manifest
        [hhEvalChronology.theory
          {name = "observation_order", identity = "observation-order-v1",
           parents = [], goals = [observation_order_goal observations]}]
    val ordered_observation_manifest = observation_order_manifest
      [prior_observation, withheld_target_observation]
    val reversed_observation_manifest = observation_order_manifest
      [withheld_target_observation, prior_observation]
    val _ = expect "chronological observation order is canonical"
      (hhEvalChronology.manifest_digest ordered_observation_manifest =
       hhEvalChronology.manifest_digest reversed_observation_manifest)
    val stream_goals = List.tabulate (32, fn index =>
      chronology_goal "stream_digest" index true)
    val stream_first = hd stream_goals
    val stream_fact = hhEvalChronology.goal_fact stream_first
    val changed_stream_fact = hhLearnData.fact_record
      {id = hhLearnData.fact_record_id stream_fact,
       aliases = hhLearnData.fact_record_aliases stream_fact,
       variant = hhLearnData.fact_record_variant stream_fact,
       db_class = hhLearnData.fact_record_db_class stream_fact,
       definition = hhLearnData.fact_record_definition stream_fact,
       pure_logic = hhLearnData.fact_record_pure_logic stream_fact,
       inventory_ordinal =
         hhLearnData.fact_record_inventory_ordinal stream_fact,
       human_dependency_order = [("changed-self-prior", 1)]}
    val changed_stream_goal = hhEvalChronology.goal
      {theory = hhEvalChronology.goal_theory stream_first,
       journal_id = hhEvalChronology.goal_journal_id stream_first,
       dep_number = hhEvalChronology.goal_dep_number stream_first,
       qualified_name = hhEvalChronology.goal_qualified_name stream_first,
       fact = changed_stream_fact,
       document = hhEvalChronology.goal_document stream_first,
       observations = hhEvalChronology.goal_observations stream_first}
    fun sealed_stream_digest goals =
      hhEvalChronology.episode_stream_digest
        (hd (hhEvalChronology.suite_episodes
          (hhEvalChronology.select_suite
            (hhEvalChronology.seal_manifest
              [hhEvalChronology.theory
                {name = "stream_digest", identity = "stream-digest-v1",
                 parents = [], goals = goals}]))))
    val _ = expect "update stream digest binds human self priors"
      (sealed_stream_digest stream_goals <>
       sealed_stream_digest (changed_stream_goal :: tl stream_goals))
    val _ = expect
      "held-out suite seals topology and selects without outcome order"
      (#qualifying_theories selection_report = 9 andalso
       #selected_theories selection_report = 8 andalso
       not (#reduced selection_report) andalso
       #minimum_goals selection_report = 32 andalso
       #measured_goal_limit selection_report = 128 andalso
       hhEvalChronology.manifest_digest selection_manifest =
         hhEvalChronology.manifest_digest reordered_manifest andalso
       suite_names selection_suite = suite_names reordered_suite andalso
       hhEvalChronology.manifest_order selection_manifest =
         Listsort.sort String.compare
           (map hhEvalChronology.theory_name selection_theories) andalso
       map hhEvalChronology.goal_dep_number
         (hhEvalChronology.theory_goals first_selection_theory) =
           List.tabulate (32, fn index => index) andalso
       map hhEvalChronology.goal_qualified_name
         (hhEvalChronology.theory_goals tie_theory) =
           ["tieTheory.a", "tieTheory.z"])
    val selected_names = suite_names selection_suite
    val sealed_suite_json = hhPhase4Preflight.describe_suite
      selection_manifest selection_suite
    fun sealed_field name = case sealed_suite_json of
        JSON.OBJECT fields => valOf (List.find
          (fn (key, _) => key = name) fields)
      | _ => raise Fail "preflight suite is not an object"
    val _ = expect "preflight seals complete outcome-independent run inputs"
      (JSONPrinter.valueToString sealed_suite_json =
       JSONPrinter.valueToString (hhPhase4Preflight.describe_suite
         reordered_manifest reordered_suite) andalso
       JSONPrinter.valueToString (#2 (sealed_field "selected")) = "8"
       andalso
       JSONPrinter.valueToString (#2 (sealed_field "timeout_seconds")) = "30"
       andalso JSONPrinter.valueToString
         (#2 (sealed_field "restart_every_source_units")) = "32" andalso
       (case #2 (sealed_field "profiles") of
           JSON.ARRAY profiles => length profiles = 7 | _ => false) andalso
       (case #2 (sealed_field "episodes") of
           JSON.ARRAY episodes => length episodes = 8 | _ => false))
    fun boundary_theory name parents count = hhEvalChronology.theory
      {name = name, identity = name ^ "-v1", parents = parents,
       goals = List.tabulate (count, fn index =>
         chronology_goal name index true)}
    val boundary_suite = hhEvalChronology.select_suite
      (hhEvalChronology.seal_manifest
        [boundary_theory "checkpoint_before" [] 45,
         boundary_theory "checkpoint_after" ["checkpoint_before"] 51])
    val boundary = hhPhase4Preflight.restart_boundary boundary_suite 32
    val declared = hhPhase4Preflight.restart_checkpoints boundary_suite 32
    val expected =
      [{episode = "checkpoint_before", ordinal = 31, source_units = 32},
       {episode = "checkpoint_after", ordinal = 18, source_units = 64},
       {episode = "checkpoint_after", ordinal = 50, source_units = 96}]
    val after_unexpected_stop = List.mapPartial (fn ordinal =>
      if boundary {episode = "checkpoint_before", ordinal = ordinal} then
        SOME ordinal else NONE) (List.tabulate (32, fn index => index + 13))
    val _ = expect "restart resumes toward fixed off-boundary source positions"
      (declared = expected andalso after_unexpected_stop = [31] andalso
       not (boundary {episode = "checkpoint_after", ordinal = 0}))
    val _ = expect "restart boundaries include preceding episode source units"
      (boundary {episode = "checkpoint_after", ordinal = 18} andalso
       not (boundary {episode = "checkpoint_after", ordinal = 31}) andalso
       null (hhPhase4Preflight.restart_checkpoints boundary_suite 0))
    val chosen_names = List.take (selected_names, 2)
    val restricted_suite = hhEvalChronology.restrict_suite selection_suite
      (List.rev chosen_names)
    val restricted_report = hhEvalChronology.suite_report restricted_suite
    val full_restriction = hhEvalChronology.restrict_suite selection_suite
      (List.rev selected_names)
    fun rejects_selection names = case Exn.capture
        (hhEvalChronology.restrict_suite selection_suite) names of
        Exn.Exn _ => true | _ => false
    fun episode_seals suite = map (fn episode =>
      (hhEvalChronology.theory_name (hhEvalChronology.episode_theory episode),
       hhEvalChronology.episode_ancestors episode,
       hhEvalChronology.episode_source_order episode,
       hhEvalChronology.episode_stream_digest episode,
       hhEvalChronology.episode_measured_digest episode))
      (hhEvalChronology.suite_episodes suite)
    val _ = expect
      "targeted suites preserve sealed episodes and selection order"
      (suite_names restricted_suite = chosen_names andalso
       hhEvalChronology.suite_manifest_digest restricted_suite =
         hhEvalChronology.suite_manifest_digest selection_suite andalso
       episode_seals restricted_suite =
         List.take (episode_seals selection_suite, 2) andalso
       #qualifying_theories restricted_report = 9 andalso
       #selected_theories restricted_report = 2 andalso
       #reduced restricted_report andalso
       hhEvalChronology.suite_selection_digest restricted_suite <>
         hhEvalChronology.suite_selection_digest selection_suite andalso
       episode_seals full_restriction = episode_seals selection_suite andalso
       hhEvalChronology.suite_report full_restriction = selection_report
       andalso hhEvalChronology.suite_selection_digest full_restriction =
         hhEvalChronology.suite_selection_digest selection_suite andalso
       rejects_selection [] andalso
       rejects_selection [hd selected_names, hd selected_names] andalso
       rejects_selection ["not-selected"])
    fun runner_theory name parents count ineligible =
      let
        fun eligible index = not (List.exists (fn excluded =>
          excluded = index) ineligible)
        val goals = List.rev (List.tabulate (count, fn index =>
          chronology_goal name index (eligible index)))
      in
        hhEvalChronology.theory
          {name = name, identity = "revision-" ^ name,
           parents = parents, goals = goals}
      end
    val runner_parent = runner_theory "runner_parent" [] 35 [1, 17, 34]
    val runner_child = runner_theory "runner_child" ["runner_parent"]
      130 []
    val runner_manifest = hhEvalChronology.seal_manifest
      [runner_child, runner_parent]
    val runner_suite = hhEvalChronology.select_suite runner_manifest
    val runner_report = hhEvalChronology.suite_report runner_suite
    val runner_episodes = hhEvalChronology.suite_episodes runner_suite
    val runner_goals = List.concat (map hhEvalChronology.theory_goals
      [runner_parent, runner_child])
    val runner_evidence = hhLearnData.evidence_set
      {compatibility = compatibility,
       facts = map hhEvalChronology.goal_fact runner_goals,
       documents = map (hhLearnData.document_record o
         hhEvalChronology.goal_document) runner_goals,
       source_proofs = [], observations = List.concat
         (map hhEvalChronology.goal_observations runner_goals)}
    val profile_ids = map hhEvalChronology.profile_id
      hhEvalChronology.standard_profiles
    val _ = expect "held-out profile matrix is fixed and bounded"
      (profile_ids =
         ["mash-e-128", "mesh-e-128", "mash-vampire-96",
          "mesh-vampire-96", "mepo-control-128", "knn-control-128",
          "ordinary-schedule-sample"] andalso
       List.all (fn profile => #timeout
         (hhEvalChronology.profile_condition profile) = 30)
         hhEvalChronology.standard_profiles andalso
       length (List.filter (fn profile =>
         hhEvalChronology.profile_kind profile =
           hhEvalChronology.OneShot)
         hhEvalChronology.standard_profiles) = 4 andalso
       length (List.filter (fn profile =>
         hhEvalChronology.profile_kind profile =
           hhEvalChronology.RankingControl)
         hhEvalChronology.standard_profiles) = 2)
    fun isolation_for suffix store_access = hhEvalView.isolation
      {store_root = store_root ^ "-chronology-" ^ suffix,
       store_id = "chronology-" ^ suffix,
       store_access = store_access,
       cache_root = cache_root ^ "-chronology-" ^ suffix,
       cache_access = hhEvalView.ReadWrite}
    val runner_isolations =
      [("runner_parent",
        {static = isolation_for "parent-static" hhEvalView.ReadOnly,
         incremental = isolation_for "parent-incremental"
           hhEvalView.ReadWrite}),
       ("runner_child",
        {static = isolation_for "child-static" hhEvalView.ReadOnly,
         incremental = isolation_for "child-incremental"
           hhEvalView.ReadWrite})]
    fun selector_filter selector = case selector of
        hhEval.Deps => "deps"
      | hhEval.Knn _ => "knn"
      | hhEval.Mepo _ => "mepo"
      | hhEval.Mash _ => "mash"
      | hhEval.Mesh _ => "mesh"
      | hhEval.PerSlice => "perslice"
    fun engine_prover (hhEval.Prover name) = name
      | engine_prover (hhEval.Sched _) = "schedule"
    fun chronology_provenance projection condition profile :
        hhEvalView.provenance =
      let
        val selected = hhEvalChronology.profile_condition profile
        val digests = hhEvalView.projection_digests projection
        val dynamic : hhEvalView.dynamic_provenance =
          {reset_epoch = 4, model_generation = 5,
           committed_generation = 6,
           committed_digest = #source_view digests,
           evidence_schema = "hh-evidence-v" ^
             Int.toString hhLearnData.codec_version,
           extractor = extractor, hash_regime = "mlFeature-int-v1",
           model_policy = hhLearn.training_policy_schema,
           requested_filter = selector_filter (#selector selected),
           selected_premise_digest = #candidate_pool digests,
           prover = engine_prover (#engine selected),
           reconstruction = "metis-checked", queue_status = "dequeued",
           ready_status = "ready", commit_status = "durable",
           timing = timing}
      in
        hhEvalView.provenance projection dynamic
      end
    fun chronology_cell
        (request : hhEvalChronology.query_request) condition :
        hhEval.journal_entry =
      let
        val profile = #profile request
        val selected = hhEvalChronology.profile_condition profile
        val goal = #goal request
        val (stop, t_total) = case #engine selected of
            hhEval.Prover _ => (NONE, NONE)
          | hhEval.Sched _ => (SOME "Exhausted", SOME 0.0)
      in
        {run = "task27", thy = hhEvalChronology.goal_theory goal,
         thm = hhEvalChronology.goal_qualified_name goal,
         goal_id = hhEvalChronology.goal_journal_id goal,
         cond = condition, regime = #regime selected,
         selector = #selector selected, engine = #engine selected,
         ho = SOME false, fresh = SOME false,
         prover = engine_prover (#engine selected),
         prover_version = SOME "fixture", nfacts = length
           (hhEvalChronology.view_candidates (#view request)),
         timeout = #timeout selected, szs = "GaveUp", t_prover = 0.0,
         axioms_used = NONE, recon_ok = SOME false,
         recon_method = NONE, t_recon = NONE, stac = NONE, error = NONE,
         stop = stop, t_total = t_total, winner = NONE, slices = []}
      end
    val query_sentinels = ref true
    val initial_snapshots = ref ([] : (string * int * int) list)
    fun chronology_query_with selected_evidence
        (request : hhEvalChronology.query_request) =
      let
        val condition = #condition_name request
        val goal = #goal request
        val view = #view request
        val candidate_ids = map (fn
          ({fact, ...} : hhLearn.training_candidate) =>
          hhLearnData.fact_id_canonical (hhLearnData.fact_record_id fact))
          (hhEvalChronology.view_candidates view)
        val observation_ids = map
          (hhLearnData.observation_id_canonical o
           hhLearnData.observation_id)
          (hhEvalChronology.view_observations view)
        val own_observations = map
          (hhLearnData.observation_id_canonical o
           hhLearnData.observation_id)
          (hhEvalChronology.goal_observations goal)
        val withheld = map hhLearnData.observation_id_canonical
          (#target_future_observations request)
        val current_absent = not (List.exists (fn identity =>
          identity = hhEvalChronology.goal_identity goal) candidate_ids)
        val proof_absent = List.all (fn identity =>
          not (List.exists (fn present => present = identity)
            observation_ids)) own_observations
        val proof_withheld = List.all (fn identity =>
          List.exists (fn held => held = identity) withheld) own_observations
        val _ = query_sentinels :=
          (!query_sentinels andalso current_absent andalso proof_absent
           andalso proof_withheld)
        val _ = if #ordinal (#cutoff request) = 0 then
          initial_snapshots :=
            (#episode request,
             length (hhEvalChronology.view_candidates view),
             length (hhEvalChronology.view_observations view)) ::
            !initial_snapshots
          else ()
        val candidates = hhEvalChronology.view_candidates view
        val projection = hhEvalView.project (hhEvalView.input
          {manifest = manifest, evidence = [selected_evidence],
           candidate_inventory = candidates,
           available_facts = map (fn
             ({fact, ...} : hhLearn.training_candidate) =>
               hhLearnData.fact_record_id fact) candidates,
           available_documents = hhEvalChronology.view_documents view,
           permitted_observations = map hhLearnData.observation_id
             (hhEvalChronology.view_observations view),
           target_future_observations =
             #target_future_observations request,
           allowed = map (fn
             ({fact, name} : hhLearn.training_candidate) =>
               {id = hhLearnData.fact_record_id fact, name = name} :
                 hhLearn.training_allowed) candidates,
           environment = environment, cutoff = #cutoff request,
           target = SOME (hhLearnData.fact_record_id
             (hhEvalChronology.goal_fact goal)),
           future = #target_future_facts request,
           source_order = #source_order request,
           episode = #episode request, condition = condition,
           isolation = #isolation request})
        val provenance = chronology_provenance projection condition
          (#profile request)
        val query : hhEval.training_query =
          {cell = chronology_cell request condition,
           provenance = provenance}
      in
        {projection = projection, query = query} :
          hhEvalChronology.projected_query
      end
    fun chronology_query request =
      chronology_query_with runner_evidence request
    fun candidate_ids view = map (fn
      ({fact, ...} : hhLearn.training_candidate) =>
      hhLearnData.fact_id_canonical (hhLearnData.fact_record_id fact))
      (hhEvalChronology.view_candidates view)
    fun document_ids view = map hhLearnData.document_canonical
      (hhEvalChronology.view_documents view)
    val matched_arrivals = ref true
    val unmeasured_advances = ref 0
    fun chronology_advance
        (request : hhEvalChronology.advance_request) =
      let
        val static_before = #static_before request
        val incremental_before = #incremental_before request
        val static_after = #static_after request
        val incremental_after = #incremental_after request
        val released = #released request
        val before_equal = candidate_ids static_before =
          candidate_ids incremental_before andalso
          document_ids static_before = document_ids incremental_before
        val after_equal = candidate_ids static_after =
          candidate_ids incremental_after andalso
          document_ids static_after = document_ids incremental_after
        val arrival_exact =
          length (candidate_ids static_after) =
            length (candidate_ids static_before) + 1 andalso
          length (document_ids static_after) =
            length (document_ids static_before) + 1 andalso
          length (hhEvalChronology.view_observations static_after) =
            length (hhEvalChronology.view_observations static_before) andalso
          length (hhEvalChronology.view_observations incremental_after) =
            length (hhEvalChronology.view_observations incremental_before) +
              length released
        val _ = matched_arrivals :=
          (!matched_arrivals andalso before_equal andalso after_equal
           andalso arrival_exact)
        fun transition (pair : hhEvalChronology.query_pair) =
          let
            val profile = #profile pair
            val name = hhEvalChronology.profile_id profile
            val provenance = #provenance (#second pair)
            val fields : hhEval.transition_fields =
              {goal_id = hhEvalChronology.goal_journal_id (#goal request),
               condition = hhEvalChronology.condition_name
                 hhEvalChronology.IncrementalHumanProofs name,
               reset_epoch = #reset_epoch provenance,
               previous_model_generation = #model_generation provenance,
               model_generation = #model_generation provenance + 1,
               committed_generation = #model_generation provenance + 1,
               committed_digest = #committed_digest provenance,
               transition_digest = #feature_documents (#view provenance),
               checkpoint_digest = #observations (#view provenance),
               queue_status = "dequeued", ready_status = "ready",
               commit_status = "durable", timing = timing,
               complete = true}
          in
            (name, fields)
          end
      in
        if #measured request then
          hhEvalChronology.MeasuredTransitions
            (map transition (#queries request))
        else
          (unmeasured_advances := (!unmeasured_advances + 1);
           if null (#queries request) then hhEvalChronology.Advanced
           else raise Fail "unmeasured chronology issued a query")
      end
    val runner_results = hhEvalChronology.run_suite
      {suite = runner_suite, isolations = runner_isolations,
       query = chronology_query, advance = chronology_advance}
    val parent_isolation = #2 (hd runner_isolations)
    val duplicate_isolation_rejected = Exn.capture (fn () =>
      hhEvalChronology.run_suite
        {suite = runner_suite,
         isolations = [("runner_parent", parent_isolation),
           ("runner_child", parent_isolation)],
         query = chronology_query, advance = chronology_advance}) ()
    val readonly_isolation_rejected = Exn.capture (fn () =>
      hhEvalChronology.run_suite
        {suite = runner_suite,
         isolations =
           [("runner_parent",
             {static = isolation_for "bad-parent-static"
                hhEvalView.ReadOnly,
              incremental = isolation_for "bad-parent-incremental"
                hhEvalView.ReadOnly}),
            ("runner_child",
             {static = isolation_for "bad-child-static"
                hhEvalView.ReadOnly,
              incremental = isolation_for "bad-child-incremental"
                hhEvalView.ReadOnly})],
         query = chronology_query, advance = chronology_advance}) ()
    val writable_static_rejected = Exn.capture (fn () =>
      hhEvalChronology.run_suite
        {suite = runner_suite,
         isolations =
           [("runner_parent",
             {static = isolation_for "write-parent-static"
                hhEvalView.ReadWrite,
              incremental = isolation_for "write-parent-incremental"
                hhEvalView.ReadWrite}),
            ("runner_child",
             {static = isolation_for "write-child-static"
                hhEvalView.ReadWrite,
              incremental = isolation_for "write-child-incremental"
                hhEvalView.ReadWrite})],
         query = chronology_query, advance = chronology_advance}) ()
    fun mismatched_query request =
      let val valid = chronology_query request in
        {projection = projection, query = #query valid} :
          hhEvalChronology.projected_query
      end
    val mismatched_projection_rejected = Exn.capture (fn () =>
      hhEvalChronology.run_suite
        {suite = runner_suite, isolations = runner_isolations,
         query = mismatched_query, advance = chronology_advance}) ()
    val production_rows = List.take (DB.theorems "bool", 32)
    fun production_goal_for owner (index, (local_name, theorem)) =
      let
        val id = hhLearnData.saved_fact_id_in context
          {owner = owner, name = local_name,
           statement = Thm.dest_thm theorem}
        val document = document id
          ("task27-production-input-" ^ owner ^ "-" ^ Int.toString index)
          ("task27-production-feature-" ^ owner ^ "-" ^ Int.toString index)
        val depid = Dep.depid_of (Tag.dep_of (Thm.tag theorem))
      in
        hhEvalChronology.goal
          {theory = owner, journal_id = owner ^ "." ^ local_name,
           dep_number = Dep.depnumber_of depid,
           qualified_name = owner ^ "Theory." ^ local_name,
           fact = record id document index, document = document,
           observations = [observation
             ("task27-production-proof-" ^ owner ^ "-" ^
               Int.toString index)
             document []]}
      end
    val production_goals = map (production_goal_for "bool")
      (Portable.enumerate 0 production_rows)
    val production_theory = hhEvalChronology.theory
      {name = "bool", identity = Theory.hash "bool",
       parents = [], goals = production_goals}
    val production_manifest = hhEvalChronology.seal_manifest
      [production_theory]
    val production_suite = hhEvalChronology.select_suite production_manifest
    val production_inventory : hhTheoryInventory.manifest =
      {entries =
         [{name = "bool", source = NONE,
           object_stem = "/compiled corpus/boolTheory",
           data = "/compiled corpus/boolTheory.dat",
           hash = Theory.hash "bool", parents = [],
           parent_closure = [],
           loadability = hhTheoryInventory.Certified}],
       coverage = {srcfiles = ["bool"], dat_theories = ["bool"],
         certified = ["bool"], excluded = [], partial = false}}
    fun production_evidence_of goals = hhLearnData.evidence_set
      {compatibility = compatibility,
       facts = map hhEvalChronology.goal_fact goals,
       documents = map (hhLearnData.document_record o
         hhEvalChronology.goal_document) goals,
       source_proofs = [], observations = List.concat
         (map hhEvalChronology.goal_observations goals)}
    val production_evidence = production_evidence_of production_goals
    val truncated_production_evidence = production_evidence_of
      (List.take (production_goals, 31))
    val ambient_list_statures = hhStature.create_statures_for "list"
    fun ambient_stature (owner, local_name, _) = hhStature.stature_of
      ambient_list_statures (owner ^ "Theory." ^ local_name)
    val simp_row =
      ("list", "APPEND", DB.fetch "list" "APPEND")
    val induction_row =
      ("list", "list_induction", DB.fetch "list" "list_induction")
    val _ = if #simp (ambient_stature simp_row) then () else raise Fail
      "TASK27 parity fixture lost its known list simp theorem"
    val _ = if #induction (ambient_stature induction_row) then ()
      else raise Fail
        "TASK27 parity fixture lost its known list induction theorem"
    fun add_distinct_row (row as (owner, local_name, _), rows) =
      if List.exists (fn (known_owner, known_name, _) =>
        known_owner = owner andalso known_name = local_name) rows then rows
      else rows @ [row]
    val list_rows = map (fn (local_name, theorem) =>
      ("list", local_name, theorem)) (List.take (DB.theorems "list", 14))
    val parity_rows = foldl add_distinct_row []
      (simp_row :: induction_row :: list_rows)
    fun parity_class DB.Axm = hhLearnData.AxiomClass
      | parity_class DB.Def = hhLearnData.DefinitionClass
      | parity_class DB.Thm = hhLearnData.TheoremClass
    fun parity_row (index, (owner, local_name, theorem)) =
      let
        val id = hhLearnData.saved_fact_id_in context
          {owner = owner, name = local_name,
           statement = Thm.dest_thm theorem}
        val document = document id
          ("task27-parity-input-" ^ owner ^ "-" ^ Int.toString index)
          ("task27-parity-feature-" ^ owner ^ "-" ^ Int.toString index)
        val info = case DB.lookup_in context
            {Thy = owner, Name = local_name} of
            SOME (_, value) => value
          | NONE => raise Fail ("TASK27 parity fixture cannot resolve " ^
              owner ^ "Theory." ^ local_name)
        val fact = hhLearnData.fact_record
          {id = id, aliases = [],
           variant = hhLearnData.document_variant document,
           db_class = parity_class (#class info),
           definition = #class info = DB.Def,
           pure_logic = hhLearn.pure_logic_concl (Thm.concl theorem),
           inventory_ordinal = index,
           human_dependency_order =
             Dep.depidl_of (Tag.dep_of (Thm.tag theorem))}
        val name = owner ^ "Theory." ^ local_name
      in
        ({fact = fact, name = name} : hhLearn.training_candidate,
         hhLearnData.document_record document,
         {id = id, name = name} : hhLearn.training_allowed,
         {name = name, theorem = theorem} : hhLearn.training_binding,
         {thmid = name, conclusion = Thm.concl theorem,
          definition = #class info = DB.Def} : hhStature.captured_fact)
      end
    val parity_data = map parity_row (Portable.enumerate 0 parity_rows)
    val parity_views = hhLearn.training_views
      {candidates = map #1 parity_data, documents = map #2 parity_data,
       source_proofs = [], observations = [], allowed = map #3 parity_data}
    val parity_live_ranker = hhLearn.training_ranker
      {current_theory = "list", views = parity_views}
    val parity_captured_ranker = hhLearn.training_ranker_captured
      {context = context, current_theory = "list", views = parity_views,
       bindings = map #4 parity_data}
    val parity_checked_bindings = hhLearn.capture_training_bindings
      {context = context, bindings = map (fn row =>
        {name = #name (#4 row),
         id = hhLearnData.fact_record_id (#fact (#1 row)),
         theorem = #theorem (#4 row)}) parity_data}
    val parity_prepared_ranker = hhLearn.training_ranker_from_captured_bindings
      {current_theory = "list", views = parity_views,
       bindings = parity_checked_bindings}
    val parity_selected_data = List.rev (List.take (parity_data, 2))
    val parity_selected_views = hhLearn.training_views
      {candidates = map #1 parity_selected_data,
       documents = map #2 parity_selected_data,
       source_proofs = [], observations = [],
       allowed = map #3 parity_selected_data}
    val parity_selected_ranker = hhLearn.training_ranker_from_captured_bindings
      {current_theory = "list", views = parity_selected_views,
       bindings = parity_checked_bindings}
    val parity_goal = Thm.dest_thm (#3 induction_row)
    val parity_capture = mlFeature.sfea_of_goal_in context true parity_goal
    val parity_features = hhEvalView.query_features projection parity_capture
    fun parity_rank ranker filter = hhLearn.rank_training ranker
      {goal = parity_goal, goal_features = parity_features,
       filter = filter, n = length parity_rows}
    val selector_parity = List.all (fn filter =>
      parity_rank parity_live_ranker filter =
        parity_rank parity_captured_ranker filter andalso
      parity_rank parity_captured_ranker filter =
        parity_rank parity_prepared_ranker filter)
      ["mepo", "mash", "mesh", "knn"]
    val _ = expect "prepared bindings preserve projected subsets and order"
      (hhLearn.rank_training parity_selected_ranker
        {goal = parity_goal, goal_features = parity_features,
         filter = "none", n = length parity_selected_data} =
       map (fn row => #name (#4 row)) parity_selected_data)
    val context_list_statures = hhStature.create_statures_from_context context
      {current_theory = "list", facts = map #5 parity_data}
    val stature_parity = List.all (fn
      ({name, ...} : hhLearn.training_binding) =>
        hhStature.stature_of ambient_list_statures name =
          hhStature.stature_of context_list_statures name)
      (map #4 parity_data)
    val _ = expect
      "captured chronological ranker preserves production selector statures"
      (#simp (ambient_stature simp_row) andalso
       #induction (ambient_stature induction_row) andalso
       parity_features = mlFeature.fea_of_goal true parity_goal andalso
       stature_parity andalso selector_parity)
    val production_isolations =
      [("bool",
        {static = hhEvalView.isolation
           {store_root = store_root ^ "-production-static",
            store_id = "task27-production-static",
            store_access = hhEvalView.ReadOnly,
            cache_root = cache_root ^ "-production-static",
            cache_access = hhEvalView.ReadWrite},
         incremental = hhEvalView.isolation
           {store_root = store_root ^ "-production-incremental",
            store_id = "task27-production-incremental",
            store_access = hhEvalView.ReadWrite,
            cache_root = cache_root ^ "-production-incremental",
            cache_access = hhEvalView.ReadWrite}})]
    val production_journal = journal_path ^ "-production"
    val restart_isolations =
      [("bool",
        {static = hhEvalView.isolation
           {store_root = store_root ^ "-restart-static",
            store_id = "task28-restart-static",
            store_access = hhEvalView.ReadOnly,
            cache_root = cache_root ^ "-restart-static",
            cache_access = hhEvalView.ReadWrite},
         incremental = hhEvalView.isolation
           {store_root = store_root ^ "-restart-incremental",
            store_id = "task28-restart-incremental",
            store_access = hhEvalView.ReadWrite,
            cache_root = cache_root ^ "-restart-incremental",
            cache_access = hhEvalView.ReadWrite}})]
    val restart_journal = journal_path ^ "-restart"
    val restart_checkpoints = reservation ^ "-task28-checkpoints"
    val production_theorems = ListPair.map
      (fn (goal, (_, theorem)) =>
        (hhEvalChronology.goal_identity goal, theorem))
      (production_goals, production_rows)
    fun make_production_input selected_inventory selected_evidence
        selected_theorems : hhEvalChronology.production_input =
      {suite = production_suite, inventory = selected_inventory,
       evidence = selected_evidence, environment = environment,
       context = context, compatibility = compatibility,
       theorems = selected_theorems,
       expdir = reservation ^ "-task27-exp",
       isolations = production_isolations,
       journals = [("bool", production_journal)], reset_epoch = 0}
    val production_input = make_production_input production_inventory
      [inactive_evidence, production_evidence] production_theorems
    val restart_input : hhEvalChronology.production_input =
      {suite = production_suite, inventory = production_inventory,
       evidence = [inactive_evidence, production_evidence],
       environment = environment, context = context,
       compatibility = compatibility, theorems = production_theorems,
       expdir = reservation ^ "-task28-exp",
       isolations = restart_isolations,
       journals = [("bool", restart_journal)], reset_epoch = 0}
    val setup_summaries = hhEvalChronology.validate_restarted_setup
      {input = restart_input,
       profiles = [valOf (List.find (fn profile =>
         hhEvalChronology.profile_id profile = "knn-control-128")
         hhEvalChronology.standard_profiles)],
       storage = [{episode = "bool", base_root = reservation ^ "-empty-base",
                   base_theories = [],
                   checkpoint_root = restart_checkpoints}]}
    val _ = expect "production resume setup executes no queries or updates"
      (List.all (fn value => #next_ordinal value = 0 andalso
         #completed_units value = 0 andalso #committed_generation value = 0)
         setup_summaries andalso
       not (OS.FileSys.access (restart_journal, [])))
    val knn_profile = case List.find (fn profile =>
        hhEvalChronology.profile_id profile = "knn-control-128")
        hhEvalChronology.standard_profiles of
        SOME profile => profile
      | NONE => raise Fail "TASK27 standard kNN control profile is missing"
    val mepo_profile = case List.find (fn profile =>
        hhEvalChronology.profile_id profile = "mepo-control-128")
        hhEvalChronology.standard_profiles of
        SOME profile => profile
      | NONE => raise Fail "TASK28 standard MePo control profile is missing"
    val mash_profile = case List.find (fn profile =>
        hhEvalChronology.profile_id profile = "mash-e-128")
        hhEvalChronology.standard_profiles of
        SOME profile => profile
      | NONE => raise Fail "TASK28 standard MaSh one-shot profile is missing"
    val preflight_list_rows = List.take (DB.theorems "list", 32)
    val preflight_list_goals = map (production_goal_for "list")
      (Portable.enumerate 0 preflight_list_rows)
    val preflight_list_theory = hhEvalChronology.theory
      {name = "list", identity = Theory.hash_in context "list",
       parents = [], goals = preflight_list_goals}
    val preflight_manifest = hhEvalChronology.seal_manifest
      [production_theory, preflight_list_theory]
    val preflight_suite = hhEvalChronology.select_suite preflight_manifest
    val preflight_episode_names = map
      (hhEvalChronology.theory_name o hhEvalChronology.episode_theory)
      (hhEvalChronology.suite_episodes preflight_suite)
    val preflight_first = hd preflight_episode_names
    val preflight_second = hd (tl preflight_episode_names)
    fun preflight_entry name : hhTheoryInventory.entry =
      {name = name, source = NONE,
       object_stem = "/compiled corpus/" ^ name ^ "Theory",
       data = "/compiled corpus/" ^ name ^ "Theory.dat",
       hash = Theory.hash_in context name, parents = [],
       parent_closure = [], loadability = hhTheoryInventory.Certified}
    val preflight_inventory : hhTheoryInventory.manifest =
      {entries = map preflight_entry ["bool", "list"],
       coverage = {srcfiles = ["bool", "list"],
         dat_theories = ["bool", "list"], certified = ["bool", "list"],
         excluded = [], partial = false}}
    val preflight_scope = hhLearnData.revision_scope_of_revisions
      (map (hhLearnData.theory_revision_in context) ["bool", "list"])
    val preflight_compatibility = hhLearnData.compatibility
      {scope = preflight_scope, extractor = extractor, mode = true,
       witness = []}
    val preflight_environment = hhEvalView.environment
      {revisions = preflight_scope, extractor = extractor, mode = true,
       witness = [], selection_metadata = [("fixture", "store-preflight")]}
    val preflight_list_compatibility = hhLearnData.compatibility
      {scope = hhLearnData.fact_id_scope
         (hhLearnData.fact_record_id
           (hhEvalChronology.goal_fact (hd preflight_list_goals))),
       extractor = extractor, mode = true, witness = []}
    val preflight_list_evidence = hhLearnData.evidence_set
      {compatibility = preflight_list_compatibility,
       facts = map hhEvalChronology.goal_fact preflight_list_goals,
       documents = map (hhLearnData.document_record o
         hhEvalChronology.goal_document) preflight_list_goals,
       source_proofs = [], observations = List.concat
         (map hhEvalChronology.goal_observations preflight_list_goals)}
    val preflight_theorems = production_theorems @ ListPair.map
      (fn (goal, (_, theorem)) =>
        (hhEvalChronology.goal_identity goal, theorem))
      (preflight_list_goals, preflight_list_rows)
    fun preflight_store name branch =
      store_root ^ "-preflight-" ^ name ^ "-" ^ branch
    fun preflight_cache name branch =
      cache_root ^ "-preflight-" ^ name ^ "-" ^ branch
    fun preflight_pair static_access name =
      {static = hhEvalView.isolation
         {store_root = preflight_store name "static",
          store_id = "task27-preflight-" ^ name ^ "-static",
          store_access = static_access,
          cache_root = preflight_cache name "static",
          cache_access = hhEvalView.ReadWrite},
       incremental = hhEvalView.isolation
         {store_root = preflight_store name "incremental",
          store_id = "task27-preflight-" ^ name ^ "-incremental",
          store_access = hhEvalView.ReadWrite,
          cache_root = preflight_cache name "incremental",
          cache_access = hhEvalView.ReadWrite}}
    val preflight_isolations = map (fn name =>
      (name, preflight_pair hhEvalView.ReadOnly name))
      preflight_episode_names
    val invalid_preflight_isolations = map (fn name =>
      (name, preflight_pair
        (if name = preflight_first then hhEvalView.ReadWrite
         else hhEvalView.ReadOnly) name)) preflight_episode_names
    fun preflight_journal name =
      journal_path ^ "-preflight-" ^ name
    val preflight_journals = map (fn name =>
      (name, preflight_journal name)) preflight_episode_names
    fun preflight_input selected_isolations selected_expdir :
        hhEvalChronology.production_input =
      {suite = preflight_suite, inventory = preflight_inventory,
       evidence = [production_evidence, preflight_list_evidence],
       environment = preflight_environment, context = context,
       compatibility = preflight_compatibility,
       theorems = preflight_theorems, expdir = selected_expdir,
       isolations = selected_isolations, journals = preflight_journals,
       reset_epoch = 0}
    val policy_expdir = reservation ^ "-task27-policy-exp"
    val prepared_events = Synchronized.var "prepared setup events" []
    fun setup_timing row = Synchronized.change prepared_events
      (fn rows => row :: rows)
    val prepared = hhEvalChronology.prepare_restarted_common
      {input = preflight_input preflight_isolations
         (reservation ^ "-prepared/problems"),
       profiles = [knn_profile], artifact_workers = 2,
       base_roots = map (fn name =>
         (name, reservation ^ "-empty-base")) preflight_episode_names,
       timing = setup_timing}
    fun prepared_layout branch : hhEvalChronology.production_layout =
      let
        val root = reservation ^ "-prepared/" ^ branch
        fun pair name =
          let
            fun isolated condition access = hhEvalView.isolation
              {store_root = root ^ "/" ^ name ^ "/" ^ condition ^ "/state",
               store_id = "prepared/" ^ branch ^ "/" ^ name ^ "/" ^ condition,
               store_access = access,
               cache_root = root ^ "/" ^ name ^ "/" ^ condition ^ "/cache",
               cache_access = hhEvalView.ReadWrite}
          in (name, {static = isolated "static" hhEvalView.ReadOnly,
                     incremental = isolated "incremental" hhEvalView.ReadWrite})
          end
      in
        {expdir = root ^ "/problems", reset_epoch = 0,
         isolations = map pair preflight_episode_names,
         journals = map (fn name => (name, root ^ "/" ^ name ^ "/paired"))
           preflight_episode_names}
      end
    fun prepared_check branch = hhEvalChronology.validate_prepared_setup
      {prepared = prepared, layout = prepared_layout branch,
       storage = map (fn name =>
         {episode = name, base_root = reservation ^ "-empty-base",
          base_theories = [], checkpoint_root = reservation ^
            "-prepared/" ^ branch ^ "/" ^ name ^ "/checkpoints"})
         preflight_episode_names, timing = setup_timing}
    val prepared_checks = hhPreparation.map 2 prepared_check
      ["paired", "restarted"]
    fun phase_count phase = length (List.filter
      (fn (row : hhEvalChronology.replay_timing) => #phase row = phase)
      (Synchronized.value prepared_events))
    val _ = expect "prepared common validation and exact ancestor load run once"
      (phase_count "input-validation" = 1 andalso
       phase_count "ancestor-base-load" = 1 andalso
       phase_count "ancestor-base-reuse" = 4)
    val _ = expect "prepared parallel layouts recover independent empty stores"
      (hd prepared_checks = hd (tl prepared_checks) andalso
       List.all (fn rows => List.all (fn row =>
         #next_ordinal row = 0 andalso #completed_units row = 0 andalso
         #committed_generation row = 0) rows) prepared_checks)
    val production_policy_rejected = Exn.capture (fn () =>
      hhEvalChronology.run_production_profiles
        {input = preflight_input invalid_preflight_isolations policy_expdir,
         profiles = [knn_profile]}) ()
    fun preflight_path_absent path =
      not (OS.FileSys.access (path, []) handle OS.SysErr _ => false)
    fun episode_outputs_absent name = List.all preflight_path_absent
      [preflight_store name "static",
       preflight_store name "incremental",
       preflight_cache name "static",
       preflight_cache name "incremental", preflight_journal name]
    val policy_left_outputs_unopened =
      preflight_path_absent policy_expdir andalso
      List.all episode_outputs_absent preflight_episode_names
    val occupied_preflight_root =
      preflight_store preflight_second "incremental"
    val _ = hhPosixFS.ensure_directory occupied_preflight_root
    val _ = write_file (join occupied_preflight_root "state") "occupied"
    val preflight_expdir = reservation ^ "-task27-preflight-exp"
    val occupied_later_store_rejected = Exn.capture (fn () =>
      hhEvalChronology.run_production_profiles
        {input = preflight_input preflight_isolations preflight_expdir,
         profiles = [knn_profile]}) ()
    val earlier_preflight_root =
      preflight_store preflight_first "incremental"
    val bad_later_left_earlier_unopened =
      preflight_path_absent earlier_preflight_root andalso
      preflight_path_absent preflight_expdir andalso
      List.all (preflight_path_absent o preflight_journal)
        preflight_episode_names
    val mismatched_inventory_rejected = Exn.capture (fn () =>
      hhEvalChronology.run_production_profiles
        {input = make_production_input manifest [production_evidence]
           production_theorems,
         profiles = [knn_profile]}) ()
    val missing_theorem_rejected = Exn.capture (fn () =>
      hhEvalChronology.run_production_profiles
        {input = make_production_input production_inventory
           [production_evidence] (tl production_theorems),
         profiles = [knn_profile]}) ()
    val missing_final_evidence_rejected = Exn.capture (fn () =>
      hhEvalChronology.run_production_profiles
        {input = make_production_input production_inventory
           [truncated_production_evidence] production_theorems,
         profiles = [knn_profile]}) ()
    val selected_knn = hhEvalChronology.profile_condition knn_profile
    val explicit_error_condition : hhEval.condition =
      {cond_id = "task27-explicit-error", regime = #regime selected_knn,
       selector = #selector selected_knn, engine = #engine selected_knn,
       timeout = #timeout selected_knn,
       reconstruct = #reconstruct selected_knn}
    val explicit_error_cell = hhEval.execute_explicit_cell
      {expdir = reservation ^ "-task27-exp", thy = "bool",
       theorem = ("TRUTH", truth_theorem),
       condition = explicit_error_condition,
       rank = fn _ => raise Fail "task27 injected ranking failure"}
    val captured_condition : hhEval.condition =
      {cond_id = "task27-captured-resolution", regime = #regime selected_knn,
       selector = #selector selected_knn,
       engine = hhEval.Prover "task27-no-such-prover", timeout = 1,
       reconstruct = true}
    val captured_missing_name = "task27Theory.not_in_ambient_database"
    val captured_id = hhLearnData.local_fact_id_in context
      (Thm.dest_thm truth_theorem)
    val captured_document = document captured_id
      "task27-captured-input" "task27-captured-feature"
    val captured_truth_record = record captured_id captured_document 0
    val captured_views = hhLearn.training_views
      {candidates =
         [{fact = captured_truth_record, name = captured_missing_name}],
       documents = [hhLearnData.document_record captured_document],
       source_proofs = [], observations = [],
       allowed = [{id = captured_id, name = captured_missing_name}]}
    val captured_ranker = hhLearn.training_ranker_captured
      {context = context, current_theory = "bool", views = captured_views,
       bindings = [{name = captured_missing_name,
         theorem = truth_theorem}]}
    val captured_ranker_rebound = Exn.capture (fn () =>
      hhLearn.training_ranker_captured
        {context = context, current_theory = "bool", views = captured_views,
         bindings = [{name = captured_missing_name,
           theorem = Thm.ASSUME boolSyntax.F}]}) ()
    val checked_binding =
      {name = captured_missing_name, id = captured_id,
       theorem = truth_theorem}
    val checked_bindings = hhLearn.capture_training_bindings
      {context = context, bindings = [checked_binding]}
    val prepared_ranker = hhLearn.training_ranker_from_captured_bindings
      {current_theory = "bool", views = captured_views,
       bindings = checked_bindings}
    val prepared_duplicate = Exn.capture (fn () =>
      hhLearn.capture_training_bindings
        {context = context, bindings = [checked_binding, checked_binding]}) ()
    val prepared_rebound = Exn.capture (fn () =>
      hhLearn.capture_training_bindings
        {context = context, bindings =
           [{name = captured_missing_name, id = captured_id,
             theorem = Thm.ASSUME boolSyntax.F}]}) ()
    (* Distinct aliases for the same exact identity remain valid input. *)
    val prepared_aliases = hhLearn.capture_training_bindings
      {context = context, bindings =
         [checked_binding,
          {name = "task28-alias", id = captured_id, theorem = truth_theorem}]}
    val alias_ranker = hhLearn.training_ranker_from_captured_bindings
      {current_theory = "bool", views = captured_views,
       bindings = prepared_aliases}
    val wrong_id = hhLearnData.local_fact_id_in context
      (Thm.dest_thm (Thm.ASSUME boolSyntax.F))
    val wrong_document = document wrong_id
      "task28-wrong-input" "task28-wrong-feature"
    val wrong_views = hhLearn.training_views
      {candidates =
         [{name = captured_missing_name,
           fact = record wrong_id wrong_document 0}],
       documents = [hhLearnData.document_record wrong_document],
       source_proofs = [], observations = [],
       allowed = [{id = wrong_id, name = captured_missing_name}]}
    val prepared_wrong_view = Exn.capture (fn () =>
      hhLearn.training_ranker_from_captured_bindings
        {current_theory = "bool", views = wrong_views,
         bindings = checked_bindings}) ()
    val prepared_missing = Exn.capture (fn () =>
      hhLearn.training_ranker_from_captured_bindings
        {current_theory = "bool", views = captured_views,
         bindings = hhLearn.capture_training_bindings
           {context = context, bindings = []}}) ()
    (* Saved identity equality binds name/revision, not statement metadata.
       Both negatives must reach the new statement guards specifically. *)
    val saved_wrong_statement = hhLearnData.saved_fact_id_in context
      {owner = "bool", name = "TRUTH", statement = ([], boolSyntax.F)}
    val _ = expect "saved statement fixture has equal canonical identity"
      (hhLearnData.fact_id_equal (truth_id, saved_wrong_statement) andalso
       hhLearnData.fact_id_canonical truth_id =
         hhLearnData.fact_id_canonical saved_wrong_statement andalso
       hhLearnData.fact_id_statement truth_id <>
         hhLearnData.fact_id_statement saved_wrong_statement)
    val saved_preparation_rebound = Exn.capture (fn () =>
      hhLearn.capture_training_bindings
        {context = context, bindings =
           [{name = "boolTheory.TRUTH", id = saved_wrong_statement,
             theorem = truth_theorem}]}) ()
    val saved_checked_bindings = hhLearn.capture_training_bindings
      {context = context, bindings =
         [{name = "boolTheory.TRUTH", id = truth_id,
           theorem = truth_theorem}]}
    val saved_wrong_document = document saved_wrong_statement
      "task28-saved-wrong-input" "task28-saved-wrong-feature"
    val saved_wrong_record = record saved_wrong_statement
      saved_wrong_document 0
    (* These constructors run outside Exn.capture; their failure cannot
       satisfy the projected-ranker rejection assertion below. *)
    val saved_wrong_views = hhLearn.training_views
      {candidates =
         [{name = "boolTheory.TRUTH", fact = saved_wrong_record}],
       documents = [hhLearnData.document_record saved_wrong_document],
       source_proofs = [], observations = [],
       allowed = [{id = saved_wrong_statement, name = "boolTheory.TRUTH"}]}
    val saved_projection_rebound = Exn.capture (fn () =>
      hhLearn.training_ranker_from_captured_bindings
        {current_theory = "bool", views = saved_wrong_views,
         bindings = saved_checked_bindings}) ()
    fun saved_rebound_from function outcome = case outcome of
        Exn.Exn (Feedback.HOL_ERR error) =>
          Feedback.top_structure_of error = "hhLearn" andalso
          Feedback.top_function_of error = function andalso
          Feedback.message_of error =
            "captured theorem is rebound for candidate boolTheory.TRUTH"
      | _ => false
    val _ = expect "prepared bindings reject saved statement substitutions"
      (saved_rebound_from "capture_training_bindings"
         saved_preparation_rebound andalso
       saved_rebound_from "training_ranker_from_captured_bindings"
         saved_projection_rebound)
    val captured_goal = Thm.dest_thm truth_theorem
    val captured_features = hhEvalView.query_features projection
      (mlFeature.sfea_of_goal_in context true captured_goal)
    val captured_ranking = hhLearn.rank_training captured_ranker
      {goal = captured_goal, goal_features = captured_features,
       filter = "none", n = 1}
    val captured_missing_cell = hhEval.execute_explicit_cell_resolved
      {expdir = reservation ^ "-task27-exp", thy = "bool",
       theorem = ("TRUTH", truth_theorem), condition = captured_condition,
       rank = fn _ => captured_ranking,
       resolve = fn names => if names = [captured_missing_name] then
           [(captured_missing_name, truth_theorem)]
         else raise Fail "unexpected captured premise request"}
    val captured_rebound_cell = hhEval.execute_explicit_cell_resolved
      {expdir = reservation ^ "-task27-exp", thy = "bool",
       theorem = ("TRUTH", truth_theorem), condition = captured_condition,
       rank = fn _ => ["boolTheory.TRUTH"],
       resolve = fn _ => [("boolTheory.rebound", truth_theorem)]}
    val production_state =
      join (store_root ^ "-production-incremental") "state"
    val _ = write_file production_journal (encoded ^ "\n")
    val stale_journal_rejected = Exn.capture (fn () =>
      hhEvalChronology.run_production_profiles
        {input = production_input, profiles = [knn_profile]}) ()
    val stale_left_store_unopened =
      not (OS.FileSys.access (production_state, []))
    val _ = OS.FileSys.remove production_journal
    val _ = write_file production_journal ""
    val production_results = hhEvalChronology.run_production_profiles
      {input = production_input, profiles = [knn_profile]}
    val production_records = hhEval.read_journal_records production_journal
    val restart_storage =
      [{episode = "bool", base_root = reservation ^ "-empty-base",
        base_theories = [], checkpoint_root = restart_checkpoints}]
    val restart_boundaries = ref ([] : hhEvalCheckpoint.boundary list)
    val restart_timings = ref ([] : hhEvalChronology.replay_timing list)
    val restart_summaries = hhEvalChronology.run_restarted_profiles_with_timing
      {input = restart_input, profiles = [knn_profile],
       storage = restart_storage,
       failpoint = fn boundary =>
         restart_boundaries := boundary :: !restart_boundaries,
       timing = fn item => restart_timings := item :: !restart_timings}
    val restart_records = hhEval.read_journal_records restart_journal
    val resumed_summaries = hhEvalChronology.run_restarted_profiles
      {input = restart_input, profiles = [knn_profile],
       storage = restart_storage, failpoint = fn _ => ()}
    val production_incremental = #incremental (#2
      (hd production_isolations))
    val restart_incremental = #incremental (#2 (hd restart_isolations))
    (* Build the oracle from sealed expected rows, then independently
       compare the journal's committed evidence before using cache-aware
       composition. Neither path runs the runtime delta sanitizer. *)
    fun oracle_difference expected actual =
      let
        fun encoded value = JSONPrinter.valueToString value
        fun equal left right = encoded left = encoded right
        fun field name (JSON.OBJECT fields) =
              (case List.find (fn (key, _) => key = name) fields of
                  SOME (_, value) => value
                | NONE => raise Fail ("missing oracle field: " ^ name))
          | field _ _ = raise Fail "oracle evidence is not an object"
        fun summary value =
          let
            val text = encoded value
            val count = case value of JSON.ARRAY rows =>
                "rows=" ^ Int.toString (length rows) ^ ","
              | _ => ""
          in count ^ "sha1=" ^ hhEvalCheckpoint.digest_text text end
        fun first path left right =
          if equal left right then NONE else
          case (left, right) of
              (JSON.OBJECT lefts, JSON.OBJECT rights) =>
                let
                  fun seek [] = SOME (path ^ ".fields")
                    | seek ((name, value) :: rest) =
                        (case List.find (fn (key, _) => key = name) rights of
                            NONE => SOME (path ^ "." ^ name ^ " missing")
                          | SOME (_, other) =>
                              (case first (path ^ "." ^ name) value other of
                                  NONE => seek rest
                                | found => found))
                in seek lefts end
            | (JSON.ARRAY lefts, JSON.ARRAY rights) =>
                let
                  fun seek _ ([], []) = NONE
                    | seek index (left :: lefts, right :: rights) =
                        (case first
                            (path ^ "[" ^ Int.toString index ^ "]")
                            left right of
                            NONE => seek (index + 1) (lefts, rights)
                          | found => found)
                    | seek index _ = SOME
                        (path ^ "[" ^ Int.toString index ^ "] missing")
                in seek 0 (lefts, rights) end
            | _ => SOME (path ^ " expected " ^ summary left ^
                " actual " ^ summary right)
        val expected_json = JSONParser.parse (JSONParser.openString expected)
        val actual_json = JSONParser.parse (JSONParser.openString actual)
        fun difference name =
          let
            val wanted = field name expected_json
            val observed = field name actual_json
          in
            case first name wanted observed of
                NONE => NONE
              | SOME path => SOME (name ^ " expected " ^ summary wanted ^
                  " actual " ^ summary observed ^ "; first=" ^ path)
          end
      in
        String.concatWith "; " (List.mapPartial difference
          ["compatibility", "facts", "documents", "source_proofs",
           "observations"])
      end
    fun assembled_oracle isolated
        (base : hhLearnBase.load_result) selected_environment
        selected_compatibility selected_goals allowed label =
      let
        val committed = hhLearnAssemble.read_committed
          (hhEvalView.assemble_store_handle
            (valOf (hhEvalView.store_read_handle isolated)))
        val expected_delta = hhLearnData.evidence_set
          {compatibility = selected_compatibility,
           facts = map hhEvalChronology.goal_fact selected_goals,
           documents = map (hhLearnData.document_record o
             hhEvalChronology.goal_document) selected_goals,
           source_proofs = [], observations = List.concat
             (map hhEvalChronology.goal_observations selected_goals)}
        val activation =
          hhEvalView.environment_activation selected_environment
        fun compose delta = hhLearnData.merged_active
          (hhLearnData.merge_evidence activation
            {base = [#evidence base], delta = delta})
        val expected = compose [expected_delta]
        val actual = compose (#evidence committed)
        fun fail message = raise Fail ("TASK28 " ^ label ^ ": " ^ message)
        val _ = if length (hhLearnData.evidence_facts expected) =
            length (hhLearnData.evidence_facts (#evidence base)) +
              length selected_goals andalso
          length (hhLearnData.evidence_documents expected) =
            length (hhLearnData.evidence_documents (#evidence base)) +
              length selected_goals andalso
          length (hhLearnData.evidence_observations expected) >=
            length (List.concat
              (map hhEvalChronology.goal_observations selected_goals))
          then () else fail "oracle activation dropped sealed rows"
        val _ = if #generation committed =
          IntInf.fromInt (length selected_goals) then () else fail
            ("oracle journal generation expected " ^
             Int.toString (length selected_goals) ^ " actual " ^
             IntInf.toString (#generation committed))
        val expected_text = hhLearnData.encode_evidence expected
        val actual_text = hhLearnData.encode_evidence actual
        val _ = if actual_text = expected_text then () else fail
          ("oracle journal differs from the sealed prefix; " ^
           "generation=" ^ IntInf.toString (#generation committed) ^
           ",epoch=" ^ IntInf.toString (#epoch committed) ^
           ",raw-buckets=" ^ Int.toString (length (#evidence committed)) ^
           "; " ^ oracle_difference expected_text actual_text)
        val loaded : hhLearnBase.load_result =
          {evidence = actual, resolver = #resolver base,
           sources = #sources base, delta = #evidence committed,
           activation = activation, hits = #hits base,
           misses = #misses base, reextractions = #reextractions base}
        val result = hhLearnAssemble.assemble_loaded
          {cache = hhEvalView.cache_handle isolated, loaded = loaded,
           delta_source = #source committed, epoch = #epoch committed,
           generation = #generation committed, view = label,
           allowed = allowed, constants = hhLearn.default_constants}
        val expected_views = hhLearn.training_views_of_evidence
          {evidence = expected, allowed = allowed}
        val expected_model = hhLearn.train_nb_from_views
          hhLearn.default_constants expected_views
        val _ = if hhLearnData.encode_evidence (#evidence result) =
          hhLearnData.encode_evidence expected andalso
          hhLearn.nb_integer_model_counts (#model result) =
            hhLearn.nb_integer_model_counts expected_model then ()
          else fail "oracle lost canonical rows or model counts"
      in result end
    val empty_base = hhLearnBase.load
      {context = context, theories = [],
       base_root = reservation ^ "-empty-base", delta = []}
    fun allowed_goals goals = map (fn goal =>
      {id = hhLearnData.fact_record_id (hhEvalChronology.goal_fact goal),
       name = hhEvalChronology.goal_qualified_name goal} :
         hhLearn.training_allowed) goals
    fun assembled_final isolated label = assembled_oracle isolated
      empty_base environment compatibility production_goals
      (allowed_goals production_goals) label
    val production_assembled = assembled_final production_incremental
      "task28-production-certificate"
    val restart_assembled = assembled_final restart_incremental
      "task28-restart-certificate"
    val restart_completed = hhEvalCheckpoint.recover
      {root = restart_checkpoints, journal = restart_journal}
    val restart_core = case restart_completed of
        hhEvalCheckpoint.Complete checkpoint =>
          hhEvalCheckpoint.checkpoint_core checkpoint
      | _ => raise Fail "TASK28 final checkpoint is not complete"
    fun diagnostics_counts (result : hhLearnAssemble.result) :
        hhEvalCheckpoint.counts =
      let val fields = #diagnostics result in
        {candidates = #candidates fields, documents = #documents fields,
         observations = #observations fields,
         source_proofs = #source_proofs fields,
         witnesses = #witnesses fields}
      end
    fun certificate (result : hhLearnAssemble.result) =
      let
        val fields = #diagnostics result
        val key = #key fields
        val stable_key : hhLearnCache.compatibility_key =
          {canonical_digest = #canonical_digest key,
           canonical_schema = #canonical_schema key,
           extractor = #extractor key,
           variant_digest = #variant_digest key,
           hash_algorithm = #hash_algorithm key,
           hash_modulus = #hash_modulus key,
           kernel_schema = #kernel_schema key,
           raw_schema = #raw_schema key, policy = #policy key,
           constants = #constants key, revision = #revision key,
           view = NONE, epoch = NONE, generation = NONE}
        val artifact = hhLearnCache.assembled_artifact
          {key = stable_key,
           counts = hhLearn.nb_integer_model_counts (#model result)}
      in
        (#canonical_digest key,
         hhEvalCheckpoint.digest_text
           (Byte.bytesToString (hhLearnCache.encode_assembled artifact)))
      end
    val (production_canonical, production_model) =
      certificate production_assembled
    val (restart_canonical, restart_model) = certificate restart_assembled
    val changed_restart_input : hhEvalChronology.production_input =
      {suite = production_suite, inventory = production_inventory,
       evidence = [inactive_evidence, production_evidence],
       environment = changed_environment, context = context,
       compatibility = compatibility, theorems = production_theorems,
       expdir = reservation ^ "-task28-exp",
       isolations = restart_isolations,
       journals = [("bool", restart_journal)], reset_epoch = 0}
    val changed_certificate_rejected = Exn.capture (fn () =>
      hhEvalChronology.run_restarted_profiles
        {input = changed_restart_input, profiles = [knn_profile],
         storage = restart_storage, failpoint = fn _ => ()}) ()
    val changed_profile_rejected = Exn.capture (fn () =>
      hhEvalChronology.run_restarted_profiles
        {input = restart_input, profiles = [mepo_profile],
         storage = restart_storage, failpoint = fn _ => ()}) ()
    val changed_base_rejected = Exn.capture (fn () =>
      hhEvalChronology.run_restarted_profiles
        {input = restart_input, profiles = [knn_profile],
         storage = [{episode = "bool",
           base_root = reservation ^ "-empty-base",
           base_theories = ["min"],
           checkpoint_root = restart_checkpoints}],
         failpoint = fn _ => ()}) ()
    val changed_epoch_input : hhEvalChronology.production_input =
      {suite = production_suite, inventory = production_inventory,
       evidence = [inactive_evidence, production_evidence],
       environment = environment, context = context,
       compatibility = compatibility, theorems = production_theorems,
       expdir = reservation ^ "-task28-exp",
       isolations = restart_isolations,
       journals = [("bool", restart_journal)], reset_epoch = 1}
    val changed_epoch_rejected = Exn.capture (fn () =>
      hhEvalChronology.run_restarted_profiles
        {input = changed_epoch_input, profiles = [knn_profile],
         storage = restart_storage, failpoint = fn _ => ()}) ()
    fun same_boundary wanted actual = case (wanted, actual) of
          (hhEvalCheckpoint.AfterFirstOutcome,
           hhEvalCheckpoint.AfterFirstOutcome) => true
        | (hhEvalCheckpoint.AfterSecondOutcome,
           hhEvalCheckpoint.AfterSecondOutcome) => true
        | (hhEvalCheckpoint.AfterStoreCommit,
           hhEvalCheckpoint.AfterStoreCommit) => true
        | (hhEvalCheckpoint.AfterCheckpointSync,
           hhEvalCheckpoint.AfterCheckpointSync) => true
        | (hhEvalCheckpoint.AfterJournalSync,
           hhEvalCheckpoint.AfterJournalSync) => true
        | (hhEvalCheckpoint.AfterCompletionPublish,
           hhEvalCheckpoint.AfterCompletionPublish) => true
        | _ => false
    fun saw_boundary wanted = List.exists (same_boundary wanted)
      (!restart_boundaries)
    fun selected_records records = map (fn record => case record of
        hhEval.TrainingRecord {first, second, ...} =>
          (#selected_premise_digest (#provenance first),
           #selected_premise_digest (#provenance second))
      | _ => raise Fail "unexpected historical chronology record") records
    fun exited code status = case status of
        Posix.Process.W_EXITSTATUS actual => Word8.toInt actual = code
      | Posix.Process.W_EXITED => code = 0
      | _ => false
    fun require_exit label expected status =
      if exited expected status then () else
      let
        val actual = case status of
            Posix.Process.W_EXITSTATUS code =>
              "exit " ^ Int.toString (Word8.toInt code)
          | Posix.Process.W_EXITED => "exit 0"
          | Posix.Process.W_SIGNALED signal => "signal " ^
              SysWord.toString (Posix.Signal.toWord signal)
          | Posix.Process.W_STOPPED signal => "stopped " ^
              SysWord.toString (Posix.Signal.toWord signal)
      in raise Fail ("TASK28 " ^ label ^ ": expected exit " ^
        Int.toString expected ^ ", actual " ^ actual) end
    fun run_fixture path input theories storage boundary occurrence guard =
      let
        val digest = hhEvalRestartFixture.write_request
          {path = path, input = input, theories = theories,
           storage = storage, boundary = boundary,
           occurrence = occurrence, guard = guard}
        val executable = join hhSelftestDirectory.repository_directory
          "eval-restart-process.exe"
        val hammer = path ^ "-hammer"
        val scratch = path ^ "-scratch"
        val _ = hhPosixFS.ensure_directory hammer
        val _ = hhPosixFS.ensure_directory scratch
        val process_path = case OS.Process.getEnv "PATH" of
            SOME value => value | NONE => "/usr/bin:/bin"
        (* A native export accepts Poly runtime options at startup.  All
           allocation and fixture serialization precede fork; the child
           only execs, so it cannot run HOL on an inherited GC heap. *)
        val execute =
          (executable, [executable, "--gcthreads=1", "--maxheap", "4096"],
           ["HHEVAL_PRODUCTION_REQUEST=" ^ path,
            "HHEVAL_PRODUCTION_DIGEST=" ^ digest,
            "HOL4_HAMMER_DIR=" ^ hammer, "HOL4_SCRATCH=" ^ scratch,
            "HOLDIR=" ^ Globals.HOLDIR,
            "PATH=" ^ process_path])
        val action = case boundary of NONE => "resume"
          | SOME value => "crash/" ^
              (case value of
                   hhEvalCheckpoint.AfterFirstOutcome => "first"
                 | hhEvalCheckpoint.AfterSecondOutcome => "second"
                 | hhEvalCheckpoint.AfterStoreCommit => "store"
                 | hhEvalCheckpoint.AfterCheckpointSync => "checkpoint"
                 | hhEvalCheckpoint.AfterJournalSync => "journal"
                 | hhEvalCheckpoint.AfterCompletionPublish => "complete") ^
              "/occurrence=" ^ Int.toString occurrence
      in hhSelftestDirectory.supervised_exec
        {command = execute, timeout = Time.fromSeconds 300,
         label = "TASK28 " ^ path ^ " " ^ action, started = fn _ => (),
         cleanup = fn () => List.app remove_tree [path, hammer, scratch]}
      end
    fun crash_case_at occurrence (label, boundary) =
      let
        val prefix = reservation ^ "-task28-crash-" ^ label
        val store = prefix ^ "-store"
        val cache = prefix ^ "-cache"
        val journal = prefix ^ ".journal"
        val checkpoints = prefix ^ "-checkpoints"
        val expdir = prefix ^ "-exp"
        val isolated = hhEvalView.isolation
          {store_root = store, store_id = "task28-crash-" ^ label,
           store_access = hhEvalView.ReadWrite, cache_root = cache,
           cache_access = hhEvalView.ReadWrite}
        val static = hhEvalView.isolation
          {store_root = prefix ^ "-static-store",
           store_id = "task28-crash-static-" ^ label,
           store_access = hhEvalView.ReadOnly,
           cache_root = prefix ^ "-static-cache",
           cache_access = hhEvalView.ReadWrite}
        fun input_for selected_journal : hhEvalChronology.production_input =
          {suite = production_suite, inventory = production_inventory,
           evidence = [inactive_evidence, production_evidence],
           environment = environment, context = context,
           compatibility = compatibility, theorems = production_theorems,
           expdir = expdir,
           isolations = [("bool", {static = static,
             incremental = isolated})],
           journals = [("bool", selected_journal)], reset_epoch = 0}
        fun storage_for root = [{episode = "bool",
          base_root = reservation ^ "-empty-base", base_theories = [],
          checkpoint_root = root}]
        val crashed = run_fixture (prefix ^ "-request") (input_for journal)
          [production_theory] (storage_for checkpoints)
          (SOME boundary) occurrence NONE
        val _ = require_exit (label ^ " crash") 28 crashed
        fun rejects_completed_head () =
          let
            val head = case hhEvalCheckpoint.recover
                {root = checkpoints, journal = journal} of
                hhEvalCheckpoint.Complete checkpoint => checkpoint
              | _ => raise Fail "TASK28 later store crash has no completed HEAD"
            val original = hhEvalCheckpoint.checkpoint_core head
            val committed = hhLearnAssemble.read_committed
              (hhEvalView.assemble_store_handle
                (valOf (hhEvalView.store_read_handle isolated)))
            val _ = if #ordinal original = occurrence - 2 andalso
              #generation committed = #committed_generation original + 1
              then () else raise Fail "TASK28 did not reach HEAD plus one"
            fun changed value =
              (if String.sub (value, 0) = #"0" then "1" else "0") ^
              String.extract (value, 1, NONE)
            fun reject label =
              let
                val counts = #counts original
                val altered_counts : hhEvalCheckpoint.counts =
                  {candidates = #candidates counts,
                   documents = #documents counts + 1,
                   observations = #observations counts,
                   source_proofs = #source_proofs counts,
                   witnesses = #witnesses counts}
                val core : hhEvalCheckpoint.core =
                  {episode = #episode original, ordinal = #ordinal original,
                   goal = #goal original, measured = #measured original,
                   previous = #previous original,
                   reset_epoch = #reset_epoch original,
                   model_generation = #model_generation original,
                   committed_generation = #committed_generation original,
                   committed_digest = if label = "committed" then
                     changed (#committed_digest original)
                     else #committed_digest original,
                   manifest_digest = #manifest_digest original,
                   stream_digest = #stream_digest original,
                   measured_digest = #measured_digest original,
                   source_order_digest = #source_order_digest original,
                   canonical_digest = if label = "canonical" then
                     changed (#canonical_digest original)
                     else #canonical_digest original,
                   model_digest = if label = "model" then
                     changed (#model_digest original)
                     else #model_digest original,
                   ranking_digest = #ranking_digest original,
                   storage_id = #storage_id original,
                   counts = if label = "counts" then altered_counts
                     else #counts original, identities = #identities original,
                   journal_prefix_bytes = #journal_prefix_bytes original,
                   journal_prefix_digest = #journal_prefix_digest original}
                val prepared = hhEvalCheckpoint.prepare core
                fun line original_line =
                  let
                    val entry = case hhEval.parse_journal_record
                        original_line of
                        hhEval.TrainingRecord entry => entry
                      | _ => raise Fail "TASK28 HEAD contains historical data"
                    val old = hhEval.paired_transition_fields
                      (#transition entry)
                    val fields : hhEval.transition_fields =
                      {goal_id = #goal_id old, condition = #condition old,
                       reset_epoch = #reset_epoch old,
                       previous_model_generation =
                         #previous_model_generation old,
                       model_generation = #model_generation old,
                       committed_generation = #committed_generation old,
                       committed_digest = #committed_digest core,
                       transition_digest = #transition_digest old,
                       checkpoint_digest =
                         hhEvalCheckpoint.prepared_digest prepared,
                       queue_status = #queue_status old,
                       ready_status = #ready_status old,
                       commit_status = #commit_status old,
                       timing = #timing old, complete = #complete old}
                    val altered : hhEval.training_journal_entry =
                      {first = #first entry, second = #second entry,
                       transition = hhEval.paired_transition
                         {first = #first entry, second = #second entry} fields}
                  in hhEval.encode_training_journal_line altered end
                val altered = hhEvalCheckpoint.seal prepared
                  (map line (hhEvalCheckpoint.checkpoint_lines head))
                val root = prefix ^ "-bad-head-" ^ label
                val bad_journal = root ^ ".journal"
                val _ = hhEvalCheckpoint.publish_prepared
                  {root = root, checkpoint = altered}
                val _ = hhEvalCheckpoint.publish_journal
                  {root = root, path = bad_journal, checkpoint = altered}
                val _ = hhEvalCheckpoint.publish_complete
                  {root = root, journal = bad_journal, checkpoint = altered}
                val store_before = hhPosixFS.read_text (join store "state")
                val journal_before = hhPosixFS.read_text bad_journal
                val result = Exn.capture (fn () =>
                  hhEvalChronology.run_restarted_profiles
                    {input = input_for bad_journal, profiles = [knn_profile],
                     storage = storage_for root, failpoint = fn _ => ()}) ()
                val unchanged = hhPosixFS.read_text (join store "state") =
                  store_before andalso hhPosixFS.read_text bad_journal =
                    journal_before
                val expected_reason = if label = "committed" then
                    "chronological checkpoint/store certificate mismatch"
                  else "chronological checkpoint model certificate mismatch"
                val _ = List.app remove_tree [root, bad_journal]
              in unchanged andalso
                (case result of Exn.Exn (Fail reason) =>
                    reason = expected_reason
                  | _ => false) end
          in List.all reject ["committed", "canonical", "model", "counts"] end
        val head_certificates_rejected = if occurrence = 1 then true else
          rejects_completed_head ()
        val resumed = run_fixture (prefix ^ "-request") (input_for journal)
          [production_theory] (storage_for checkpoints) NONE 1 NONE
        val _ = require_exit (label ^ " resume") 0 resumed
        val records = hhEval.read_journal_records journal
        val assembled = assembled_final isolated
          ("task28-crash-certificate-" ^ label)
        val recovered = hhEvalCheckpoint.recover
          {root = checkpoints, journal = journal}
        val (crash_canonical, crash_model) = certificate assembled
        val equal = exited 28 crashed andalso exited 0 resumed andalso
          head_certificates_rejected andalso
          length records = 32 andalso
          selected_records records = selected_records production_records
          andalso hhLearnData.encode_evidence (#evidence assembled) =
            hhLearnData.encode_evidence (#evidence production_assembled)
          andalso hhLearn.nb_integer_model_counts (#model assembled) =
            hhLearn.nb_integer_model_counts (#model production_assembled)
          andalso (case recovered of
              hhEvalCheckpoint.Complete checkpoint =>
                let val core = hhEvalCheckpoint.checkpoint_core checkpoint in
                  #ordinal core = 31 andalso
                  #canonical_digest core = crash_canonical andalso
                  crash_canonical = production_canonical andalso
                  #model_digest core = crash_model andalso
                  crash_model = production_model andalso
                  #counts core = diagnostics_counts assembled andalso
                  #ranking_digest core = #ranking_digest restart_core andalso
                  #manifest_digest core = #manifest_digest restart_core
                end
            | _ => false)
        val _ = List.app remove_tree
          [store, cache, journal, checkpoints, expdir,
           prefix ^ "-static-store", prefix ^ "-static-cache"]
      in equal end
    val crash_boundaries =
      [("first", hhEvalCheckpoint.AfterFirstOutcome),
       ("second", hhEvalCheckpoint.AfterSecondOutcome),
       ("store", hhEvalCheckpoint.AfterStoreCommit),
       ("checkpoint", hhEvalCheckpoint.AfterCheckpointSync),
       ("journal", hhEvalCheckpoint.AfterJournalSync),
       ("complete", hhEvalCheckpoint.AfterCompletionPublish)]
    fun fixture_codec_cases () =
      let
        val prefix = reservation ^ "-task28-codec"
        val request = prefix ^ "-request"
        val static = hhEvalView.isolation
          {store_root = prefix ^ "-static-store", store_id = "codec-static",
           store_access = hhEvalView.ReadOnly,
           cache_root = prefix ^ "-static-cache",
           cache_access = hhEvalView.ReadWrite}
        val incremental = hhEvalView.isolation
          {store_root = prefix ^ "-store", store_id = "codec-incremental",
           store_access = hhEvalView.ReadWrite,
           cache_root = prefix ^ "-cache", cache_access = hhEvalView.ReadWrite}
        val input : hhEvalChronology.production_input =
          {suite = production_suite, inventory = production_inventory,
           evidence = [inactive_evidence, production_evidence],
           environment = environment, context = context,
           compatibility = compatibility, theorems = production_theorems,
           expdir = prefix ^ "-exp",
           isolations = [("bool", {static = static,
             incremental = incremental})],
           journals = [("bool", prefix ^ ".journal")], reset_epoch = 0}
        val digest = hhEvalRestartFixture.write_request
          {path = request, input = input, theories = [production_theory],
           storage = [{episode = "bool",
             base_root = reservation ^ "-empty-base", base_theories = [],
             checkpoint_root = prefix ^ "-checkpoints"}],
           boundary = NONE, occurrence = 1, guard = NONE}
        val original = hhPosixFS.read_text request
        val _ = hhEvalRestartFixture.validate_request
          {path = request, digest = digest}
        val value = JSONParser.parse (JSONParser.openString original)
        fun replace name replacement (JSON.OBJECT fields) = JSON.OBJECT
              (map (fn (key, old) =>
                (key, if key = name then replacement else old)) fields)
          | replace _ _ _ = raise Fail "codec fixture object expected"
        fun reject encoded expected_reason supplied_digest =
          let
            val _ = write_file request encoded
            val result = Exn.capture (fn () =>
              hhEvalRestartFixture.validate_request
                {path = request, digest = supplied_digest}) ()
          in
            case (result, expected_reason) of
                (Exn.Exn (Fail reason), SOME wanted) => reason = wanted
              | (Exn.Exn _, NONE) => true
              | _ => false
          end
        fun resealed altered reason =
          let val encoded = JSONPrinter.valueToString altered in
            reject encoded (SOME reason)
              (hhEvalCheckpoint.digest_text encoded)
          end
        val malformed = reject "[" NONE (hhEvalCheckpoint.digest_text "[")
        val transport = reject (original ^ " ")
          (SOME "restart fixture transport digest mismatch") digest
        val version = resealed
          (replace "schema" (JSON.STRING "unsupported") value)
          "restart fixture transport schema or canonical encoding mismatch"
        val suite = resealed
          (replace "suite" (JSON.STRING "bad-suite") value)
          "restart fixture suite or episode seal mismatch"
        val episodes = case value of JSON.OBJECT fields =>
            (case List.find (fn (key, _) => key = "episodes") fields of
                SOME (_, JSON.ARRAY (first :: rest)) => JSON.ARRAY
                  (replace "stream" (JSON.STRING "bad-stream") first :: rest)
              | _ => raise Fail "codec fixture episode missing")
          | _ => raise Fail "codec fixture object expected"
        val episode = resealed (replace "episodes" episodes value)
          "restart fixture suite or episode seal mismatch"
        val empty_selection = resealed
          (replace "episodes" (JSON.ARRAY []) value)
          "chronological selected episode set is empty"
        val selected_episode = case value of JSON.OBJECT fields =>
            (case List.find (fn (key, _) => key = "episodes") fields of
                SOME (_, JSON.ARRAY [selected]) => selected
              | _ => raise Fail "codec fixture episode missing")
          | _ => raise Fail "codec fixture object expected"
        val duplicate_selection = resealed
          (replace "episodes"
            (JSON.ARRAY [selected_episode, selected_episode]) value)
          "duplicate chronological selected episode: bool"
        val unknown_selection = resealed
          (replace "episodes" (JSON.ARRAY
            [replace "name" (JSON.STRING "not-selected")
              selected_episode]) value)
          "chronological selected episode is not in the suite"
        val environment = resealed
          (replace "environment" (JSON.STRING "bad-environment") value)
          "restart fixture captured environment mismatch"
        val numeric = resealed
          (replace "occurrence" (JSON.STRING "01") value)
          "restart fixture integer is not canonical"
        val boundary = resealed
          (replace "boundary" (JSON.STRING "unknown") value)
          "restart fixture boundary is unknown"
        fun guarded episode generation = replace "guard" (JSON.OBJECT
          [("episode", JSON.STRING episode),
           ("generation", JSON.STRING generation)]) value
        val negative_guard = resealed (guarded "bool" "~1")
          "restart fixture guard generation must be nonnegative"
        val missing_guard = resealed (guarded "missing" "1")
          "restart fixture guard episode missing"
        val excessive_guard = resealed (guarded "bool" "33")
          "restart fixture guard generation exceeds episode"
        val missing_isolation = resealed
          (replace "isolations" (JSON.ARRAY []) (guarded "bool" "1"))
          "restart fixture guard isolation missing"
        fun get name (JSON.OBJECT fields) =
              (case List.find (fn (key, _) => key = name) fields of
                  SOME (_, value) => value
                | NONE => raise Fail "codec fixture field missing")
          | get _ _ = raise Fail "codec fixture object expected"
        val unreadable_isolations = case get "isolations" value of
            JSON.ARRAY [isolation] => JSON.ARRAY
              [replace "incremental"
                (replace "store_access" (JSON.STRING "none")
                  (get "incremental" isolation)) isolation]
          | _ => raise Fail "codec fixture isolation missing"
        val unreadable_guard = resealed
          (replace "isolations" unreadable_isolations (guarded "bool" "1"))
          "restart fixture guard store is unreadable"
        (* A default suite with no qualifying episodes is still a valid
           transport. Only an explicit restriction rejects an empty set. *)
        val empty_theory = hhEvalChronology.theory
          {name = hhEvalChronology.theory_name production_theory,
           identity = hhEvalChronology.theory_identity production_theory,
           parents = hhEvalChronology.theory_parents production_theory,
           goals = []}
        val empty_suite = hhEvalChronology.select_suite
          (hhEvalChronology.seal_manifest [empty_theory])
        val empty_input : hhEvalChronology.production_input =
          {suite = empty_suite, inventory = #inventory input,
           evidence = #evidence input, environment = #environment input,
           context = #context input, compatibility = #compatibility input,
           theorems = [], expdir = #expdir input, isolations = [],
           journals = [], reset_epoch = #reset_epoch input}
        val empty_digest = hhEvalRestartFixture.write_request
          {path = request, input = empty_input, theories = [empty_theory],
           storage = [], boundary = NONE, occurrence = 1, guard = NONE}
        val _ = hhEvalRestartFixture.validate_request
          {path = request, digest = empty_digest}
        val outputs_absent = List.all preflight_path_absent
          [prefix ^ "-store", prefix ^ "-cache", prefix ^ "-static-store",
           prefix ^ "-static-cache", prefix ^ "-exp", prefix ^ ".journal",
           prefix ^ "-checkpoints"]
        val _ = OS.FileSys.remove request
      in malformed andalso transport andalso version andalso suite andalso
        episode andalso empty_selection andalso duplicate_selection andalso
        unknown_selection andalso environment andalso numeric andalso
        boundary andalso
        negative_guard andalso missing_guard andalso excessive_guard andalso
        missing_isolation andalso unreadable_guard andalso
        outputs_absent
      end
    val _ = expect "TASK28 exec transport rejects bad seals before store I/O"
      (fixture_codec_cases ())
    val crash_boundaries_ok = List.all (crash_case_at 1) crash_boundaries
    val later_store_boundary_ok = crash_case_at 2
      ("later-store", hhEvalCheckpoint.AfterStoreCommit)
    fun bad_certificate_cases () =
      let
        val prefix = reservation ^ "-task28-bad-certificate"
        val store = prefix ^ "-store"
        val cache = prefix ^ "-cache"
        val original_journal = prefix ^ ".journal"
        val original_root = prefix ^ "-checkpoints"
        val isolated = hhEvalView.isolation
          {store_root = store, store_id = "task28-bad-certificate",
           store_access = hhEvalView.ReadWrite, cache_root = cache,
           cache_access = hhEvalView.ReadWrite}
        val static = hhEvalView.isolation
          {store_root = prefix ^ "-static-store",
           store_id = "task28-bad-certificate-static",
           store_access = hhEvalView.ReadOnly,
           cache_root = prefix ^ "-static-cache",
           cache_access = hhEvalView.ReadWrite}
        fun input journal : hhEvalChronology.production_input =
          {suite = production_suite, inventory = production_inventory,
           evidence = [inactive_evidence, production_evidence],
           environment = environment, context = context,
           compatibility = compatibility, theorems = production_theorems,
           expdir = prefix ^ "-exp",
           isolations = [("bool", {static = static,
             incremental = isolated})],
           journals = [("bool", journal)], reset_epoch = 0}
        fun storage root = [{episode = "bool",
          base_root = reservation ^ "-empty-base", base_theories = [],
          checkpoint_root = root}]
        val crashed = run_fixture (prefix ^ "-request")
          (input original_journal) [production_theory]
          (storage original_root) (SOME hhEvalCheckpoint.AfterCheckpointSync)
          2 NONE
        val _ = require_exit "certificate crash" 28 crashed
        val (prior, pending) = case hhEvalCheckpoint.recover
            {root = original_root, journal = original_journal} of
            hhEvalCheckpoint.Pending {completed = SOME prior, pending} =>
              (prior, pending)
          | _ => raise Fail "TASK28 expected a pending second checkpoint"
        val original_core = hhEvalCheckpoint.checkpoint_core pending
        val original_lines = hhEvalCheckpoint.checkpoint_lines pending
        fun change_identity wanted replacement = map
          (fn (name, value) => if name = wanted then
              (name, replacement)
            else (name, value)) (#identities original_core)
        fun core model identities model_generation committed_generation :
            hhEvalCheckpoint.core =
          {episode = #episode original_core,
           ordinal = #ordinal original_core, goal = #goal original_core,
           measured = #measured original_core,
           previous = #previous original_core,
           reset_epoch = #reset_epoch original_core,
           model_generation = model_generation,
           committed_generation = committed_generation,
           committed_digest = #committed_digest original_core,
           manifest_digest = #manifest_digest original_core,
           stream_digest = #stream_digest original_core,
           measured_digest = #measured_digest original_core,
           source_order_digest = #source_order_digest original_core,
           canonical_digest = #canonical_digest original_core,
           model_digest = model,
           ranking_digest = #ranking_digest original_core,
           storage_id = #storage_id original_core,
           counts = #counts original_core, identities = identities,
           journal_prefix_bytes = #journal_prefix_bytes original_core,
           journal_prefix_digest = #journal_prefix_digest original_core}
        fun replace_once text old replacement =
          let
            val limit = String.size text - String.size old
            fun find index =
              if index > limit then raise Fail
                "TASK28 cannot locate view digest"
              else if String.substring
                (text, index, String.size old) = old then index
              else find (index + 1)
            val index = find 0
          in
            String.substring (text, 0, index) ^ replacement ^
            String.extract (text, index + String.size old, NONE)
          end
        val first_entry = case original_lines of
            line :: _ => (case hhEval.parse_journal_record line of
                hhEval.TrainingRecord entry => entry
              | _ => raise Fail "TASK28 pending line is historical")
          | [] => raise Fail "TASK28 pending measured unit has no line"
        val transition_fields = hhEval.paired_transition_fields
          (#transition first_entry)
        val bad_transition_fields : hhEval.transition_fields =
          {goal_id = #goal_id transition_fields,
           condition = #condition transition_fields,
           reset_epoch = #reset_epoch transition_fields,
           previous_model_generation =
             #previous_model_generation transition_fields,
           model_generation = #model_generation transition_fields,
           committed_generation = #committed_generation transition_fields,
           committed_digest = #committed_digest transition_fields,
           transition_digest = String.implode
             (List.tabulate (40, fn _ => #"8")),
           checkpoint_digest = #checkpoint_digest transition_fields,
           queue_status = #queue_status transition_fields,
           ready_status = #ready_status transition_fields,
           commit_status = #commit_status transition_fields,
           timing = #timing transition_fields,
           complete = #complete transition_fields}
        val bad_transition_entry : hhEval.training_journal_entry =
          {first = #first first_entry, second = #second first_entry,
           transition = hhEval.paired_transition
             {first = #first first_entry, second = #second first_entry}
             bad_transition_fields}
        val bad_transition_lines =
          hhEval.encode_training_journal_line bad_transition_entry ::
          List.drop (original_lines, 1)
        fun change_committed_digest
            (provenance : hhEvalView.provenance) : hhEvalView.provenance =
          {view = #view provenance, cutoff = #cutoff provenance,
           episode = #episode provenance, condition = #condition provenance,
           source_order = #source_order provenance,
           source_order_digest = #source_order_digest provenance,
           reset_epoch = #reset_epoch provenance,
           model_generation = #model_generation provenance,
           committed_generation = #committed_generation provenance,
           committed_digest = String.implode
             (List.tabulate (40, fn _ => #"7")),
           base_manifest = #base_manifest provenance,
           evidence_schema = #evidence_schema provenance,
           extractor = #extractor provenance,
           hash_regime = #hash_regime provenance,
           model_policy = #model_policy provenance,
           requested_filter = #requested_filter provenance,
           selected_premise_digest = #selected_premise_digest provenance,
           environment = #environment provenance,
           replay_scope = #replay_scope provenance,
           storage = #storage provenance, prover = #prover provenance,
           reconstruction = #reconstruction provenance,
           queue_status = #queue_status provenance,
           ready_status = #ready_status provenance,
           commit_status = #commit_status provenance,
           timing = #timing provenance}
        val bad_prior_second : hhEval.training_query =
          {cell = #cell (#second first_entry),
           provenance = change_committed_digest
             (#provenance (#second first_entry))}
        val bad_prior_entry : hhEval.training_journal_entry =
          {first = #first first_entry, second = bad_prior_second,
           transition = hhEval.paired_transition
             {first = #first first_entry, second = bad_prior_second}
             transition_fields}
        val bad_prior_lines =
          hhEval.encode_training_journal_line bad_prior_entry ::
          List.drop (original_lines, 1)
        val source_digest = #source_view
          (#view (#provenance (#first first_entry)))
        val wrong_digest = String.implode
          (List.tabulate (String.size source_digest, fn _ => #"f"))
        val wrong_view_lines = case original_lines of
            line :: rest => replace_once line source_digest wrong_digest :: rest
          | [] => []
        val bad_model = String.implode (List.tabulate (40, fn _ => #"9"))
        val base_identities = #identities original_core
        val variants =
          [("model", core bad_model base_identities
              (#model_generation original_core)
              (#committed_generation original_core), original_lines),
           ("schema", core (#model_digest original_core)
              (change_identity "evidence-schema" "hh-evidence-v999")
              (#model_generation original_core)
              (#committed_generation original_core), original_lines),
           ("policy", core (#model_digest original_core)
              (change_identity "model-policy" "wrong-policy")
              (#model_generation original_core)
              (#committed_generation original_core), original_lines),
           ("selection", core (#model_digest original_core)
              (change_identity "episodes" "wrong-selection")
              (#model_generation original_core)
              (#committed_generation original_core), original_lines),
           ("generation", core (#model_digest original_core)
              base_identities (#model_generation original_core + 1)
              (#committed_generation original_core + 1), original_lines),
           ("incomplete", core (#model_digest original_core)
              base_identities (#model_generation original_core)
              (#committed_generation original_core), []),
           ("view", core (#model_digest original_core)
              base_identities (#model_generation original_core)
              (#committed_generation original_core), wrong_view_lines),
           ("transition", core (#model_digest original_core)
              base_identities (#model_generation original_core)
              (#committed_generation original_core),
            bad_transition_lines),
           ("prior-digest", core (#model_digest original_core)
              base_identities (#model_generation original_core)
              (#committed_generation original_core), bad_prior_lines)]
        fun rejects (label, fields, lines) =
          let
            val root = prefix ^ "-" ^ label ^ "-root"
            val journal = prefix ^ "-" ^ label ^ ".journal"
            val checkpoint = hhEvalCheckpoint.seal
              (hhEvalCheckpoint.prepare fields) lines
            val _ = hhEvalCheckpoint.publish_prepared
              {root = root, checkpoint = prior}
            val _ = hhEvalCheckpoint.publish_journal
              {root = root, path = journal, checkpoint = prior}
            val _ = hhEvalCheckpoint.publish_complete
              {root = root, journal = journal, checkpoint = prior}
            val _ = hhEvalCheckpoint.publish_prepared
              {root = root, checkpoint = checkpoint}
            val _ = hhEvalCheckpoint.publish_journal
              {root = root, path = journal, checkpoint = checkpoint}
            val _ = hhEvalCheckpoint.publish_complete
              {root = root, journal = journal, checkpoint = checkpoint}
            val result = Exn.capture (fn () =>
              hhEvalChronology.run_restarted_profiles
                {input = input journal, profiles = [knn_profile],
                 storage = storage root, failpoint = fn _ => ()}) ()
            val _ = remove_tree root
            val _ = remove_tree journal
          in case result of Exn.Exn _ => true | _ => false end
        val rejected = exited 28 crashed andalso List.all rejects variants
        val _ = ignore (hhEvalChronology.run_restarted_profiles
          {input = input original_journal, profiles = [knn_profile],
           storage = storage original_root, failpoint = fn _ => ()})
        val writer = hhEvalView.open_store_writer
          (valOf (hhEvalView.store_write_handle isolated))
          {reset_epoch = 0, snapshot_generation = 0}
        val unrelated = hhLearnStore.commit writer
          {epoch = 0,
           operations = [hhLearnStore.upsert_fact_variant
             {compatibility = compatibility, fact = prior_record,
              document = hhLearnData.document_record prior_document,
              source_proof = NONE}],
           cancelled = fn () => false, attempts = 3,
           backoff = Time.zeroTime}
        val _ = hhLearnStore.close_writer writer
        val _ = case unrelated of
            hhLearnStore.Durable {sequence, ...} =>
              if sequence = 33 then () else raise Fail
                "TASK28 unrelated store transition has wrong generation"
          | hhLearnStore.NotDurable _ => raise Fail
              "TASK28 unrelated store transition was not durable"
        val unrelated_rejected = Exn.capture (fn () =>
          hhEvalChronology.run_restarted_profiles
            {input = input original_journal, profiles = [knn_profile],
             storage = storage original_root, failpoint = fn _ => ()}) ()
        val _ = List.app remove_tree
          [store, cache, original_journal, original_root, prefix ^ "-exp",
           prefix ^ "-static-store", prefix ^ "-static-cache"]
      in
        rejected andalso
        (case unrelated_rejected of Exn.Exn _ => true | _ => false)
      end
    val bad_certificates_rejected = bad_certificate_cases ()
    fun nonempty_base_restart_case () =
      let
        val prefix = reservation ^ "-task28-nonempty-base"
        val base_root = prefix ^ "-base"
        val generated = hhLearnBase.generate
          {context = context, theories = ["bool"],
           output_root = base_root}
        val _ = if #complete generated then () else raise Fail
          "TASK28 could not generate its nonempty ancestor base"
        val loaded = hhLearnBase.load
          {context = context, theories = ["bool"],
           base_root = base_root, delta = []}
        val base_hash = Theory.hash_in context "bool"
        val target_hash = Theory.hash_in context "list"
        val base_entry : hhTheoryInventory.entry =
          {name = "bool", source = NONE,
           object_stem = "/compiled corpus/boolTheory",
           data = "/compiled corpus/boolTheory.dat",
           hash = base_hash, parents = [], parent_closure = [],
           loadability = hhTheoryInventory.Certified}
        val base_theory = hhEvalChronology.theory_from_inventory base_entry
          {evidence = #evidence loaded, resolver = #resolver loaded}
        val base_goals = hhEvalChronology.theory_goals base_theory
        val base_theorems = map (fn goal =>
          let val binding = case List.find (fn row =>
              hhLearnData.fact_id_equal (#id row,
                hhLearnData.fact_record_id (hhEvalChronology.goal_fact goal)))
              (#resolver loaded) of
                  SOME row => row
                | NONE => raise Fail "TASK28 ancestor binding is missing"
          in (hhEvalChronology.goal_identity goal, #theorem binding) end)
          base_goals
        val target_theory = hhEvalChronology.theory
          {name = "list", identity = target_hash, parents = ["bool"],
           goals = preflight_list_goals}
        (* The full bool corpus seeds the list initial view and remains
           sealed ancestor evidence.  This fixture's transition under
           crash/restart is list; it does not reevaluate the bool episode. *)
        val full_suite = hhEvalChronology.select_suite
          (hhEvalChronology.seal_manifest [base_theory, target_theory])
        val suite = hhEvalChronology.restrict_suite full_suite ["list"]
        val _ = if suite_names suite = ["list"] andalso
          hhEvalChronology.suite_manifest_digest suite =
            hhEvalChronology.suite_manifest_digest full_suite andalso
          #selected_theories (hhEvalChronology.suite_report suite) = 1
          then () else raise Fail "TASK28 ancestor fixture selection mismatch"
        val inventory : hhTheoryInventory.manifest =
          {entries =
             [base_entry,
              {name = "list", source = NONE,
               object_stem = "/compiled corpus/listTheory",
               data = "/compiled corpus/listTheory.dat",
               hash = target_hash,
               parents = [{name = "bool", hash = base_hash}],
               parent_closure = [{name = "bool", hash = base_hash}],
               loadability = hhTheoryInventory.Certified}],
           coverage = {srcfiles = ["bool", "list"],
             dat_theories = ["bool", "list"],
             certified = ["bool", "list"], excluded = [],
             partial = false}}
        val target_scope = hhLearnData.fact_id_scope
          (hhLearnData.fact_record_id
            (hhEvalChronology.goal_fact (hd preflight_list_goals)))
        val target_compatibility = hhLearnData.compatibility
          {scope = target_scope, extractor = extractor,
           mode = true, witness = []}
        val target_environment = hhEvalView.environment
          {revisions = target_scope, extractor = extractor,
           mode = true, witness = [],
           selection_metadata =
             [("filter", "mash\n128"),
              ("policy", "phase4:\"fixed\"")]}
        val target_evidence = hhLearnData.evidence_set
          {compatibility = target_compatibility,
           facts = map hhEvalChronology.goal_fact preflight_list_goals,
           documents = map (hhLearnData.document_record o
             hhEvalChronology.goal_document) preflight_list_goals,
           source_proofs = [], observations = List.concat
             (map hhEvalChronology.goal_observations preflight_list_goals)}
        val target_theorems = ListPair.map
          (fn (goal, (_, theorem)) =>
            (hhEvalChronology.goal_identity goal, theorem))
          (preflight_list_goals, preflight_list_rows)
        fun isolated label =
          {static = hhEvalView.isolation
             {store_root = prefix ^ "-" ^ label ^ "-static-store",
              store_id = "task28-base-" ^ label ^ "-static",
              store_access = hhEvalView.ReadOnly,
              cache_root = prefix ^ "-" ^ label ^ "-static-cache",
              cache_access = hhEvalView.ReadWrite},
           incremental = hhEvalView.isolation
             {store_root = prefix ^ "-" ^ label ^ "-store",
              store_id = "task28-base-" ^ label,
              store_access = hhEvalView.ReadWrite,
              cache_root = prefix ^ "-" ^ label ^ "-cache",
              cache_access = hhEvalView.ReadWrite}}
        val uninterrupted_isolation = isolated "uninterrupted"
        val restarted_isolation = isolated "restarted"
        val episode_names = map
          (hhEvalChronology.theory_name o hhEvalChronology.episode_theory)
          (hhEvalChronology.suite_episodes suite)
        fun episode_isolation label list_pair name =
          if name = "list" then list_pair else isolated (label ^ "-" ^ name)
        fun episode_journal label list_journal name =
          if name = "list" then list_journal
          else prefix ^ "-" ^ label ^ "-" ^ name ^ ".journal"
        fun input label pair journal : hhEvalChronology.production_input =
          {suite = suite, inventory = inventory,
           evidence = [#evidence loaded, target_evidence],
           environment = target_environment, context = context,
           compatibility = target_compatibility,
           theorems = base_theorems @ target_theorems,
           expdir = prefix ^ "-" ^ label ^ "-exp",
           isolations = map (fn name =>
             (name, episode_isolation label pair name)) episode_names,
           journals = map (fn name =>
             (name, episode_journal label journal name)) episode_names,
           reset_epoch = 0}
        val uninterrupted_journal = prefix ^ "-uninterrupted.journal"
        val restarted_journal = prefix ^ "-restarted.journal"
        val uninterrupted_root = prefix ^ "-uninterrupted-checkpoints"
        val restarted_root = prefix ^ "-restarted-checkpoints"
        fun storage label root = map (fn name =>
          {episode = name, base_root = base_root,
           base_theories = if name = "list" then ["bool"] else [],
           checkpoint_root = if name = "list" then root
             else prefix ^ "-" ^ label ^ "-" ^ name ^ "-checkpoints"})
          episode_names
        val uninterrupted_input = input "uninterrupted"
          uninterrupted_isolation uninterrupted_journal
        val restarted_input = input "restarted" restarted_isolation
          restarted_journal
        val setup_events = Synchronized.var "nonempty prepared events" []
        fun setup_timing row = Synchronized.change setup_events
          (fn rows => row :: rows)
        val legacy_setup = hhEvalChronology.validate_restarted_setup
          {input = uninterrupted_input, profiles = [knn_profile],
           storage = storage "uninterrupted" uninterrupted_root}
        val prepared = hhEvalChronology.prepare_restarted_common
          {input = uninterrupted_input, profiles = [knn_profile],
           base_roots = [("list", base_root)], artifact_workers = 2,
           timing = setup_timing}
        fun prepared_setup (input : hhEvalChronology.production_input,
                            selected_storage) =
          hhEvalChronology.validate_prepared_setup
            {prepared = prepared, storage = selected_storage,
             layout = {expdir = #expdir input, isolations = #isolations input,
               journals = #journals input, reset_epoch = #reset_epoch input},
             timing = setup_timing}
        exception SetupObserverFailure
        val setup_failure = Exn.capture (fn () =>
          hhEvalChronology.validate_prepared_setup
            {prepared = prepared,
             storage = storage "restarted" restarted_root,
             layout = {expdir = #expdir restarted_input,
               isolations = #isolations restarted_input,
               journals = #journals restarted_input, reset_epoch = 0},
             timing = fn row => if #phase row = "assembly-start" then
               raise SetupObserverFailure else ()}) ()
        val _ = expect "failed setup observer retires registered store writers"
          (case setup_failure of Exn.Exn SetupObserverFailure => true
           | _ => false)
        val reused = hhPreparation.map 2 prepared_setup
          [(uninterrupted_input, storage "uninterrupted" uninterrupted_root),
           (restarted_input, storage "restarted" restarted_root)]
        fun phase_count phase = length (List.filter
          (fn (row : hhEvalChronology.replay_timing) => #phase row = phase)
          (Synchronized.value setup_events))
        val _ = expect "prepared ancestor models match normal nonempty setup"
          (List.all (fn result => result = legacy_setup) reused andalso
           phase_count "ancestor-base-load" = 1 andalso
           phase_count "ancestor-base-reuse" = 2 andalso
           phase_count "assembly" = 2 andalso
           phase_count "initial-canonical-proof" = 1 andalso
           phase_count "assembly-initial-canonical-reuse" = 2)
        val _ = ignore (hhEvalChronology.run_restarted_profiles
          {input = uninterrupted_input, profiles = [knn_profile],
           storage = storage "uninterrupted" uninterrupted_root,
           failpoint = fn _ => ()})
        val crashed = run_fixture (prefix ^ "-request") restarted_input
          [base_theory, target_theory] (storage "restarted" restarted_root)
          (SOME hhEvalCheckpoint.AfterStoreCommit) 1 (SOME ("list", 1))
        val _ = require_exit "ancestor crash" 28 crashed
        val resumed = run_fixture (prefix ^ "-request") restarted_input
          [base_theory, target_theory] (storage "restarted" restarted_root)
          NONE 1 NONE
        val _ = require_exit "ancestor resume" 0 resumed
        fun final
            (pair : {static : hhEvalView.isolation,
                     incremental : hhEvalView.isolation}) label =
          assembled_oracle (#incremental pair) loaded target_environment
            target_compatibility preflight_list_goals
            (allowed_goals (base_goals @ preflight_list_goals))
            ("task28-base-final-" ^ label)
        val uninterrupted_model = final uninterrupted_isolation
          "uninterrupted"
        val restarted_model = final restarted_isolation "restarted"
        val uninterrupted_records = hhEval.read_journal_records
          uninterrupted_journal
        val restarted_records = hhEval.read_journal_records restarted_journal
        val uninterrupted_checkpoint = hhEvalCheckpoint.recover
          {root = uninterrupted_root, journal = uninterrupted_journal}
        val restarted_checkpoint = hhEvalCheckpoint.recover
          {root = restarted_root, journal = restarted_journal}
        fun checkpoint_core recovery = case recovery of
            hhEvalCheckpoint.Complete item =>
              hhEvalCheckpoint.checkpoint_core item
          | _ => raise Fail "TASK28 nonempty-base checkpoint is incomplete"
        val first_core = checkpoint_core uninterrupted_checkpoint
        val second_core = checkpoint_core restarted_checkpoint
        val first_query_has_base = case hd uninterrupted_records of
            hhEval.TrainingRecord {first, second, ...} =>
              #nfacts (#cell first) > 0 andalso #nfacts (#cell second) > 0
          | _ => false
        val equal = exited 28 crashed andalso exited 0 resumed andalso
          not (null base_goals) andalso first_query_has_base andalso
          length (hhLearnData.evidence_facts (#evidence uninterrupted_model))
            = length base_goals + length preflight_list_goals andalso
          #documents (#diagnostics uninterrupted_model) =
            length base_goals + length preflight_list_goals andalso
          #observations (#diagnostics uninterrupted_model) >=
            length preflight_list_goals andalso
          selected_records uninterrupted_records =
            selected_records restarted_records andalso
          hhLearnData.encode_evidence (#evidence uninterrupted_model) =
            hhLearnData.encode_evidence (#evidence restarted_model) andalso
          hhLearn.nb_integer_model_counts (#model uninterrupted_model) =
            hhLearn.nb_integer_model_counts (#model restarted_model) andalso
          #model_digest first_core = #model_digest second_core andalso
          #counts first_core = #counts second_core andalso
          #ranking_digest first_core = #ranking_digest second_core andalso
          #manifest_digest first_core = #manifest_digest second_core
        val _ = List.app (fn label => List.app (fn name =>
          if name = "list" then () else
            let
              val stem = prefix ^ "-" ^ label ^ "-" ^ name
            in List.app remove_tree
              [stem ^ ".journal", stem ^ "-checkpoints",
               stem ^ "-static-store", stem ^ "-static-cache",
               stem ^ "-store", stem ^ "-cache"] end)
          episode_names) ["uninterrupted", "restarted"]
        val _ = List.app remove_tree
          [base_root, uninterrupted_journal, restarted_journal,
           uninterrupted_root, restarted_root,
           prefix ^ "-uninterrupted-static-store",
           prefix ^ "-uninterrupted-static-cache",
           prefix ^ "-uninterrupted-store",
           prefix ^ "-uninterrupted-cache",
           prefix ^ "-restarted-static-store",
           prefix ^ "-restarted-static-cache",
           prefix ^ "-restarted-store", prefix ^ "-restarted-cache",
           prefix ^ "-uninterrupted-exp", prefix ^ "-restarted-exp"]
      in equal end
    val nonempty_base_restart_ok = nonempty_base_restart_case ()
    val cached_prefix = reservation ^ "-task28-cached-outcome"
    val cached_journal = cached_prefix ^ ".journal"
    val cached_root = cached_prefix ^ "-checkpoints"
    val cached_isolations =
      [("bool",
        {static = hhEvalView.isolation
           {store_root = cached_prefix ^ "-static-store",
            store_id = "task28-cached-static",
            store_access = hhEvalView.ReadOnly,
            cache_root = cached_prefix ^ "-static-cache",
            cache_access = hhEvalView.ReadWrite},
         incremental = hhEvalView.isolation
           {store_root = cached_prefix ^ "-store",
            store_id = "task28-cached-incremental",
            store_access = hhEvalView.ReadWrite,
            cache_root = cached_prefix ^ "-cache",
            cache_access = hhEvalView.ReadWrite}})]
    val cached_input : hhEvalChronology.production_input =
      {suite = production_suite, inventory = production_inventory,
       evidence = [inactive_evidence, production_evidence],
       environment = environment, context = context,
       compatibility = compatibility, theorems = production_theorems,
       expdir = cached_prefix ^ "-exp", isolations = cached_isolations,
       journals = [("bool", cached_journal)], reset_epoch = 0}
    val cached_goal = hd production_goals
    val cached_pair = #2 (hd cached_isolations)
    val cached_condition = hhEvalChronology.profile_condition mash_profile
    val cached_static_name = hhEvalChronology.condition_name
      hhEvalChronology.StaticProofs
      (hhEvalChronology.profile_id mash_profile)
    val cached_incremental_name = hhEvalChronology.condition_name
      hhEvalChronology.IncrementalHumanProofs
      (hhEvalChronology.profile_id mash_profile)
    val cached_cutoff : hhEvalView.cutoff =
      {ordinal = 0,
       identity = chronology_digest "phase4-cutoff-v1"
         ["bool", "0", hhEvalChronology.goal_identity cached_goal]}
    val cached_future = tl production_goals
    val cached_future_facts = map
      (hhLearnData.fact_record_id o hhEvalChronology.goal_fact) cached_future
    val cached_withheld = List.concat (map (map hhLearnData.observation_id o
      hhEvalChronology.goal_observations) production_goals)
    val cached_source_order = map hhEvalChronology.goal_identity
      production_goals
    fun cached_projection condition isolated = hhEvalView.project
      (hhEvalView.input
        {manifest = production_inventory,
         evidence = [inactive_evidence, production_evidence],
         candidate_inventory = [], available_facts = [],
         available_documents = [], permitted_observations = [],
         target_future_observations = cached_withheld,
         allowed = [], environment = environment, cutoff = cached_cutoff,
         target = SOME (hhLearnData.fact_record_id
           (hhEvalChronology.goal_fact cached_goal)),
         future = cached_future_facts, source_order = cached_source_order,
         episode = "bool", condition = condition, isolation = isolated})
    val cached_static_projection = cached_projection cached_static_name
      (#static cached_pair)
    val cached_incremental_projection = cached_projection
      cached_incremental_name (#incremental cached_pair)
    val cached_timing : hhEvalView.timing =
      {extraction_us = 0, cache_read_us = 0, cache_write_us = 0,
       queue_us = 0, ready_us = 0, commit_us = 0, cache_hits = 1,
       conversions = 0, bytes_read = 0, bytes_written = 0}
    val cached_selected = chronology_digest
      "hh-eval-selected-premises-v1" ["mash"]
    val cached_prover = case #engine cached_condition of
        hhEval.Prover name => name
      | _ => raise Fail "TASK28 cached fixture requires a one-shot prover"
    fun cached_dynamic () : hhEvalView.dynamic_provenance =
      {reset_epoch = 0, model_generation = 0, committed_generation = 0,
       committed_digest = hhLearnStore.initial_digest,
       evidence_schema = "hh-evidence-v" ^
         Int.toString hhLearnData.codec_version,
       extractor = extractor, hash_regime = "mlFeature-int-v1",
       model_policy = hhLearn.training_policy_schema,
       requested_filter = "mash",
       selected_premise_digest = cached_selected, prover = cached_prover,
       reconstruction = "metis-checked", queue_status = "dequeued",
       ready_status = "ready", commit_status = "durable",
       timing = cached_timing}
    val cached_static_provenance = hhEvalView.provenance
      cached_static_projection (cached_dynamic ())
    val cached_incremental_provenance = hhEvalView.provenance
      cached_incremental_projection (cached_dynamic ())
    fun cached_cell condition szs recon_ok : hhEval.journal_entry =
      {run = "task28-cached", thy = "bool",
       thm = #1 (hd production_rows),
       goal_id = hhEvalChronology.goal_journal_id cached_goal,
       cond = condition, regime = #regime cached_condition,
       selector = #selector cached_condition,
       engine = #engine cached_condition, ho = SOME false,
       fresh = SOME false, prover = cached_prover,
       prover_version = SOME "cached-fixture", nfacts = 0,
       timeout = #timeout cached_condition, szs = szs, t_prover = 0.0,
       axioms_used = if recon_ok then SOME [] else NONE,
       recon_ok = SOME recon_ok,
       recon_method = if recon_ok then SOME "metis" else NONE,
       t_recon = if recon_ok then SOME 0.0 else NONE,
       stac = if recon_ok then SOME "metis_tac []" else NONE,
       error = NONE, stop = NONE, t_total = NONE, winner = NONE,
       slices = []}
    val cached_first : hhEval.training_query =
      {cell = cached_cell cached_static_name "GaveUp" false,
       provenance = cached_static_provenance}
    val cached_second : hhEval.training_query =
      {cell = cached_cell cached_incremental_name "Theorem" true,
       provenance = cached_incremental_provenance}
    val cached_transition_digest = chronology_digest
      "phase4-learning-transition-v1"
      (hhEvalChronology.goal_identity cached_goal ::
       Listsort.sort String.compare (map
         (hhLearnData.observation_id_canonical o hhLearnData.observation_id)
         (hhEvalChronology.goal_observations cached_goal)))
    val cached_transition = hhEval.paired_transition
      {first = cached_first, second = cached_second}
      {goal_id = hhEvalChronology.goal_journal_id cached_goal,
       condition = cached_incremental_name, reset_epoch = 0,
       previous_model_generation = 0, model_generation = 0,
       committed_generation = 0,
       committed_digest = hhLearnStore.initial_digest,
       transition_digest = cached_transition_digest,
       checkpoint_digest = chronology_digest
         "task28-missing-checkpoint-v1" [],
       queue_status = "dequeued", ready_status = "ready",
       commit_status = "pending", timing = cached_timing,
       complete = false}
    val cached_entry : hhEval.training_journal_entry =
      {first = cached_first, second = cached_second,
       transition = cached_transition}
    val cached_line = hhEval.encode_training_journal_line cached_entry
    val _ = write_file cached_journal (cached_line ^ "\n")
    val matching_cached_success = case
        hhEval.parse_journal_record cached_line of
        record as hhEval.TrainingRecord
          {first, second = {cell, provenance}, transition} =>
          #goal_id cell = hhEvalChronology.goal_journal_id cached_goal andalso
          #cond cell = cached_incremental_name andalso
          #selector cell = #selector cached_condition andalso
          #engine cell = #engine cached_condition andalso
          #goal_id (#cell first) =
            hhEvalChronology.goal_journal_id cached_goal andalso
          #cond (#cell first) = cached_static_name andalso
          #view (#provenance first) =
            hhEvalView.projection_digests cached_static_projection andalso
          #view provenance =
            hhEvalView.projection_digests cached_incremental_projection andalso
          #cutoff provenance = cached_cutoff andalso
          #episode provenance = "bool" andalso
          #condition provenance = cached_incremental_name andalso
          #source_order provenance = cached_source_order andalso
          #requested_filter provenance = "mash" andalso
          #prover provenance = cached_prover andalso
          #model_generation provenance = 0 andalso
          #committed_digest provenance = hhLearnStore.initial_digest andalso
          #szs cell = "Theorem" andalso #fresh cell = SOME false andalso
          #recon_ok cell = SOME true andalso
          not (hhEval.training_record_complete record) andalso
          not (#complete (hhEval.paired_transition_fields transition))
      | _ => false
    val cached_outcome_rejected = Exn.capture (fn () =>
      hhEvalChronology.run_restarted_profiles
        {input = cached_input, profiles = [mash_profile],
         storage = [{episode = "bool",
           base_root = reservation ^ "-empty-base", base_theories = [],
           checkpoint_root = cached_root}], failpoint = fn _ => ()}) ()
    val cached_outcome_cannot_advance = matching_cached_success andalso
      (case cached_outcome_rejected of Exn.Exn _ => true | _ => false)
      andalso not (OS.FileSys.access
        (join (cached_prefix ^ "-store") "state", []))
      andalso hhPosixFS.read_text cached_journal = cached_line ^ "\n"
    val _ = List.app remove_tree
      [cached_journal, cached_root, cached_prefix ^ "-static-store",
       cached_prefix ^ "-static-cache", cached_prefix ^ "-store",
       cached_prefix ^ "-cache", cached_prefix ^ "-exp"]
    val nonempty_production_rejected = Exn.capture (fn () =>
      hhEvalChronology.run_production_profiles
        {input = production_input, profiles = [knn_profile]}) ()
    fun raised (Exn.Exn _) = true
      | raised _ = false
    val _ = expect "explicit cell converts a ranking exception to Error"
      (#szs explicit_error_cell = "Error" andalso
       isSome (#error explicit_error_cell))
    val _ = expect "captured candidate order exposes its sealed binding"
      (captured_ranking = [captured_missing_name])
    val _ = expect "captured ranking rejects a rebound theorem binding"
      (raised captured_ranker_rebound)
    val _ = expect "prepared bindings preserve captured selector parity"
      (List.all (fn ranker =>
        hhLearn.rank_training ranker
          {goal = captured_goal, goal_features = captured_features,
           filter = "none", n = 1} = captured_ranking)
        [prepared_ranker, alias_ranker])
    val _ = expect "prepared bindings reject duplicates and identity changes"
      (raised prepared_duplicate andalso raised prepared_rebound andalso
       raised prepared_wrong_view andalso raised prepared_missing)
    val _ = expect "restart timings identify recovery query and assembly"
      (List.all (fn item => #elapsed_us item >= 0) (!restart_timings) andalso
       List.all (fn phase => List.exists (fn item =>
         #phase item = phase andalso #episode item = "bool" andalso
         #ordinal item = 0) (!restart_timings))
         ["recovery", "query/static-proof/knn-control-128",
          "query/incremental-human/knn-control-128", "store-commit"] andalso
       List.exists (fn item => #phase item = "assembly" andalso
         #episode item = "bool" andalso #ordinal item = 1) (!restart_timings))
    val _ = expect "restart assembly exposes bounded component intervals"
      (List.all (fn phase => List.exists (fn item =>
         #phase item = "assembly-" ^ phase andalso #episode item = "bool"
         andalso #ordinal item = 1) (!restart_timings))
         ["delta-validation", "expected-merge", "evidence-merge",
          "canonical-verification", "training-views",
          "assembled-identity", "assembled-path", "model-metadata",
          "assembled-probe-restore", "training-counts", "retention"])
    val _ = expect "explicit execution resolves a nonambient sealed premise"
      (#szs captured_missing_cell = "RunFailure" andalso
       #nfacts captured_missing_cell = 1)
    val _ = expect "explicit execution rejects a rebound premise name"
      (#szs captured_rebound_cell = "Error" andalso
       isSome (#error captured_rebound_cell))
    val _ = expect "a stale production journal leaves its store unopened"
      (raised stale_journal_rejected andalso stale_left_store_unopened)
    val _ = expect
      "invalid production isolation policy leaves every output unopened"
      (raised production_policy_rejected andalso
       policy_left_outputs_unopened)
    val _ = expect
      "an occupied later store leaves the earlier store and outputs unopened"
      (raised occupied_later_store_rejected andalso
       bad_later_left_earlier_unopened)
    val _ = expect "production rejects a mismatched sealed inventory"
      (raised mismatched_inventory_rejected)
    val _ = expect "production rejects an incomplete theorem binding set"
      (raised missing_theorem_rejected)
    val _ = expect "production rejects missing final-goal evidence"
      (raised missing_final_evidence_rejected)
    val _ = expect "production returns exactly one episode"
      (length production_results = 1)
    val _ = expect "production episode contains exactly 32 paired cells"
      (length (hhEvalChronology.result_entries (hd production_results)) = 32)
    val _ = expect "production appends exactly 32 paired journal records"
      (length production_records = 32)
    val _ = expect
      "restarted production has identical rankings and idempotent resume"
      (length restart_records = 32 andalso
       List.all saw_boundary
         [hhEvalCheckpoint.AfterFirstOutcome,
          hhEvalCheckpoint.AfterSecondOutcome,
          hhEvalCheckpoint.AfterStoreCommit,
          hhEvalCheckpoint.AfterCheckpointSync,
          hhEvalCheckpoint.AfterJournalSync,
          hhEvalCheckpoint.AfterCompletionPublish] andalso
       selected_records restart_records = selected_records production_records
       andalso
       (case (restart_summaries, resumed_summaries) of
            ([first], [second]) =>
              #next_ordinal first = 32 andalso
              #completed_units first = 32 andalso
              #recovered_ordinal second = 31 andalso
              #next_ordinal second = 32 andalso
              #completed_units second = 0 andalso
              #committed_generation first =
                #committed_generation second andalso
              #committed_digest first = #committed_digest second andalso
              #checkpoint_digest first = #checkpoint_digest second
          | _ => false))
    val _ = expect
      ("restarted production preserves canonical model/count/manifest " ^
       "certificates")
      (hhLearnData.encode_evidence (#evidence production_assembled) =
         hhLearnData.encode_evidence (#evidence restart_assembled) andalso
       hhLearn.nb_integer_model_counts (#model production_assembled) =
         hhLearn.nb_integer_model_counts (#model restart_assembled) andalso
       #counts restart_core = diagnostics_counts restart_assembled andalso
       #canonical_digest restart_core = restart_canonical andalso
       restart_canonical = production_canonical andalso
       #model_digest restart_core = restart_model andalso
       restart_model = production_model andalso
       #manifest_digest restart_core =
         hhEvalChronology.suite_manifest_digest production_suite andalso
       crash_boundaries_ok andalso
       later_store_boundary_ok andalso
       bad_certificates_rejected andalso
       nonempty_base_restart_ok andalso
       cached_outcome_cannot_advance andalso
       (case changed_certificate_rejected of
            Exn.Exn _ => true
          | _ => false) andalso
       (case changed_profile_rejected of Exn.Exn _ => true | _ => false)
       andalso
       (case changed_base_rejected of Exn.Exn _ => true | _ => false)
       andalso
       (case changed_epoch_rejected of Exn.Exn _ => true | _ => false))
    val _ = expect "every appended production record is complete"
      (List.all hhEval.training_record_complete production_records)
    val _ = expect "production durably creates its incremental store"
      (OS.FileSys.access (production_state, []))
    val _ = expect "production rejects a nonempty rerun"
      (raised nonempty_production_rejected)
    fun result_named name = case List.find (fn result =>
        hhEvalChronology.theory_name (hhEvalChronology.episode_theory
          (hhEvalChronology.result_episode result)) = name) runner_results of
        SOME result => result
      | NONE => raise Fail ("TASK27 chronology result is missing: " ^ name)
    val parent_result = result_named "runner_parent"
    val child_result = result_named "runner_child"
    fun count_event predicate events = length (List.filter predicate events)
    fun is_unmeasured (hhEvalChronology.AppliedUnmeasured _) = true
      | is_unmeasured _ = false
    fun is_queried (hhEvalChronology.Queried _) = true
      | is_queried _ = false
    fun snapshot_present wanted = List.exists (fn snapshot =>
      snapshot = wanted) (!initial_snapshots)
    val expected_entries = foldl (fn (episode, total) =>
      total + foldl (fn (goal, count) => count + length (List.filter
        (fn profile => hhEvalChronology.profile_applies profile goal)
        hhEvalChronology.standard_profiles)) 0
        (hhEvalChronology.episode_measured_goals episode)) 0 runner_episodes
    val all_entries = List.concat
      (map hhEvalChronology.result_entries runner_results)
    val _ = expect
      "paired chronology isolates episodes and applies every predecessor"
      (#qualifying_theories runner_report = 2 andalso
       #selected_theories runner_report = 2 andalso
       #reduced runner_report andalso length runner_results = 2 andalso
       hhEvalChronology.manifest_order runner_manifest =
         ["runner_parent", "runner_child"] andalso
       !query_sentinels andalso !matched_arrivals andalso
       !unmeasured_advances = 5 andalso
       (case duplicate_isolation_rejected of
            Exn.Exn _ => true
          | _ => false) andalso
       (case readonly_isolation_rejected of
            Exn.Exn _ => true
          | _ => false) andalso
       (case writable_static_rejected of
            Exn.Exn _ => true
          | _ => false) andalso
       (case mismatched_projection_rejected of
            Exn.Exn _ => true
          | _ => false) andalso
       count_event is_unmeasured
         (hhEvalChronology.result_trace parent_result) = 3 andalso
       count_event is_unmeasured
         (hhEvalChronology.result_trace child_result) = 2 andalso
       count_event is_queried
         (hhEvalChronology.result_trace parent_result) = 32 andalso
       count_event is_queried
         (hhEvalChronology.result_trace child_result) = 128 andalso
       snapshot_present ("runner_parent", 0, 0) andalso
       snapshot_present ("runner_child", 35, 32) andalso
       List.all (fn episode =>
         hhEvalChronology.episode_stream_digest episode <> "" andalso
         hhEvalChronology.episode_measured_digest episode <> "")
         runner_episodes andalso
       length (hhEvalChronology.episode_source_order
         (hhEvalChronology.result_episode parent_result)) = 35 andalso
       length (hhEvalChronology.episode_measured_goals
         (hhEvalChronology.result_episode parent_result)) = 32 andalso
       length (hhEvalChronology.episode_source_order
         (hhEvalChronology.result_episode child_result)) = 130 andalso
       length (hhEvalChronology.episode_measured_goals
         (hhEvalChronology.result_episode child_result)) = 128 andalso
       length all_entries = expected_entries andalso
       List.all (hhEval.training_record_complete o
         hhEval.TrainingRecord) all_entries andalso
       length (hhEvalChronology.view_candidates
         (hhEvalChronology.result_static_view parent_result)) = 35 andalso
       length (hhEvalChronology.view_observations
         (hhEvalChronology.result_static_view parent_result)) = 0 andalso
       length (hhEvalChronology.view_observations
         (hhEvalChronology.result_incremental_view parent_result)) = 32
       andalso
       length (hhEvalChronology.view_candidates
         (hhEvalChronology.result_static_view child_result)) = 165 andalso
       length (hhEvalChronology.view_observations
         (hhEvalChronology.result_static_view child_result)) = 32 andalso
       length (hhEvalChronology.view_observations
         (hhEvalChronology.result_incremental_view child_result)) = 162)
    val dependency_seed = List.tabulate (32, fn index =>
      chronology_goal "runner_dependencies" index true)
    val dependency_first = hd dependency_seed
    val dependency_second = hd (tl dependency_seed)
    val dependency_observation = observation "chronology-delayed-premise"
      (hhEvalChronology.goal_document dependency_first)
      [hhLearnData.fact_record_id
        (hhEvalChronology.goal_fact dependency_second)]
    val dependency_goal = hhEvalChronology.goal
      {theory = "runner_dependencies",
       journal_id = hhEvalChronology.goal_journal_id dependency_first,
       dep_number = hhEvalChronology.goal_dep_number dependency_first,
       qualified_name = hhEvalChronology.goal_qualified_name dependency_first,
       fact = hhEvalChronology.goal_fact dependency_first,
       document = hhEvalChronology.goal_document dependency_first,
       observations = [dependency_observation]}
    val dependency_goals = dependency_goal :: tl dependency_seed
    val dependency_evidence = hhLearnData.evidence_set
      {compatibility = compatibility,
       facts = map hhEvalChronology.goal_fact dependency_goals,
       documents = map (hhLearnData.document_record o
         hhEvalChronology.goal_document) dependency_goals,
       source_proofs = [], observations = List.concat
         (map hhEvalChronology.goal_observations dependency_goals)}
    val dependency_suite = hhEvalChronology.select_suite
      (hhEvalChronology.seal_manifest [hhEvalChronology.theory
        {name = "runner_dependencies", identity = "revision-dependencies",
         parents = [], goals = dependency_goals}])
    val dependency_hidden = ref false
    val dependency_visible = ref false
    fun dependency_query request =
      let
        val result = chronology_query_with dependency_evidence request
        val observations = hhEvalView.projection_observation_ids
          (#projection result)
        val id = hhLearnData.observation_id_canonical
          (hhLearnData.observation_id dependency_observation)
        val ordinal = #ordinal (#cutoff request)
        val _ = if #condition request =
            hhEvalChronology.IncrementalHumanProofs then
          if ordinal = 1 then dependency_hidden := not
            (List.exists (fn present => present = id) observations)
          else if ordinal = 2 then dependency_visible :=
            List.exists (fn present => present = id) observations
          else ()
        else ()
      in result end
    val dependency_results = hhEvalChronology.run_suite
      {suite = dependency_suite,
       isolations = [("runner_dependencies",
         {static = isolation_for "dependencies-static" hhEvalView.ReadOnly,
          incremental = isolation_for "dependencies-incremental"
            hhEvalView.ReadWrite})],
       query = dependency_query, advance = chronology_advance}
    val missing_dependency_evidence = hhLearnData.evidence_set
      {compatibility = compatibility,
       facts = map hhEvalChronology.goal_fact dependency_goals,
       documents = map (hhLearnData.document_record o
         hhEvalChronology.goal_document) dependency_goals,
       source_proofs = [], observations = []}
    val missing_visible_observation_rejected = Exn.capture (fn () =>
      hhEvalChronology.run_suite
        {suite = dependency_suite,
         isolations = [("runner_dependencies",
           {static = isolation_for "dependencies-static" hhEvalView.ReadOnly,
            incremental = isolation_for "dependencies-incremental"
              hhEvalView.ReadWrite})],
         query = chronology_query_with missing_dependency_evidence,
         advance = chronology_advance}) ()
    val _ = expect
      "chronology exposes proof observations only with all visible premises"
      (!dependency_hidden andalso !dependency_visible andalso
       (case missing_visible_observation_rejected of
            Exn.Exn _ => true | _ => false) andalso
       length dependency_results = 1 andalso
       length (hhEvalChronology.view_observations
         (hhEvalChronology.result_incremental_view
           (hd dependency_results))) = 32)
      in
        ()
      end
    val outcome = Exn.capture action ()
    val _ = cleanup ()
  in
    Exn.release outcome
  end
