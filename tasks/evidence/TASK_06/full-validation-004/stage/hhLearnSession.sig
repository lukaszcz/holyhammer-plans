signature hhLearnSession =
sig
  type service
  type view_token
  type captured_source
  type captured_binding
  type anonymous_capture
  type checked_capture

  datatype binding_kind =
      SavedBinding
    | ProvisionalBinding
    | NamespaceBinding

  type dependency_capture =
    {raw_ids : (string * int) list,
     saved : hhLearnData.fact_id list,
     provisional : string list,
     unresolved : (string * int) list}

  type diagnostics =
    {service_identity : string,
     notifications : int,
     coalesced : int,
     missed : int,
     pending_requests : int,
     rescan_required : bool,
     scans : int,
     hook_failures : int,
     last_hook_error : string option}

  (* The identity names durable store ownership.  It is deliberately not a
     logical view token and is not stored in Context.Data. *)
  val initialize : {identity : string} -> service
  val service_identity : service -> string
  val service_instance : service -> IntInf.int

  val view_token_in : Context.t -> view_token option
  val current_view_token : unit -> view_token option
  val view_token_equal : view_token * view_token -> bool
  val view_token_string : view_token -> string

  (* Rescans run on the foreground owner of the namespace.  Notifications
     merely request this operation; TASK_18 supplies worker scheduling. *)
  val rescan : service -> captured_source
  val current_source : service -> captured_source option
  val request_pending : service -> bool
  val take_rescan_request : service -> bool
  val source_is_current : service -> captured_source -> bool
  val diagnostics : service -> diagnostics

  val source_context : captured_source -> Context.t
  val source_token : captured_source -> view_token
  val source_generation : captured_source -> IntInf.int
  val source_inventory : captured_source ->
    hhTheoryInventory.runtime_inventory
  val source_theories : captured_source -> string list
  val source_database : captured_source -> captured_binding list
  val source_namespace : captured_source -> captured_binding list
  val source_bindings : captured_source -> captured_binding list

  val binding_kind : captured_binding -> binding_kind
  val binding_identity : captured_binding -> string
  val binding_name : captured_binding -> string
  val binding_local_name : captured_binding -> string
  val binding_owner : captured_binding -> string option
  val binding_theorem : captured_binding -> Thm.thm
  val binding_fact_id : captured_binding -> hhLearnData.fact_id option
  val binding_db_class : captured_binding -> hhLearnData.db_class option
  val binding_definition : captured_binding -> bool
  (* Zero-based within the captured owner database or namespace order. *)
  val binding_ordinal : captured_binding -> int
  val binding_aliases : captured_binding -> string list
  val binding_dependencies : captured_binding -> dependency_capture

  (* A captured anonymous proof is durable exactly when its goal owners and
     all named premises have sealed identities.  Missing/local premises are
     retained rather than projected away. *)
  val capture_anonymous :
    {source : captured_source, goal : Abbrev.goal,
     premises : captured_binding list, unresolved : string list} ->
    anonymous_capture
  val capture_checked : captured_source -> hhReconstruct.checked_result ->
    checked_capture
  val checked_hammer_observation : captured_source -> checked_capture ->
    hhLearnData.proof_observation
  val anonymous_scope : anonymous_capture ->
    hhLearnData.revision_scope option
  val anonymous_premises : anonymous_capture -> hhLearnData.fact_id list
  val anonymous_unresolved : anonymous_capture -> string list
  val anonymous_source : anonymous_capture -> captured_source
  val anonymous_goal : anonymous_capture -> Abbrev.goal
  val anonymous_premise_bindings : anonymous_capture ->
    captured_binding list
  val anonymous_input_unresolved : anonymous_capture -> string list
  val anonymous_provisional : anonymous_capture -> bool
  val transition_anonymous :
    {capture : anonymous_capture, destination : captured_source} ->
    anonymous_capture

  datatype promotion =
      NotSealed of {retained : captured_source, reason : string}
    | Recomputed of
        {retained : captured_source, artifact : hhLearnBase.artifact,
         changed : string list,
         unresolved : (string * (string * int) list) list,
         relationships : (string * hhLearnData.fact_id) list}
    | Promoted of
        {retained : captured_source, artifact : hhLearnBase.artifact,
         relationships : (string * hhLearnData.fact_id) list}

  val promote_theory :
    {provisional : captured_source, sealed : captured_source,
     theory : string} -> promotion

  (* Purely synchronous extension points.  They use the captured Context.t;
     neither function installs it as the live context. *)
  val load_captured : captured_source ->
    {theories : string list, base_root : string,
     delta : hhLearnData.evidence_set list} -> hhLearnBase.load_result
  val assemble_captured : captured_source ->
    {cache : hhLearnAssemble.cache_handle,
     store : hhLearnAssemble.store_handle,
     theories : string list, base_root : string, view : string,
     allowed : hhLearn.training_allowed list,
     constants : hhLearn.constants} -> hhLearnAssemble.result

  (* A service has at most one coalescing worker.  Its fixed handles make
     journal and cache ownership explicit; callers enqueue only immutable
     captured inputs. *)
  type worker_limits
  val default_worker_limits : worker_limits
  val worker_limits :
    {commit_interval : Time.time, max_batch : int,
     commit_attempts : int, retry_backoff : Time.time} -> worker_limits

  datatype work_status =
      WorkQueued
    | WorkMaterializing
    | WorkMemoryReady
    | WorkCommitted of {epoch : IntInf.int, generation : IntInf.int}
    | WorkCancelled
    | WorkFailed of string
  type worker_ticket

  datatype generation_durability =
      MemoryGeneration
    | DurableGeneration of
        {epoch : IntInf.int, generation : IntInf.int, digest : string}
  type retained_generation
  val generation_source : retained_generation -> captured_source
  val generation_result : retained_generation -> hhLearnAssemble.result
  val generation_durability : retained_generation -> generation_durability

  datatype invocation_kind =
      NewlyPublished
    | CompatibleRetained
    | CapturedFallback
  type invocation
  val acquire_generation : service -> captured_source -> invocation
  val invocation_kind : invocation -> invocation_kind
  val invocation_pending : invocation -> bool
  val invocation_source : invocation -> captured_source
  val invocation_generation : invocation -> retained_generation option

  (* Captured selector used by the public HolyHammer entry point.  The
     selector owns one source snapshot and one retained model for all slices;
     rank/export callers must check [hammer_context_current] before touching
     live theorem values. *)
  type hammer_context
  val public_service : unit -> service
  val public_learning_service : unit -> service
  val capture_hammer_context : service -> hammer_context
  (* Certifies the model owned by this exact context; a fallback has NONE.
     Call hammer_context_current before consuming the returned generation. *)
  val hammer_context_generation : hammer_context -> retained_generation option
  val hammer_context_current : hammer_context -> bool
  val hammer_context_pool : hammer_context -> string list
  val hammer_context_rank : hammer_context ->
    {filter : string, goal : Abbrev.goal, n : int} -> string list

  datatype worker_phase =
      WorkerNotStarted
    | WorkerWaiting
    | WorkerMaterializing
    | WorkerCommitting
    | WorkerStopped
  type worker_diagnostics =
    {phase : worker_phase, queued : int, materialized : bool,
     committed_generation : IntInf.int, memory_ready : bool,
     durable_ready : bool, cancelled : int, flush_requested : bool,
     flush_waiters : int,
     retry_diagnostics : string list}

  (* The service uses this writer until its worker is quiesced.  With learning
     controls started, successful learning_shutdown joins and closes it.  A
     worker-only caller must quiesce before closing it; a heap lifecycle
     boundary closes it when detaching an already-stopped unmanaged worker. *)
  val start_worker : service ->
    {cache : hhLearnAssemble.cache_handle,
     store : hhLearnAssemble.store_handle,
     writer : hhLearnStore.writer, base_root : string, view : string,
     constants : hhLearn.constants, initial_epoch : IntInf.int,
     limits : worker_limits} -> unit

  datatype captured_input =
      CapturedHuman of
        {bindings : captured_binding list,
         proofs : anonymous_capture list}
    | CapturedHammerSuccess of checked_capture
    | Refresh
  val enqueue : service ->
    {source : captured_source, theories : string list,
     allowed : hhLearn.training_allowed list,
     input : captured_input,
     epoch : IntInf.int} -> worker_ticket
  val cancel : service -> worker_ticket -> unit
  val ticket_status : service -> worker_ticket -> work_status
  val worker_diagnostics : service -> worker_diagnostics

  datatype flush_outcome =
      FlushComplete of {committed_generation : IntInf.int}
    | FlushPending of string
    | FlushTimedOut
    | FlushNotRunning
  val worker_flush : service -> {deadline : Time.time} -> flush_outcome

  datatype quiescence_outcome =
      WorkerQuiesced
    | WorkerQuiescenceFailed of flush_outcome
  val worker_quiesce : service ->
    {deadline : Time.time} -> quiescence_outcome

  (* Reset ordering uses this publication/commit fence: generations and
     queued work from another epoch cannot become current. *)
  val worker_set_epoch : service -> IntInf.int -> unit

  datatype learning_status =
      Queued
    | Running
    | Completed
    | Failed of string
    | Cancelled
  (* Terminal handles never own a later write retry.  Retryable reset I/O
     failures remain Running behind the reset fence.  Cancellation retires
     the reset and captured relearn scan; recovery needs a fresh command. *)
  type learning_job

  datatype learning_failure =
      LearningPending of string
    | LearningTimedOut
    | LearningNotRunning
  datatype learning_flush_outcome =
      LearningFlushed of
        {epoch : IntInf.int, committed_generation : IntInf.int}
    | LearningFlushFailed of learning_failure

  type learning_diagnostics =
    {automatic : bool, accepting : bool,
     active_facts : int, base_facts : int, delta_facts : int,
     documents : int, observations : int,
     queued_jobs : int, running_jobs : int, completed_jobs : int,
     failed_jobs : int, cancelled_jobs : int,
     model_generation : IntInf.int,
     committed_generation : IntInf.int, reset_epoch : IntInf.int,
     reset_pending : bool, maintenance_pending : bool,
     missing_bases : int, stale_bases : int,
     incompatible_bases : int, incompatible_schemas : int,
     last_persistence_error : string option,
     cache_hits : int, cache_rebuilds : int}

  (* This internal service constructor is intentionally not forwarded by
     holyHammer until TASK_23.  Starting with automatic=false still loads a
     compatible committed model read-only; explicit learning remains able to
     commit journal evidence. *)
  val start_learning_controls : service ->
    {automatic : bool, initial_epoch : IntInf.int,
     graceful_timeout : Time.time} -> unit
  (* Once start_learning has succeeded, heap checkpoints must use
     Portable.save_heap / Portable.with_heap_save and loads must pass through
     Portable.with_heap_load.  Raw runtime save/load calls can persist stale
     publications and process resources. *)
  val start_learning : service ->
    {options : hhConfig.learning_options, view : string,
     constants : hhLearn.constants, limits : worker_limits,
     graceful_timeout : Time.time} -> unit
  (* Explicit bounded initial publication for lifecycle and evaluation
     fixtures.  The durable descriptor retains only theories and canonical
     allowed identities; after a heap boundary it rescans a fresh source.
     start_learning continues to publish the full sealed namespace. *)
  val start_learning_captured : service ->
    {options : hhConfig.learning_options, view : string,
     constants : hhLearn.constants, limits : worker_limits,
     graceful_timeout : Time.time, source : captured_source,
     theories : string list,
     allowed : hhLearn.training_allowed list} -> unit
  val hh_learn : service -> learning_job
  (* Explicit captured-input control for evaluation and lifecycle fixtures;
     it has the same command/barrier semantics as hh_learn. *)
  val hh_learn_captured : service ->
    {source : captured_source, theories : string list,
     allowed : hhLearn.training_allowed list,
     input : captured_input} -> learning_job
  val hh_unlearn : service -> learning_job
  val hh_relearn : service -> learning_job
  val hh_relearn_captured : service ->
    {source : captured_source, theories : string list,
     allowed : hhLearn.training_allowed list,
     input : captured_input} -> learning_job
  val hh_automatic_learn : service -> learning_job option
  val learning_reload_captured : service ->
    {source : captured_source, theories : string list,
     allowed : hhLearn.training_allowed list} -> unit
  val hh_learning_status : learning_job -> learning_status
  val hh_learning_wait : learning_job -> learning_status
  val learning_flush : service ->
    {deadline : Time.time} -> learning_flush_outcome
  val learning_shutdown : service ->
    {deadline : Time.time} -> learning_flush_outcome
  val learning_diagnostics : service -> learning_diagnostics

  type heap_diagnostics =
    {supported : bool, registered : bool, attached : bool,
     runtime_generation : IntInf.int, active_threads : int}
  (* A larger runtime generation proves that synchronization, worker and
     writer resources were reconstructed after a heap lifecycle boundary.
     active_threads counts the runtime's physically live owned threads. *)
  val heap_diagnostics : service -> heap_diagnostics
  (* Lookup supports checkpoint drivers and restart validation without
     exposing the module's durable service registry. *)
  val managed_service : string -> service option

  (* Deterministic concurrency/failure seams for the contract tests.  The
     gate is also the hand-off point for TASK_18's nonblocking notifier. *)
  val with_notification_gate : service -> (unit -> 'a) -> 'a
  val inject_hook_failure : service -> string -> unit
  val inject_scan_action : service -> (unit -> unit) -> unit
  val with_publication_gate : service -> (unit -> 'a) -> 'a
  val configure_learning_maintenance : service ->
    {journal_bytes : IntInf.int, snapshot_factor : IntInf.int} -> unit
  val inject_learning_submit_action : service -> (unit -> unit) -> unit
  val inject_reset_outcome_action : service -> (unit -> unit) -> unit
  val inject_reset_settlement_action : service -> (unit -> unit) -> unit
  val inject_reset_retry_launch_action : service -> (unit -> unit) -> unit
  (* Gate-held, nonblocking follower join observation for tests. *)
  val inject_reset_retry_join_action : service -> (unit -> unit) -> unit
  val inject_maintenance_receipt_action : service -> (unit -> unit) -> unit
  val inject_reload_receipt_action : service -> (unit -> unit) -> unit
  val inject_maintenance_action : service -> (unit -> unit) -> unit
  val inject_materialize_action : service -> (unit -> unit) -> unit
  (* Pure worker policy; no clock or execution dependency.  An inherited
     schedule preserves the independent commit and automatic retry deadlines.
     Zero per-operation backoff uses the existing default for outer retries. *)
  val worker_deadline_due :
    {immediate : bool, deadline : Time.time, now : Time.time} -> bool
  val worker_batch_schedule :
    {admitted_at : Time.time, commit_interval : Time.time,
     previous : {commit_at : Time.time, retry_at : Time.time} option} ->
    {commit_at : Time.time, retry_at : Time.time}
  val automatic_retry_delay : Time.time -> Time.time
  datatype worker_checkpoint =
      BeforeBatchSelection
    | AfterHumanCapture
    | BeforeNamedSubjectValidation
    | AfterCommittedRead
    | DuringBaseLoad
    | AfterCapturedLoad
    | BeforeModelConstruction
    | DuringModelConstruction
    | AfterModelConstruction
  val inject_worker_checkpoint : service ->
    (worker_checkpoint -> unit) -> unit
  (* Test seam for checking that logical token/source cycles follow ordinary
     weak-reference ownership.  The marker carries no logical state. *)
  val source_ownership_marker : captured_source -> unit ref
end
