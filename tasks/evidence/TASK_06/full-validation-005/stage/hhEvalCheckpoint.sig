signature hhEvalCheckpoint =
sig
  datatype boundary =
      AfterFirstOutcome
    | AfterSecondOutcome
    | AfterStoreCommit
    | AfterCheckpointSync
    | AfterJournalSync
    | AfterCompletionPublish

  type counts =
    {candidates : int, documents : int, observations : int,
     source_proofs : int, witnesses : int}

  type core =
    {episode : string, ordinal : int, goal : string, measured : bool,
     previous : string option, reset_epoch : IntInf.int,
     model_generation : IntInf.int, committed_generation : IntInf.int,
     committed_digest : string, manifest_digest : string,
     stream_digest : string, measured_digest : string,
     source_order_digest : string, canonical_digest : string,
     model_digest : string, ranking_digest : string,
     storage_id : string, counts : counts,
     identities : (string * string) list,
     journal_prefix_bytes : int, journal_prefix_digest : string}

  type prepared
  type checkpoint
  val prepare : core -> prepared
  val digest_text : string -> string
  val prepared_digest : prepared -> string
  val seal : prepared -> string list -> checkpoint
  val checkpoint_core : checkpoint -> core
  val checkpoint_digest : checkpoint -> string
  val checkpoint_lines : checkpoint -> string list
  val checkpoint_bundle_digest : checkpoint -> string
  val predecessor : {root : string, checkpoint : checkpoint} ->
    checkpoint option
  val encode : checkpoint -> string
  val decode : string -> checkpoint

  datatype recovery =
      Empty
    | Complete of checkpoint
    | Pending of {completed : checkpoint option, pending : checkpoint}

  val publish_prepared :
    {root : string, checkpoint : checkpoint} -> unit
  val publish_journal :
    {root : string, path : string, checkpoint : checkpoint} -> unit
  val publish_complete :
    {root : string, journal : string, checkpoint : checkpoint} -> unit
  val recover : {root : string, journal : string} -> recovery

  val summary : checkpoint -> string
end
