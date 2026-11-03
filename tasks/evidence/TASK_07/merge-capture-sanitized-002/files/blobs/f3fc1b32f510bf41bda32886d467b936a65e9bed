signature hhPhase4Preflight =
sig
  (* All paths are absolute. Preparation creates outcome-independent inputs;
     validation opens no evaluation store and executes no query. *)
  val prepare : {root : string, inventory : string, base : string} -> unit
  val prepare_with_resources :
    {root : string, inventory : string, base : string,
     artifact_workers : int, setup_workers : int} -> unit
  val validate : string -> unit
  val dry_run : string -> unit
  val describe_suite : hhEvalChronology.manifest ->
    hhEvalChronology.suite -> JSON.value
  val restart_checkpoints : hhEvalChronology.suite -> int ->
    {episode : string, ordinal : int, source_units : int} list
  val restart_boundary : hhEvalChronology.suite -> int ->
    {episode : string, ordinal : int} -> bool
  (* Each run name has independent episode/condition stores and caches.
     A positive interval exits with status 28 at fixed absolute positions
     in the complete ordered source stream, including after a resume. *)
  val run : {root : string, name : string, profiles : string list,
             restart_interval : int} -> unit
  val main : string list -> unit
end
