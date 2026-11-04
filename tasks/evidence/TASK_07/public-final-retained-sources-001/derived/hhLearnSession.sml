structure hhLearnSession :> hhLearnSession =
struct

val ERR = Feedback.mk_HOL_ERR "hhLearnSession"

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

datatype binding_origin =
    SavedOrigin of hhLearnData.fact_id
  | ProvisionalOrigin of
      {service : IntInf.int, generation : IntInf.int,
       owner : string, name : string}
  | NamespaceOrigin of
      {service : IntInf.int, generation : IntInf.int, name : string}

datatype captured_binding = Binding of
  {origin : binding_origin, identity : string, name : string,
   local_name : string, owner : string option, theorem : Thm.thm,
   statement : string, db_class : hhLearnData.db_class option,
   definition : bool, ordinal : int, aliases : string list,
   dependencies : dependency_capture}

type namespace_stamp = (string * Thm.thm) list

datatype generation_durability =
    MemoryGeneration
  | DurableGeneration of
      {epoch : IntInf.int, generation : IntInf.int, digest : string}

datatype retained_generation = RetainedGeneration of
  {source : captured_source, candidate : IntInf.int,
   owner : IntInf.int, selection : string,
   epoch : IntInf.int, result : hhLearnAssemble.result,
   durability : generation_durability, tickets : worker_ticket list}
and worker_ticket = WorkerTicket of
  {service : IntInf.int, serial : IntInf.int,
   cancelled : bool Unsynchronized.ref,
   status : work_status Unsynchronized.ref}
and work_status =
    WorkQueued
  | WorkMaterializing
  | WorkMemoryReady
  | WorkCommitted of {epoch : IntInf.int, generation : IntInf.int}
  | WorkCancelled
  | WorkFailed of string
and view_token = ViewToken of
  {serial : IntInf.int, memo : captured_source option Unsynchronized.ref,
   retained : retained_generation option Unsynchronized.ref}
and captured_source = Source of
  {context : Context.t, token : view_token, generation : IntInf.int,
   inventory : hhTheoryInventory.runtime_inventory,
   theories : string list, database : captured_binding list,
   namespace : captured_binding list, statures : hhStature.statures,
   namespace_stamp : namespace_stamp,
   ownership : unit ref}

datatype invocation_kind =
    NewlyPublished
  | CompatibleRetained
  | CapturedFallback

datatype invocation = Invocation of
  {kind : invocation_kind, pending : bool, source : captured_source,
   generation : retained_generation option}

datatype worker_limits = WorkerLimits of
  {commit_interval : Time.time, max_batch : int,
   commit_attempts : int, retry_backoff : Time.time}

val default_worker_limits = WorkerLimits
  {commit_interval = Time.fromSeconds 30, max_batch = 32,
   commit_attempts = 3, retry_backoff = Time.fromMilliseconds 10}

(* Pure scheduling policy, shared by the worker and contract fixtures. *)
fun worker_deadline_due {immediate, deadline, now} =
  immediate orelse Time.<= (deadline, now)

fun worker_batch_schedule {admitted_at, commit_interval, previous} =
  case previous of
      SOME deadlines => deadlines
    | NONE =>
        let val deadline = Time.+ (admitted_at, commit_interval)
        in {commit_at = deadline, retry_at = deadline} end

(* Zero still means no delay within one store operation.  Automatic outer
   retries must wait, using the already configured positive default. *)
fun automatic_retry_delay backoff =
  if Time.> (backoff, Time.zeroTime) then backoff
  else
    let val WorkerLimits {retry_backoff, ...} = default_worker_limits
    in retry_backoff end


fun worker_limits fields =
  if #max_batch fields <= 0 then
    raise ERR "worker_limits" "max_batch must be positive"
  else if #commit_attempts fields <= 0 then
    raise ERR "worker_limits" "commit_attempts must be positive"
  else if Time.< (#commit_interval fields, Time.zeroTime) then
    raise ERR "worker_limits" "commit_interval must be nonnegative"
  else if Time.< (#retry_backoff fields, Time.zeroTime) then
    raise ERR "worker_limits" "retry_backoff must be nonnegative"
  else WorkerLimits fields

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

datatype flush_outcome =
    FlushComplete of {committed_generation : IntInf.int}
  | FlushPending of string
  | FlushTimedOut
  | FlushNotRunning

datatype quiescence_outcome =
    WorkerQuiesced
  | WorkerQuiescenceFailed of flush_outcome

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

datatype anonymous_capture = Anonymous of
  {source : captured_source, goal : Abbrev.goal,
   premise_bindings : captured_binding list,
   input_unresolved : string list,
   scope : hhLearnData.revision_scope option,
   premises : hhLearnData.fact_id list, unresolved : string list}

datatype checked_capture = CheckedCapture of
  {source : captured_source, result : hhReconstruct.checked_result}

fun checked_capture_source (CheckedCapture {source, ...}) = source
fun checked_capture_result (CheckedCapture {result, ...}) = result

datatype captured_input =
    CapturedHuman of
      {bindings : captured_binding list,
       proofs : anonymous_capture list}
  | CapturedHammerSuccess of checked_capture
  | Refresh

datatype learning_status =
    Queued
  | Running
  | Completed
  | Failed of string
  | Cancelled

type learning_job_resource =
  {gate : Mutex.mutex, changed : ConditionVar.conditionVar}

datatype learning_job = LearningJob of
  {service : IntInf.int, serial : IntInf.int,
   resource : learning_job_resource option Unsynchronized.ref,
   status : learning_status Unsynchronized.ref}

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

type learning_counts =
  {active_facts : int, base_facts : int, delta_facts : int,
   documents : int, observations : int,
   base_documents : int, base_observations : int,
   missing_bases : int, stale_bases : int, incompatible_bases : int,
   incompatible_schemas : int, cache_hits : int, cache_rebuilds : int,
   model_generation : IntInf.int}

fun empty_learning_counts () : learning_counts =
  {active_facts = 0, base_facts = 0, delta_facts = 0,
   documents = 0, observations = 0,
   base_documents = 0, base_observations = 0,
   missing_bases = 0, stale_bases = 0, incompatible_bases = 0,
   incompatible_schemas = 0, cache_hits = 0, cache_rebuilds = 0,
   model_generation = 0}

type learning_scan =
  {source : captured_source, theories : string list,
   allowed : hhLearn.training_allowed list, input : captured_input}

datatype learning_command = LearningCommand of
  {job : learning_job, order : IntInf.int, epoch : IntInf.int,
   scan : learning_scan option, reset_target : IntInf.int option,
   relearn : bool}

datatype maintenance_phase =
    MaintenanceIdle
  | MaintenancePreparing of IntInf.int
  | MaintenancePublishing of IntInf.int

datatype maintenance_election =
    MaintenanceSkipped
  | MaintenanceWait
  | MaintenanceOwned of
      {generation : IntInf.int, epoch : IntInf.int,
       thresholds : hhLearnStore.maintenance_thresholds,
       pending : hhLearnStore.maintenance_pending option,
       action : (unit -> unit) option}

type learning_control =
  {gate : Mutex.mutex, changed : ConditionVar.conditionVar,
   queue : learning_command list Unsynchronized.ref,
   current : learning_command option Unsynchronized.ref,
   current_cancel : (unit -> unit) option Unsynchronized.ref,
   active : (learning_job * worker_ticket) list Unsynchronized.ref,
   completed_jobs : int Unsynchronized.ref,
   failed_jobs : int Unsynchronized.ref,
   cancelled_jobs : int Unsynchronized.ref,
   thread : Thread.thread option Unsynchronized.ref,
   started : bool Unsynchronized.ref,
   accepting : bool Unsynchronized.ref,
   automatic : bool Unsynchronized.ref,
   stop : bool Unsynchronized.ref,
   epoch : IntInf.int Unsynchronized.ref,
   reset_fence : bool Unsynchronized.ref,
   reset_owner : (IntInf.int * IntInf.int) option Unsynchronized.ref,
   reset_revision : IntInf.int Unsynchronized.ref,
   reset_retrying : bool Unsynchronized.ref,
   retry_thread : (IntInf.int * Thread.thread) option Unsynchronized.ref,
   retry_cancel : (IntInf.int * (unit -> unit)) option Unsynchronized.ref,
   pending_reset : hhLearnStore.pending option Unsynchronized.ref,
   pending_target : IntInf.int option Unsynchronized.ref,
   pending_command : learning_command option Unsynchronized.ref,
   write_elected : bool Unsynchronized.ref,
   maintenance_thresholds : hhLearnStore.maintenance_thresholds option
     Unsynchronized.ref,
   maintenance_pending : hhLearnStore.maintenance_pending option
     Unsynchronized.ref,
   maintenance_retry : bool Unsynchronized.ref,
   maintenance_serial : IntInf.int Unsynchronized.ref,
   maintenance_phase : maintenance_phase Unsynchronized.ref,
   maintenance_thread : (IntInf.int * Thread.thread) option
     Unsynchronized.ref,
   maintenance_cancel : bool Unsynchronized.ref,
   maintenance_action : (unit -> unit) option Unsynchronized.ref,
   maintenance_receipt_action : (unit -> unit) option Unsynchronized.ref,
   reset_outcome_action : (unit -> unit) option Unsynchronized.ref,
   reset_settlement_action : (unit -> unit) option Unsynchronized.ref,
   reset_retry_launch_action : (unit -> unit) option Unsynchronized.ref,
   reset_retry_join_action : (unit -> unit) option Unsynchronized.ref,
   reload_receipt_action : (unit -> unit) option Unsynchronized.ref,
   commit_error : (IntInf.int * string) option Unsynchronized.ref,
   reset_error : (IntInf.int * string) option Unsynchronized.ref,
   maintenance_error : (IntInf.int * string) option Unsynchronized.ref,
   submit_action : (unit -> unit) option Unsynchronized.ref,
   counts : learning_counts Unsynchronized.ref,
   graceful_timeout : Time.time Unsynchronized.ref}

datatype worker_config = WorkerConfig of
  {cache : hhLearnAssemble.cache_handle,
   store : hhLearnAssemble.store_handle, writer : hhLearnStore.writer,
   base_root : string, view : string, constants : hhLearn.constants,
   owner : IntInf.int, limits : worker_limits}

datatype queued_work = QueuedWork of
  {ticket : worker_ticket, source : captured_source,
   theories : string list, allowed : hhLearn.training_allowed list,
   input : captured_input, selection : string, epoch : IntInf.int,
   queued_at : Time.time}

datatype canonical_contribution =
    FactContribution of
      {evidence : hhLearnData.evidence_set,
       compatibility : hhLearnData.compatibility,
       fact : hhLearnData.fact_record,
       document : hhLearnData.document_record,
       proof : hhLearnData.source_proof}
  | ObservationContribution of
      {evidence : hhLearnData.evidence_set,
       compatibility : hhLearnData.compatibility,
       document : hhLearnData.document_record,
       observation : hhLearnData.proof_observation}

type prepared_work =
  {work : queued_work, contributions : canonical_contribution list,
   operations : hhLearnStore.operation list}

datatype prepared_batch = PreparedBatch of
  {items : prepared_work list, generation : retained_generation,
   pending : hhLearnStore.pending option, commit_at : Time.time,
   retry_at : Time.time}

datatype flush_completion = FlushCompletion of
  {result : flush_outcome option Unsynchronized.ref,
   waiters : int Unsynchronized.ref}

type worker_control =
  {gate : Mutex.mutex, changed : ConditionVar.conditionVar,
   config : worker_config option Unsynchronized.ref,
   thread : Thread.thread option Unsynchronized.ref,
   queue : queued_work list Unsynchronized.ref,
   deferred : queued_work list Unsynchronized.ref,
   prepared : prepared_batch option Unsynchronized.ref,
   inflight : queued_work list Unsynchronized.ref,
   accepting : bool Unsynchronized.ref,
   stop : bool Unsynchronized.ref,
   phase : worker_phase Unsynchronized.ref,
   flush_request : flush_completion option Unsynchronized.ref,
   materialize_retry_at : Time.time option Unsynchronized.ref,
   promotion_source : (captured_source * IntInf.int) option
     Unsynchronized.ref,
   committed_generation : IntInf.int Unsynchronized.ref,
   cancelled : int Unsynchronized.ref,
   retry_diagnostics : string list Unsynchronized.ref,
   materialize_action : (unit -> unit) option Unsynchronized.ref,
   checkpoint_action : (worker_checkpoint -> unit) option
     Unsynchronized.ref}

type state =
  {generation : IntInf.int,
   event_serial : IntInf.int,
   notifications : int,
   coalesced : int,
   missed : int,
   pending : bool,
   rescan_required : bool,
   scans : int,
   hook_failures : int,
   last_hook_error : string option}

type service_runtime =
  {identity : string, instance : IntInf.int, gate : Mutex.mutex,
   fallback_gate : Mutex.mutex,
   state : state Unsynchronized.ref, missed_latch : bool Unsynchronized.ref,
   missed_count : int Unsynchronized.ref,
   fallback_error : string option Unsynchronized.ref,
   fail_next : string option Unsynchronized.ref,
   scan_action : (unit -> unit) option Unsynchronized.ref,
   worker : worker_control, publication_gate : Mutex.mutex,
   staged : retained_generation option Unsynchronized.ref,
   worker_pending : bool Unsynchronized.ref,
   worker_epoch : IntInf.int Unsynchronized.ref,
   worker_owner : IntInf.int option Unsynchronized.ref,
   worker_selection : string option Unsynchronized.ref,
   latest_inventory : IntInf.int Unsynchronized.ref,
   owned_threads_gate : Mutex.mutex,
   owned_threads : Thread.thread list Unsynchronized.ref,
   learning : learning_control}

type learning_start_selection =
  {theories : string list, allowed : hhLearn.training_allowed list}

type learning_start_options =
  {options : hhConfig.learning_options, view : string,
   constants : hhLearn.constants, limits : worker_limits,
   graceful_timeout : Time.time}

type learning_start_config =
  {options : hhConfig.learning_options, view : string,
   constants : hhLearn.constants, limits : worker_limits,
   graceful_timeout : Time.time,
   selection : learning_start_selection option}

datatype service = Service of
  {identity : string, instance : IntInf.int,
   runtime : service_runtime option Unsynchronized.ref,
   lifecycle : learning_start_config option Unsynchronized.ref,
   runtime_generation : IntInf.int Unsynchronized.ref,
   self : service option Unsynchronized.ref}

datatype hammer_context = HammerContext of
  {service : service, source : captured_source, context : hhLearn.context,
   pool : string list, generation : retained_generation option}

val token_slot : view_token option Context.Data.slot = Context.Data.new
  {name = "holyhammer.learning.view-token", empty = NONE,
   pp = fn NONE => "NONE"
         | SOME (ViewToken {serial, ...}) =>
             "SOME " ^ IntInf.toString serial}

val allocation_gate = Unsynchronized.ref (SOME (Mutex.mutex ()))
val next_token = Unsynchronized.ref (0 : IntInf.int)
val next_service = Unsynchronized.ref (0 : IntInf.int)

fun with_mutex mutex action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original_attributes =>
      let
        val _ = Mutex.lock mutex
        val result = Exn.capture (fn () =>
          Thread_Attributes.with_attributes original_attributes
            (fn _ => action ())) ()
        val _ = Mutex.unlock mutex
      in Exn.release result end)

fun current_gate name gate =
  case !gate of
      SOME value => value
    | NONE => raise ERR name "heap lifecycle transition in progress"

fun lock_current_gate name slot =
  let
    val captured = current_gate name slot
    val _ = Mutex.lock captured
  in
    case !slot of
        SOME current =>
          if Portable.pointer_eq (captured, current) then captured
          else (Mutex.unlock captured;
                raise ERR name "heap lifecycle transition in progress")
      | NONE => (Mutex.unlock captured;
                 raise ERR name "heap lifecycle transition in progress")
  end

fun with_current_gate name slot action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original_attributes =>
      let
        val gate = lock_current_gate name slot
        val result = Exn.capture (fn () =>
          Thread_Attributes.with_attributes original_attributes
            (fn _ => action ())) ()
        val _ = Mutex.unlock gate
      in Exn.release result end)

fun allocate counter = with_current_gate "allocate" allocation_gate (fn () =>
  let val value = !counter + 1
      val _ = counter := value
  in value end)

fun runtime_of (Service {runtime, ...}) =
  case !runtime of
      SOME value => value
    | NONE => raise ERR "service" "learning service is detached"

fun lifecycle_of (Service {lifecycle, ...}) = !lifecycle
fun set_runtime (Service {runtime, ...}) value = runtime := value
fun set_lifecycle (Service {lifecycle, ...}) value = lifecycle := value
fun runtime_generation (Service {runtime_generation, ...}) =
  !runtime_generation

fun register_owned_thread service thread =
  let
    val {owned_threads_gate, owned_threads, ...} = runtime_of service
  in
    with_mutex owned_threads_gate (fn () =>
      owned_threads := thread ::
        List.filter Thread.isActive (!owned_threads))
  end

fun owned_threads_active service =
  let
    val {owned_threads_gate, owned_threads, ...} = runtime_of service
  in
    with_mutex owned_threads_gate (fn () =>
      let val running = List.filter Thread.isActive (!owned_threads)
          val _ = owned_threads := running
      in not (null running) end)
  end

fun wait_owned_threads service deadline =
  let
    fun wait () =
      if not (owned_threads_active service) then true
      else if Time.<= (deadline, Time.now ()) then false
      else (OS.Process.sleep (Time.fromMilliseconds 1); wait ())
  in wait () end

fun view_token_in context = Context.Data.get token_slot context
fun current_view_token () = view_token_in (Context.snapshot ())
fun view_token_equal
    (ViewToken {serial = left, ...}, ViewToken {serial = right, ...}) =
  left = right
fun view_token_string (ViewToken {serial, ...}) =
  "view:" ^ IntInf.toString serial

fun token_retained (ViewToken {retained, ...}) = !retained
fun set_token_retained (ViewToken {retained, ...}) generation =
  retained := generation

fun service_identity (Service {identity, ...}) = identity
fun service_instance (Service {instance, ...}) = instance

(* The hook target preserves the pre-TASK19 foreground capture behaviour.
   Exit ownership is separate: only running controls are registered. *)
val hook_service = Unsynchronized.ref (NONE : service option)
val saved_hook_service = Unsynchronized.ref (NONE : service option)
val hook_transition = Unsynchronized.ref false
val hook_registry_missed = Unsynchronized.ref (0 : IntInf.int)
val hook_registry_absorbed = Unsynchronized.ref (0 : IntInf.int)
val detached_services = Unsynchronized.ref ([] : service list)
type service_admission =
  {gate : Mutex.mutex, changed : ConditionVar.conditionVar,
   active : int Unsynchronized.ref, open_for_calls : bool Unsynchronized.ref,
   mutation_gate : Mutex.mutex,
   owners : Thread.thread list Unsynchronized.ref}

fun make_service_admission open_for_calls : service_admission =
  {gate = Mutex.mutex (), changed = ConditionVar.conditionVar (),
   active = Unsynchronized.ref 0,
   open_for_calls = Unsynchronized.ref open_for_calls,
   mutation_gate = Mutex.mutex (),
   owners = Unsynchronized.ref []}

val service_registry_gate = Unsynchronized.ref
  (SOME (make_service_admission true))
(* Poly/ML weakens ref cells.  A service owns its self-cell and the registry
   weakens that cell, so the service/self cycle remains collectable once no
   public handle or lifecycle root retains the service. *)
val service_registry = Unsynchronized.ref
  ([] : service option ref option ref list)
val running_services_gate = Unsynchronized.ref (SOME (Mutex.mutex ()))
val running_services = Unsynchronized.ref ([] : service list)
val suspended_running_services = Unsynchronized.ref ([] : service list)
val managed_services_gate = Unsynchronized.ref (SOME (Mutex.mutex ()))
val managed_services = Unsynchronized.ref ([] : service list)

(* A theory hook must never wait for the service registry: its owner may be
   the foreground operation holding that registry.  A failed trylock records
   only a process-global pure latch, so it cannot retain or enter a runtime
   while heap detachment waits behind the current registry owner.  Theory
   export supplies the latch's single foreground writer; multiple missed
   events deliberately coalesce into one required rescan. *)
fun absorb_registry_miss_locked () =
  let val missed = !hook_registry_missed in
    if missed = !hook_registry_absorbed then ()
    else
      let
        (* The hook only advances missed.  Publishing the observed serial in
           a separate cell means a hook racing this absorption remains newer
           and is consumed by the next admitted source operation. *)
        val _ = case !hook_service of
            NONE => ()
          | SOME service =>
              let
                val {fallback_gate, missed_latch, missed_count, ...} =
                  runtime_of service
              in
                with_mutex fallback_gate (fn () =>
                  (missed_latch := true;
                   missed_count := !missed_count + 1))
              end
        val _ = hook_registry_absorbed := missed
      in () end
  end

