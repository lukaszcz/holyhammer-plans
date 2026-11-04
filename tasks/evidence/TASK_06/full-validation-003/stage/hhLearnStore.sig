signature hhLearnStore =
sig
  type header
  type operation
  type transaction
  datatype replay_status = Clean
    | IncompleteTail of {valid_bytes : int, tail_bytes : int}
    | Corrupt of {offset : int, reason : string}
    | UnsupportedSchema of int
    | MalformedHeader of string
  type replay =
    {header : header option, evidence : hhLearnData.evidence_set list,
     current_epoch : IntInf.int, sequence : IntInf.int,
     committed_digest : string, committed_bytes : int,
     status : replay_status}
  type sequence_replay = {latest : replay, prefix : replay}
  type file_ops = {read_bytes : string -> string}
  type writer
  type writer_ops =
    {try_lock : Posix.IO.file_desc -> bool,
     unlock : Posix.IO.file_desc -> unit,
     write_vec : Posix.IO.file_desc * Word8VectorSlice.slice -> int,
     sync : Posix.IO.file_desc -> unit,
     truncate : Posix.IO.file_desc * Position.int -> unit,
     rename : {old : string, new : string} -> unit,
     sync_directory : string -> unit}
  datatype persistence_error = Cancelled
    | LockUnavailable
    | EpochChanged of {expected : IntInf.int, actual : IntInf.int}
    | StoreIdentityChanged of {expected : string, actual : string}
    | MigrationRequired of int
    | SourceAdvanced of {expected : IntInf.int, actual : IntInf.int}
    | JournalRejected of replay_status
    | PersistenceIO of string
  datatype pending = PendingRequest of
    {epoch : IntInf.int, operations : operation list}
  datatype commit_outcome = Durable of
    {epoch : IntInf.int, sequence : IntInf.int, digest : string,
     committed_bytes : int, wrote_frame : bool}
    | NotDurable of {pending : pending, error : persistence_error}
  datatype maintenance_kind = Compaction | Migration
  type maintenance_thresholds
  type maintenance_pending
  val maintenance_pending_equal : maintenance_pending *
    maintenance_pending -> bool
  datatype preparation_outcome = MaintenanceNotRequired
    | MaintenancePrepared of maintenance_pending
    | MaintenancePreparationFailed of persistence_error
  datatype maintenance_outcome = MaintenanceDurable of
    {kind : maintenance_kind, epoch : IntInf.int, sequence : IntInf.int,
     digest : string, committed_bytes : int}
    | MaintenanceNotDurable of
        {pending : maintenance_pending, error : persistence_error}
    | MaintenanceUnavailable of persistence_error
  (* Version 1 is the Task11/12 replay-and-migrate input.  Version 2 is the
     only writable version.  Its optional private snapshot is a singleton S
     operation in the first transaction at [snapshot_generation]. *)
  val schema_version : int
  val readable_schema_versions : int list
  val initial_digest : string
  val header : {store_id : string, reset_epoch : IntInf.int,
    snapshot_generation : IntInf.int} -> header
  val header_store_id : header -> string
  val header_schema_version : header -> int
  val header_reset_epoch : header -> IntInf.int
  val header_snapshot_generation : header -> IntInf.int
  val encode_header_with_checkpoint : (unit -> unit) -> header -> string
  val encode_header : header -> string
  val upsert_fact_variant_with_checkpoint : (unit -> unit) ->
    {compatibility : hhLearnData.compatibility,
     fact : hhLearnData.fact_record,
     document : hhLearnData.document_record,
     source_proof : hhLearnData.source_proof option} -> operation
  val upsert_fact_variant :
    {compatibility : hhLearnData.compatibility,
     fact : hhLearnData.fact_record,
     document : hhLearnData.document_record,
     source_proof : hhLearnData.source_proof option} -> operation
  val insert_observation_with_checkpoint : (unit -> unit) ->
    {compatibility : hhLearnData.compatibility,
     document : hhLearnData.document_record,
     observation : hhLearnData.proof_observation} -> operation
  val insert_observation :
    {compatibility : hhLearnData.compatibility,
     document : hhLearnData.document_record,
     observation : hhLearnData.proof_observation} -> operation
  val merge_provenance_with_checkpoint : (unit -> unit) ->
    {compatibility : hhLearnData.compatibility,
     document : hhLearnData.document_record,
     observation : hhLearnData.proof_observation} -> operation
  val merge_provenance :
    {compatibility : hhLearnData.compatibility,
     document : hhLearnData.document_record,
     observation : hhLearnData.proof_observation} -> operation
  val reset : operation
  val encode_transaction_with_checkpoint : (unit -> unit) ->
    {epoch : IntInf.int, sequence : IntInf.int,
     previous_digest : string, operations : operation list} -> transaction
  val encode_transaction :
    {epoch : IntInf.int, sequence : IntInf.int,
     previous_digest : string, operations : operation list} -> transaction
  val transaction_digest : transaction -> string
  val transaction_bytes : transaction -> string
  val replay_bytes_with_checkpoint :
    (unit -> unit) -> string -> replay
  val replay_bytes : string -> replay
  val replay_file_with_checkpoint :
    (unit -> unit) -> string -> replay
  val replay_file_with : file_ops -> string -> replay
  val replay_file : string -> replay
  (* Capture one file/byte image and validate its entire journal before
     returning the requested committed frame and the latest prefix.
     Missing or compacted-away sequences and corrupt later frames reject;
     an incomplete append after a verified commit remains readable. *)
  val replay_bytes_at_sequence_with_checkpoint : (unit -> unit) ->
    IntInf.int -> string -> sequence_replay
  val replay_bytes_at_sequence : IntInf.int -> string -> sequence_replay
  val replay_file_at_sequence_with_checkpoint : (unit -> unit) ->
    IntInf.int -> string -> sequence_replay
  val replay_file_at_sequence : IntInf.int -> string -> sequence_replay
  val default_writer_ops : writer_ops
  val open_writer_with : writer_ops ->
    {state_dir : string, store_id : string, reset_epoch : IntInf.int,
     snapshot_generation : IntInf.int} -> writer
  (* Test seam: the observer runs only after a nonblocking nonregular journal
     read has actually returned EAGAIN/EWOULDBLOCK, before its cancellable
     retry boundary. Production writers use a no-op observer. *)
  val open_writer_with_read_retry_observer : (unit -> unit) -> writer_ops ->
    {state_dir : string, store_id : string, reset_epoch : IntInf.int,
     snapshot_generation : IntInf.int} -> writer
  val open_writer :
    {state_dir : string, store_id : string, reset_epoch : IntInf.int,
     snapshot_generation : IntInf.int} -> writer
  (* Release this caller's process-local ownership.  The caller must first
     join every operation using this handle; close is not a concurrent
     cancellation primitive.  Other handles for the same canonical root
     remain usable until their own release.  Callers must close explicitly;
     an abandoned handle remains a conservative export blocker until its
     weak resource is collected, but its idle resource retains no open fd. *)
  val close_writer : writer -> unit
  (* Heap lifecycle boundary. Suspension succeeds only after every writer
     handle has released its process-local resource ownership. *)
  val suspend_writer_registry : unit -> unit
  val resume_writer_registry : unit -> unit
  val writer_registry_empty : unit -> bool
  val writer_root : writer -> string
  (* Canonical persistence ownership, including an identity adopted from an
     existing journal before this accessor is called. *)
  val writer_identity : writer -> {root : string, store_id : string}
  val default_maintenance_thresholds : maintenance_thresholds
  val maintenance_thresholds :
    {max_journal_bytes : IntInf.int, size_factor : IntInf.int} ->
    maintenance_thresholds
  val should_compact : maintenance_thresholds ->
    {journal_bytes : IntInf.int, snapshot_bytes : IntInf.int} -> bool
  val commit : writer ->
    {epoch : IntInf.int, operations : operation list,
     cancelled : unit -> bool, attempts : int,
     backoff : Time.time} -> commit_outcome
  val retry : writer ->
    {pending : pending, cancelled : unit -> bool, attempts : int,
     backoff : Time.time} -> commit_outcome
  val prepare_compaction_with_checkpoint : (unit -> unit) -> writer ->
    maintenance_thresholds -> preparation_outcome
  val prepare_compaction : writer -> maintenance_thresholds ->
    preparation_outcome
  val prepare_migration_with_checkpoint : (unit -> unit) -> writer ->
    preparation_outcome
  val prepare_migration : writer -> preparation_outcome
  val publish_maintenance : writer ->
    {pending : maintenance_pending, cancelled : unit -> bool,
     attempts : int, backoff : Time.time} -> maintenance_outcome
  val retry_maintenance : writer ->
    {pending : maintenance_pending, cancelled : unit -> bool,
     attempts : int, backoff : Time.time} -> maintenance_outcome
  val compact : writer ->
    {thresholds : maintenance_thresholds, cancelled : unit -> bool,
     attempts : int, backoff : Time.time} -> maintenance_outcome option
  val migrate : writer ->
    {cancelled : unit -> bool, attempts : int, backoff : Time.time} ->
    maintenance_outcome option
end
