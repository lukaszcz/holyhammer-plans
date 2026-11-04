signature hhEvalChronology =
sig
  datatype learning_condition = StaticProofs | IncrementalHumanProofs
  val condition_name : learning_condition -> string -> string

  type goal
  val goal :
    {theory : string, journal_id : string, dep_number : int,
     qualified_name : string, fact : hhLearnData.fact_record,
     document : hhLearnData.document_id,
     observations : hhLearnData.proof_observation list} -> goal
  val goal_theory : goal -> string
  val goal_journal_id : goal -> string
  val goal_identity : goal -> string
  val goal_dep_number : goal -> int
  val goal_qualified_name : goal -> string
  val goal_fact : goal -> hhLearnData.fact_record
  val goal_document : goal -> hhLearnData.document_id
  val goal_observations : goal -> hhLearnData.proof_observation list
  val goal_eligible : goal -> bool

  type theory
  val theory :
    {name : string, identity : string, parents : string list,
     goals : goal list} -> theory
  val theory_name : theory -> string
  val theory_identity : theory -> string
  val theory_parents : theory -> string list
  val theory_goals : theory -> goal list
  val theory_from_inventory :
    hhTheoryInventory.entry ->
    {evidence : hhLearnData.evidence_set,
     resolver : hhLearnBase.resolver_binding list} -> theory

  type manifest
  val seal_manifest : theory list -> manifest
  val seal_inventory :
    {inventory : hhTheoryInventory.manifest,
     sources :
       (string *
        {evidence : hhLearnData.evidence_set,
         resolver : hhLearnBase.resolver_binding list}) list} -> manifest
  val manifest_theories : manifest -> theory list
  val manifest_order : manifest -> string list
  val manifest_digest : manifest -> string

  type suite_report =
    {qualifying_theories : int, selected_theories : int, reduced : bool,
     theory_limit : int, minimum_goals : int, measured_goal_limit : int}
  type episode
  type suite
  val select_suite : manifest -> suite
  (* Bounded targeted execution of already-selected episodes.  Ancestor
     evidence, the full manifest, and each episode's seals remain intact. *)
  val restrict_suite : suite -> string list -> suite
  val suite_manifest_digest : suite -> string
  val suite_selection_digest : suite -> string
  val suite_report : suite -> suite_report
  val suite_episodes : suite -> episode list
  val episode_theory : episode -> theory
  val episode_ancestors : episode -> string list
  val episode_source_order : episode -> string list
  val episode_stream_digest : episode -> string
  val episode_measured_digest : episode -> string
  val episode_measured_goals : episode -> goal list

  datatype profile_kind =
      OneShot
    | RankingControl
    | OrdinaryScheduleSample
  type profile
  val standard_profiles : profile list
  val profile_id : profile -> string
  val profile_kind : profile -> profile_kind
  val profile_condition : profile -> hhEval.condition
  val profile_applies : profile -> goal -> bool

  type view
  val view_candidates : view -> hhLearn.training_candidate list
  val view_documents : view -> hhLearnData.document_id list
  val view_observations : view -> hhLearnData.proof_observation list
  val view_processed : view -> string list

  type query_request =
    {condition : learning_condition, condition_name : string,
     profile : profile, goal : goal, view : view,
     isolation : hhEvalView.isolation,
     target_future_facts : hhLearnData.fact_id list,
     target_future_observations : hhLearnData.observation_id list,
     cutoff : hhEvalView.cutoff, episode : string,
     source_order : string list}
  type projected_query =
    {projection : hhEvalView.projection, query : hhEval.training_query}
  type query_pair =
    {profile : profile, first : hhEval.training_query,
     second : hhEval.training_query}
  type advance_request =
    {goal : goal, measured : bool, static_before : view,
     incremental_before : view, static_after : view,
     incremental_after : view,
     released : hhLearnData.proof_observation list,
     queries : query_pair list}
  datatype advance_result =
      Advanced
    | MeasuredTransitions of
        (string * hhEval.transition_fields) list
  datatype trace_event =
      Queried of string
    | AppliedUnmeasured of string
    | AppliedMeasured of string
    | CertifiedMeasured of string
  type episode_result
  val result_episode : episode_result -> episode
  val result_entries : episode_result -> hhEval.training_journal_entry list
  val result_trace : episode_result -> trace_event list
  val result_static_view : episode_result -> view
  val result_incremental_view : episode_result -> view

  val run_suite :
    {suite : suite,
     isolations :
       (string *
        {static : hhEvalView.isolation,
         incremental : hhEvalView.isolation}) list,
     query : query_request -> projected_query,
     advance : advance_request -> advance_result} -> episode_result list

  type production_input =
    {suite : suite, inventory : hhTheoryInventory.manifest,
     evidence : hhLearnData.evidence_set list,
     environment : hhEvalView.environment, context : Context.t,
     compatibility : hhLearnData.compatibility,
     theorems : (string * Thm.thm) list, expdir : string,
     isolations :
       (string *
        {static : hhEvalView.isolation,
         incremental : hhEvalView.isolation}) list,
     journals : (string * string) list, reset_epoch : IntInf.int}
  (* This executes one uninterrupted sealed suite.  Recovery and restart
     scheduling consume its durable journals in TASK28. *)
  val run_production : production_input -> episode_result list
  (* Bounded profile subset for hermetic validation and targeted execution;
     profiles remain abstract members of [standard_profiles]. *)
  val run_production_profiles :
    {input : production_input, profiles : profile list} ->
    episode_result list

  type restart_storage =
    {episode : string, base_root : string, base_theories : string list,
     checkpoint_root : string}
  type resume_summary =
    {episode : string, recovered_ordinal : int, next_ordinal : int,
     completed_units : int, retried_units : int,
     model_generation : IntInf.int,
     committed_generation : IntInf.int, committed_digest : string,
     checkpoint_digest : string}
  (* Per-invocation diagnostics. Timings do not form checkpoint identity. *)
  type replay_timing =
    {episode : string, ordinal : int, phase : string, elapsed_us : IntInf.int}
  val run_restarted_profiles_with_timing :
    {input : production_input, profiles : profile list,
     storage : restart_storage list,
     failpoint : hhEvalCheckpoint.boundary -> unit,
     timing : replay_timing -> unit} -> resume_summary list
  val run_restarted_profiles :
    {input : production_input, profiles : profile list,
     storage : restart_storage list,
     failpoint : hhEvalCheckpoint.boundary -> unit} ->
    resume_summary list
  type production_layout =
    {expdir : string,
     isolations : (string *
       {static : hhEvalView.isolation,
        incremental : hhEvalView.isolation}) list,
     journals : (string * string) list, reset_epoch : IntInf.int}
  type prepared_production
  (* Invocation-local checked common input and exact ordered ancestor loads.
     No common evidence/context/profile override or raw-source constructor. *)
  val prepare_restarted_common :
    {input : production_input, profiles : profile list,
     base_roots : (string * string) list, artifact_workers : int,
     timing : replay_timing -> unit} -> prepared_production
  val validate_prepared_setup :
    {prepared : prepared_production, layout : production_layout,
     storage : restart_storage list, timing : replay_timing -> unit} ->
    resume_summary list
  val validate_restarted_setup_with_timing :
    {input : production_input, profiles : profile list,
     storage : restart_storage list, timing : replay_timing -> unit} ->
    resume_summary list
  (* Opens and validates the same production input, isolated stores, base
     and initial/recovered models, then closes resources without a query or
     learning transition. Useful for preflight and resumable setup checks. *)
  val validate_restarted_setup :
    {input : production_input, profiles : profile list,
     storage : restart_storage list} -> resume_summary list
end