fun absorb_registry_miss (admission : service_admission) =
  with_mutex (#mutation_gate admission) absorb_registry_miss_locked

fun try_absorb_registry_miss (admission : service_admission) =
  let val gate = #mutation_gate admission in
    Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
      (fn _ =>
        if Mutex.trylock gate then
          let
            val result = Exn.capture absorb_registry_miss_locked ()
            val _ = Mutex.unlock gate
          in Exn.release result end
        else ())
  end

fun with_running_services action = with_current_gate "running_services"
  running_services_gate action

fun current_service_admission name =
  case !service_registry_gate of
      SOME admission => admission
    | NONE => raise ERR name "heap lifecycle transition in progress"

fun enter_service_registry () =
  let
    val admission = current_service_admission "service_registry"
    val {gate, active, open_for_calls, owners, ...} = admission
    val _ = Mutex.lock gate
    val current = case !service_registry_gate of
        SOME value => Portable.pointer_eq (#gate value, gate)
      | NONE => false
  in
    if current andalso !open_for_calls then
      (active := !active + 1;
       owners := Thread.self () :: !owners;
       Mutex.unlock gate; admission)
    else
      (Mutex.unlock gate;
       raise ERR "service_registry" "heap lifecycle transition in progress")
  end

fun leave_service_registry (admission : service_admission) =
  Thread_Attributes.uninterruptible (fn _ => fn () =>
    let
      val {gate, changed, active, owners, ...} = admission
      val _ = Mutex.lock gate
      val _ = active := Int.max (0, !active - 1)
      fun remove_owner [] = []
        | remove_owner (owner :: rest) =
            if Thread.equal (Thread.self (), owner) then rest
            else owner :: remove_owner rest
      val _ = owners := remove_owner (!owners)
      val _ = ConditionVar.broadcast changed
    in Mutex.unlock gate end) ()

fun with_service_registry action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original_attributes =>
      let
        (* Admission and release stay masked, so every active increment has
           an installed cleanup path before caller interrupts are restored. *)
        val admission = enter_service_registry ()
        val result = Exn.capture (fn () =>
          let
            val _ = absorb_registry_miss admission
            val value = Thread_Attributes.with_attributes
              original_attributes (fn _ => action ())
            val _ = absorb_registry_miss admission
          in value end) ()
        val _ = leave_service_registry admission
      in Exn.release result end)

fun with_service_registry_mutation action =
  let val {mutation_gate, ...} : service_admission =
    current_service_admission "service_registry_mutation"
  in with_mutex mutation_gate action end

fun close_service_registry name =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original_attributes =>
      let
        val admission = current_service_admission name
        val {gate, changed, active, open_for_calls, owners, ...} = admission
        val _ = Mutex.lock gate
        val current = case !service_registry_gate of
            SOME value => Portable.pointer_eq (#gate value, gate)
          | NONE => false
        val _ = if current then open_for_calls := false
          else (Mutex.unlock gate;
                raise ERR name "heap lifecycle transition in progress")
        val admitted_here = List.exists
          (fn owner => Thread.equal (Thread.self (), owner)) (!owners)
        val _ = if admitted_here then
          (Mutex.unlock gate;
           raise ERR name "heap export from an admitted service operation")
          else ()
        fun wait () = if !active = 0 then ()
          else (ConditionVar.wait (changed, gate); wait ())
        val result = Exn.capture (fn () =>
          Thread_Attributes.with_attributes original_attributes
            (fn _ => wait ())) ()
        (* Keep admission closed even when the wait is interrupted.  The
           mandatory after-save unwind drains it before publishing fresh
           process resources, so no caller can enter an abandoned gate. *)
        val _ = Mutex.unlock gate
      in Exn.release result; admission end)

fun open_service_registry (admission : service_admission) =
  Thread_Attributes.uninterruptible (fn _ => fn () =>
    let val {gate, changed, open_for_calls, ...} = admission
        val _ = Mutex.lock gate
        (* Hook and ordinary admission become visible as one state change. *)
        val _ = hook_transition := false
        val _ = open_for_calls := true
        val _ = ConditionVar.broadcast changed
    in Mutex.unlock gate end) ()

fun live_services_locked () =
  let
    fun target weak = Option.mapPartial (fn cell => !cell) (!weak)
    fun retain (weak, (weaks, services)) = case target weak of
        NONE => (weaks, services)
      | SOME service => (weak :: weaks, service :: services)
    val (weaks, services) = List.foldl retain ([], []) (!service_registry)
    val _ = service_registry := rev weaks
  in rev services end

fun register_running service = with_running_services (fn () =>
  if List.exists (fn candidate =>
       service_instance candidate = service_instance service)
       (!running_services)
  then () else running_services := service :: !running_services)

fun unregister_running service = with_running_services (fn () =>
  running_services := List.filter (fn candidate =>
    service_instance candidate <> service_instance service)
    (!running_services))

fun with_managed_services action = with_current_gate "managed_services"
  managed_services_gate action

fun register_managed service = with_managed_services (fn () =>
  if List.exists (fn candidate =>
       service_instance candidate = service_instance service)
       (!managed_services)
  then ()
  else if List.exists (fn candidate =>
       service_identity candidate = service_identity service)
       (!managed_services)
  then raise ERR "register_managed"
    "a managed service already owns this durable identity"
  else managed_services := !managed_services @ [service])

fun unregister_managed service = with_managed_services (fn () =>
  managed_services := List.filter (fn candidate =>
    service_instance candidate <> service_instance service)
    (!managed_services))

fun empty_state () : state =
  {generation = 0, event_serial = 0, notifications = 0,
   coalesced = 0, missed = 0, pending = false,
   rescan_required = true, scans = 0, hook_failures = 0,
   last_hook_error = NONE}

fun state_generation (state : state) = #generation state

fun map_state fields : state = fields

fun absorb_fallback service =
  let
    val {state, fallback_gate, missed_latch, missed_count,
         fallback_error, ...} = runtime_of service
    val old = !state
    val (latched, missed, error) = with_mutex fallback_gate (fn () =>
      let
        val captured = (!missed_latch, !missed_count, !fallback_error)
        val _ = missed_latch := false
        val _ = missed_count := 0
        val _ = fallback_error := NONE
      in captured end)
    val required = #rescan_required old orelse latched orelse isSome error
    val next = map_state
      {generation = #generation old,
       event_serial = #event_serial old,
       notifications = #notifications old,
       coalesced = #coalesced old,
       missed = #missed old + missed,
       pending = #pending old orelse required,
       rescan_required = required,
       scans = #scans old,
       hook_failures = #hook_failures old +
         (case error of NONE => 0 | SOME _ => 1),
       last_hook_error =
         (case error of
              NONE => #last_hook_error old
            | SOME value => SOME value)}
    val _ = state := next
  in next end

fun locked service action =
  let val {gate, ...} = runtime_of service
  in with_mutex gate (fn () => action (absorb_fallback service)) end

fun replace_state service next =
  let val {state, ...} = runtime_of service in state := next end

fun frame text = Int.toString (size text) ^ ":" ^ text

fun sort_unique compare items =
  Binaryset.listItems (Binaryset.addList (Binaryset.empty compare, items))

fun db_class DB.Axm = hhLearnData.AxiomClass
  | db_class DB.Def = hhLearnData.DefinitionClass
  | db_class DB.Thm = hhLearnData.TheoremClass

fun dep_compare ((left_owner, left_number), (right_owner, right_number)) =
  case String.compare (left_owner, right_owner) of
      EQUAL => Int.compare (left_number, right_number)
    | order => order

fun depnumber theorem = SOME (Dep.depnumber_of
  (Dep.depid_of (Tag.dep_of (Thm.tag theorem))))
  handle Feedback.HOL_ERR _ => NONE

fun dependencies theorem = Dep.depidl_of (Tag.dep_of (Thm.tag theorem))

fun statement theorem =
  hhLearnData.structural_goal_text (Thm.dest_thm theorem)

fun loaded_theories context =
  sort_unique String.compare (Theory.ancestry_in context "-" @
    (case Context.current_thy context of NONE => [] | SOME name => [name]))

fun runtime_sealed (inventory : hhTheoryInventory.runtime_inventory) name =
  case List.find (fn {name = candidate, ...} => candidate = name)
      (#entries inventory) of
      SOME {revision = hhTheoryInventory.Sealed _, ...} => true
    | _ => false

type raw_binding =
  {origin : binding_origin, identity : string, name : string,
   local_name : string, owner : string option, theorem : Thm.thm,
   statement : string, db_class : hhLearnData.db_class option,
   definition : bool, ordinal : int}

fun origin_fact_id (SavedOrigin id) = SOME id
  | origin_fact_id _ = NONE

fun origin_kind (SavedOrigin _) = SavedBinding
  | origin_kind (ProvisionalOrigin _) = ProvisionalBinding
  | origin_kind (NamespaceOrigin _) = NamespaceBinding

fun raw_database_with_checkpoint checkpoint
    context inventory service generation theories =
  let
    (* One fixed captured context owns this lazy table. Only successful
       immutable preparations are published; names and aliases stay per row. *)
    val owners = Unsynchronized.ref (Redblackmap.mkDict
      (hhLearnData.compare_canonical_strings_with_checkpoint checkpoint))
    fun prepared owner =
      let
        val _ = checkpoint ()
        val result = case Redblackmap.peek (!owners, owner) of
            SOME value => value
          | NONE =>
              let
                val value =
                  hhLearnData.prepare_saved_fact_owner_in_with_checkpoint
                    checkpoint context owner
                val next = Redblackmap.insert (!owners, owner, value)
                val _ = owners := next
              in value end
        val _ = checkpoint ()
      in result end
    val userdefs = DefnBaseCore.userdef_thmnames_in context
    fun is_userdef owner name = List.exists (fn {Thy, Name} =>
      Thy = owner andalso Name = name) userdefs
    fun one theory = Portable.mapi (fn ordinal => fn
      ((((owner, name), (theorem, info))) : DB.data) =>
        let
          val _ = checkpoint ()
          val qualified = owner ^ "Theory." ^ name
          val encoded_statement = statement theorem
          val (origin, identity) = if runtime_sealed inventory owner then
              let
                val id =
                  hhLearnData.saved_fact_id_from_prepared_with_checkpoint
                    checkpoint (prepared owner)
                  {name = name, statement = Thm.dest_thm theorem}
              in
                (SavedOrigin id,
                 "saved:" ^ hhLearnData.fact_id_canonical id)
              end
            else
              let
                val provisional =
                  {service = service, generation = generation,
                   owner = owner, name = name}
              in
                (ProvisionalOrigin provisional,
                 String.concat
                   ["provisional:", frame (IntInf.toString service),
                    frame (IntInf.toString generation), frame owner,
                    frame name, frame encoded_statement])
              end
          val definition = #class info = DB.Def orelse
            is_userdef owner name
        in
          {origin = origin, identity = identity, name = qualified,
           local_name = name, owner = SOME owner, theorem = theorem,
           statement = encoded_statement,
           db_class = SOME (db_class (#class info)),
           definition = definition, ordinal = ordinal} : raw_binding
        end) (DB.thy_in context theory)
  in List.concat (map one theories) end

fun raw_database context inventory service generation theories =
  raw_database_with_checkpoint hhReadinessMetrics.checkpoint
    context inventory service generation theories

fun raw_namespace service generation captured =
  Portable.mapi (fn ordinal => fn (name, theorem) =>
    {origin = NamespaceOrigin
       {service = service, generation = generation, name = name},
     identity = String.concat
       ["namespace:", frame (IntInf.toString service),
        frame (IntInf.toString generation), frame name,
        frame (statement theorem)],
     name = name, local_name = name, owner = NONE, theorem = theorem,
     statement = statement theorem, db_class = NONE,
     definition = false, ordinal = ordinal} : raw_binding) captured

(* This compiler-typed getter is deliberately called only by foreground
   capture/currentness operations.  Workers receive the resulting theorem
   values and never evaluate namespace lookup strings. *)
fun namespace_theorems () = mlThmData.unsafe_namespace_thms ()

fun stamp_of_namespace captured = Listsort.sort
  (fn ((left, _), (right, _)) => String.compare (left, right)) captured

fun namespace_stamp_equal ([], []) = true
  | namespace_stamp_equal
      ((left_name, left_value) :: left,
       (right_name, right_value) :: right) =
      left_name = right_name andalso
      Portable.pointer_eq (left_value, right_value) andalso
      namespace_stamp_equal (left, right)
  | namespace_stamp_equal _ = false

fun dependency_index rows =
  let
    fun add_first (row : raw_binding, table) =
      case depnumber (#theorem row) of
          NONE => table
        | SOME number =>
            let val owner = valOf (#owner row) in
              case Redblackmap.peek (table, (owner, number)) of
                  SOME _ => table
                | NONE => Redblackmap.insert
                    (table, (owner, number), (row, []))
            end
    fun add_alias_rev (row : raw_binding, table) =
      case (#owner row, depnumber (#theorem row)) of
          (SOME owner, SOME number) =>
            let
              val (first, aliases) =
                valOf (Redblackmap.peek (table, (owner, number)))
            in
              Redblackmap.insert
                (table, (owner, number), (first, #name row :: aliases))
            end
        | _ => table
    fun finish_group (key, (first, aliases), table) =
      Redblackmap.insert (table, key, (first, rev aliases))
    val database = List.filter (isSome o #owner) rows
    val first = foldl add_first (Redblackmap.mkDict dep_compare) database
    val reversed = foldl add_alias_rev first database
  in
    Redblackmap.foldl finish_group
      (Redblackmap.mkDict dep_compare) reversed
  end

fun aliases_of table row =
  case (#owner row, depnumber (#theorem row)) of
      (SOME owner, SOME number) =>
        #2 (valOf (Redblackmap.peek (table, (owner, number))))
    | _ => [#name row]

fun finish_binding context table (row : raw_binding) =
  let
    fun resolve raw =
      case Redblackmap.peek (table, raw) of
          NONE => ([], [], [raw])
        | SOME (candidate, _) =>
            if not (Theory.uptodate_thm_in context
                (#theorem candidate)) then ([], [], [raw])
            else (case origin_fact_id (#origin candidate) of
                 SOME id => ([id], [], [])
               | NONE => ([], [#identity candidate], []))
    val raw_ids = dependencies (#theorem row)
    val captures = map resolve raw_ids
    val dependency : dependency_capture =
      {raw_ids = raw_ids,
       saved = List.concat (map #1 captures),
       provisional = List.concat (map #2 captures),
       unresolved = List.concat (map #3 captures)}
  in
    Binding
      {origin = #origin row, identity = #identity row, name = #name row,
       local_name = #local_name row, owner = #owner row,
       theorem = #theorem row, statement = #statement row,
       db_class = #db_class row, definition = #definition row,
       ordinal = #ordinal row, aliases = aliases_of table row,
       dependencies = dependency}
  end

fun capture_source instance generation token context =
  let
    val captured_namespace = namespace_theorems ()
    val stamp = stamp_of_namespace captured_namespace
    val inventory = hhTheoryInventory.capture_runtime context
      (loaded_theories context)
    val theories = #order inventory
    val database_raw = raw_database context inventory instance generation
      theories
    fun stature_fact (row : raw_binding) : hhStature.captured_fact =
      {thmid = #name row, conclusion = Thm.concl (#theorem row),
       definition = #definition row}
    val statures = hhStature.create_statures_from_inventory context
      {current_theory = Context.current_thy context, theories = theories,
       facts = map stature_fact database_raw}
    val index = dependency_index database_raw
    val namespace_raw = raw_namespace instance generation captured_namespace
    fun finish row = (hhReadinessMetrics.checkpoint ();
      finish_binding context index row)
    val database = map finish database_raw
    val namespace = map finish namespace_raw
  in
    Source {context = context, token = token, generation = generation,
      inventory = inventory, theories = theories, database = database,
      namespace = namespace, statures = statures,
      namespace_stamp = stamp, ownership = ref ()}
  end

fun source_context (Source {context, ...}) = context
fun source_token (Source {token, ...}) = token
fun source_generation (Source {generation, ...}) = generation
fun source_inventory (Source {inventory, ...}) = inventory
fun source_theories (Source {theories, ...}) = theories
fun source_database (Source {database, ...}) = database
fun source_namespace (Source {namespace, ...}) = namespace
fun source_statures (Source {statures, ...}) = statures
fun source_bindings source = source_database source @ source_namespace source
fun source_namespace_stamp (Source {namespace_stamp, ...}) = namespace_stamp
fun source_ownership_marker (Source {ownership, ...}) = ownership

fun binding_kind (Binding {origin, ...}) = origin_kind origin
fun binding_identity (Binding {identity, ...}) = identity
fun binding_name (Binding {name, ...}) = name
fun binding_local_name (Binding {local_name, ...}) = local_name
fun binding_owner (Binding {owner, ...}) = owner
fun binding_theorem (Binding {theorem, ...}) = theorem
fun binding_fact_id (Binding {origin, ...}) = origin_fact_id origin
fun binding_db_class (Binding {db_class, ...}) = db_class
fun binding_definition (Binding {definition, ...}) = definition
fun binding_ordinal (Binding {ordinal, ...}) = ordinal
fun binding_aliases (Binding {aliases, ...}) = aliases
fun binding_dependencies (Binding {dependencies, ...}) = dependencies

(* Each logical token owns exactly one immutable source through its one-fill
   memo.  The source in turn retains the Context.t containing that token.
   This GC-managed cycle preserves live snapshots without a process-history
   root; absent an external snapshot/source handle, the pair is reclaimable. *)
fun fill_token (ViewToken {memo, ...}) source = memo := SOME source

fun token_source (ViewToken {memo, ...}) = !memo

fun begin_scan service = locked service (fn old =>
  let
    val generation = state_generation old + 1
    val token = ViewToken
      {serial = allocate next_token, memo = Unsynchronized.ref NONE,
       retained = Unsynchronized.ref NONE}
    val serial = #event_serial old
    val next = map_state
      {generation = generation, event_serial = serial,
       notifications = #notifications old, coalesced = #coalesced old,
       missed = #missed old, pending = #pending old,
       rescan_required = true, scans = #scans old,
       hook_failures = #hook_failures old,
       last_hook_error = #last_hook_error old}
    val _ = replace_state service next
  in (generation, token, serial, #missed old, #hook_failures old) end)

fun finish_scan service serial missed failures source = locked service
  (fn old =>
  let
    val clean = #event_serial old = serial andalso
      #missed old = missed andalso #hook_failures old = failures
    val next = map_state
      {generation = #generation old, event_serial = #event_serial old,
       notifications = #notifications old, coalesced = #coalesced old,
       missed = #missed old, pending = if clean then false else #pending old,
       rescan_required = if clean then false else true,
       scans = #scans old + 1, hook_failures = #hook_failures old,
       last_hook_error = #last_hook_error old}
    val _ = replace_state service next
  in source end)

fun rescan_runtime service =
  let
    val instance = service_instance service
    val (generation, token, serial, missed, failures) = begin_scan service
    val {scan_action, ...} = runtime_of service
    val action = !scan_action
    val _ = scan_action := NONE
    val _ = Option.app (fn run => run ()) action
    val context = Context.gen_update (fn old =>
      let val installed = Context.Data.put token_slot (SOME token) old
      in (installed, installed) end)
    val source = capture_source instance generation token context
    val _ = fill_token token source
  in finish_scan service serial missed failures source end

fun rescan service = with_service_registry (fn () =>
  rescan_runtime service)

fun make_runtime identity instance : service_runtime =
  let
    val worker : worker_control =
      {gate = Mutex.mutex (), changed = ConditionVar.conditionVar (),
       config = Unsynchronized.ref NONE,
       thread = Unsynchronized.ref NONE,
       queue = Unsynchronized.ref [], deferred = Unsynchronized.ref [],
       prepared = Unsynchronized.ref NONE,
       inflight = Unsynchronized.ref [],
       accepting = Unsynchronized.ref false,
       stop = Unsynchronized.ref false,
       phase = Unsynchronized.ref WorkerNotStarted,
       flush_request = Unsynchronized.ref NONE,
       materialize_retry_at = Unsynchronized.ref NONE,
       promotion_source = Unsynchronized.ref NONE,
       committed_generation = Unsynchronized.ref 0,
       cancelled = Unsynchronized.ref 0,
       retry_diagnostics = Unsynchronized.ref [],
       materialize_action = Unsynchronized.ref NONE,
       checkpoint_action = Unsynchronized.ref NONE}
    val learning : learning_control =
      {gate = Mutex.mutex (), changed = ConditionVar.conditionVar (),
       queue = Unsynchronized.ref [], current = Unsynchronized.ref NONE,
       current_cancel = Unsynchronized.ref NONE,
       active = Unsynchronized.ref [],
       completed_jobs = Unsynchronized.ref 0,
       failed_jobs = Unsynchronized.ref 0,
       cancelled_jobs = Unsynchronized.ref 0,
       thread = Unsynchronized.ref NONE,
       started = Unsynchronized.ref false,
       accepting = Unsynchronized.ref false,
       automatic = Unsynchronized.ref true,
       stop = Unsynchronized.ref false,
       epoch = Unsynchronized.ref 0,
       reset_fence = Unsynchronized.ref false,
       reset_owner = Unsynchronized.ref NONE,
       reset_revision = Unsynchronized.ref 0,
       reset_retrying = Unsynchronized.ref false,
       retry_thread = Unsynchronized.ref NONE,
       retry_cancel = Unsynchronized.ref NONE,
       pending_reset = Unsynchronized.ref NONE,
       pending_target = Unsynchronized.ref NONE,
       pending_command = Unsynchronized.ref NONE,
       write_elected = Unsynchronized.ref false,
       maintenance_thresholds = Unsynchronized.ref NONE,
       maintenance_pending = Unsynchronized.ref NONE,
       maintenance_retry = Unsynchronized.ref false,
       maintenance_serial = Unsynchronized.ref 0,
       maintenance_phase = Unsynchronized.ref MaintenanceIdle,
       maintenance_thread = Unsynchronized.ref NONE,
       maintenance_cancel = Unsynchronized.ref false,
       maintenance_action = Unsynchronized.ref NONE,
       maintenance_receipt_action = Unsynchronized.ref NONE,
       reset_outcome_action = Unsynchronized.ref NONE,
       reset_settlement_action = Unsynchronized.ref NONE,
       reset_retry_launch_action = Unsynchronized.ref NONE,
       reset_retry_join_action = Unsynchronized.ref NONE,
       reload_receipt_action = Unsynchronized.ref NONE,
       commit_error = Unsynchronized.ref NONE,
       reset_error = Unsynchronized.ref NONE,
       maintenance_error = Unsynchronized.ref NONE,
       submit_action = Unsynchronized.ref NONE,
       counts = Unsynchronized.ref (empty_learning_counts ()),
       graceful_timeout = Unsynchronized.ref (Time.fromSeconds 2)}
    val runtime =
      {identity = identity, instance = instance, gate = Mutex.mutex (),
       state = Unsynchronized.ref (empty_state ()),
       fallback_gate = Mutex.mutex (),
       missed_latch = Unsynchronized.ref false,
       missed_count = Unsynchronized.ref 0,
       fallback_error = Unsynchronized.ref NONE,
       fail_next = Unsynchronized.ref NONE,
       scan_action = Unsynchronized.ref NONE,
       worker = worker, publication_gate = Mutex.mutex (),
       staged = Unsynchronized.ref NONE,
       worker_pending = Unsynchronized.ref false,
       worker_epoch = Unsynchronized.ref 0,
       worker_owner = Unsynchronized.ref NONE,
       worker_selection = Unsynchronized.ref NONE,
       latest_inventory = Unsynchronized.ref 0,
       owned_threads_gate = Mutex.mutex (),
       owned_threads = Unsynchronized.ref [],
       learning = learning}
  in runtime end

fun attach_fresh_runtime
    (service as Service {runtime, runtime_generation, ...}) =
  let
    val _ = if isSome (!runtime) then
        raise ERR "attach_fresh_runtime" "service runtime is already attached"
      else ()
    val fresh = make_runtime (service_identity service)
      (service_instance service)
    val _ = runtime := SOME fresh
    val _ = runtime_generation := !runtime_generation + 1
  in () end

fun initialize {identity} =
  with_service_registry (fn () => let
    val instance = allocate next_service
    val self = Unsynchronized.ref (NONE : service option)
    val service = Service
      {identity = identity, instance = instance,
       runtime = Unsynchronized.ref
         (SOME (make_runtime identity instance)),
       lifecycle = Unsynchronized.ref NONE,
       runtime_generation = Unsynchronized.ref 1, self = self}
    val _ = self := SOME service
    val _ = with_service_registry_mutation (fn () =>
      (service_registry := Weak.weak (SOME self) :: !service_registry;
       hook_service := SOME service))
    val _ = rescan_runtime service
  in service end)

fun mark_rescan_required service = locked service (fn old =>
  let
    val next = map_state
      {generation = #generation old, event_serial = #event_serial old,
       notifications = #notifications old, coalesced = #coalesced old,
       missed = #missed old, pending = true, rescan_required = true,
       scans = #scans old, hook_failures = #hook_failures old,
       last_hook_error = #last_hook_error old}
    val _ = replace_state service next
  in () end)

fun current_source_runtime service =
  if locked service #rescan_required then NONE
  else
    let
      val context = Context.snapshot ()
      val candidate = Option.mapPartial token_source
        (view_token_in context)
      val valid = case candidate of
          NONE => false
        | SOME source =>
            Portable.pointer_eq (context, source_context source) andalso
            namespace_stamp_equal
              (stamp_of_namespace (namespace_theorems ()),
               source_namespace_stamp source) andalso
            Portable.pointer_eq (context, Context.snapshot ())
      val still_clean = not (locked service #rescan_required)
    in
      if valid andalso still_clean then candidate
      else (if still_clean then mark_rescan_required service else (); NONE)
    end

fun current_source service = with_service_registry (fn () =>
  current_source_runtime service)

fun source_is_current_runtime service source =
  case current_source_runtime service of
      SOME current => view_token_equal
        (source_token current, source_token source)
    | NONE => false

fun source_is_current service source = with_service_registry (fn () =>
  source_is_current_runtime service source)

fun registry_miss_for service =
  !hook_registry_missed <> !hook_registry_absorbed andalso
  (case !hook_service of
       SOME current => service_instance current = service_instance service
     | NONE => false)

fun request_pending_runtime service =
  let val missed = registry_miss_for service
  in locked service (fn old => #pending old orelse missed) end

fun request_pending service = with_service_registry (fn () =>
  request_pending_runtime service)

fun take_rescan_request_runtime service =
  if registry_miss_for service then true
  else locked service (fn old =>
    if not (#pending old) then false
    else
      let
        val next = map_state
          {generation = #generation old, event_serial = #event_serial old,
           notifications = #notifications old, coalesced = #coalesced old,
           missed = #missed old, pending = false,
           rescan_required = #rescan_required old, scans = #scans old,
           hook_failures = #hook_failures old,
           last_hook_error = #last_hook_error old}
        val _ = replace_state service next
      in true end)

fun take_rescan_request service = with_service_registry (fn () =>
  take_rescan_request_runtime service)

fun diagnostics_runtime service =
  let val registry_missed = registry_miss_for service in
    locked service (fn old =>
      let
        val identity = service_identity service
        val rescan_required = #rescan_required old orelse registry_missed
        val pending = #pending old orelse registry_missed
      in
        {service_identity = identity, notifications = #notifications old,
         coalesced = #coalesced old,
         missed = #missed old + (if registry_missed then 1 else 0),
         pending_requests = if pending then 1 else 0,
         rescan_required = rescan_required, scans = #scans old,
         hook_failures = #hook_failures old,
         last_hook_error = #last_hook_error old}
      end)
  end

fun diagnostics service = with_service_registry (fn () =>
  diagnostics_runtime service)

fun cheap_notify (service as Service {runtime, ...}) =
  case !runtime of
      NONE => ()
    | SOME runtime =>
        let
          val {gate, state, missed_latch, missed_count,
               fallback_gate, fallback_error, fail_next, ...} = runtime
          val injected = !fail_next
          val _ = fail_next := NONE
          fun record_failure error = with_mutex fallback_gate (fn () =>
            (fallback_error := SOME (General.exnMessage error);
             missed_latch := true))
          fun notify () =
            ((case injected of
                 NONE => ()
               | SOME message => raise ERR "theory_hook" message);
             Thread_Attributes.with_attributes
               Thread_Attributes.no_interrupts
               (fn original_attributes =>
                 if Mutex.trylock gate then
                   let
                     val result = Exn.capture (fn () =>
                       let
                         val old = absorb_fallback service
                         val next = map_state
                           {generation = #generation old,
                            event_serial = #event_serial old + 1,
                            notifications = #notifications old + 1,
                            coalesced = #coalesced old +
                              (if #pending old then 1 else 0),
                            missed = #missed old, pending = true,
                            rescan_required = true, scans = #scans old,
                            hook_failures = #hook_failures old,
                            last_hook_error = #last_hook_error old}
                         val _ = state := next
                       in () end) ()
                     val _ = Mutex.unlock gate
                   in Exn.release result end
                 else
                   Thread_Attributes.with_attributes original_attributes
                     (fn _ => with_mutex fallback_gate (fn () =>
                       (missed_latch := true;
                        missed_count := !missed_count + 1)))))
        in notify () handle error => record_failure error end

fun notify_hook () = case !hook_service of
    NONE => ()
  | SOME service => cheap_notify service

fun record_registry_miss () =
  hook_registry_missed := !hook_registry_missed + 1

fun theory_hook _ =
  if !hook_transition then record_registry_miss ()
  else case !service_registry_gate of
      NONE => record_registry_miss ()
    | SOME captured =>
        let val gate = #gate captured in
        Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
          (fn _ =>
            if Mutex.trylock gate then
              let
                val result = Exn.capture (fn () =>
                  case !service_registry_gate of
                      SOME current =>
                        if Portable.pointer_eq (gate, #gate current)
                           andalso !(#open_for_calls current)
                           andalso not (!hook_transition)
                        then (try_absorb_registry_miss captured;
                              notify_hook ())
                        else record_registry_miss ()
                    | NONE => record_registry_miss ()) ()
                val _ = Mutex.unlock gate
              in Exn.release result end
            else record_registry_miss ())
        end

val _ = Theory.register_hook ("hhLearnSession", theory_hook)

fun with_notification_gate service action =
  with_service_registry (fn () =>
    let val {gate, ...} = runtime_of service
    in with_mutex gate action end)

fun inject_hook_failure service message = with_service_registry (fn () =>
  let val {fail_next, ...} = runtime_of service
  in fail_next := SOME message end)

fun inject_scan_action service action = with_service_registry (fn () =>
  let val {scan_action, ...} = runtime_of service
  in scan_action := SOME action end)

fun merge_scopes context scopes =
  let
    val names = sort_unique String.compare
      (List.concat (map (map #1 o hhLearnData.revision_scope_entries) scopes))
    val revisions = map (hhLearnData.theory_revision_in context) names
  in hhLearnData.revision_scope_of_revisions revisions end

fun goal_fresh context (assumptions, conclusion) =
  List.all (Term.uptodate_term_in context) (conclusion :: assumptions)

fun binding_evidence_equal context (left, right) =
  let
    val Binding {statement = left_statement, ...} = left
    val Binding {statement = right_statement, ...} = right
  in
    binding_local_name left = binding_local_name right andalso
    binding_owner left = binding_owner right andalso
    left_statement = right_statement andalso
    #raw_ids (binding_dependencies left) =
      #raw_ids (binding_dependencies right) andalso
    binding_db_class left = binding_db_class right andalso
    binding_definition left = binding_definition right andalso
    Theory.uptodate_thm_in context (binding_theorem left) andalso
    Theory.uptodate_thm_in context (binding_theorem right)
  end

fun derive_anonymous
    {source, goal, premise_bindings, input_unresolved, destination} =
  let
    val context = source_context destination
    fun captured binding = List.exists (fn candidate =>
      binding_identity candidate = binding_identity binding)
      (source_bindings source)
    fun destination_binding binding =
      case binding_owner binding of
          NONE => NONE
        | SOME owner => List.find (fn candidate =>
            binding_owner candidate = SOME owner andalso
            binding_local_name candidate = binding_local_name binding)
            (source_database destination)
    fun durable_fact binding = case destination_binding binding of
        SOME candidate =>
          if captured binding andalso
             binding_evidence_equal context (binding, candidate)
          then binding_fact_id candidate else NONE
      | NONE => NONE
    val facts = List.mapPartial durable_fact premise_bindings
    val local_missing = List.mapPartial (fn binding =>
      case durable_fact binding of
          SOME _ => NONE
        | NONE => SOME (binding_identity binding)) premise_bindings
    val unresolved = input_unresolved @ local_missing
    val goal_scope =
      if goal_fresh context goal then
        SOME (hhLearnData.revision_scope_of_goal context goal)
        handle Feedback.HOL_ERR _ => NONE
      else NONE
    val scope = case goal_scope of
        NONE => NONE
      | SOME base => if null unresolved then
          SOME (merge_scopes context
            (base :: map hhLearnData.fact_id_scope facts))
        else NONE
  in Anonymous
    {source = source, goal = goal, premise_bindings = premise_bindings,
     input_unresolved = input_unresolved, scope = scope, premises = facts,
     unresolved = unresolved} end

fun capture_anonymous {source, goal, premises, unresolved} =
  derive_anonymous
    {source = source, goal = goal, premise_bindings = premises,
     input_unresolved = unresolved, destination = source}

fun capture_checked source result =
  CheckedCapture {source = source, result = result}

fun anonymous_scope (Anonymous {scope, ...}) = scope
fun anonymous_premises (Anonymous {premises, ...}) = premises
fun anonymous_unresolved (Anonymous {unresolved, ...}) = unresolved
fun anonymous_source (Anonymous {source, ...}) = source
fun anonymous_goal (Anonymous {goal, ...}) = goal
fun anonymous_premise_bindings
    (Anonymous {premise_bindings, ...}) = premise_bindings
fun anonymous_input_unresolved
    (Anonymous {input_unresolved, ...}) = input_unresolved
fun anonymous_provisional anonymous =
  not (isSome (anonymous_scope anonymous))

fun transition_anonymous
    {capture = Anonymous
       {source, goal, premise_bindings, input_unresolved, ...},
     destination} =
  derive_anonymous
    {source = source, goal = goal, premise_bindings = premise_bindings,
     input_unresolved = input_unresolved, destination = destination}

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

fun theory_revision inventory theory =
  Option.map #revision (List.find
    (fn {name, ...} => name = theory) (#entries inventory))

fun theory_bindings source theory = List.filter
  (fn binding => binding_owner binding = SOME theory)
  (source_database source)

fun compare_binding_sets context old fresh =
  let
    fun named name bindings =
      case List.filter
        (fn binding => binding_local_name binding = name) bindings of
          [binding] => SOME binding
        | _ => NONE
    fun compare_old binding =
      case named (binding_local_name binding) fresh of
          SOME candidate =>
            if binding_evidence_equal context (binding, candidate)
            then (SOME (binding, candidate), NONE)
            else (NONE, SOME (binding_local_name binding))
        | NONE => (NONE, SOME (binding_local_name binding))
    val comparisons = map compare_old old
    val added = List.mapPartial (fn binding =>
      if isSome (named (binding_local_name binding) old) then NONE
      else SOME (binding_local_name binding)) fresh
    val changed = sort_unique String.compare
      (List.mapPartial #2 comparisons @ added)
    val relationships = List.mapPartial #1 comparisons
  in
    {exact = null changed andalso length old = length fresh,
     changed = changed, relationships = relationships}
  end

fun unresolved_artifact artifact = List.mapPartial (fn evidence =>
  case hhLearnData.evidence_source_proofs evidence of
      [proof] =>
        let
          val missing = List.concat (map
            (hhLearnData.dependency_unresolved o
             hhLearnData.source_witness_evidence)
            (hhLearnData.source_proof_witnesses proof))
          val owner = hhLearnData.source_proof_owner proof
        in if null missing then NONE else
          SOME (valOf (hhLearnData.fact_id_name owner), missing) end
    | _ => NONE) (hhLearnBase.artifact_evidence artifact)

fun artifact_fact_map artifact = List.mapPartial (fn evidence =>
  case hhLearnData.evidence_facts evidence of
      [fact] => SOME (valOf (hhLearnData.fact_id_name
        (hhLearnData.fact_record_id fact)), hhLearnData.fact_record_id fact)
    | _ => NONE) (hhLearnBase.artifact_evidence artifact)

fun promote_theory {provisional, sealed, theory} =
  case theory_revision (source_inventory provisional) theory of
      SOME (hhTheoryInventory.Open _) =>
        (case theory_revision (source_inventory sealed) theory of
             SOME (hhTheoryInventory.Sealed _) =>
               ((let
                   val artifact = hhLearnBase.capture_theory
                     (source_context sealed) theory
                   val old = theory_bindings provisional theory
                   val fresh = theory_bindings sealed theory
                   val comparison = compare_binding_sets
                     (source_context sealed) old fresh
                   val changed = #changed comparison
                   val unresolved = unresolved_artifact artifact
                   val facts = artifact_fact_map artifact
                   fun relationship (binding, _) =
                     let val qualified = theory ^ "Theory." ^
                           binding_local_name binding
                     in case List.find (fn (name, _) => name = qualified)
                           facts of
                           SOME (_, id) => SOME (binding_identity binding, id)
                         | NONE => NONE
                     end
                   val relationships = List.mapPartial relationship
                     (#relationships comparison)
                 in
                   if #exact comparison andalso null unresolved andalso
                      length relationships = length old then
                     Promoted {retained = provisional, artifact = artifact,
                       relationships = relationships}
                   else Recomputed
                     {retained = provisional, artifact = artifact,
                      changed = changed, unresolved = unresolved,
                      relationships = relationships}
                 end)
                handle error => if Exn.is_interrupt error then
                    Exn.reraise error
                  else NotSealed
                    {retained = provisional,
                     reason = General.exnMessage error})
           | _ => NotSealed
               {retained = provisional,
                reason = "theory has no confirmed sealed revision"})
    | _ => NotSealed
        {retained = provisional,
         reason = "captured source is not provisional for theory"}

fun all_sealed source theories = List.all (fn theory =>
  case theory_revision (source_inventory source) theory of
      SOME (hhTheoryInventory.Sealed _) => true
    | _ => false) theories

fun load_captured_with_validation checkpoint source
    {theories, validation_theories, base_root, delta} =
  if all_sealed source validation_theories then
    hhLearnBase.load_with_validation_checkpoint checkpoint
      {context = source_context source, theories = theories,
       validation_theories = validation_theories,
       base_root = base_root, delta = delta}
  else raise ERR "load_captured" "requested source includes an open theory"

fun load_captured_with_checkpoint checkpoint source
    {theories, base_root, delta} =
  if all_sealed source theories then
    hhLearnBase.load_with_checkpoint checkpoint
      {context = source_context source, theories = theories,
       base_root = base_root, delta = delta}
  else raise ERR "load_captured" "requested source includes an open theory"

fun load_captured source fields =
  load_captured_with_checkpoint (fn () => ()) source fields

fun assemble_captured source
    {cache, store, theories, base_root, view, allowed, constants} =
  if all_sealed source theories then
    hhLearnAssemble.assemble_store
      {cache = cache, store = store, context = source_context source,
       theories = theories, base_root = base_root, view = view,
       allowed = allowed, constants = constants}
  else raise ERR "assemble_captured"
    "requested source includes an open theory"

fun generation_source
    (RetainedGeneration {source, ...}) = source
fun generation_result
    (RetainedGeneration {result, ...}) = result
fun generation_durability
    (RetainedGeneration {durability, ...}) = durability
fun generation_candidate
    (RetainedGeneration {candidate, ...}) = candidate
fun generation_epoch
    (RetainedGeneration {epoch, ...}) = epoch
fun generation_tickets
    (RetainedGeneration {tickets, ...}) = tickets
fun generation_owner
    (RetainedGeneration {owner, ...}) = owner
fun generation_selection
    (RetainedGeneration {selection, ...}) = selection

fun invocation_kind (Invocation {kind, ...}) = kind
fun invocation_pending (Invocation {pending, ...}) = pending
fun invocation_source (Invocation {source, ...}) = source
fun invocation_generation (Invocation {generation, ...}) = generation

val public_service_slot = Unsynchronized.ref (NONE : service option)

fun public_service () =
  with_service_registry (fn () =>
    let
      val _ = Task07Probe.hit "service"
      val service = case !hook_service of
          SOME current => current
        | NONE =>
            (case !public_service_slot of
                 SOME current => current
               | NONE => initialize {identity = "holyhammer-public"})
      val _ = public_service_slot := SOME service
    in service end)

fun ticket_serial (WorkerTicket {serial, ...}) = serial
fun ticket_service (WorkerTicket {service, ...}) = service
fun ticket_cancelled (WorkerTicket {cancelled, ...}) = !cancelled
fun set_ticket_cancelled (WorkerTicket {cancelled, ...}) =
  cancelled := true
fun clear_ticket_cancelled (WorkerTicket {cancelled, ...}) =
  cancelled := false
fun raw_ticket_status (WorkerTicket {status, ...}) = !status
fun set_ticket_status (WorkerTicket {status, ...}) value = status := value

fun queued_ticket (QueuedWork {ticket, ...}) = ticket
fun queued_epoch (QueuedWork {epoch, ...}) = epoch
fun queued_at (QueuedWork {queued_at, ...}) = queued_at
fun queued_source (QueuedWork {source, ...}) = source
fun queued_theories (QueuedWork {theories, ...}) = theories
fun queued_allowed (QueuedWork {allowed, ...}) = allowed
fun queued_input (QueuedWork {input, ...}) = input
fun queued_selection (QueuedWork {selection, ...}) = selection
fun queued_with_source source
      (QueuedWork {ticket, theories, allowed, input, selection, epoch,
                   queued_at, ...}) =
  QueuedWork {ticket = ticket, source = source, theories = theories,
    allowed = allowed, input = input, selection = selection, epoch = epoch,
    queued_at = queued_at}

fun prepared_work (item : prepared_work) = #work item
fun prepared_ticket item = queued_ticket (prepared_work item)
fun prepared_evidence (item : prepared_work) = map (fn contribution =>
  case contribution of
      FactContribution {evidence, ...} => evidence
    | ObservationContribution {evidence, ...} => evidence)
  (#contributions item)

fun contribution_operation_with_checkpoint checkpoint contribution =
  case contribution of
      FactContribution
        {compatibility, fact, document, proof, ...} =>
          hhLearnStore.upsert_fact_variant_with_checkpoint checkpoint
            {compatibility = compatibility, fact = fact,
             document = document, source_proof = SOME proof}
    | ObservationContribution
        {compatibility, document, observation, ...} =>
          hhLearnStore.insert_observation_with_checkpoint checkpoint
            {compatibility = compatibility, document = document,
             observation = observation}

fun contribution_operation contribution =
  contribution_operation_with_checkpoint (fn () => ()) contribution

fun prepared_operations (item : prepared_work) = #operations item

fun control_of service = #worker (runtime_of service)
fun learning_control_of service = #learning (runtime_of service)

fun with_learning_gate service action =
  let val {gate, ...} = learning_control_of service
  in with_mutex gate action end

fun signal_learning service =
  let val {changed, ...} = learning_control_of service
  in ConditionVar.broadcast changed end

fun evidence_fact_count evidence = List.foldl (fn (item, count) =>
  count + length (hhLearnData.evidence_facts item)) 0 evidence

fun evidence_document_count evidence = List.foldl (fn (item, count) =>
  count + length (hhLearnData.evidence_documents item)) 0 evidence

fun evidence_observation_count evidence = List.foldl (fn (item, count) =>
  count + length (hhLearnData.evidence_source_proofs item) +
    length (hhLearnData.evidence_observations item)) 0 evidence

fun record_learning_counts_guarded service guard epoch candidate
    (loaded : hhLearnBase.load_result) (result : hhLearnAssemble.result) =
  let
    val base = List.concat (map hhLearnBase.loaded_source_evidence
      (#sources loaded))
    fun classify ((_, reason), (missing, stale, incompatible, schemas)) =
      case reason of
          hhLearnBase.Missing => (missing + 1, stale, incompatible, schemas)
        | hhLearnBase.Stale _ =>
            (missing, stale + 1, incompatible, schemas)
        | hhLearnBase.Incompatible _ =>
            (missing, stale, incompatible + 1, schemas)
        | hhLearnBase.Unsupported _ =>
            (missing, stale, incompatible + 1, schemas + 1)
        | hhLearnBase.Malformed _ =>
            (missing, stale, incompatible + 1, schemas)
    val (missing, stale, incompatible, schemas) =
      List.foldl classify (0, 0, 0, 0) (#misses loaded)
    val diagnostics = #diagnostics result
    val metrics = #source_metrics diagnostics
    val counts : learning_counts =
      {active_facts = length (hhLearnData.evidence_facts
         (#evidence result)),
       base_facts = evidence_fact_count base,
       delta_facts = evidence_fact_count (#delta loaded),
       documents = #documents diagnostics,
       observations = #observations diagnostics,
       base_documents = evidence_document_count base,
       base_observations = evidence_observation_count base,
       missing_bases = missing, stale_bases = stale,
       incompatible_bases = incompatible,
       incompatible_schemas = schemas,
       cache_hits = #cache_hits metrics +
         (case #status diagnostics of
              hhLearnAssemble.AssembledHit => 1
            | _ => 0),
       cache_rebuilds = length (#rebuilds metrics) +
         (case #status diagnostics of
              hhLearnAssemble.AssembledHit => 0
            | _ => 1),
       model_generation = candidate}
    val {worker_epoch, latest_inventory, ...} = runtime_of service
    val {counts = stored, ...} = learning_control_of service
  in
    with_learning_gate service (fn () =>
      let
        val {epoch = control_epoch, reset_fence, ...} =
          learning_control_of service
      in
        with_mutex (#gate (control_of service)) (fn () =>
          if guard () andalso !control_epoch = epoch andalso
             not (!reset_fence) andalso
             !worker_epoch = epoch andalso !latest_inventory = candidate
          then stored := counts else ());
        signal_learning service
      end)
  end

fun record_learning_counts service epoch candidate loaded result =
  record_learning_counts_guarded service (fn () => true) epoch candidate
    loaded result

fun with_worker_gate service action =
  let val {gate, ...} = control_of service
  in with_mutex gate action end

fun signal_worker service =
  let val {changed, ...} = control_of service
  in ConditionVar.broadcast changed end

fun worker_idle service =
  let val {queue, deferred, prepared, inflight, ...} = control_of service
  in null (!queue) andalso null (!deferred) andalso
    not (isSome (!prepared)) andalso null (!inflight)
  end

fun refresh_worker_pending service =
  let val {worker_pending, ...} = runtime_of service
  in worker_pending := not (worker_idle service) end

fun service_has_pending service =
  let val {state, worker_pending, ...} = runtime_of service
  in #pending (!state) orelse !worker_pending end

fun persistence_error_text error =
  case error of
      hhLearnStore.Cancelled => "cancelled"
    | hhLearnStore.LockUnavailable => "journal lock unavailable"
    | hhLearnStore.EpochChanged {expected, actual} =>
        "journal epoch changed from " ^ IntInf.toString expected ^ " to " ^
        IntInf.toString actual
    | hhLearnStore.StoreIdentityChanged {expected, actual} =>
        "store identity changed from " ^ expected ^ " to " ^ actual
    | hhLearnStore.MigrationRequired schema =>
        "journal schema " ^ Int.toString schema ^ " requires migration"
    | hhLearnStore.SourceAdvanced {expected, actual} =>
        "journal advanced from " ^ IntInf.toString expected ^ " to " ^
        IntInf.toString actual
    | hhLearnStore.JournalRejected _ => "journal rejected"
    | hhLearnStore.PersistenceIO message => message

(* Called with the learning gate held.  Invalidation retires the operation,
   not merely its current attempt: old continuations cannot restore a token. *)
fun invalidate_maintenance_locked service =
  let
    val {maintenance_cancel, maintenance_serial, maintenance_phase,
         maintenance_pending, maintenance_retry, maintenance_error, ...} =
      learning_control_of service
  in
    maintenance_cancel := true;
    maintenance_serial := !maintenance_serial + 1;
    maintenance_phase := MaintenanceIdle;
    maintenance_pending := NONE;
    maintenance_retry := false;
    maintenance_error := NONE
  end

fun run_learning_maintenance service cancelled =
  let
    val control = learning_control_of service
    val WorkerConfig {writer, limits = WorkerLimits limits, ...} =
      with_worker_gate service (fn () => valOf
        (!(#config (control_of service))))
    fun phase_generation phase = case phase of
        MaintenanceIdle => NONE
      | MaintenancePreparing generation => SOME generation
      | MaintenancePublishing generation => SOME generation
    fun owned generation epoch =
      phase_generation (!(#maintenance_phase control)) = SOME generation
      andalso !(#epoch control) = epoch
      andalso not (!(#reset_fence control))
    val election = with_learning_gate service (fn () =>
      let
        val {write_elected, maintenance_thresholds, maintenance_pending,
             maintenance_retry, maintenance_serial, maintenance_phase,
             maintenance_cancel, maintenance_action, maintenance_error,
             epoch, reset_fence, ...} = control
        val permitted = !write_elected orelse isSome (!maintenance_pending)
          orelse !maintenance_retry
      in
        case (!maintenance_thresholds, !maintenance_phase) of
            (NONE, _) => MaintenanceSkipped
          | (_, phase) => if isSome (!(#maintenance_thread control)) orelse
              isSome (phase_generation phase) then
              MaintenanceWait
            else if not permitted orelse !reset_fence orelse cancelled () then
              MaintenanceSkipped
            else
              let
                val generation = !maintenance_serial + 1
                val _ = maintenance_serial := generation
                val _ = maintenance_phase := MaintenancePreparing generation
                val _ = maintenance_cancel := false
                val _ = case !maintenance_error of
                    NONE => ()
                  | SOME (_, message) =>
                      maintenance_error := SOME (generation, message)
              in
                MaintenanceOwned
                  {generation = generation, epoch = !epoch,
                   thresholds = valOf (!maintenance_thresholds),
                   pending = !maintenance_pending,
                   action = !maintenance_action}
              end
      end)
    fun wait_for_owner () =
      let
        val {gate, changed, maintenance_phase, maintenance_cancel, ...} =
          control
        fun wait () = if not (isSome (!(#maintenance_thread control))) andalso
            !maintenance_phase = MaintenanceIdle then ()
          else if cancelled () then
              (maintenance_cancel := true; ConditionVar.broadcast changed)
            else (ignore (ConditionVar.waitUntil (changed, gate,
                    Time.+ (Time.now (), Time.fromMilliseconds 10)));
                  wait ())
      in with_mutex gate wait end
    fun update generation epoch action =
      with_learning_gate service (fn () =>
        (if owned generation epoch then action () else ();
         signal_learning service))
    fun store_error generation epoch pending error =
      update generation epoch (fn () =>
        (#maintenance_pending control := pending;
         #maintenance_retry control := true;
         #maintenance_error control := SOME
           (generation, persistence_error_text error);
         #maintenance_phase control := MaintenanceIdle))
    fun store_success generation epoch =
      update generation epoch (fn () =>
        (#maintenance_pending control := NONE;
         #maintenance_retry control := false;
         #maintenance_error control := NONE;
         #maintenance_phase control := MaintenanceIdle))
    fun own {generation, epoch, thresholds, pending, action} =
      let
        (* Always retain the exact most recently prepared usable token, even
           when an exception crosses preparation or publication. *)
        val retained = Unsynchronized.ref pending
        fun poll () =
          let
            fun stopped () = with_learning_gate service (fn () =>
              !(#maintenance_cancel control) orelse cancelled () orelse
              not (owned generation epoch))
            val _ = if stopped () then raise Interrupt else ()
            val _ = Option.app (fn checkpoint => checkpoint ()) action
          in if stopped () then raise Interrupt else () end
        fun prepare () = hhLearnStore.prepare_compaction_with_checkpoint
          poll writer thresholds
        fun publish replacements preparation =
          case preparation of
              hhLearnStore.MaintenanceNotRequired =>
                store_success generation epoch
            | hhLearnStore.MaintenancePreparationFailed error =>
                store_error generation epoch (!retained) error
            | hhLearnStore.MaintenancePrepared token =>
                let
                  val _ = retained := SOME token
                  val elected = with_learning_gate service (fn () =>
                    if owned generation epoch then
                      (#maintenance_pending control := SOME token;
                       #maintenance_phase control :=
                         MaintenancePublishing generation; true)
                    else false)
                in
                  if not elected then ()
                  else case hhLearnStore.publish_maintenance writer
                    {pending = token, cancelled = (fn () =>
                       (poll (); false) handle Interrupt => true),
                     attempts = #commit_attempts limits,
                     backoff = #retry_backoff limits} of
                      hhLearnStore.MaintenanceDurable {epoch = receipt_epoch,
                          sequence, ...} =>
                        let
                          val receipt_action =
                            with_learning_gate service (fn () =>
                              let
                                val saved =
                                  !(#maintenance_receipt_action control)
                                val _ = #maintenance_receipt_action control :=
                                  NONE
                              in saved end)
                          val _ = Option.app (fn run => run ()) receipt_action
                          val _ = update generation epoch (fn () =>
                            if receipt_epoch <> epoch then () else
                              with_worker_gate service (fn () =>
                                let val {committed_generation, ...} =
                                  control_of service
                                in committed_generation := IntInf.max
                                  (!committed_generation, sequence) end))
                        in store_success generation epoch end
                    | hhLearnStore.MaintenanceNotDurable
                        {pending = token, error} =>
                        (retained := SOME token;
                         case error of
                             hhLearnStore.SourceAdvanced _ =>
                               if replacements > 0 then
                                 (poll (); publish (replacements - 1)
                                   (prepare ()))
                               else store_error generation epoch
                                 (!retained) error
                           | _ => store_error generation epoch
                               (!retained) error)
                    | hhLearnStore.MaintenanceUnavailable error =>
                        store_error generation epoch (!retained) error
                end
        val prepared = case pending of
            SOME token => hhLearnStore.MaintenancePrepared token
          | NONE => prepare ()
      in
        publish (#commit_attempts limits) prepared
        handle error => store_error generation epoch (!retained)
          (if Exn.is_interrupt error then hhLearnStore.Cancelled
           else hhLearnStore.PersistenceIO (General.exnMessage error))
      end
  in
    case election of
        MaintenanceSkipped => ()
      | MaintenanceWait =>
          (wait_for_owner ();
           if cancelled () orelse
              not (with_learning_gate service (fn () =>
                !(#maintenance_retry control)))
           then () else run_learning_maintenance service cancelled)
      | MaintenanceOwned ownership =>
          let
            val generation = #generation ownership
            val _ = with_learning_gate service (fn () =>
              if not (owned generation (#epoch ownership)) orelse
                 isSome (!(#maintenance_thread control)) then () else
              let
                fun finish () = with_learning_gate service (fn () =>
                  (case !(#maintenance_thread control) of
                       SOME (owner, _) => if owner = generation then
                         #maintenance_thread control := NONE else ()
                     | NONE => ();
                   signal_learning service))
                fun work () =
                  ((own ownership handle error =>
                      store_error generation (#epoch ownership)
                        (#pending ownership)
                        (hhLearnStore.PersistenceIO
                          (General.exnMessage error)));
                   finish ())
                val _ = Thread_Attributes.with_attributes
                  Thread_Attributes.no_interrupts (fn _ =>
                    let
                      val _ = Task07Probe.hit "learning-fork-1"
                      val thread = Thread.fork (work,
                        [Thread.InterruptState Thread.InterruptDefer])
                      val _ = register_owned_thread service thread
                    in
                      #maintenance_thread control := SOME (generation, thread)
                    end)
              in () end)
          in wait_for_owner () end
  end

fun take_at_most count items =
  let
    fun take 0 rest taken = (rev taken, rest)
      | take _ [] taken = (rev taken, [])
      | take left (item :: rest) taken =
          take (left - 1) rest (item :: taken)
  in take count items [] end

fun retain_diagnostic message values =
  #1 (take_at_most 4 (message :: values))

fun same_source (left, right) =
  view_token_equal (source_token left, source_token right)

fun all_generation_tickets_live generation =
  List.all (not o ticket_cancelled) (generation_tickets generation)

fun generation_compatible service source epoch generation =
  let val {worker_owner, worker_selection, ...} = runtime_of service
  in
    same_source (source, generation_source generation) andalso
    generation_epoch generation = epoch andalso
    SOME (generation_owner generation) = !worker_owner andalso
    SOME (generation_selection generation) = !worker_selection andalso
    all_generation_tickets_live generation
  end

fun durable generation =
  case generation_durability generation of
      DurableGeneration _ => true
    | MemoryGeneration => false

fun prefer_generation old fresh =
  generation_candidate fresh > generation_candidate old orelse
  (generation_candidate fresh = generation_candidate old andalso
   durable fresh andalso not (durable old))

fun install_staged service generation =
  let
    val {publication_gate, staged, worker_epoch,
         latest_inventory, ...} = runtime_of service
  in with_mutex publication_gate (fn () =>
    if generation_epoch generation <> !worker_epoch orelse
       generation_candidate generation <> !latest_inventory orelse
       not (generation_compatible service (generation_source generation)
         (!worker_epoch) generation)
    then ()
    else case !staged of
        NONE => staged := SOME generation
      | SOME old => if not (generation_compatible service
          (generation_source old) (!worker_epoch) old) orelse
          prefer_generation old generation
          then staged := SOME generation else ())
  end

fun acquire_generation_runtime service source =
  let
    val {publication_gate, staged, worker_epoch,
         latest_inventory, ...} = runtime_of service
    val current = source_is_current_runtime service source
    val pending = service_has_pending service
    val epoch = !worker_epoch
    fun fallback () = Invocation
      {kind = CapturedFallback, pending = pending, source = source,
       generation = NONE}
    fun retained () =
      case token_retained (source_token source) of
          SOME generation =>
            if generation_compatible service source epoch generation
            then Invocation
              {kind = CompatibleRetained, pending = pending,
               source = source, generation = SOME generation}
            else fallback ()
        | NONE => fallback ()
    fun acquired () =
      let
        val existing = case token_retained (source_token source) of
            SOME generation =>
              if generation_compatible service source epoch generation
              then SOME generation else NONE
          | NONE => NONE
        val candidate = case !staged of
            SOME generation =>
              if generation_candidate generation = !latest_inventory andalso
                 generation_compatible service source epoch generation
              then SOME generation else NONE
          | NONE => NONE
        val selected = case (existing, candidate) of
            (NONE, value) => value
          | (value, NONE) => value
          | (SOME old, SOME fresh) =>
              SOME (if prefer_generation old fresh then fresh else old)
        val published = case (existing, selected) of
            (NONE, SOME _) => true
          | (SOME old, SOME fresh) => prefer_generation old fresh
          | _ => false
        val _ = case selected of
            SOME generation =>
              if generation_compatible service source epoch generation
              then set_token_retained (source_token source) selected
              else ()
          | NONE => ()
      in
        case selected of
            SOME generation =>
              if generation_compatible service source epoch generation
              then Invocation
                {kind = if published then NewlyPublished
                        else CompatibleRetained,
                 pending = pending, source = source,
                 generation = SOME generation}
              else fallback ()
          | NONE => fallback ()
      end
  in
    if not current then fallback ()
    else
      Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
        (fn _ =>
          if Mutex.trylock publication_gate then
            let
              val result = Exn.capture acquired ()
              val _ = Mutex.unlock publication_gate
            in Exn.release result end
          else retained ())
  end

fun acquire_generation service source = with_service_registry (fn () =>
  acquire_generation_runtime service source)

(* Empty cannot name a HOL theory.  At the captured selector boundary it
   represents no current theory: no local bonus or matching theory marker.
   It is never used as an ancestry lookup target. *)
fun current_theory_name context =
  Option.getOpt (Context.current_thy context, "")

fun captured_selector_data service source =
  let
    val context = source_context source
    val current = current_theory_name context
    val bindings = source_bindings source
    val statures = source_statures source
    val invocation = acquire_generation_runtime service source
    val retained = invocation_generation invocation
    val retained_rows = case retained of
        NONE => []
      | SOME generation =>
          #2 (hhLearn.training_candidate_thmdata
            (#views (generation_result generation)))
    fun selector_name binding =
      case binding_owner binding of
          SOME _ => binding_name binding
        | NONE => mlThmData.namespace_tag ^ "Theory." ^ binding_name binding
    fun retained_features name =
      Option.map #2 (List.find (fn (candidate, _) => candidate = name)
        retained_rows)
    fun append_binding (binding, (rows, facts, seen)) =
      let
        val _ = hhReadinessMetrics.checkpoint ()
        val theorem = binding_theorem binding
        val goal = Thm.dest_thm theorem
      in
        if isSome (binding_owner binding) andalso
           not (Theory.uptodate_thm_in context theorem) then
          (rows, facts, seen)
        else
          let
            val name = selector_name binding
            val features = case retained_features name of
                SOME captured => captured
              | NONE =>
                  let
                    val captured = hhReadinessMetrics.measure
                      hhReadinessMetrics.Extraction (fn () =>
                        mlFeature.sfea_of_goal_in context true goal)
                    val _ = hhReadinessMetrics.count
                      "selector_feature_rows" 1
                  in
                    hhReadinessMetrics.measure
                      hhReadinessMetrics.Conversion (fn () =>
                        let val strings = mlFeature.captured_sfea captured
                            val result = aiLib.mk_fast_set Int.compare
                              (map (fn value =>
                                (hhReadinessMetrics.checkpoint ();
                                 aiLib.hash_string value)) strings)
                            val _ = hhReadinessMetrics.count
                              "selector_conversions"
                              (IntInf.fromInt (length strings))
                        in result end)
                  end
            val fact =
              {thmid = name,
               theory = valOf (binding_owner binding)
                 handle Option => mlThmData.namespace_tag,
               concl = #2 goal, stature = hhStature.stature_of statures name}
          in
            ((name, features) :: rows, fact :: facts, goal :: seen)
          end
      end
    val (reversed_rows, reversed_facts, _) =
      foldl append_binding ([], [], []) bindings
    val rows = rev reversed_rows
    val facts = rev reversed_facts
    val thmdata = (mlFeature.learn_tfidf rows, rows)
    val dependencies =
      let
        fun resolve (owner, number) =
          case List.find (fn binding =>
              binding_owner binding = SOME owner andalso
              (mlThmData.depnumber_of_thm (binding_theorem binding) = number
               handle _ => false)) bindings of
              SOME binding => [selector_name binding]
            | NONE => []
        fun row binding =
              (selector_name binding,
               List.concat (map resolve
             (#raw_ids (binding_dependencies binding))))
      in hhLearn.dep_table_of (map row bindings) end
    val metadata : hhLearn.context_metadata =
      {model_generation = 0, source_view = "captured",
       feature_schema = "mlFeature.v1",
       policy = hhLearn.training_policy_schema, selection = "public"}
    val mepo_facts = facts
    val context = case retained of
        NONE => hhLearn.make_context_from_captured
          {current_theory = current, thmdata = thmdata,
           model_thmdata = thmdata, dependencies = dependencies,
           statures = statures, captured_facts = mepo_facts,
           mepo_facts = mepo_facts, metadata = metadata}
      | SOME generation =>
          let
            val result = generation_result generation
            val model = #model result
            val identity = hhLearn.nb_model_identity model
            val metadata = case identity of
                NONE => metadata
              | SOME {generation, source, schema, policy} =>
                  {model_generation = IntInf.fromInt generation,
                   source_view = source, feature_schema = schema,
                   policy = policy, selection = "public"}
          in
            hhLearn.make_context_from_captured_model
              {current_theory = current, thmdata = thmdata,
               model = model, dependencies = dependencies,
               statures = statures, captured_facts = mepo_facts,
               mepo_facts = mepo_facts, metadata = metadata}
          end
  in (context, map #1 rows, invocation) end

fun capture_hammer_context service = with_service_registry (fn () =>
  let
    val _ = Task07Probe.hit "capture"
    val source = case current_source_runtime service of
        SOME current => current
      | NONE => rescan_runtime service
    val (context, pool, invocation) = captured_selector_data service source
    val _ = if source_is_current_runtime service source then ()
      else raise ERR "capture_hammer_context"
        "captured theorem inventory is stale"
  in HammerContext {service = service, source = source,
                    context = context, pool = pool,
                    generation = invocation_generation invocation} end)

fun hammer_context_generation_current service source generation =
  case generation of
      NONE => true
    | SOME retained => generation_compatible service source
        (generation_epoch retained) retained

(* The exact model retained by this selector, with the same freshness
   checks as ranking. NONE explicitly identifies the temporary fallback. *)
fun hammer_context_generation
      (HammerContext {service, source, generation, ...}) =
  with_service_registry (fn () =>
    if source_is_current_runtime service source andalso
       hammer_context_generation_current service source generation then
      generation
    else raise ERR "hammer_context_generation"
      "captured theorem inventory is stale")

fun hammer_context_current
      (HammerContext {service, source, generation, ...}) =
  with_service_registry (fn () =>
    source_is_current_runtime service source andalso
    hammer_context_generation_current service source generation)

fun hammer_context_pool
      (HammerContext {service, source, pool, generation, ...}) =
  with_service_registry (fn () =>
    if source_is_current_runtime service source andalso
       hammer_context_generation_current service source generation then pool
    else raise ERR "hammer_context_pool" "captured theorem inventory is stale")

fun hammer_context_rank
      (HammerContext {service, source, context, pool, generation})
      {filter, goal, n} =
  with_service_registry (fn () =>
    if source_is_current_runtime service source andalso
       hammer_context_generation_current service source generation then
      hhLearn.rank context
        {filter = filter, pool = SOME pool, goal = goal, n = n}
    else raise ERR "hammer_context_rank" "captured theorem inventory is stale")

fun work_status_is_final status =
  case status of
      WorkCommitted _ => true
    | WorkCancelled => true
    | WorkFailed _ => true
    | _ => false

fun mark_cancelled service items =
  let
    val {cancelled, ...} = control_of service
    fun one item =
      let val ticket = queued_ticket item in
        if work_status_is_final (raw_ticket_status ticket) then ()
        else
          (set_ticket_status ticket WorkCancelled;
           cancelled := !cancelled + 1)
      end
  in List.app one items end

fun prepared_items (PreparedBatch {items, ...}) = items

fun recompute_latest_inventory service =
  let
    val {staged, latest_inventory, worker_selection, ...} = runtime_of service
    val {queue, deferred, prepared, inflight, ...} = control_of service
    val pending = !queue @ !deferred @ !inflight @
      (case !prepared of
           NONE => []
         | SOME batch => map prepared_work (prepared_items batch))
    fun usable item =
      let val ticket = queued_ticket item in
        not (ticket_cancelled ticket) andalso
        (case raw_ticket_status ticket of
             WorkFailed _ => false
           | WorkCancelled => false
           | _ => true)
      end
    val candidates = map (fn item =>
      (ticket_serial (queued_ticket item), queued_selection item))
      (List.filter usable pending)
    val candidates = case !staged of
        SOME generation =>
          if all_generation_tickets_live generation
          then (generation_candidate generation,
                generation_selection generation) :: candidates
          else candidates
      | NONE => candidates
    fun newer (candidate, NONE) = SOME candidate
      | newer (candidate as (serial, _), old as SOME (old_serial, _)) =
          if serial > old_serial then SOME candidate else old
    val latest = foldl newer NONE candidates
  in
    case latest of
        NONE => (latest_inventory := 0; worker_selection := NONE)
      | SOME (serial, selection) =>
          (latest_inventory := serial;
           worker_selection := SOME selection)
  end

fun active_items service items =
  let
    val {worker_epoch, ...} = runtime_of service
    fun active item = not (ticket_cancelled (queued_ticket item)) andalso
      queued_epoch item = !worker_epoch
    val (live, stale) = List.partition active items
    val _ = mark_cancelled service stale
    val _ = recompute_latest_inventory service
  in live end

fun active_prepared service items =
  let
    val live = active_items service (map prepared_work items)
    fun retained item = List.exists (fn work =>
      ticket_serial (queued_ticket work) =
        ticket_serial (prepared_ticket item)) live
  in List.filter retained items end

fun selection_identity (WorkerConfig {view, constants, ...}) theories allowed =
  String.concat
    (["selection.v1", frame view,
      frame (hhLearn.constants_identity constants)] @
     map frame theories @
     map (fn {id, name} : hhLearn.training_allowed =>
       frame name ^ frame (hhLearnData.fact_id_canonical id)) allowed)

fun checkpoint_action service point =
  let
    val action = with_worker_gate service (fn () =>
      let val {checkpoint_action, ...} = control_of service
      in !checkpoint_action end)
  in Option.app (fn run => run point) action end

exception MaterializationChanged

fun work_live_locked service work =
  let val {worker_epoch, ...} = runtime_of service in
    if not (ticket_cancelled (queued_ticket work)) andalso
       queued_epoch work = !worker_epoch then true
    else (ignore (active_items service [work]); false)
  end

fun live_work_checkpoint service work point () =
  let
    val action_and_live = with_worker_gate service (fn () =>
      let
        val {checkpoint_action, ...} = control_of service
      in (!checkpoint_action, work_live_locked service work) end)
    val live = case action_and_live of
        (NONE, value) => value
      | (SOME action, _) =>
          (action point;
           with_worker_gate service
             (fn () => work_live_locked service work))
  in if live then () else raise MaterializationChanged end

fun captured_goal_features checkpoint context goal =
  mlFeature.sfea_of_goal_in_with_checkpoint checkpoint context true goal

fun projection_length checkpoint values =
  List.foldl (fn (_, count) => (checkpoint (); count + 1)) 0 values

fun projection_concat checkpoint chunks =
  let
    val total = List.foldl (fn (chunk, count) =>
      (checkpoint (); count + String.size chunk)) 0 chunks
    val remaining = ref chunks
    val current = ref ""
    val offset = ref 0
    fun advance () = case !remaining of
        [] => raise ERR "projection_concat" "length mismatch"
      | chunk :: rest =>
          (remaining := rest; current := chunk; offset := 0;
           if chunk = "" then (checkpoint (); advance ()) else ())
    fun next index =
      let
        val _ = if !offset = String.size (!current) then advance () else ()
        val character = String.sub (!current, !offset)
        val _ = offset := !offset + 1
        val _ = if index mod 1024 = 0 then checkpoint () else ()
      in character end
    val result = if total = 0 then "" else CharVector.tabulate (total, next)
    val _ = checkpoint ()
  in result end

fun projection_frame checkpoint text = projection_concat checkpoint
  [Int.toString (String.size text), ":", text]

fun binding_contribution checkpoint subject_checkpoint source binding =
  case binding_fact_id binding of
      NONE => NONE
    | SOME id =>
        let
          val context = source_context source
          val goal = Thm.dest_thm (binding_theorem binding)
          val captured = captured_goal_features checkpoint context goal
          val document_id = hhLearnData.document_of_captured_with_checkpoint
            checkpoint (hhLearnData.fact_subject id) captured
          val document = hhLearnData.document_record document_id
          val dependencies = binding_dependencies binding
          val provisional = #provisional dependencies
          val unresolved = #unresolved dependencies
          val evidence = hhLearnData.dependency_evidence_with_checkpoint
            checkpoint {source = hhLearnData.KernelDependencies,
             raw_ids = #raw_ids dependencies,
             original_count = projection_length checkpoint
               (#raw_ids dependencies),
             intact = null provisional andalso null unresolved,
             resolved = #saved dependencies, unresolved = unresolved}
          val class = valOf (binding_db_class binding)
          val definition = binding_definition binding
          val fresh = Theory.uptodate_thm_in context
            (binding_theorem binding)
          val witness = hhLearnData.source_witness_with_checkpoint checkpoint
            {source = "kernel:" ^ binding_name binding,
             evidence = evidence, db_class = class,
             definition = definition,
             pure_logic = hhLearn.pure_logic_concl_with_checkpoint checkpoint
               (Thm.concl (binding_theorem binding)),
             admitted = fresh,
             eligible = fresh andalso null provisional andalso
               null unresolved andalso not definition,
             provenance = hhLearnData.HumanProof,
             audit = if fresh then [] else ["stale-in-captured-context"]}
          val _ = subject_checkpoint ()
          val fact = hhLearnData.fact_record_with_checkpoint checkpoint
            {id = id, aliases = binding_aliases binding,
             variant = hhLearnData.document_variant document_id,
             db_class = class, definition = definition,
             pure_logic = hhLearn.pure_logic_concl_with_checkpoint checkpoint
               (Thm.concl (binding_theorem binding)),
             inventory_ordinal = binding_ordinal binding,
             human_dependency_order = #raw_ids dependencies}
          val proof = hhLearnData.source_proof_with_checkpoint checkpoint
            {owner = id, document = document_id, witness = witness}
          val compatibility = hhLearnData.compatibility_with_checkpoint
            checkpoint
            {scope = hhLearnData.fact_id_scope id,
             extractor = mlFeature.captured_extractor captured,
             mode = mlFeature.captured_mode captured,
             witness = mlFeature.captured_witness captured}
          val canonical = hhLearnData.evidence_set_with_checkpoint checkpoint
            {compatibility = compatibility, facts = [fact],
             documents = [document], source_proofs = [proof],
             observations = []}
        in SOME (FactContribution
          {evidence = canonical, compatibility = compatibility,
           fact = fact, document = document, proof = proof}) end

fun anonymous_contribution checkpoint source anonymous =
  let
    val _ = checkpoint ()
    val context = source_context source
    val goal = anonymous_goal anonymous
    val id = hhLearnData.goal_id_in_with_checkpoint checkpoint context goal
    val captured = captured_goal_features checkpoint context goal
    val document_id = hhLearnData.document_of_captured_with_checkpoint
      checkpoint (hhLearnData.goal_subject id) captured
    val document = hhLearnData.document_record document_id
    val premises = anonymous_premises anonymous
    val unresolved = anonymous_unresolved anonymous
    val _ = if null unresolved then () else
      raise ERR "anonymous_contribution"
        "incomplete captured proof has no final observation"
    val dependency = hhLearnData.dependency_evidence_with_checkpoint checkpoint
      {source = hhLearnData.SuppliedPremises, raw_ids = [],
       original_count = projection_length checkpoint premises,
       intact = true, resolved = premises, unresolved = []}
    val premise_frames = List.map (fn premise =>
      (checkpoint ();
       projection_frame checkpoint (hhLearnData.fact_id_canonical premise)))
      premises
    val unresolved_frames = List.map (fn item =>
      (checkpoint (); projection_frame checkpoint item)) unresolved
    val all_frames = List.foldr (fn (item, result) =>
      (checkpoint (); item :: result)) unresolved_frames premise_frames
    val source_name = projection_concat checkpoint
      ("human-anonymous:" ::
       projection_frame checkpoint (hhLearnData.goal_id_canonical id) ::
       all_frames)
    val witness = hhLearnData.source_witness_with_checkpoint checkpoint
      {source = source_name, evidence = dependency,
       db_class = hhLearnData.TheoremClass, definition = false,
       pure_logic = hhLearn.pure_logic_concl_with_checkpoint checkpoint
         (#2 goal), admitted = true,
       eligible = null unresolved, provenance = hhLearnData.HumanProof,
       audit = List.map (fn item =>
         (checkpoint (); "unresolved:" ^ item)) unresolved}
    val observation = hhLearnData.proof_observation_with_checkpoint checkpoint
      {document = document_id, premises = premises, witnesses = [witness]}
    val compatibility = hhLearnData.compatibility_with_checkpoint checkpoint
      {scope = hhLearnData.goal_id_scope id,
       extractor = mlFeature.captured_extractor captured,
       mode = mlFeature.captured_mode captured,
       witness = mlFeature.captured_witness captured}
    val canonical = hhLearnData.evidence_set_with_checkpoint checkpoint
      {compatibility = compatibility, facts = [], documents = [document],
       source_proofs = [], observations = [observation]}
    val result = ObservationContribution
      {evidence = canonical, compatibility = compatibility,
       document = document, observation = observation}
    val _ = checkpoint ()
  in result end

fun hammer_binding checkpoint source name =
  case List.find (fn binding =>
      (checkpoint (); binding_name binding = name orelse
       List.exists (fn alias => (checkpoint (); alias = name))
         (binding_aliases binding))) (source_bindings source) of
      SOME binding => binding
    | NONE => raise ERR "hammer_success" ("premise is not resolvable: " ^ name)

fun hammer_scope_closed scope =
  List.all (fn (_, hash) => hash <> "")
    (hhLearnData.revision_scope_entries scope)

fun hammer_oracles theorem = #1 (Tag.dest_tag (Thm.tag theorem))

fun hammer_oracle_member name names =
  name = "DISK_THM" orelse List.exists (fn item => item = name) names

fun hammer_success_contribution checkpoint source
    (CheckedCapture {source = origin, result}) =
  let
    val _ = if same_source (source, origin) then () else
      raise ERR "hammer_success" "checked replay belongs to another source"
    val goal = hhReconstruct.checked_result_goal result
    val theorem = hhReconstruct.checked_result_theorem result
    val premise_pairs = hhReconstruct.checked_result_premises result
    val premises = map #1 premise_pairs
    val (goal_hypotheses, goal_conclusion) = goal
    val (theorem_hypotheses, theorem_conclusion) = Thm.dest_thm theorem
    val _ = if Term.aconv goal_conclusion theorem_conclusion then () else
      raise ERR "hammer_success" "replay conclusion differs from captured goal"
    val _ = if List.all (fn hypothesis =>
        List.exists (fn allowed => Term.aconv hypothesis allowed)
          goal_hypotheses) theorem_hypotheses then () else
      raise ERR "hammer_success" "replay has an extra theorem hypothesis"
    val bindings = map (hammer_binding checkpoint source) premises
    val _ = ListPair.app (fn (binding, (_, replay_theorem)) =>
      let
        val theorem' = binding_theorem binding
        val dependencies = binding_dependencies binding
        val (replay_hypotheses, replay_conclusion) =
          Thm.dest_thm replay_theorem
        val (captured_hypotheses, captured_conclusion) =
          Thm.dest_thm theorem'
      in
        if Term.aconv captured_conclusion replay_conclusion andalso
           ListPair.allEq (fn (left, right) => Term.aconv left right)
             (captured_hypotheses, replay_hypotheses) andalso
           Tag.dest_tag (Thm.tag theorem') =
             Tag.dest_tag (Thm.tag replay_theorem) then ()
        else raise ERR "hammer_success" "replay premise identity changed";
        if Theory.uptodate_thm_in (source_context source) theorem' then ()
        else raise ERR "hammer_success" "stale replay premise";
        if null (#provisional dependencies) andalso
           null (#unresolved dependencies) then ()
        else raise ERR "hammer_success" "incomplete replay premise"
      end) (bindings, premise_pairs)
    val raw_ids = map (fn binding =>
      case binding_fact_id binding of
          SOME id => id
        | NONE => raise ERR "hammer_success"
            "replay premise has no durable identity") bindings
    fun canonicalize ((binding, id), (seen, ids)) =
      let val key = hhLearnData.fact_id_canonical id in
        if List.exists (fn old => old = key) seen then (seen, ids)
        else (key :: seen, id :: ids)
      end
    val (_, reverse_ids) = List.foldl canonicalize
      ([], []) (ListPair.zip (bindings, raw_ids))
    val ids = rev reverse_ids
    val goal_id = hhLearnData.goal_id_in_with_checkpoint checkpoint
      (source_context source) goal
    val goal_scope_closed = hammer_scope_closed
      (hhLearnData.goal_id_scope goal_id)
    val premise_scope_closed = List.all (hammer_scope_closed o
      hhLearnData.fact_id_scope) ids
    val premise_oracles = hhReconstruct.checked_result_background_oracles result
    val _ = if List.all (fn oracle =>
        hammer_oracle_member oracle premise_oracles) (hammer_oracles theorem)
      then () else raise ERR "hammer_success" "replay introduces an oracle tag"
    val captured = captured_goal_features checkpoint (source_context source)
      goal
    val document_id = hhLearnData.document_of_captured_with_checkpoint
      checkpoint (hhLearnData.goal_subject goal_id) captured
    val document = hhLearnData.document_record document_id
    val dependency = hhLearnData.dependency_evidence_with_checkpoint checkpoint
      {source = hhLearnData.SuppliedPremises,
       raw_ids = [], original_count = length ids, intact = true,
       resolved = ids, unresolved = []}
    val source_name = projection_concat checkpoint
      ("hammer-success:" ::
       projection_frame checkpoint (hhLearnData.goal_id_canonical goal_id) ::
       map (projection_frame checkpoint o hhLearnData.fact_id_canonical) ids)
    val witness = hhLearnData.source_witness_with_checkpoint checkpoint
      {source = source_name, evidence = dependency,
       db_class = hhLearnData.TheoremClass, definition = false,
       pure_logic = hhLearn.pure_logic_concl_with_checkpoint checkpoint
         theorem_conclusion, admitted = true,
       eligible = goal_scope_closed andalso premise_scope_closed,
       provenance = hhLearnData.HammerSuccess,
       audit = ["replay", "minimization-complete"] @
         (if goal_scope_closed andalso premise_scope_closed then []
          else ["provisional-revision-scope"])}
    val observation = hhLearnData.proof_observation_with_checkpoint checkpoint
      {document = document_id, premises = ids, witnesses = [witness]}
    val compatibility = hhLearnData.compatibility_with_checkpoint checkpoint
      {scope = hhLearnData.goal_id_scope goal_id,
       extractor = mlFeature.captured_extractor captured,
       mode = mlFeature.captured_mode captured,
       witness = mlFeature.captured_witness captured}
    val canonical = hhLearnData.evidence_set_with_checkpoint checkpoint
      {compatibility = compatibility, facts = [], documents = [document],
       source_proofs = [], observations = [observation]}
  in
    ObservationContribution
      {evidence = canonical, compatibility = compatibility,
       document = document, observation = observation}
  end

fun checked_hammer_observation source capture =
  case hammer_success_contribution (fn () => ()) source
      capture of
      ObservationContribution {observation, ...} => observation
    | FactContribution _ => raise ERR "hammer_success"
        "checked replay did not produce an observation"

fun destination_binding_with_checkpoint checkpoint destination id =
  List.find (fn binding =>
    (checkpoint ();
     case binding_fact_id binding of
         SOME candidate => hhLearnData.fact_id_equal_with_checkpoint checkpoint
           (id, candidate)
       | NONE => false)) (source_database destination)

fun destination_binding destination id =
  destination_binding_with_checkpoint (fn () => ()) destination id

fun promote_binding checkpoint destination source binding =
  case binding_fact_id binding of
      SOME id => destination_binding_with_checkpoint checkpoint destination id
    | NONE =>
        (case binding_owner binding of
             NONE => NONE
           | SOME theory =>
               (case promote_theory
                   {provisional = source, sealed = destination,
                    theory = theory} of
                    Promoted {relationships, ...} =>
                      (case List.find (fn (identity, _) =>
                          (checkpoint ();
                           identity = binding_identity binding))
                        relationships of
                           SOME (_, id) =>
                             destination_binding_with_checkpoint checkpoint
                               destination id
                         | NONE => NONE)
                  | Recomputed {relationships, ...} =>
                      (case List.find (fn (identity, _) =>
                          (checkpoint ();
                           identity = binding_identity binding))
                        relationships of
                           SOME (_, id) =>
                             destination_binding_with_checkpoint checkpoint
                               destination id
                         | NONE => NONE)
                  | NotSealed _ => NONE))

fun complete_anonymous destination source proof =
  if not (same_source (source, anonymous_source proof)) then
    raise ERR "enqueue" "anonymous proof belongs to another source"
  else
    let
      val transitioned = if same_source (source, destination) then proof
        else transition_anonymous {capture = proof, destination = destination}
    in
      if anonymous_provisional transitioned orelse
         not (null (anonymous_unresolved transitioned))
      then NONE else SOME transitioned
    end

datatype preparation = Prepared of prepared_work | Deferred

fun prepare_work service destination work =
  case queued_input work of
      Refresh =>
        Prepared {work = work, contributions = [], operations = []}
    | CapturedHammerSuccess capture =>
        let
          val checkpoint = live_work_checkpoint service work AfterHumanCapture
          val contribution = hammer_success_contribution checkpoint
            destination capture
          val operations = [contribution_operation_with_checkpoint checkpoint
            contribution]
        in
          Prepared {work = queued_with_source destination work,
                    contributions = [contribution], operations = operations}
        end
    | CapturedHuman {bindings, proofs} =>
        let
          val checkpoint = live_work_checkpoint service work AfterHumanCapture
          val subject_checkpoint = live_work_checkpoint service work
            BeforeNamedSubjectValidation
          val _ = checkpoint ()
          val source = queued_source work
          fun belongs binding = List.exists (fn captured =>
            (checkpoint ();
             binding_identity captured = binding_identity binding))
            (source_bindings source)
          val _ = if List.all (fn binding =>
            (checkpoint (); belongs binding)) bindings then ()
            else raise ERR "enqueue"
              "captured binding belongs to another source"
          val promoted = map (fn binding =>
            (checkpoint ();
             promote_binding checkpoint destination source binding))
            bindings
          val transitioned = map (fn proof =>
            (checkpoint (); complete_anonymous destination source proof)) proofs
        in
          if List.exists (fn item => (checkpoint (); not (isSome item)))
               promoted orelse
             List.exists (fn item => (checkpoint (); not (isSome item)))
               transitioned
          then Deferred
          else
            let
              fun capture_binding binding =
                let
                  val _ = checkpoint ()
                  val contribution = valOf
                    (binding_contribution checkpoint subject_checkpoint
                      destination binding)
                  val _ = checkpoint ()
                in contribution end
              fun capture_proof proof =
                let
                  val _ = checkpoint ()
                  val contribution = anonymous_contribution checkpoint
                    destination proof
                  val _ = checkpoint ()
                in contribution end
              val named = map capture_binding
                (List.mapPartial (fn value =>
                  (checkpoint (); value)) promoted)
              val anonymous = map capture_proof
                (List.mapPartial (fn value =>
                  (checkpoint (); value)) transitioned)
              val contributions = List.foldr (fn (item, result) =>
                (checkpoint (); item :: result)) anonymous named
              val operations = map (fn contribution =>
                (checkpoint ();
                 contribution_operation_with_checkpoint checkpoint
                   contribution)) contributions
              val result = Prepared
                {work = queued_with_source destination work,
                 contributions = contributions, operations = operations}
              val _ = checkpoint ()
            in result end
        end

fun contribution_evidence items =
  List.concat (map prepared_evidence items)

fun prepared_validation_theories items =
  let
    fun owner binding = binding_owner binding
    fun input item = case queued_input (prepared_work item) of
        Refresh => []
      | CapturedHammerSuccess capture =>
          let
            val source = queued_source (prepared_work item)
            val _ = if same_source (source, checked_capture_source capture)
              then () else
              raise ERR "enqueue" "checked replay belongs to another source"
            val names = map #1
              (hhReconstruct.checked_result_premises
                (checked_capture_result capture))
          in
            List.mapPartial (fn name => binding_owner
              (hammer_binding (fn () => ()) source name)) names
          end
      | CapturedHuman {bindings, proofs} =>
          List.mapPartial owner bindings @
          List.concat (map (List.mapPartial owner o
            anonymous_premise_bindings) proofs)
    val selected = List.concat (map
      (queued_theories o prepared_work) items)
  in sort_unique String.compare (selected @ List.concat (map input items)) end

fun all_operations items =
  List.concat (map prepared_operations items)

type materialization =
  {generation : retained_generation,
   committed : hhLearnAssemble.committed_delta}

fun prepared_live_locked service item =
  work_live_locked service (prepared_work item)

fun bounded_work_checkpoint service items point () =
  let
    fun live_locked () = List.all (prepared_live_locked service) items
    val action_and_live = with_worker_gate service (fn () =>
      let
        val {checkpoint_action, ...} = control_of service
      in (!checkpoint_action, live_locked ()) end)
    val live = case action_and_live of
        (NONE, value) => value
      | (SOME action, _) =>
          (action point; with_worker_gate service live_locked)
  in if live then () else raise MaterializationChanged end

fun validate_prepared service config prior item =
  let
    val WorkerConfig {store, base_root, ...} = config
    val work = prepared_work item
    val QueuedWork {source, theories, allowed, epoch, ...} = work
    val committed = hhLearnAssemble.read_committed_with_checkpoint
      (bounded_work_checkpoint service [item] AfterCommittedRead) store
    val _ = if #epoch committed = epoch then () else
      raise ERR "materialize" "captured and committed epochs differ"
    val units = prior @ [item]
    val delta = #evidence committed @ contribution_evidence units
    val loaded = load_captured_with_validation
      (bounded_work_checkpoint service [item] DuringBaseLoad) source
      {theories = theories,
       validation_theories = prepared_validation_theories units,
       base_root = base_root, delta = delta}
    val _ = ignore (hhLearn.training_views_of_evidence_with_checkpoint
      (bounded_work_checkpoint service [item] DuringModelConstruction)
      {evidence = #evidence loaded, allowed = allowed})
  in () end

fun materialize service config items include_pending : materialization option =
  let
    val WorkerConfig
      {cache, store, base_root, view, constants, owner, ...} = config
    fun current values = with_worker_gate service
      (fn () => active_prepared service values)
    val live = current items
  in
    case rev live of
        [] => NONE
      | candidate_item :: _ =>
          let
            val QueuedWork
              {ticket, source, theories, allowed, selection, epoch, ...} =
              prepared_work candidate_item
            val committed = hhLearnAssemble.read_committed_with_checkpoint
              (bounded_work_checkpoint service live AfterCommittedRead) store
            val _ = checkpoint_action service AfterCommittedRead
            val after_read = current live
          in
            if length after_read <> length live then
              materialize service config after_read include_pending
            else
              let
                val _ = if #epoch committed = epoch then () else
                  raise ERR "materialize"
                    "captured and committed epochs differ"
                val delta = #evidence committed @
                  (if include_pending
                   then contribution_evidence after_read else [])
                val loaded = load_captured_with_validation
                  (bounded_work_checkpoint service after_read DuringBaseLoad)
                  source
                  {theories = theories,
                   validation_theories =
                     prepared_validation_theories after_read,
                   base_root = base_root, delta = delta}
                val _ = checkpoint_action service AfterCapturedLoad
                val after_load = current after_read
              in
                if length after_load <> length after_read then
                  materialize service config after_load include_pending
                else
                  let
                    val _ = checkpoint_action service
                      BeforeModelConstruction
                    val before_model = current after_load
                  in
                    if length before_model <> length after_load then
                      materialize service config before_model include_pending
                    else
                      let
                        val serial = ticket_serial ticket
                        val result =
                          hhLearnAssemble.assemble_loaded_with_checkpoint
                          (bounded_work_checkpoint service before_model
                            DuringModelConstruction)
                          {cache = cache, loaded = loaded,
                           delta_source = #source committed ^ "/pending:" ^
                             IntInf.toString serial,
                           epoch = epoch, generation = serial, view = view,
                           allowed = allowed, constants = constants}
                        val _ = checkpoint_action service
                          AfterModelConstruction
                        val after_model = current before_model
                        val _ = if length after_model =
                            length before_model then
                          record_learning_counts service epoch serial
                            loaded result
                          else ()
                        val generation = RetainedGeneration
                          {source = source, candidate = serial, owner = owner,
                           selection = selection, epoch = epoch,
                           result = result,
                           durability = MemoryGeneration,
                           tickets = map prepared_ticket after_model}
                      in
                        if null after_model then NONE
                        else if length after_model <>
                            length before_model then
                          materialize service config after_model
                            include_pending
                        else SOME
                          {generation = generation, committed = committed}
                      end
                  end
              end
          end
  end
  handle MaterializationChanged =>
    let
      val live = with_worker_gate service
        (fn () => active_prepared service items)
    in materialize service config live include_pending end

fun durable_generation memory fields =
  let
    val RetainedGeneration
      {source, candidate, owner, selection, result, tickets, ...} = memory
  in RetainedGeneration
    {source = source, candidate = candidate, owner = owner,
     selection = selection, epoch = #epoch fields, result = result,
     durability = DurableGeneration fields,
     tickets = tickets}
  end

fun any_cancelled items =
  List.exists (ticket_cancelled o prepared_ticket) items

fun complete_flush service outcome =
  let val {flush_request, ...} = control_of service
  in
    case !flush_request of
        NONE => ()
      | SOME (FlushCompletion {result, ...}) =>
          (result := SOME outcome; flush_request := NONE)
  end

fun finish_flush_if_idle service =
  let
    val {committed_generation, ...} =
      control_of service
  in
    if worker_idle service then
      (refresh_worker_pending service;
       complete_flush service (FlushComplete
         {committed_generation = !committed_generation}))
    else refresh_worker_pending service;
    signal_worker service
  end

fun finish_failure service message =
  let
    val {retry_diagnostics, ...} =
      control_of service
    val _ = retry_diagnostics := retain_diagnostic message
      (!retry_diagnostics)
    val _ = complete_flush service (FlushPending message)
    val _ = refresh_worker_pending service
  in signal_worker service end

fun record_commit_receipt service items fields =
  let
    val {committed_generation, ...} = control_of service
    fun complete item =
      let val ticket = prepared_ticket item in
        clear_ticket_cancelled ticket;
        set_ticket_status ticket (WorkCommitted
          {epoch = #epoch fields, generation = #generation fields})
      end
  in
    List.app complete items;
    committed_generation := IntInf.max
      (!committed_generation, #generation fields)
  end

fun complete_commit_state service items memory fields =
  let
    val {committed_generation, inflight, phase, ...} = control_of service
    fun complete item =
      let val ticket = prepared_ticket item in
        clear_ticket_cancelled ticket;
        set_ticket_status ticket (WorkCommitted
          {epoch = #epoch fields, generation = #generation fields})
      end
    val _ = List.app complete items
    val _ = recompute_latest_inventory service
    val generation = durable_generation memory fields
    val _ = committed_generation := IntInf.max
      (!committed_generation, #generation fields)
    val _ = inflight := []
    val _ = phase := WorkerWaiting
  in generation end

fun pending_commit service batch pending message retry_at =
  let
    val {prepared, inflight, phase, ...} = control_of service
    val PreparedBatch {items, generation, commit_at, ...} = batch
    val live = active_prepared service items
    val _ = if null live then prepared := NONE
      else prepared := SOME (PreparedBatch
        {items = live, generation = generation, pending = pending,
         commit_at = commit_at, retry_at = retry_at})
    val _ = inflight := []
    val _ = phase := WorkerWaiting
  in finish_failure service message end

fun commit_batch service config
    (batch as PreparedBatch {items, generation = memory, pending, ...}) =
  let
    val WorkerConfig {writer, limits = WorkerLimits limits, ...} = config
    fun cancelled () = any_cancelled items orelse
      generation_epoch memory <
        let val {worker_epoch, ...} = runtime_of service in !worker_epoch end
    val request =
      {cancelled = cancelled, attempts = #commit_attempts limits,
       backoff = #retry_backoff limits}
    val outcome = case pending of
        NONE => hhLearnStore.commit writer
          {epoch = generation_epoch memory,
           operations = all_operations items,
           cancelled = #cancelled request, attempts = #attempts request,
           backoff = #backoff request}
      | SOME value => hhLearnStore.retry writer
          {pending = value, cancelled = #cancelled request,
           attempts = #attempts request, backoff = #backoff request}
  in
    case outcome of
        hhLearnStore.Durable {epoch, sequence, digest, ...} =>
          let
            val fields =
              {epoch = epoch, generation = sequence, digest = digest}
            val _ = with_worker_gate service (fn () =>
              record_commit_receipt service items fields)
          in case Exn.capture
              (fn () => materialize service config items false) () of
               Exn.Res (SOME refreshed) =>
                 let
                   val generation = with_worker_gate service (fn () =>
                     complete_commit_state service items
                       (#generation refreshed) fields)
                   val _ = install_staged service generation
                   (* Durability is already truthful.  Maintenance is a
                      bounded, separately retryable post-commit phase. *)
                   val _ = run_learning_maintenance service (fn () => false)
                 in with_worker_gate service (fn () =>
                   finish_flush_if_idle service) end
             | Exn.Res NONE => with_worker_gate service (fn () =>
                 let val {inflight, phase, ...} = control_of service
                 in inflight := []; phase := WorkerWaiting;
                    finish_flush_if_idle service end)
             | Exn.Exn error =>
                 if Exn.is_interrupt error then Exn.reraise error
                 else with_worker_gate service (fn () =>
                   let
                     val message = General.exnMessage error
                     val {inflight, phase, ...} = control_of service
                     val _ = inflight := []
                     val _ = phase := WorkerWaiting
                   in finish_failure service message end)
          end
      | hhLearnStore.NotDurable {pending = next, error} =>
          with_worker_gate service (fn () =>
            let
              val message = persistence_error_text error
              val retry_at = Time.+ (Time.now (),
                automatic_retry_delay (#retry_backoff limits))
              val terminal = case error of
                  hhLearnStore.EpochChanged _ => true
                | hhLearnStore.StoreIdentityChanged _ => true
                | hhLearnStore.MigrationRequired _ => true
                | hhLearnStore.SourceAdvanced _ => true
                | hhLearnStore.JournalRejected _ => true
                | _ => false
            in
              if terminal then
                let
                  val {prepared, inflight, phase, ...} = control_of service
                  val _ = List.app (fn item => set_ticket_status
                    (prepared_ticket item) (WorkFailed message)) items
                  val _ = prepared := NONE
                  val _ = inflight := []
                  val _ = phase := WorkerWaiting
                in finish_failure service message end
              else
                let
                  val reusable = if any_cancelled items
                    then NONE else SOME next
                in pending_commit service batch reusable message retry_at end
            end)
  end

fun retryable_materialization error =
  case error of
      OS.SysErr _ => true
    | IO.Io {cause, ...} => retryable_materialization cause
    | hhLearnCache.CacheFailure {cause, ...} =>
        retryable_materialization cause
    | _ => false

fun run_new_batch service config previous initial =
  let
    val items = with_worker_gate service
      (fn () => active_items service initial)
    val old_items = case previous of
        NONE => []
      | SOME (PreparedBatch {items, ...}) => with_worker_gate service
          (fn () => active_prepared service items)
    fun fail attempted error =
      if Exn.is_interrupt error then Exn.reraise error
      else with_worker_gate service (fn () =>
        let
          val message = General.exnMessage error
          val {queue, prepared, inflight, phase,
               materialize_retry_at, ...} = control_of service
          val WorkerLimits limits =
            let val WorkerConfig {limits, ...} = config in limits end
          val retryable = retryable_materialization error
          val _ = if retryable then
              (queue := attempted @ !queue;
               List.app (fn item => set_ticket_status
                 (queued_ticket item) WorkQueued) attempted;
               materialize_retry_at := SOME (Time.+
                 (Time.now (),
                  automatic_retry_delay (#retry_backoff limits))))
            else List.app (fn item => set_ticket_status
              (queued_ticket item) (WorkFailed message)) attempted
          val _ = prepared := previous
          val _ = inflight := []
          val _ = phase := WorkerWaiting
          val _ = recompute_latest_inventory service
        in finish_failure service message end)
  in
    if null items andalso null old_items then
      with_worker_gate service (fn () =>
      let val {inflight, phase, ...} = control_of service in
        inflight := []; phase := WorkerWaiting;
        finish_flush_if_idle service
      end)
    else
      let
        val action = with_worker_gate service (fn () =>
          let
            val {materialize_action, ...} = control_of service
            val action = !materialize_action
            val _ = materialize_action := NONE
          in action end)
        val _ = Option.app (fn run => run ()) action
        val still_live = with_worker_gate service
          (fn () => active_items service items)
      in
        if null still_live andalso null old_items then
          with_worker_gate service (fn () =>
            let val {inflight, phase, ...} = control_of service in
              inflight := []; phase := WorkerWaiting;
              finish_flush_if_idle service
            end)
        else
          let
            val candidate_work = case still_live of
                work :: _ => work
              | [] => prepared_work (hd old_items)
            val destination = with_worker_gate service (fn () =>
              let val {promotion_source, ...} = control_of service
              in case !promotion_source of
                    SOME (source, epoch) =>
                      if epoch = queued_epoch candidate_work then source
                      else queued_source candidate_work
                  | NONE => queued_source candidate_work
              end)
            fun prepare item =
              (item, Exn.capture
                (fn () => prepare_work service destination item) ())
            val attempts = map prepare still_live
            val _ = List.app (fn (_, Exn.Exn error) =>
                if Exn.is_interrupt error then Exn.reraise error else ()
              | _ => ()) attempts
            val prepared_candidates = List.mapPartial (fn (_, outcome) =>
              case outcome of
                  Exn.Res (Prepared item) => SOME item
                | _ => NONE) attempts
            fun validate_candidates accepted outcomes [] =
                  (rev accepted, rev outcomes)
              | validate_candidates accepted outcomes (item :: rest) =
                  let
                    val outcome = Exn.capture
                      (fn () => validate_prepared service config
                        (old_items @ rev accepted) item) ()
                    val next = case outcome of
                        Exn.Res () => item :: accepted
                      | Exn.Exn _ => accepted
                  in validate_candidates next ((item, outcome) :: outcomes)
                    rest end
            val (newly_prepared, validations) =
              validate_candidates [] [] prepared_candidates
            val _ = List.app (fn (_, Exn.Exn error) =>
                if Exn.is_interrupt error then Exn.reraise error else ()
              | _ => ()) validations
            val successful = map prepared_work newly_prepared
            val deferred_items = List.mapPartial (fn (work, outcome) =>
              case outcome of
                  Exn.Res Deferred => SOME work
                | _ => NONE) attempts
            val preparation_failures = List.mapPartial
              (fn (work, outcome) =>
                case outcome of
                    Exn.Exn error =>
                      if ticket_cancelled (queued_ticket work) then NONE
                      else SOME (work, error)
                  | _ => NONE) attempts
            val validation_failures = List.mapPartial
              (fn (item, outcome) =>
                case outcome of
                    Exn.Exn error =>
                      let val work = prepared_work item in
                        if ticket_cancelled (queued_ticket work) then NONE
                        else SOME (work, error)
                      end
                  | _ => NONE) validations
            val failures = preparation_failures @ validation_failures
            val retrying = List.filter
              (retryable_materialization o #2) failures
            val rejected = List.filter
              (not o retryable_materialization o #2) failures
            val _ = with_worker_gate service (fn () =>
              let
                val {queue, deferred, inflight, phase,
                     materialize_retry_at, retry_diagnostics, ...} =
                  control_of service
                val WorkerLimits limits =
                  let val WorkerConfig {limits, ...} = config in limits end
                fun queued (work, _) =
                  set_ticket_status (queued_ticket work) WorkQueued
                fun failed (work, error) =
                  set_ticket_status (queued_ticket work)
                    (WorkFailed (General.exnMessage error))
                val _ = List.app queued retrying
                val _ = List.app failed rejected
                val _ = List.app (fn item => set_ticket_status
                  (queued_ticket item) WorkQueued) deferred_items
                val _ = queue := map #1 retrying @ !queue
                val _ = deferred := !deferred @ deferred_items
                val _ = if null retrying then () else
                  materialize_retry_at := SOME (Time.+
                    (Time.now (),
                     automatic_retry_delay (#retry_backoff limits)))
                val _ = List.app (fn (_, error) =>
                  retry_diagnostics := retain_diagnostic
                    (General.exnMessage error) (!retry_diagnostics)) failures
                val _ = inflight := map prepared_work old_items @ successful
                val _ = phase := WorkerMaterializing
              in recompute_latest_inventory service end)
            val combined = old_items @ newly_prepared
            val _ = checkpoint_action service AfterHumanCapture
          in
            if null combined then with_worker_gate service (fn () =>
              let val {inflight, phase, ...} = control_of service in
                inflight := []; phase := WorkerWaiting;
                if not (null deferred_items) then finish_failure service
                  "captured input remains provisional or incomplete"
                else if not (null retrying) then finish_failure service
                  (General.exnMessage (#2 (hd retrying)))
                else finish_flush_if_idle service
              end)
            else if null newly_prepared andalso
              (case previous of
                   SOME batch =>
                     length old_items = length (prepared_items batch)
                 | NONE => false)
            then
              with_worker_gate service (fn () =>
                let
                  val {prepared, inflight, phase, ...} = control_of service
                  val _ = prepared := previous
                  val _ = inflight := []
                  val _ = phase := WorkerWaiting
                  val _ = refresh_worker_pending service
                in signal_worker service end)
            else
              (case Exn.capture
                  (fn () => materialize service config combined true) () of
                   Exn.Res (SOME built) =>
                     let val memory = #generation built in
                     (install_staged service memory;
                      with_worker_gate service (fn () =>
                        let
                          val {prepared, inflight, phase,
                               materialize_retry_at, ...} =
                            control_of service
                          val WorkerLimits limits =
                            let
                              val WorkerConfig {limits, ...} = config
                            in limits end
                          val inherited = case previous of
                              SOME (PreparedBatch
                                {commit_at, retry_at, ...}) =>
                                  SOME {commit_at = commit_at,
                                        retry_at = retry_at}
                            | NONE => NONE
                          val {commit_at, retry_at} = worker_batch_schedule
                            {admitted_at = queued_at
                               (prepared_work (hd combined)),
                             commit_interval = #commit_interval limits,
                             previous = inherited}
                          val batch = PreparedBatch
                            {items = active_prepared service combined,
                             generation = memory, pending = NONE,
                             commit_at = commit_at, retry_at = retry_at}
                        in
                          prepared := SOME batch;
                          inflight := [];
                          if null retrying then materialize_retry_at := NONE
                          else ();
                          phase := WorkerWaiting;
                          List.app (fn item =>
                            if ticket_cancelled (prepared_ticket item)
                            then ()
                            else set_ticket_status (prepared_ticket item)
                              WorkMemoryReady) combined;
                          refresh_worker_pending service;
                          signal_worker service
                        end);
                      ())
                     end
                 | Exn.Res NONE => with_worker_gate service (fn () =>
                     let val {inflight, phase, ...} = control_of service
                     in inflight := []; phase := WorkerWaiting;
                        finish_flush_if_idle service end)
                 | Exn.Exn error => fail successful error)
          end
      end
  end

fun run_prepared service config
    (batch as PreparedBatch {items, ...}) =
  let
    val live = with_worker_gate service
      (fn () => active_prepared service items)
  in
    if length live = length items then
      commit_batch service config batch
    else run_new_batch service config (SOME batch) []
  end

datatype worker_action =
    StopWorker
  | StartBatch of worker_config * prepared_batch option * queued_work list
  | RetryBatch of worker_config * prepared_batch

fun next_worker_action service =
  let
    val {gate, changed, config, queue, deferred, prepared, inflight, stop,
         phase, flush_request, materialize_retry_at, ...} = control_of service
    fun wait () =
      let
        val configured = valOf (!config)
        val WorkerConfig {limits = WorkerLimits limits, ...} = configured
        val immediate = isSome (!flush_request)
        val now = Time.now ()
        fun take_queue previous items =
          let
            val occupied = case previous of
                NONE => 0
              | SOME old => length (prepared_items old)
            val capacity = #max_batch limits - occupied
            val available = !deferred @ items
            val (batch, rest) = take_at_most capacity available
            val _ = deferred := []
            val _ = queue := rest
            val _ = prepared := NONE
            val _ = inflight := batch @
              (case previous of NONE => []
                | SOME old => map prepared_work (prepared_items old))
            val _ = phase := WorkerMaterializing
            val _ = List.app (fn item =>
              let val ticket = queued_ticket item in
                if ticket_cancelled ticket then ()
                else set_ticket_status ticket WorkMaterializing
              end) batch
          in StartBatch (configured, previous, batch) end
      in
        case !prepared of
            SOME (batch as PreparedBatch {items, retry_at, ...}) =>
              if length (active_prepared service items) <> length items then
                (prepared := NONE;
                 inflight := map prepared_work items;
                 phase := WorkerMaterializing;
                 StartBatch (configured, SOME batch, []))
              else if worker_deadline_due
                  {immediate = immediate, deadline = retry_at, now = now} then
                (prepared := NONE; inflight := map prepared_work items;
                 phase := WorkerCommitting;
                 RetryBatch (configured, batch))
              else if not (null (!queue)) andalso
                  length items < #max_batch limits
              then
                (case !materialize_retry_at of
                     NONE => take_queue (SOME batch) (!queue)
                   | SOME materialize_at =>
                       if worker_deadline_due
                            {immediate = immediate,
                             deadline = materialize_at, now = now}
                       then take_queue (SOME batch) (!queue)
                       else
                         let val wake = if Time.< (materialize_at, retry_at)
                               then materialize_at else retry_at
                         in ignore (ConditionVar.waitUntil
                              (changed, gate, wake)); wait () end)
              else
                (ignore (ConditionVar.waitUntil
                   (changed, gate, retry_at)); wait ())
          | NONE =>
              (case !queue of
                   [] => if !stop andalso null (!deferred) then StopWorker
                     else if immediate andalso not (null (!deferred)) then
                       (complete_flush service (FlushPending
                          "captured input remains provisional or incomplete");
                        ConditionVar.broadcast changed;
                        wait ())
                     else (phase := WorkerWaiting;
                           ConditionVar.wait (changed, gate); wait ())
                 | items =>
                     (case !materialize_retry_at of
                          SOME retry_at =>
                            if worker_deadline_due
                                {immediate = immediate,
                                 deadline = retry_at, now = now}
                            then take_queue NONE items
                            else (ignore (ConditionVar.waitUntil
                              (changed, gate, retry_at)); wait ())
                        | NONE => take_queue NONE items))
      end
  in with_mutex gate wait end

fun worker_loop service =
  (checkpoint_action service BeforeBatchSelection;
   case next_worker_action service of
      StopWorker =>
        if with_worker_gate service (fn () =>
          let val {thread, phase, stop, ...} = control_of service in
            if !stop then
              (thread := NONE; phase := WorkerStopped;
               refresh_worker_pending service; signal_worker service; true)
            else false
          end)
        then () else worker_loop service
    | StartBatch (config, previous, items) =>
        (run_new_batch service config previous items; worker_loop service)
    | RetryBatch (config, batch) =>
        (run_prepared service config batch; worker_loop service))

(* Internal restart entry: the caller already owns the service transition. *)
fun start_worker_runtime service
    {cache, store, writer, base_root, view, constants, initial_epoch,
     limits} =
  let
    val _ = Task07Probe.hit "worker"
    val {publication_gate, staged, worker_epoch, worker_owner,
         worker_selection, latest_inventory, ...} = runtime_of service
    val store_identity = hhLearnAssemble.store_identity store
    val writer_identity = hhLearnStore.writer_identity writer
    val _ = if #root store_identity = #root writer_identity then () else
      raise ERR "start_worker" "store and writer roots differ"
    val _ = if #store_id store_identity = #store_id writer_identity then ()
      else raise ERR "start_worker" "store and writer identities differ"
    val owner = allocate next_service
  in
  with_worker_gate service (fn () =>
    let
      val {config, thread, accepting, stop, phase, ...} = control_of service
      val _ = if isSome (!thread) then
          raise ERR "start_worker" "service worker is already running"
        else ()
      val _ = config := SOME (WorkerConfig
        {cache = cache, store = store, writer = writer,
         base_root = base_root, view = view, constants = constants,
         owner = owner, limits = limits})
      val _ = worker_epoch := initial_epoch
      val _ = worker_owner := SOME owner
      val _ = worker_selection := NONE
      val _ = latest_inventory := 0
      val _ = accepting := true
      val _ = stop := false
      val _ = phase := WorkerWaiting
      val _ = Thread_Attributes.with_attributes
        Thread_Attributes.no_interrupts (fn _ =>
          let
            val _ = Task07Probe.hit "learning-fork-2"
            val launched = Thread.fork
              (fn () => worker_loop service,
               [Thread.InterruptState Thread.InterruptDefer])
            val _ = register_owned_thread service launched
          in thread := SOME launched end)
    in signal_worker service end);
  with_mutex publication_gate (fn () => staged := NONE)
  end

fun start_worker service config = with_service_registry (fn () =>
  start_worker_runtime service config)

fun enqueue_runtime service
    {source, theories, allowed, input, epoch} =
  let
    val instance = service_instance service
    val {latest_inventory, worker_pending, ...} = runtime_of service
  in with_worker_gate service (fn () =>
    let
      val {config, queue, deferred, accepting, promotion_source, ...} =
        control_of service
      val _ = if isSome (!config) andalso !accepting then () else
        raise ERR "enqueue" "service worker is not accepting work"
      val {worker_epoch, ...} = runtime_of service
      val _ = if epoch = !worker_epoch then () else
        raise ERR "enqueue" "work epoch differs from the worker fence"
      val configured = valOf (!config)
      val selection = selection_identity configured theories allowed
      val serial = allocate next_token
      val ticket = WorkerTicket
        {service = instance, serial = serial,
         cancelled = Unsynchronized.ref false,
         status = Unsynchronized.ref WorkQueued}
      val item = QueuedWork
        {ticket = ticket, source = source, theories = theories,
         allowed = allowed, input = input, selection = selection,
         epoch = epoch, queued_at = Time.now ()}
      val _ = List.app (fn pending => set_ticket_status
        (queued_ticket pending) WorkQueued) (!deferred)
      val _ = queue := !queue @ !deferred @ [item]
      val _ = deferred := []
      val _ = promotion_source := SOME (source, epoch)
      val _ = latest_inventory := serial
      val {worker_selection, ...} = runtime_of service
      val _ = worker_selection := SOME selection
      val _ = worker_pending := true
      val _ = signal_worker service
    in ticket end) end

fun enqueue service request = with_service_registry (fn () =>
  enqueue_runtime service request)

fun require_ticket service ticket =
  let val instance = service_instance service in
    if ticket_service ticket = instance then ()
    else raise ERR "worker_ticket" "ticket belongs to another service"
  end

fun cancel_runtime service ticket = with_worker_gate service (fn () =>
  let
    val _ = require_ticket service ticket
    val {cancelled, deferred, ...} = control_of service
    val _ = if work_status_is_final (raw_ticket_status ticket) then ()
      else
        (set_ticket_cancelled ticket;
         set_ticket_status ticket WorkCancelled;
         cancelled := !cancelled + 1)
    val _ = deferred := List.filter (fn item =>
      ticket_serial (queued_ticket item) <> ticket_serial ticket) (!deferred)
    val _ = recompute_latest_inventory service
    val _ = refresh_worker_pending service
    val _ = if worker_idle service then finish_flush_if_idle service else ()
  in signal_worker service end)

fun cancel service ticket = with_service_registry (fn () =>
  cancel_runtime service ticket)

fun ticket_status_runtime service ticket = with_worker_gate service (fn () =>
  (require_ticket service ticket; raw_ticket_status ticket))

fun ticket_status service ticket = with_service_registry (fn () =>
  ticket_status_runtime service ticket)

fun worker_diagnostics_runtime service = with_worker_gate service (fn () =>
  let
    val {phase, queue, deferred, prepared, inflight, committed_generation,
         cancelled, flush_request,
         retry_diagnostics, ...} = control_of service
    val staged = let val {staged, ...} = runtime_of service in !staged end
    val memory_ready = isSome staged
    val durable_ready = case staged of
        SOME generation => durable generation
      | NONE => false
  in
    {phase = !phase, queued = length (!queue) + length (!deferred),
     materialized = isSome (!prepared) orelse
       (case !phase of WorkerCommitting => not (null (!inflight))
                     | _ => false),
     committed_generation = !committed_generation,
     memory_ready = memory_ready, durable_ready = durable_ready,
    cancelled = !cancelled, flush_requested = isSome (!flush_request),
    flush_waiters = (case !flush_request of
        NONE => 0
      | SOME (FlushCompletion {waiters, ...}) => !waiters),
    retry_diagnostics = !retry_diagnostics}
  end)

fun worker_diagnostics service = with_service_registry (fn () =>
  worker_diagnostics_runtime service)

fun worker_flush_runtime service {deadline} =
  let
    val {gate, changed, phase, flush_request,
         committed_generation, ...} = control_of service
    val joined = Unsynchronized.ref (NONE : flush_completion option)
    fun await (completion as FlushCompletion {result, ...}) =
      case !result of
          SOME outcome => outcome
        | NONE => wait completion
    and wait completion =
      if Time.<= (deadline, Time.now ()) then FlushTimedOut
      else
        (ignore (ConditionVar.waitUntil (changed, gate, deadline));
         await completion)
    fun leave () = case !joined of
        NONE => ()
      | SOME (FlushCompletion {waiters, ...}) =>
          waiters := Int.max (0, !waiters - 1)
    fun flush () =
      Thread_Attributes.uninterruptible (fn restore_attributes => fn () =>
        let
          val result = Exn.capture (restore_attributes (fn () =>
            if (case !phase of WorkerNotStarted => true
                              | WorkerStopped => true | _ => false)
            then FlushNotRunning
            else if worker_idle service then
              FlushComplete {committed_generation = !committed_generation}
            else
              let
                val completion = case !flush_request of
                    SOME (active as FlushCompletion {waiters, ...}) =>
                      (waiters := !waiters + 1; active)
                  | NONE =>
                      let val created = FlushCompletion
                        {result = Unsynchronized.ref NONE,
                         waiters = Unsynchronized.ref 1}
                      in flush_request := SOME created; created end
                val _ = joined := SOME completion
                val _ = ConditionVar.broadcast changed
              in await completion end)) ()
          val _ = leave ()
        in Exn.release result end) ()
  in with_mutex gate flush end

fun worker_flush service request = with_service_registry (fn () =>
  worker_flush_runtime service request)

fun worker_quiesce_runtime service {deadline} =
  let
    val _ = with_worker_gate service (fn () =>
      let val {accepting, ...} = control_of service
      in accepting := false; signal_worker service end)
    val flushed = worker_flush_runtime service {deadline = deadline}
  in
    case flushed of
        FlushComplete _ =>
          (let
            val {gate, changed, stop, phase, ...} = control_of service
            fun wait () = case !phase of
                WorkerStopped => true
              | _ => if Time.<= (deadline, Time.now ()) then false
                else (ignore (ConditionVar.waitUntil
                  (changed, gate, deadline)); wait ())
            val stopped = with_mutex gate (fn () =>
              (stop := true;
               ConditionVar.broadcast changed;
               wait ()))
            val exited = stopped andalso
              wait_owned_threads service deadline
          in
            if stopped andalso exited then WorkerQuiesced
            else WorkerQuiescenceFailed FlushTimedOut
          end)
      | failure =>
          (with_worker_gate service (fn () =>
             let val {accepting, ...} = control_of service
             in accepting := true end);
           WorkerQuiescenceFailed failure)
  end

fun worker_quiesce service request = with_service_registry (fn () =>
  worker_quiesce_runtime service request)

fun worker_set_epoch_runtime service epoch =
  let
    val {publication_gate, staged, worker_epoch, ...} = runtime_of service
    val _ = with_worker_gate service (fn () =>
      let
        val {queue, deferred, prepared, promotion_source, ...} =
          control_of service
        val (kept, retired) = List.partition
          (fn item => queued_epoch item = epoch) (!queue)
        val (kept_deferred, retired_deferred) = List.partition
          (fn item => queued_epoch item = epoch) (!deferred)
        val _ = queue := kept
        val _ = deferred := kept_deferred
        val _ = mark_cancelled service (retired @ retired_deferred)
        val _ = case !promotion_source of
            SOME (_, source_epoch) =>
              if source_epoch = epoch then () else promotion_source := NONE
          | NONE => ()
        val _ = case !prepared of
            SOME (PreparedBatch {items, ...}) =>
              if List.all (fn item =>
                   queued_epoch (prepared_work item) = epoch) items
              then ()
              else
                (mark_cancelled service (map prepared_work items);
                 prepared := NONE)
          | NONE => ()
        val _ = worker_epoch := epoch
        val _ = refresh_worker_pending service
      in signal_worker service end)
  in with_mutex publication_gate (fn () => staged := NONE) end

fun worker_set_epoch service epoch = with_service_registry (fn () =>
  worker_set_epoch_runtime service epoch)

fun hh_learning_status (LearningJob {resource, status, ...}) =
  case !resource of
      SOME {gate, ...} => with_mutex gate (fn () => !status)
    | NONE => !status

fun final_learning_status status =
  case status of
      Completed => true
    | Failed _ => true
    | Cancelled => true
    | _ => false

(* Status is monotonic.  The job cell remains a valid handle after completion,
   while the service drops its ownership and retains only cumulative totals. *)
fun set_learning_status_locked service
    (job as LearningJob {serial = job_serial, resource, status, ...}) value =
  case !resource of
      NONE => ()
    | SOME {gate, changed} =>
        let
          val terminal = with_mutex gate (fn () =>
            if final_learning_status (!status) then false
            else
              let
                val {active, pending_command, completed_jobs, failed_jobs,
                     cancelled_jobs, ...} = learning_control_of service
                val _ = status := value
                val terminal = final_learning_status value
                val _ = if not terminal then () else
                  (active := List.filter
                     (fn (LearningJob {serial, ...}, _) =>
                       serial <> job_serial) (!active);
                   (case !pending_command of
                        SOME (LearningCommand
                          {job = LearningJob {serial, ...}, ...}) =>
                            if serial = job_serial
                            then pending_command := NONE else ()
                      | NONE => ());
                   case value of
                       Completed => completed_jobs := !completed_jobs + 1
                     | Failed _ => failed_jobs := !failed_jobs + 1
                     | Cancelled => cancelled_jobs := !cancelled_jobs + 1
                     | _ => ())
                val _ = ConditionVar.broadcast changed
                val _ = signal_learning service
              in terminal end)
        in if terminal then resource := NONE else () end

fun set_learning_status service job value =
  with_learning_gate service (fn () =>
    set_learning_status_locked service job value)

fun hh_learning_wait (LearningJob {resource, status, ...}) =
  case !resource of
      NONE => !status
    | SOME {gate, changed} =>
        let
          fun wait () = if final_learning_status (!status) then !status
            else (ConditionVar.wait (changed, gate); wait ())
        in with_mutex gate wait end

fun make_learning_job service = LearningJob
  {service = service_instance service, serial = allocate next_token,
   resource = Unsynchronized.ref (SOME
     {gate = Mutex.mutex (), changed = ConditionVar.conditionVar ()}),
   status = Unsynchronized.ref Queued}

fun learning_job_serial (LearningJob {serial, ...}) = serial
fun learning_job_live (LearningJob {resource, status, ...}) =
  case !resource of
      NONE => false
    | SOME {gate, ...} =>
        with_mutex gate (fn () => not (final_learning_status (!status)))
fun set_learning_running (LearningJob {resource, status, ...}) =
  case !resource of
      NONE => false
    | SOME {gate, changed} => with_mutex gate (fn () =>
        if final_learning_status (!status) then false
        else (status := Running; ConditionVar.broadcast changed; true))

fun command_job (LearningCommand {job, ...}) = job

(* The learning gate owns every live logical slot.  Resource thread roots are
   retained separately until their tagged callbacks return. *)
fun learning_jobs_locked service =
  let
    val {queue, current, pending_command, active, ...} =
      learning_control_of service
    val jobs = map command_job (!queue) @ map #1 (!active) @
      (case !current of NONE => [] | SOME command => [command_job command]) @
      (case !pending_command of
           NONE => [] | SOME command => [command_job command])
    fun add (job, (seen, unique)) =
      let val serial = learning_job_serial job in
        if Binaryset.member (seen, serial) then (seen, unique)
        else (Binaryset.add (seen, serial), job :: unique)
      end
    val (_, unique) = List.foldl add
      (Binaryset.empty IntInf.compare, []) jobs
  in unique end

fun command_order (LearningCommand {order, ...}) = order
fun command_epoch (LearningCommand {epoch, ...}) = epoch
fun command_scan (LearningCommand {scan, ...}) = scan
fun command_target (LearningCommand {reset_target, ...}) = reset_target
fun command_resets command = isSome (command_target command)
fun command_relearns (LearningCommand {relearn, ...}) = relearn
fun same_command left right = command_order left = command_order right

fun configured_worker service = with_worker_gate service (fn () =>
  let val {config, ...} = control_of service
  in case !config of
        SOME value => value
      | NONE => raise ERR "learning" "worker is not configured"
  end)

fun sealed_theories source = List.filter (fn theory =>
  case theory_revision (source_inventory source) theory of
      SOME (hhTheoryInventory.Sealed _) => true
    | _ => false) (source_theories source)

fun learning_allowed source =
  let
    fun add (binding, (seen, result)) = case binding_fact_id binding of
        NONE => (seen, result)
      | SOME id =>
          let val key = hhLearnData.fact_id_canonical id in
            if Binaryset.member (seen, key) then (seen, result)
            else (Binaryset.add (seen, key),
                  ({id = id, name = binding_name binding} :
                    hhLearn.training_allowed) :: result)
          end
    val (_, reversed) = List.foldl add
      (Binaryset.empty String.compare, []) (source_database source)
  in rev reversed end

fun capture_learning_source service =
  case current_source_runtime service of
      SOME source => source
    | NONE => rescan_runtime service

fun set_commit_error service job value =
  let val owner = learning_job_serial job in
    with_learning_gate service (fn () =>
      let
        val {commit_error, ...} = learning_control_of service
        val jobs = learning_jobs_locked service
        val owned = List.exists (fn candidate =>
          learning_job_serial candidate = owner) jobs
      in
        case value of
            SOME message => if owned andalso learning_job_live job andalso
              not (!(#reset_fence (learning_control_of service))) then
                commit_error := SOME (owner, message) else ()
          | NONE => (case !commit_error of
                SOME (current, _) => if current = owner
                  then commit_error := NONE else ()
              | NONE => ())
      end)
  end

fun fail_learning service job message =
  (set_commit_error service job (SOME message);
   set_learning_status service job (Failed message))

fun full_learning_scan source : learning_scan =
  {source = source, theories = sealed_theories source,
   allowed = learning_allowed source,
   input = CapturedHuman
     {bindings = List.filter (isSome o binding_fact_id)
        (source_database source),
      proofs = []}}

fun reset_counts_locked service =
  let
    val {counts, ...} = learning_control_of service
    val old = !counts
  in
    counts :=
      {active_facts = #base_facts old, base_facts = #base_facts old,
       delta_facts = 0, documents = #base_documents old,
       observations = #base_observations old,
       base_documents = #base_documents old,
       base_observations = #base_observations old,
       missing_bases = #missing_bases old,
       stale_bases = #stale_bases old,
       incompatible_bases = #incompatible_bases old,
       incompatible_schemas = #incompatible_schemas old,
       cache_hits = #cache_hits old, cache_rebuilds = #cache_rebuilds old,
       model_generation = 0}
  end

fun reset_retired_counts service =
  with_learning_gate service (fn () => reset_counts_locked service)

fun submit_learning_scan service command
    ({source, theories, allowed, input} : learning_scan) =
  let
    val job = command_job command
    (* The deterministic action is taken after [current] owns the selected
       command, but before the atomic control-to-worker handoff. *)
    val action = with_learning_gate service (fn () =>
      let val {submit_action, ...} = learning_control_of service
          val saved = !submit_action
          val _ = submit_action := NONE
      in saved end)
    val _ = Option.app (fn run => run ()) action
    val submitted = with_learning_gate service (fn () =>
      let
        val {current, pending_command, active, epoch, reset_fence, ...} =
          learning_control_of service
        fun owns slot = case slot of
            SOME owned => same_command owned command
          | NONE => false
        val owned = owns (!current) orelse owns (!pending_command)
        val valid = owned andalso not (!reset_fence) andalso
          command_epoch command = !epoch andalso learning_job_live job
      in
        if not valid then false
        else
          let
            (* Lock order is learning-control -> TASK18 worker.  [enqueue]
               independently checks the supplied immutable epoch. *)
            val ticket = enqueue_runtime service
              {source = source, theories = theories, allowed = allowed,
               input = input, epoch = command_epoch command}
            val running = set_learning_running job
            val _ = if running then active := !active @ [(job, ticket)]
              else cancel_runtime service ticket
            val _ = case !pending_command of
                SOME pending => if same_command pending command
                  then pending_command := NONE else ()
              | NONE => ()
            val _ = signal_learning service
          in running end
      end)
  in
    if submitted then () else set_learning_status service job Cancelled
  end
  handle error =>
    if Exn.is_interrupt error then
      set_learning_status service (command_job command) Cancelled
    else fail_learning service (command_job command)
      (General.exnMessage error)

fun finish_ticket service (job, ticket) =
  case ticket_status_runtime service ticket of
      WorkCommitted _ =>
        (set_commit_error service job NONE;
         set_learning_status service job Completed)
    | WorkCancelled => set_learning_status service job Cancelled
    | WorkFailed message => fail_learning service job message
    | _ => ()

fun refresh_learning_tickets service =
  let
    val tickets = with_learning_gate service (fn () =>
      let val {active, ...} = learning_control_of service in !active end)
  in List.app (finish_ticket service) tickets end

fun retryable_reset_error error =
  case error of
      hhLearnStore.LockUnavailable => true
    | hhLearnStore.PersistenceIO _ => true
    | _ => false

fun reset_commit service target pending cancelled =
  let
    val WorkerConfig {writer, limits = WorkerLimits limits, ...} =
      configured_worker service
    val request =
      {cancelled = cancelled, attempts = #commit_attempts limits,
       backoff = #retry_backoff limits}
  in
    case pending of
        NONE => hhLearnStore.commit writer
          {epoch = target - 1, operations = [hhLearnStore.reset],
           cancelled = #cancelled request, attempts = #attempts request,
           backoff = #backoff request}
      | SOME value => hhLearnStore.retry writer
          {pending = value, cancelled = #cancelled request,
           attempts = #attempts request, backoff = #backoff request}
  end

fun reset_operation command =
  (learning_job_serial (command_job command),
   valOf (command_target command))

(* The learning gate must remain held for both this test and its effects. *)
fun owns_reset_locked service command =
  !(#reset_owner (learning_control_of service)) =
    SOME (reset_operation command)

fun reset_outcome_checkpoint service =
  let
    val action = with_learning_gate service (fn () =>
      let val control = learning_control_of service
          val action = !(#reset_outcome_action control)
          val _ = #reset_outcome_action control := NONE
      in action end)
  in Option.app (fn run => run ()) action end

fun reset_settlement_checkpoint service =
  let
    val action = with_learning_gate service (fn () =>
      let val control = learning_control_of service
          val action = !(#reset_settlement_action control)
          val _ = #reset_settlement_action control := NONE
      in action end)
  in Option.app (fn run => run ()) action end

fun finish_durable_reset service command receipt_epoch generation =
  if receipt_epoch <> valOf (command_target command) then
    raise ERR "finish_durable_reset" "durable reset reached wrong epoch"
  else with_learning_gate service (fn () =>
    let
      val control as {epoch, reset_owner, reset_fence, reset_retrying,
          pending_reset, pending_target, pending_command, reset_error, ...} =
        learning_control_of service
      val owned = owns_reset_locked service command
      (* A durable old receipt remains acknowledged, but never installs its
         obsolete barrier or epoch.  Generations are monotonic in this store. *)
      val _ = with_worker_gate service (fn () =>
        let val {committed_generation, ...} = control_of service
        in committed_generation := IntInf.max
          (!committed_generation, generation) end)
      val _ = if not owned then () else
        (epoch := receipt_epoch; reset_owner := NONE; reset_fence := false;
         reset_retrying := false; pending_reset := NONE;
         pending_target := NONE;
         pending_command := (if command_relearns command
           then SOME command else NONE);
         reset_error := NONE; reset_counts_locked service;
         if command_relearns command then () else
           set_learning_status_locked service (command_job command) Completed)
      val _ = signal_learning service
    in owned end)

fun retain_retryable_reset service command pending error =
  let
    val retained = with_learning_gate service (fn () =>
      let
        val {pending_reset, pending_target, pending_command, reset_retrying,
             reset_error, ...} = learning_control_of service
      in
        if not (owns_reset_locked service command) then false else
          (pending_reset := SOME pending;
           pending_target := command_target command;
           pending_command := SOME command;
           reset_retrying := false;
           reset_error := SOME
             (learning_job_serial (command_job command),
              persistence_error_text error);
           signal_learning service; true)
      end)
  in if retained then () else
    set_learning_status service (command_job command) Cancelled end

(* Lock order for reset establishment is learning gate, worker gate, then
   publication gate.  Worker paths never acquire the learning gate while
   holding either worker/publication lock.  Consequently the target fence is
   installed before the command is visible to the command worker. *)
fun enqueue_learning_command service {scan, reset, relearn} =
  let
    val job = make_learning_job service
    val rejected_and_retired = with_learning_gate service (fn () =>
      let
        val {started, accepting, queue, current, reset_fence, epoch,
             write_elected, reset_owner, pending_command, ...} =
          learning_control_of service
      in
        if not (!started) orelse not (!accepting) then
          (SOME "learning service is not accepting commands", [])
        else if reset andalso !reset_fence then
          (SOME "a durable reset is already pending", [])
        else if reset then
          let
            val target = !epoch + 1
            val command = LearningCommand
              {job = job, order = learning_job_serial job, epoch = target,
               scan = scan, reset_target = SOME target, relearn = relearn}
            val retired = learning_jobs_locked service
            val _ = write_elected := true
            val _ = #reset_revision (learning_control_of service) :=
              !(#reset_revision (learning_control_of service)) + 1
            val _ = reset_owner := SOME
              (learning_job_serial job, target)
            val _ = pending_command := NONE
            val _ = invalidate_maintenance_locked service
            val _ = #commit_error (learning_control_of service) := NONE
            val _ = reset_fence := true
            val _ = worker_set_epoch_runtime service target
            val _ = reset_counts_locked service
            val _ = queue := [command]
            val _ = List.app (fn old =>
              set_learning_status_locked service old Cancelled) retired
            val _ = signal_learning service
          in (NONE, retired) end
        else
          let
            val command = LearningCommand
              {job = job, order = learning_job_serial job, epoch = !epoch,
               scan = scan, reset_target = NONE, relearn = relearn}
            val _ = write_elected := true
            val _ = queue := !queue @ [command]
            val _ = signal_learning service
          in (NONE, []) end
      end)
    val (rejected, retired) = rejected_and_retired
    val _ = List.app (fn old =>
      set_learning_status service old Cancelled) retired
    val _ = case rejected of
        SOME message => fail_learning service job message
      | NONE => ()
  in job end

fun hh_learn_runtime service = enqueue_learning_command service
  {scan = SOME (full_learning_scan (capture_learning_source service)),
   reset = false, relearn = false}

fun hh_learn service = with_service_registry (fn () =>
  hh_learn_runtime service)

fun hh_learn_captured service request = with_service_registry (fn () =>
  enqueue_learning_command service
    {scan = SOME request, reset = false, relearn = false})

fun hh_unlearn service = with_service_registry (fn () =>
  enqueue_learning_command service
    {scan = NONE, reset = true, relearn = false})

fun hh_relearn_runtime service = enqueue_learning_command service
  {scan = SOME (full_learning_scan (capture_learning_source service)),
   reset = true, relearn = true}

fun hh_relearn service = with_service_registry (fn () =>
  hh_relearn_runtime service)

fun hh_relearn_captured service request = with_service_registry (fn () =>
  enqueue_learning_command service
    {scan = SOME request, reset = true, relearn = true})

fun hh_automatic_learn service =
  with_service_registry (fn () => let
    val enabled = with_learning_gate service (fn () =>
      let val {automatic, accepting, reset_fence, ...} =
            learning_control_of service
      in !automatic andalso !accepting andalso not (!reset_fence) end)
  in if enabled then SOME (hh_learn_runtime service) else NONE end)

fun same_committed left right =
  #epoch left = #epoch right andalso
  #generation left = #generation right andalso
  #digest left = #digest right andalso
  #committed_bytes left = #committed_bytes right

fun reconcile_committed_epoch_guarded service guard committed =
  let
    val (accepted, retired) = with_learning_gate service (fn () =>
      let
        val control as {queue, current, current_cancel, active, epoch,
             reset_owner, reset_fence, reset_retrying, pending_reset,
             pending_target, pending_command, reset_error, commit_error,
             ...} = learning_control_of service
        val known = with_worker_gate service (fn () =>
          !(#committed_generation (control_of service)))
        val fresh = guard () andalso #epoch committed >= !epoch andalso
          #generation committed >= known
        val changed = fresh andalso #epoch committed <> !epoch
        val jobs = if changed then learning_jobs_locked service else []
        val _ = if not changed then () else
          (#reset_revision control := !(#reset_revision control) + 1;
           reset_owner := NONE; reset_fence := true;
           worker_set_epoch_runtime service (#epoch committed);
           Option.app (fn cancel => cancel ()) (!current_cancel);
           queue := []; epoch := #epoch committed;
           reset_retrying := false; pending_reset := NONE;
           pending_target := NONE; pending_command := NONE;
           invalidate_maintenance_locked service;
           reset_error := NONE; commit_error := NONE;
           reset_counts_locked service; reset_fence := false;
           List.app (fn job =>
             set_learning_status_locked service job Cancelled) jobs)
        val _ = if not fresh then () else
          with_worker_gate service (fn () =>
            let val {committed_generation, ...} = control_of service
            in committed_generation := IntInf.max
              (!committed_generation, #generation committed) end)
        val _ = signal_learning service
      in (fresh, jobs) end)
    val _ = List.app (fn job => set_learning_status service job Cancelled)
      retired
  in accepted end

fun reconcile_committed_epoch service committed =
  reconcile_committed_epoch_guarded service (fn () => true) committed

fun learning_reload_guarded service guard
    {source, theories, allowed} =
  let
    val configured as WorkerConfig
      {cache, store, base_root, view, constants, owner, ...} =
      configured_worker service
    fun refresh () =
      if not (with_learning_gate service guard) then () else let
        (* This one committed value supplies all construction inputs and the
           eventual durability receipt. *)
        val committed = hhLearnAssemble.read_committed_with_checkpoint
          hhReadinessMetrics.checkpoint store
        val reconciled =
          reconcile_committed_epoch_guarded service guard committed
        val loaded = load_captured_with_checkpoint
          hhReadinessMetrics.checkpoint source
          {theories = theories, base_root = base_root,
           delta = #evidence committed}
        val serial = allocate next_token
        val selection = selection_identity configured theories allowed
        val result = hhLearnAssemble.assemble_loaded_with_checkpoint
          hhReadinessMetrics.checkpoint
          {cache = cache, loaded = loaded, delta_source = #source committed,
           epoch = #epoch committed, generation = #generation committed,
           view = view, allowed = allowed, constants = constants}
        val validated = hhLearnAssemble.read_committed_with_checkpoint
          hhReadinessMetrics.checkpoint store
        val action = with_learning_gate service (fn () =>
          let val control = learning_control_of service
              val action = !(#reload_receipt_action control)
              val _ = #reload_receipt_action control := NONE
          in action end)
        val _ = Option.app (fn run => run ()) action
      in
        if not reconciled orelse
           not (same_committed committed validated) then refresh ()
        else
          let
            val generation = RetainedGeneration
              {source = source, candidate = serial, owner = owner,
               selection = selection, epoch = #epoch committed,
               result = result,
               durability = DurableGeneration
                 {epoch = #epoch committed,
                  generation = #generation committed,
                  digest = #digest committed},
               tickets = []}
            val {latest_inventory, worker_selection, ...} = runtime_of service
            val {committed_generation, ...} = control_of service
            val installed = with_learning_gate service (fn () =>
              let val {epoch, reset_fence, ...} =
                learning_control_of service
              in
                if not (guard ()) orelse
                   !epoch <> #epoch committed orelse !reset_fence then false
                else with_worker_gate service (fn () =>
                  if !committed_generation > #generation committed then false
                  else
                    (latest_inventory := serial;
                     worker_selection := SOME selection;
                     committed_generation := IntInf.max
                       (!committed_generation, #generation committed);
                     install_staged service generation; true))
              end)
            val _ = if installed andalso
              with_learning_gate service guard then
                record_learning_counts_guarded service guard (#epoch committed)
                  serial loaded result else ()
          in () end
      end
  in refresh () end

fun learning_reload_captured_runtime service request =
  learning_reload_guarded service (fn () => true) request

fun learning_reload_captured service request = with_service_registry (fn () =>
  learning_reload_captured_runtime service request)

fun publish_committed_view service source =
  learning_reload_captured_runtime service
    {source = source, theories = sealed_theories source,
     allowed = learning_allowed source}

fun publish_configured_view service
    ({selection, ...} : learning_start_config) source =
  case selection of
      NONE => publish_committed_view service source
    | SOME {theories, allowed} =>
        learning_reload_captured_runtime service
          {source = source, theories = theories, allowed = allowed}

(* A terminal result owns no write retry.  Store reports Cancelled only
   before irreversible publication, so the last acknowledged control epoch
   remains safe.  Detach all reset ownership and restore that worker fence
   before attempting a read-only refresh: a failed journal read must never
   retain a request that a later flush can execute behind a terminal handle. *)
fun resolve_terminal_reset_status service command message cancelled =
  let
    val serial = learning_job_serial (command_job command)
    val WorkerConfig {store, ...} = configured_worker service
    val source = case command_scan command of
        SOME ({source, ...} : learning_scan) => SOME source
      | NONE => current_source_runtime service
    val settlement = with_learning_gate service (fn () =>
      let
        val {epoch, reset_owner, reset_fence, reset_retrying, pending_reset,
             pending_target, pending_command, reset_error, ...} =
          learning_control_of service
      in
        if not (owns_reset_locked service command) then NONE else
          (reset_owner := NONE; reset_fence := true;
           worker_set_epoch_runtime service (!epoch);
           reset_retrying := false; pending_reset := NONE;
           pending_target := NONE; pending_command := NONE;
           reset_error := (if cancelled then NONE else SOME (serial, message));
           reset_counts_locked service; reset_fence := false;
           set_learning_status_locked service (command_job command)
             (if cancelled then Cancelled else Failed message);
           signal_learning service;
           SOME (!epoch, !(#reset_revision
             (learning_control_of service))))
      end)
    (* Terminal write ownership and the terminal handle are retired together.
       Read-only refresh has its own revision guard and resource root. *)
    val _ = if isSome settlement then () else
      set_learning_status service (command_job command) Cancelled
    val _ = reset_settlement_checkpoint service
    val refreshed = Exn.capture (fn () => case settlement of
        NONE => ()
      | SOME (settled_epoch, revision) =>
          let
            fun valid () =
              !(#reset_revision (learning_control_of service)) = revision
            val committed = hhLearnAssemble.read_committed store
            val accepted =
              reconcile_committed_epoch_guarded service valid committed
          in
            if not accepted orelse #epoch committed <> settled_epoch orelse
               (#generation committed = 0 andalso null (#evidence committed))
            then () else Option.app (fn captured =>
              learning_reload_guarded service valid
                {source = captured, theories = sealed_theories captured,
                 allowed = learning_allowed captured}) source
          end) ()
    val _ = case refreshed of
        Exn.Res () => ()
      | Exn.Exn error => with_learning_gate service (fn () =>
          let val {epoch, reset_owner, reset_error, ...} =
            learning_control_of service
          in
            if settlement = SOME (!epoch, !(#reset_revision
                 (learning_control_of service))) andalso
               not (isSome (!reset_owner)) then
              (reset_error := SOME (serial,
                "terminal reset view refresh failed: " ^
                General.exnMessage error); signal_learning service)
            else ()
          end)
  in () end

fun resolve_terminal_reset service command error =
  resolve_terminal_reset_status service command
    (persistence_error_text error)
    (case error of hhLearnStore.Cancelled => true | _ => false)

fun resolve_reset_exception service command error =
  resolve_terminal_reset_status service command (General.exnMessage error)
    (Exn.is_interrupt error)

fun complete_reset_receipt service command epoch sequence =
  let
    val owned = finish_durable_reset service command epoch sequence
    val _ = reset_settlement_checkpoint service
  in
    if owned andalso command_relearns command then
      submit_learning_scan service command (valOf (command_scan command))
    else set_learning_status service (command_job command)
      (if owned orelse not (command_relearns command)
       then Completed else Cancelled)
  end

fun run_reset_command service command =
  let
    val job = command_job command
    val cancelled = Unsynchronized.ref false
    val _ = set_learning_status service job Running
    val _ = with_learning_gate service (fn () =>
      if owns_reset_locked service command then
        #current_cancel (learning_control_of service) :=
          SOME (fn () => cancelled := true)
      else cancelled := true)
    fun stopped () = !cancelled orelse
      not (with_learning_gate service (fn () =>
        owns_reset_locked service command))
    val outcome = reset_commit service
      (valOf (command_target command)) NONE stopped
    val _ = reset_outcome_checkpoint service
  in
    case outcome of
        hhLearnStore.Durable {epoch, sequence, ...} =>
          complete_reset_receipt service command
                              epoch sequence
      | hhLearnStore.NotDurable {pending, error} =>
          if retryable_reset_error error then
            retain_retryable_reset service command pending error
          else resolve_terminal_reset service command error
  end

fun next_learning_command service =
  let
    val _ = refresh_learning_tickets service
    val {gate, changed, queue, current, current_cancel, stop,
         pending_reset, thread, active, ...} = learning_control_of service
    fun next () =
      if isSome (!pending_reset) then
        (ignore (ConditionVar.waitUntil (changed, gate,
           Time.+ (Time.now (), Time.fromMilliseconds 20)));
         NONE)
      else case !queue of
          command :: rest =>
            (queue := rest; current := SOME command;
             current_cancel := NONE; SOME command)
        | [] => if !stop andalso null (!active) then
            (thread := NONE; ConditionVar.broadcast changed; NONE)
          else
            (ignore (ConditionVar.waitUntil (changed, gate,
               Time.+ (Time.now (), Time.fromMilliseconds 20)));
             NONE)
  in with_mutex gate next end

fun run_learning_command service command =
  if command_resets command then run_reset_command service command
  else
    submit_learning_scan service command (valOf (command_scan command))

fun learning_loop service =
  let
    val command = next_learning_command service
    val _ = case command of
        NONE => ()
      | SOME value =>
          ((run_learning_command service value
            handle error =>
              if command_resets value then
                resolve_reset_exception service value error
              else if Exn.is_interrupt error then
                set_learning_status service (command_job value) Cancelled
              else fail_learning service (command_job value)
                (General.exnMessage error));
           with_learning_gate service (fn () =>
             let val {current, current_cancel, ...} =
                   learning_control_of service
             in
               (case !current of
                    SOME owned => if same_command owned value
                      then (current := NONE; current_cancel := NONE) else ()
                  | NONE => ());
               signal_learning service
             end))
    val running = with_learning_gate service (fn () =>
      let val {thread, ...} = learning_control_of service
      in isSome (!thread) end)
  in if running then learning_loop service else () end

(* Internal restart entry: the caller already owns the service transition. *)
fun start_learning_controls_runtime service
    {automatic, initial_epoch, graceful_timeout} =
  let
    val WorkerConfig {store, ...} = configured_worker service
    val committed = hhLearnAssemble.read_committed store
    val _ = if #epoch committed = initial_epoch then () else
      raise ERR "start_learning_controls"
        "control and committed epochs differ"
    val {worker_epoch, ...} = runtime_of service
    val _ = if with_worker_gate service
        (fn () => !worker_epoch = initial_epoch) then () else
      raise ERR "start_learning_controls"
        "control and worker epochs differ"
    val {committed_generation, ...} = control_of service
    val _ = with_worker_gate service (fn () =>
      committed_generation := IntInf.max
        (!committed_generation, #generation committed))
    val control = learning_control_of service
    val _ = with_learning_gate service (fn () =>
      let
        val {started, accepting, automatic = automatic_ref,
             epoch, graceful_timeout = timeout_ref, thread, ...} = control
        val _ = if !started then
            raise ERR "start_learning_controls"
              "learning controls are already running"
          else ()
        val _ = started := true
        val _ = accepting := true
        val _ = automatic_ref := automatic
        val _ = epoch := initial_epoch
        val _ = timeout_ref := graceful_timeout
        val _ = Thread_Attributes.with_attributes
          Thread_Attributes.no_interrupts (fn _ =>
            let
              val _ = Task07Probe.hit "learning-fork-3"
              val launched = Thread.fork
                (fn () => learning_loop service,
                 [Thread.InterruptState Thread.InterruptDefer])
              val _ = register_owned_thread service launched
            in thread := SOME launched end)
      in signal_learning service end)
  in register_running service end

fun start_learning_controls service config = with_service_registry (fn () =>
  start_learning_controls_runtime service config)

fun wait_learning_stopped service deadline =
  let
    val {gate, changed, thread, ...} = learning_control_of service
    fun wait () = if not (isSome (!thread)) andalso
          not (isSome (!(#retry_thread (learning_control_of service))))
          andalso not (isSome (!(#maintenance_thread
            (learning_control_of service)))) then true
      else if Time.<= (deadline, Time.now ()) then false
      else (ignore (ConditionVar.waitUntil (changed, gate, deadline)); wait ())
  in with_mutex gate wait end

fun start_learning_runtime service initial_source
    (config as {options : hhConfig.learning_options, view, constants, limits,
      graceful_timeout, ...} : learning_start_config) =
  let
    val {automatic, state_dir, base_dir, derived_cache,
         compaction_journal_bytes, compaction_snapshot_factor, ...} = options
    val thresholds = hhLearnStore.maintenance_thresholds
      {max_journal_bytes = compaction_journal_bytes,
       size_factor = compaction_snapshot_factor}
    val _ = with_learning_gate service (fn () =>
      let val {maintenance_thresholds, ...} = learning_control_of service
      in maintenance_thresholds := SOME thresholds end)
    val cache_access = if not derived_cache then
        hhLearnAssemble.CacheDisabled
      else if automatic then hhLearnAssemble.CacheReadWrite
      else hhLearnAssemble.CacheReadOnly
    val store = hhLearnAssemble.store_handle
      {state_root = state_dir, store_id = service_identity service}
    val committed = hhLearnAssemble.read_committed store
    val cache = hhLearnAssemble.cache_handle
      {state_root = state_dir, access = cache_access}
    val writer = hhLearnStore.open_writer
      {state_dir = state_dir, store_id = service_identity service,
       reset_epoch = #epoch committed,
       snapshot_generation = #generation committed}
    val WorkerLimits supplied_limits = limits
    val configured_limits = WorkerLimits
      {commit_interval = #commit_interval options,
       max_batch = #max_batch supplied_limits,
       commit_attempts = #commit_attempts supplied_limits,
       retry_backoff = #retry_backoff supplied_limits}
    val started = Exn.capture (fn () => start_worker_runtime service
      {cache = cache, store = store, writer = writer,
       base_root = base_dir, view = view, constants = constants,
       initial_epoch = #epoch committed, limits = configured_limits}) ()
    val _ = case started of
        Exn.Res () => ()
      | Exn.Exn error =>
          (hhLearnStore.close_writer writer; raise error)
    val setup = Exn.capture (fn () =>
      let
        val source = case initial_source of
            SOME value => value
          | NONE => capture_learning_source service
        val _ = start_learning_controls_runtime service
          {automatic = automatic, initial_epoch = #epoch committed,
           graceful_timeout = graceful_timeout}
      in publish_configured_view service config source end) ()
  in
    case setup of
        Exn.Res () => ()
      | Exn.Exn error =>
          let
            val deadline = Time.+ (Time.now (), graceful_timeout)
            val _ = with_learning_gate service (fn () =>
              let val {accepting, automatic, stop, ...} =
                    learning_control_of service
              in accepting := false; automatic := false; stop := true;
                 signal_learning service end)
            val command_stopped =
              (wait_learning_stopped service deadline handle _ => false)
            val quiesced = if command_stopped then
                (worker_quiesce_runtime service {deadline = deadline}
                 handle _ => WorkerQuiescenceFailed FlushTimedOut)
              else WorkerQuiescenceFailed FlushTimedOut
            val _ = case (command_stopped, quiesced) of
                (true, WorkerQuiesced) =>
                  (with_learning_gate service (fn () =>
                     let val {started, ...} = learning_control_of service
                     in started := false end);
                   unregister_running service;
                   hhLearnStore.close_writer writer)
              | _ => register_running service
          in raise error end
  end

fun retry_pending_reset service deadline =
  let
    val control = learning_control_of service
    val election_owner = Unsynchronized.ref
      (NONE : (IntInf.int * IntInf.int) option)
    fun recover_election error = with_learning_gate service (fn () =>
      Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
        (fn _ =>
          (case !election_owner of
               NONE => ()
             | SOME (serial, target) =>
                 (election_owner := NONE;
                  if !(#reset_owner control) = SOME (serial, target) andalso
                     !(#reset_retrying control) andalso
                     not (isSome (!(#retry_thread control))) then
                    (#reset_retrying control := false;
                     #reset_error control := SOME (serial,
                       "reset retry launch failed: " ^
                       General.exnMessage error)) else ());
           signal_learning service)))
    fun run () = let
    datatype election = NoRetry | JoinRetry
      | LaunchRetry of hhLearnStore.pending * IntInf.int * learning_command *
          (unit -> unit) option
    fun pending_result () =
      case (!(#pending_reset control), !(#pending_target control),
            !(#pending_command control)) of
          (NONE, NONE, _) => NONE
        | (SOME _, SOME target, SOME command) =>
            if owns_reset_locked service command andalso
               command_target command = SOME target andalso
               learning_job_live (command_job command) then
              SOME (case !(#reset_error control) of
                  SOME (owner, message) =>
                    if owner = learning_job_serial (command_job command)
                    then message else "durable reset pending"
                | NONE => "durable reset pending")
            else raise ERR "retry_pending_reset"
              "reset retry requires its live command owner"
        | _ => raise ERR "retry_pending_reset"
            "inconsistent reset retry ownership"
    val snapshot = with_learning_gate service (fn () =>
      if !(#reset_retrying control) orelse isSome (!(#retry_thread control))
      then (Option.app (fn run => run ())
              (!(#reset_retry_join_action control)); JoinRetry)
      else case (!(#pending_reset control), !(#pending_target control),
                 !(#pending_command control)) of
          (NONE, NONE, _) => NoRetry
        | (SOME pending, SOME target, SOME command) =>
            (ignore (pending_result ());
             let val action = !(#reset_retry_launch_action control)
             in
               Thread_Attributes.with_attributes
                 Thread_Attributes.no_interrupts (fn _ =>
                   (election_owner := SOME (reset_operation command);
                    #reset_retry_launch_action control := NONE;
                    #reset_retrying control := true;
                    signal_learning service;
                    LaunchRetry (pending, target, command, action)))
             end)
        | _ => raise ERR "retry_pending_reset"
            "inconsistent reset retry ownership")
    (* Followers join the service resource, including its election-to-launch
       gap and durable-to-scan handoff.  Their deadlines never cancel it.
       A launching caller may cancel only its own tagged resource.  Neither
       path elects another retry when the joined outcome retains
       pending work. *)
    fun join elected =
      let
        val {gate, changed, ...} = control
        fun busy () = !(#reset_retrying control) orelse
          isSome (!(#retry_thread control))
        fun cancel_owned () = case elected of
            NONE => ()
          | SOME (serial, cancel) =>
              let
                val owned = case !(#retry_thread control) of
                    SOME (owner, _) => owner = serial
                  | NONE => (case !(#reset_owner control) of
                        SOME (owner, _) => owner = serial
                      | NONE => false)
              in if owned andalso busy () then cancel := true else () end
        fun wait () =
          if Time.<= (deadline, Time.now ()) then
            (cancel_owned (); SOME "timeout")
          else if busy () then
            (ignore (ConditionVar.waitUntil (changed, gate, deadline)); wait ())
          else pending_result ()
      in with_mutex gate wait end
  in
    case snapshot of
        NoRetry => NONE
      | JoinRetry => join NONE
      | LaunchRetry (pending, target, command, action) =>
          let
            val serial = learning_job_serial (command_job command)
            val cancel = Unsynchronized.ref
              (Time.<= (deadline, Time.now ()))
            val launched = Exn.capture (fn () =>
              (Option.app (fn run => run ()) action;
               with_learning_gate service (fn () =>
                 if not (owns_reset_locked service command) orelse
                    not (!(#reset_retrying control)) orelse
                    isSome (!(#retry_thread control)) then () else
                 let
                   fun finish () = with_learning_gate service (fn () =>
                     (case !(#retry_thread control) of
                          SOME (owner, _) => if owner = serial then
                            (#retry_thread control := NONE;
                             #retry_cancel control := NONE) else ()
                        | NONE => ();
                      signal_learning service))
                   fun stopped () = !cancel orelse
                     not (with_learning_gate service (fn () =>
                       owns_reset_locked service command))
                   fun work () =
                     ((let
                         val outcome = reset_commit service target
                           (SOME pending) stopped
                         val _ = reset_outcome_checkpoint service
                       in
                         case outcome of
                             hhLearnStore.Durable {epoch, sequence, ...} =>
                               complete_reset_receipt service command
                                 epoch sequence
                           | hhLearnStore.NotDurable
                               {pending = next, error} =>
                               if retryable_reset_error error then
                                 retain_retryable_reset service command
                                   next error
                               else resolve_terminal_reset service
                                 command error
                       end handle error =>
                         resolve_reset_exception service command error);
                      finish ())
                 in
                   (* Defer interruption only across fork and registration:
                      a live writer must always have its tagged resource root.
                      Gate acquisition, caller joins and I/O remain outside. *)
                   Thread_Attributes.with_attributes
                     Thread_Attributes.no_interrupts (fn _ =>
                       let
                         val _ = Task07Probe.hit "learning-fork-4"
                         val thread = Thread.fork (work,
                           [Thread.InterruptState Thread.InterruptDefer])
                         val _ = register_owned_thread service thread
                         val _ = #retry_thread control := SOME (serial, thread)
                         val _ = #retry_cancel control := SOME
                           (serial, fn () => cancel := true)
                         val _ = election_owner := NONE
                       in signal_learning service end)
                 end))) ()
            val _ = case launched of
                Exn.Res () => ()
              | Exn.Exn error =>
                  if Exn.is_interrupt error then Exn.reraise error
                  else recover_election error
          in join (SOME (serial, cancel)) end
    end
    (* Cover interruption during election, restoration and the launch gap,
       before a resource exists.  Registered writers keep their owned root;
       follower interruption never retires another caller's election. *)
    val result = Exn.capture run ()
  in case result of
      Exn.Res outcome => outcome
    | Exn.Exn error => (recover_election error; Exn.reraise error)
  end

fun owned_error value = case value of
    SOME (_, message) => SOME message
  | NONE => NONE

fun current_persistence_error control =
  let
    val {reset_error, commit_error, maintenance_error, ...} = control
  in
    case owned_error (!reset_error) of
        SOME message => SOME message
      | NONE => (case owned_error (!commit_error) of
            SOME message => SOME message
          | NONE => owned_error (!maintenance_error))
  end

fun wait_learning_commands service deadline =
  let
    val {gate, changed, queue, current, pending_reset, pending_command,
         ...} = learning_control_of service
    fun wait () =
      if isSome (!pending_reset) then
        SOME (Option.getOpt (owned_error
          (!(#reset_error (learning_control_of service))),
          "durable reset pending"))
      else if null (!queue) andalso not (isSome (!current)) andalso
              not (isSome (!pending_command)) andalso
              not (isSome (!(#retry_thread
                (learning_control_of service)))) then NONE
      else if Time.<= (deadline, Time.now ()) then SOME "timeout"
      else (ignore (ConditionVar.waitUntil (changed, gate, deadline)); wait ())
  in with_mutex gate wait end

fun learning_flush_runtime service {deadline} =
  let
    val {started, epoch, ...} = learning_control_of service
  in
    if not (with_learning_gate service (fn () => !started)) then
      LearningFlushFailed LearningNotRunning
    else case retry_pending_reset service deadline of
        SOME "timeout" => LearningFlushFailed LearningTimedOut
      | SOME message => LearningFlushFailed (LearningPending message)
      | NONE =>
          (case wait_learning_commands service deadline of
               SOME "timeout" => LearningFlushFailed LearningTimedOut
             | SOME message =>
                 LearningFlushFailed (LearningPending message)
             | NONE =>
                 (case worker_flush_runtime service {deadline = deadline} of
                      FlushComplete {committed_generation} =>
                        let
                          val _ = refresh_learning_tickets service
                          val _ = run_learning_maintenance service
                            (fn () => Time.<= (deadline, Time.now ()))
                        in
                          with_learning_gate service (fn () =>
                            let
                              val control as {queue, current, active,
                                  pending_command, pending_reset, reset_fence,
                                  maintenance_thread, maintenance_retry,
                                  maintenance_error, retry_thread, ...} =
                                learning_control_of service
                              val pending = not (null (!queue)) orelse
                                isSome (!current) orelse not (null (!active))
                                orelse isSome (!pending_command) orelse
                                isSome (!pending_reset) orelse !reset_fence
                                orelse isSome (!retry_thread) orelse
                                isSome (!maintenance_thread)
                              val error = if !maintenance_retry then
                                owned_error (!maintenance_error) else NONE
                            in
                              if Time.<= (deadline, Time.now ()) then
                                LearningFlushFailed LearningTimedOut
                              else if pending then LearningFlushFailed
                                (LearningPending "learning owner still running")
                              else case error of
                                  SOME message => LearningFlushFailed
                                    (LearningPending message)
                                | NONE => with_worker_gate service (fn () =>
                                    if not (worker_idle service) then
                                      LearningFlushFailed (LearningPending
                                        "worker accepted newer work")
                                    else LearningFlushed
                                      {epoch = !epoch,
                                       committed_generation =
                                         !(#committed_generation
                                           (control_of service))})
                            end)
                        end
                    | FlushPending message =>
                        LearningFlushFailed (LearningPending message)
                    | FlushTimedOut =>
                        LearningFlushFailed LearningTimedOut
                    | FlushNotRunning =>
                        LearningFlushFailed LearningNotRunning))
  end

fun learning_flush service request = with_service_registry (fn () =>
  learning_flush_runtime service request)

fun learning_shutdown_runtime service {deadline} =
  let
    val control = learning_control_of service
    val cancel = with_learning_gate service (fn () =>
      let val {accepting, automatic, current_cancel, retry_cancel,
               maintenance_cancel, ...} = control
      in
        accepting := false; automatic := false;
        maintenance_cancel := true;
        Option.app (fn (_, cancel) => cancel ()) (!retry_cancel);
        signal_learning service; !current_cancel
      end)
    val _ = Option.app (fn action => action ()) cancel
    val flushed = learning_flush_runtime service {deadline = deadline}
    val _ = (case flushed of
        LearningFlushed _ => with_learning_gate service (fn () =>
          let val {stop, ...} = control
          in stop := true; signal_learning service end)
      | _ => ())
    val command_stopped = case flushed of
        LearningFlushed _ => wait_learning_stopped service deadline
      | _ => false
    val quiesced = case (flushed, command_stopped) of
        (LearningFlushed _, true) =>
          worker_quiesce_runtime service {deadline = deadline}
      | _ => WorkerQuiescenceFailed FlushTimedOut
    val outcome = case (flushed, quiesced) of
        (success as LearningFlushed _, WorkerQuiesced) => success
      | (LearningFlushed _, WorkerQuiescenceFailed FlushTimedOut) =>
          LearningFlushFailed LearningTimedOut
      | (LearningFlushed _, WorkerQuiescenceFailed
          (FlushPending message)) =>
          LearningFlushFailed (LearningPending message)
      | (LearningFlushed _, WorkerQuiescenceFailed FlushNotRunning) =>
          LearningFlushFailed LearningNotRunning
      | (LearningFlushed _, WorkerQuiescenceFailed _) =>
          LearningFlushFailed LearningTimedOut
      | (failure, _) => failure
    val _ = case outcome of
        LearningFlushed _ =>
          let
            val WorkerConfig {writer, ...} = configured_worker service
            (* Once the physical threads are gone, release all process
               ownership as one interruption-free state transition. *)
            val _ = Thread_Attributes.uninterruptible (fn _ => fn () =>
              (with_learning_gate service (fn () =>
                 let val {started, ...} = control
                 in started := false end);
               unregister_running service;
               hhLearnStore.close_writer writer;
               case lifecycle_of service of
                   NONE => ()
                 | SOME _ => (unregister_managed service;
                              set_lifecycle service NONE))) ()
          in () end
      | _ => ()
  in outcome end

fun learning_shutdown service request = with_service_registry (fn () =>
  learning_shutdown_runtime service request)

fun flush_failure_text failure =
  case failure of
      LearningPending message => message
    | LearningTimedOut => "learning quiescence timed out"
    | LearningNotRunning => "learning service is not running"

fun resume_heap_runtime service (config : learning_start_config) =
  let
    val automatic = #automatic (#options config)
    (* The loop and this restart inspect/update stop and thread under the
       same gate.  A retiring loop either sees stop cleared and continues,
       or clears thread as its final service mutation; only the latter case
       launches a replacement.  Retry and maintenance tails are not
       relaunched here. *)
    val _ = with_worker_gate service (fn () =>
      let
        val {thread, accepting, stop, phase, ...} = control_of service
        fun launch () = Thread_Attributes.with_attributes
          Thread_Attributes.no_interrupts (fn _ =>
            let
              val _ = Task07Probe.hit "learning-fork-5"
              val launched = Thread.fork
                (fn () => worker_loop service,
                 [Thread.InterruptState Thread.InterruptDefer])
              val _ = register_owned_thread service launched
            in thread := SOME launched; phase := WorkerWaiting end)
        val _ = accepting := true
        val _ = stop := false
        val _ = case !thread of
            SOME running => if Thread.isActive running then
              Task07Probe.hit "reuse-5" else
              (Task07Probe.hit "replace-5"; launch ())
          | NONE => (Task07Probe.hit "replace-5"; launch ())
      in signal_worker service end)
    val _ = with_learning_gate service (fn () =>
      let
        val {thread, started, accepting, automatic = automatic_ref,
             stop, maintenance_thread, maintenance_cancel, ...} =
          learning_control_of service
        fun launch () = Thread_Attributes.with_attributes
          Thread_Attributes.no_interrupts (fn _ =>
            let
              val _ = Task07Probe.hit "learning-fork-6"
              val launched = Thread.fork
                (fn () => learning_loop service,
                 [Thread.InterruptState Thread.InterruptDefer])
              val _ = register_owned_thread service launched
            in thread := SOME launched end)
        val _ = started := true
        val _ = accepting := true
        val _ = automatic_ref := automatic
        val _ = stop := false
        (* A failed quiescence can leave a bounded maintenance tail that
           still owns this cancellation cell.  Do not revive that owner;
           its next checkpoint must retire it.  A later maintenance
           election clears cancellation for its own fresh generation. *)
        val _ = if isSome (!maintenance_thread) then ()
          else maintenance_cancel := false
        val _ = case !thread of
            SOME running => if Thread.isActive running then
              Task07Probe.hit "reuse-6" else
              (Task07Probe.hit "replace-6"; launch ())
          | NONE => (Task07Probe.hit "replace-6"; launch ())
      in signal_learning service end)
  in register_running service end

fun quiesce_heap_runtime service (config : learning_start_config) =
  let
    val deadline = Time.+ (Time.now (), #graceful_timeout config)
    val WorkerConfig {writer, ...} = configured_worker service
    val _ = with_learning_gate service (fn () =>
      let val {accepting, automatic, ...} = learning_control_of service
      in accepting := false; automatic := false; signal_learning service end)
    val _ = Task07Probe.fault 1
    val flushed = learning_flush_runtime service {deadline = deadline}
    (* MLHeapLifecycle always invokes after_save for a participant whose
       before_save began.  Centralizing recovery there restarts once, after
       process registries and admission have fresh runtime state. *)
    fun failed message = raise ERR "heap_before_save" message
  in
    case flushed of
        LearningFlushFailed failure => failed (flush_failure_text failure)
      | LearningFlushed _ =>
          let
            val _ = with_learning_gate service (fn () =>
              let val {stop, ...} = learning_control_of service
              in stop := true; signal_learning service end)
            val command_stopped = wait_learning_stopped service deadline
            val quiesced = if command_stopped then
                worker_quiesce_runtime service {deadline = deadline}
              else WorkerQuiescenceFailed FlushTimedOut
          in
            case quiesced of
                WorkerQuiesced =>
                  (Task07Probe.fault 2;
                   Thread_Attributes.uninterruptible (fn _ => fn () =>
                    (with_learning_gate service (fn () =>
                       let val {started, ...} =
                             learning_control_of service
                       in started := false end);
                     unregister_running service;
                     hhLearnStore.close_writer writer;
                     set_runtime service NONE)) ())
              | WorkerQuiescenceFailed _ =>
                  failed "worker did not stop before the heap deadline"
          end
  end

fun canonical_start_config selection
    ({options, view, constants, limits,
      graceful_timeout} : learning_start_options) =
  let
    val {automatic, state_dir, base_dir, commit_interval,
         compaction_journal_bytes, compaction_snapshot_factor,
         derived_cache} = options
    fun absolute path = OS.Path.mkCanonical
      (if OS.Path.isAbsolute path then path
       else OS.Path.concat (OS.FileSys.getDir (), path))
    fun existing_absolute path =
      let val normalized = absolute path
      in OS.FileSys.fullPath normalized handle OS.SysErr _ => normalized end
    val state_root = absolute state_dir
    val _ = hhPosixFS.ensure_directory state_root
    val canonical_options : hhConfig.learning_options =
      {automatic = automatic, state_dir = OS.FileSys.fullPath state_root,
       base_dir = existing_absolute base_dir,
       commit_interval = commit_interval,
       compaction_journal_bytes = compaction_journal_bytes,
       compaction_snapshot_factor = compaction_snapshot_factor,
       derived_cache = derived_cache}
  in
    {options = canonical_options, view = view, constants = constants,
     limits = limits, graceful_timeout = graceful_timeout,
     selection = selection}
  end

fun start_learning_with_selection service selection initial_source
    supplied_config =
  with_service_registry (fn () => let
    val _ = case lifecycle_of service of
        NONE => ()
      | SOME _ => raise ERR "start_learning"
          "learning service is already lifecycle-managed"
    val config = canonical_start_config selection supplied_config
    val _ = start_learning_runtime service initial_source config
    val registered = Exn.capture (fn () =>
      (set_lifecycle service (SOME config); register_managed service)) ()
  in
    case registered of
        Exn.Res () => ()
      | Exn.Exn error =>
          let
            val deadline = Time.+ (Time.now (), #graceful_timeout config)
            val _ = ignore
              (learning_shutdown_runtime service {deadline = deadline})
              handle _ => ()
            val _ = set_lifecycle service NONE
          in raise error end
  end)

fun start_learning service supplied_config =
  start_learning_with_selection service NONE NONE supplied_config

fun start_learning_captured service
    {options, view, constants, limits, graceful_timeout,
     source, theories, allowed} =
  start_learning_with_selection service
    (SOME {theories = theories, allowed = allowed}) (SOME source)
    {options = options, view = view, constants = constants,
     limits = limits, graceful_timeout = graceful_timeout}

fun public_learning_service () =
  let
    val service = public_service ()
    val _ = with_service_registry (fn () =>
      with_service_registry_mutation (fn () =>
        let
          val running = case #phase (worker_diagnostics_runtime service) of
              WorkerNotStarted => false
            | WorkerStopped => false
            | _ => true
        in if running then () else
          start_learning service
            {options = hhConfig.learning_snapshot (), view = "public",
             constants = hhLearn.default_constants,
             limits = default_worker_limits,
             graceful_timeout = Time.fromSeconds 30}
        end))
  in service end

type heap_diagnostics =
  {supported : bool, registered : bool, attached : bool,
   runtime_generation : IntInf.int, active_threads : int}

fun service_attached (Service {runtime, ...}) = isSome (!runtime)

val heap_lifecycle_supported = Unsynchronized.ref false

fun heap_diagnostics_runtime service : heap_diagnostics =
  let
    val attached = service_attached service
    val active_threads = if not attached then 0 else
      let
        val {owned_threads_gate, owned_threads, ...} = runtime_of service
      in with_mutex owned_threads_gate (fn () =>
        let val active = List.filter Thread.isActive (!owned_threads)
            val _ = owned_threads := active
        in length active end)
      end
  in
    {supported = !heap_lifecycle_supported,
     registered = isSome (lifecycle_of service), attached = attached,
     runtime_generation = runtime_generation service,
     active_threads = active_threads}
  end

fun heap_diagnostics service = with_service_registry (fn () =>
  heap_diagnostics_runtime service)

fun managed_service identity = with_service_registry (fn () =>
  with_managed_services (fn () =>
    case List.filter (fn service => service_identity service = identity)
        (!managed_services) of
        [] => NONE
      | [service] => SOME service
      | _ => raise ERR "managed_service" "managed identity is ambiguous"))

fun clear_learning_view () =
  Context.gen_update (fn context =>
    let val cleared = Context.Data.put token_slot NONE context
    in (cleared, ()) end)

fun restart_heap_service service =
  case lifecycle_of service of
      NONE => ()
    | SOME config =>
        if service_attached service then
          (* Quiescence failed before this service detached.  Its queued
             captures and foreground source remain authoritative in the
             original process; rescanning here would strand that work. *)
          resume_heap_runtime service config
        else
          (attach_fresh_runtime service;
           hook_service := SOME service;
           start_learning_runtime service NONE config)

fun restore_process_resources () =
  Thread_Attributes.uninterruptible (fn _ => fn () =>
    case !service_registry_gate of
        SOME admission =>
          let
            (* Before-save only restores interrupts while draining admission
               and later while prepare runs.  A SOME slot therefore proves
               that no service was detached and no process gate was cleared.
               Existing active calls still own a counted admission and leave
               normally, so preserve the current hook and reopen in place. *)
            val _ = detached_services := []
            val _ = suspended_running_services := []
            val _ = saved_hook_service := NONE
            val _ = open_service_registry admission
          in () end
      | NONE =>
    let
      val failures = Unsynchronized.ref ([] : exn list)
      fun record result = case result of
          Exn.Res _ => ()
        | Exn.Exn error => failures := error :: !failures
      fun attempt action = record (Exn.capture action ())
      val registry_admission = make_service_admission false
      val _ = allocation_gate := SOME (Mutex.mutex ())
      val _ = service_registry_gate := SOME registry_admission
      val _ = running_services := []
      val _ = running_services_gate := SOME (Mutex.mutex ())
      val _ = managed_services_gate := SOME (Mutex.mutex ())
      val _ = hook_service := NONE
      val detached = !detached_services
      val suspended_running = !suspended_running_services
      val saved_hook = !saved_hook_service
      val hook_instance = Option.map service_instance saved_hook
      fun same_service left right =
        service_instance left = service_instance right
      fun is_managed service = List.exists (same_service service)
        (!managed_services)
      fun is_hook service = hook_instance = SOME (service_instance service)
      fun restart service = attempt (fn () => restart_heap_service service)
      fun restart_inactive service = attempt (fn () =>
        (if service_attached service then ()
         else attach_fresh_runtime service;
         ignore (rescan_runtime service)))
      val managed_non_hook = List.filter (not o is_hook) (!managed_services)
      val managed_hook = List.filter is_hook (!managed_services)
      val inactive = List.filter (not o is_managed) detached
      val inactive_non_hook = List.filter (not o is_hook) inactive
      val inactive_hook = List.filter is_hook inactive
      val _ = record (Exn.capture hhLearnStore.resume_writer_registry ())
      val _ = List.app restart managed_non_hook
      val _ = List.app restart_inactive inactive_non_hook
      val _ = List.app restart managed_hook
      val _ = List.app restart_inactive inactive_hook
      val _ = List.app (fn service =>
        record (Exn.capture register_running service)) suspended_running
      val _ = ignore (live_services_locked ())
      val _ = hook_service := saved_hook
      (* Transition-time hooks only advance the pure missed-event serial.
         Leave it for the next admitted foreground operation to absorb: an
         event can race even the fresh rescan performed above. *)
      val _ = detached_services := []
      val _ = suspended_running_services := []
      val _ = saved_hook_service := NONE
      (* Publish the complete fresh registry and hook state atomically before
         exposing any restart failure or pending caller interrupt. *)
      val _ = open_service_registry registry_admission
    in
      case rev (!failures) of
          [] => ()
        | error :: _ => raise error
    end) ()

fun before_heap_save () =
  Thread_Attributes.uninterruptible (fn restore_attributes => fn () =>
  let
    (* Announce the transition before waiting for the registry.  A hook that
       already acquired the registry completes before this lock succeeds;
       later nonblocking hooks record only the pure missed-event serial. *)
    val _ = (hook_transition := true;
             saved_hook_service := !hook_service)
    (* Keep the locally supplied restore function at one SML instantiation:
       every restored action returns unit, and this cell carries its value. *)
    val admission_result = Unsynchronized.ref
      (NONE : service_admission option)
    val _ = restore_attributes (fn () =>
      admission_result := SOME
        (close_service_registry "heap_before_save")) ()
    val registry_admission = valOf (!admission_result)
    (* Admission is now closed and drained, so retain the final hook chosen
       by any call that was already active at the transition announcement. *)
    val original_hook = !hook_service
    val _ = saved_hook_service := original_hook
    val services =
      let
        val running = live_services_locked ()
        fun same left right =
          service_instance left = service_instance right
      in
        case !public_service_slot of
            SOME service =>
              if List.exists (same service) running then running
              else service :: running
          | NONE => running
      end
    val _ = absorb_registry_miss registry_admission
    val _ = detached_services := []
    val _ = suspended_running_services := []
    val _ = hook_service := NONE
    val allocation_fence = Unsynchronized.ref (NONE : Mutex.mutex option)
    val running_fence = Unsynchronized.ref (NONE : Mutex.mutex option)
    fun managed service = List.exists (fn candidate =>
      service_instance candidate = service_instance service)
      (!managed_services)
    fun remember service =
      detached_services := service :: !detached_services
    fun detach_unmanaged service =
      if managed service orelse not (service_attached service) then ()
      else
        let
          val worker_running = with_worker_gate service (fn () =>
            isSome (!(#thread (control_of service))))
          val controls_running = with_learning_gate service (fn () =>
            !(#started (learning_control_of service)))
          val threads_running = owned_threads_active service
          val writer = with_worker_gate service (fn () =>
            case !(#config (control_of service)) of
                SOME (WorkerConfig {writer, ...}) => SOME writer
              | NONE => NONE)
        in
          if worker_running orelse controls_running orelse threads_running then
            raise ERR "heap_before_save"
              "low-level learning controls are not lifecycle-managed"
          else
            Thread_Attributes.uninterruptible (fn _ => fn () =>
              (Option.app hhLearnStore.close_writer writer;
               set_runtime service NONE;
               remember service)) ()
        end
    fun quiesce_managed service = case lifecycle_of service of
        NONE => raise ERR "heap_before_save"
          "managed service has no durable start configuration"
      | SOME config =>
          (quiesce_heap_runtime service config; remember service)
    fun fence_process_registries () =
      let
        val allocation = lock_current_gate "heap_before_save"
          allocation_gate
        val running = lock_current_gate "heap_before_save"
          running_services_gate
          handle error => (Mutex.unlock allocation; raise error)
        val _ = allocation_fence := SOME allocation
        val _ = running_fence := SOME running
        val active = !running_services
      in
        if null active then ()
        else
          (suspended_running_services := active;
           raise ERR "heap_before_save"
             "running service registry was not empty after quiescence")
      end
    fun prepare_services () =
      (List.app quiesce_managed (!managed_services);
       List.app detach_unmanaged services;
       (* Keep an unmanaged public wrapper reachable through the lifecycle
          boundary even when it was not present in the weak running list. *)
       case !public_service_slot of
           SOME service => if service_attached service then ()
             else if List.exists (fn candidate =>
               service_instance candidate = service_instance service)
               (!detached_services) then ()
             else remember service
         | NONE => ())
    val prepared = Exn.capture (restore_attributes prepare_services) ()
    (* Even an earlier quiescence failure must fence callers that already
       entered allocation/running registration before these slots are
       replaced for after_save recovery. *)
    val fenced = Exn.capture fence_process_registries ()
    val result = case (prepared, fenced) of
        (Exn.Res (), Exn.Res ()) => Exn.capture
          (restore_attributes (fn () =>
            (clear_learning_view ();
             hhLearnStore.suspend_writer_registry ()))) ()
      | (Exn.Exn error, _) => Exn.Exn error
      | (_, Exn.Exn error) => Exn.Exn error
    (* These roots must contain no process synchronization object while the
       raw heap exporter traverses the graph.  Managed and detached lists
       hold only durable wrappers whose runtime slots are NONE on success;
       the saved hook is another reference to one of those wrappers;
       the all-service registry contains weak cells only, and the suspended
       running list is necessarily empty before the raw action can run. *)
    val _ = hook_service := NONE
    val _ = running_services := []
    val _ = allocation_gate := NONE
    val _ = service_registry_gate := NONE
    val _ = running_services_gate := NONE
    val _ = managed_services_gate := NONE
    val _ = Option.app Mutex.unlock (!running_fence)
    val _ = Option.app Mutex.unlock (!allocation_fence)
  in Exn.release result end) ()

fun after_heap_save () = restore_process_resources ()
fun after_heap_load () = restore_process_resources ()

val heap_lifecycle_registration =
  (heap_lifecycle_supported := true;
   SOME (Portable.register_heap_lifecycle
     {name = "holyhammer-learning-session",
      before_save = before_heap_save,
      after_save = after_heap_save,
      after_load = after_heap_load}))
  handle Portable.HeapLifecycleUnsupported _ =>
    (heap_lifecycle_supported := false; NONE)

val _ = OS.Process.atExit (fn () =>
  let
    val services = with_running_services (fn () => !running_services)
    fun stop service =
      let
        val {graceful_timeout, ...} = learning_control_of service
        val timeout = with_learning_gate service
          (fn () => !graceful_timeout)
        val deadline = Time.+ (Time.now (), timeout)
      in ignore (learning_shutdown service {deadline = deadline}) end
      handle _ => ()
  in List.app stop services end)

fun learning_diagnostics_runtime service : learning_diagnostics =
  let
    val snapshot = with_learning_gate service (fn () =>
      let
        val control as
          {automatic, accepting, queue, current, active, pending_command,
           completed_jobs, failed_jobs, cancelled_jobs, epoch, reset_fence,
           pending_reset, maintenance_pending, maintenance_retry,
           maintenance_phase, counts, ...} = learning_control_of service
        val statuses = map hh_learning_status (learning_jobs_locked service)
        val worker = worker_diagnostics_runtime service
      in
        (!automatic, !accepting, statuses, worker, !completed_jobs,
         !failed_jobs,
         !cancelled_jobs, !epoch,
         !reset_fence orelse isSome (!pending_reset),
         isSome (!maintenance_pending) orelse !maintenance_retry orelse
           (case !maintenance_phase of MaintenanceIdle => false | _ => true)
           orelse isSome (!(#maintenance_thread control)),
         current_persistence_error control, !counts)
      end)
    val (automatic, accepting, statuses, worker, completed, failed,
         cancelled, epoch,
         reset_pending, maintenance_pending, last_error, values) = snapshot
    fun count predicate = length (List.filter predicate statuses)
  in
    {automatic = automatic, accepting = accepting,
     active_facts = #active_facts values,
     base_facts = #base_facts values,
     delta_facts = #delta_facts values,
     documents = #documents values,
     observations = #observations values,
     queued_jobs = count (fn Queued => true | _ => false),
     running_jobs = count (fn Running => true | _ => false),
     completed_jobs = completed, failed_jobs = failed,
     cancelled_jobs = cancelled,
     model_generation = #model_generation values,
     committed_generation = #committed_generation worker,
     reset_epoch = epoch, reset_pending = reset_pending,
     maintenance_pending = maintenance_pending,
     missing_bases = #missing_bases values,
     stale_bases = #stale_bases values,
     incompatible_bases = #incompatible_bases values,
     incompatible_schemas = #incompatible_schemas values,
     last_persistence_error = last_error,
     cache_hits = #cache_hits values,
     cache_rebuilds = #cache_rebuilds values}
  end

fun learning_diagnostics service = with_service_registry (fn () =>
  learning_diagnostics_runtime service)

fun with_publication_gate service action =
  with_service_registry (fn () =>
    let val {publication_gate, ...} = runtime_of service
    in with_mutex publication_gate action end)

fun configure_learning_maintenance service
    {journal_bytes, snapshot_factor} =
  with_service_registry (fn () => let
    val thresholds = hhLearnStore.maintenance_thresholds
      {max_journal_bytes = journal_bytes, size_factor = snapshot_factor}
  in
    with_learning_gate service (fn () =>
      let val {maintenance_thresholds, ...} = learning_control_of service
      in maintenance_thresholds := SOME thresholds end)
  end)

fun inject_learning_submit_action service action =
  with_service_registry (fn () =>
    with_learning_gate service (fn () =>
      let val {submit_action, ...} = learning_control_of service
      in submit_action := SOME action end))

(* The join observation runs with the learning gate held; it must not block. *)
fun inject_reset_retry_join_action service action =
  with_service_registry (fn () =>
    with_learning_gate service (fn () =>
      #reset_retry_join_action (learning_control_of service) := SOME action))

fun inject_reset_retry_launch_action service action =
  with_service_registry (fn () =>
    with_learning_gate service (fn () =>
      #reset_retry_launch_action (learning_control_of service) := SOME action))

fun inject_reset_settlement_action service action =
  with_service_registry (fn () =>
    with_learning_gate service (fn () =>
      #reset_settlement_action (learning_control_of service) := SOME action))

fun inject_reset_outcome_action service action =
  with_service_registry (fn () =>
    with_learning_gate service (fn () =>
      #reset_outcome_action (learning_control_of service) := SOME action))

fun inject_maintenance_receipt_action service action =
  with_service_registry (fn () =>
    with_learning_gate service (fn () =>
      #maintenance_receipt_action (learning_control_of service) :=
        SOME action))

fun inject_reload_receipt_action service action =
  with_service_registry (fn () =>
    with_learning_gate service (fn () =>
      #reload_receipt_action (learning_control_of service) := SOME action))

fun inject_maintenance_action service action =
  with_service_registry (fn () =>
    with_learning_gate service (fn () =>
      let val {maintenance_action, ...} = learning_control_of service
      in maintenance_action := SOME action end))

fun inject_materialize_action service action =
  with_service_registry (fn () =>
    with_worker_gate service (fn () =>
      let val {materialize_action, ...} = control_of service
      in materialize_action := SOME action end))

fun inject_worker_checkpoint service action =
  with_service_registry (fn () =>
    with_worker_gate service (fn () =>
      let val {checkpoint_action, ...} = control_of service
      in checkpoint_action := SOME action end))

end
