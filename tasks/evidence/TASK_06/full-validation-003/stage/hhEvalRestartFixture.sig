signature hhEvalRestartFixture =
sig
  (* Test-only transport of sealed inputs to an exec'd HOL process.  The
     digest travels separately from the file; decoded theorem bindings and
     all suite/environment/episode seals must match before replay starts. *)
  val write_request :
    {path : string, input : hhEvalChronology.production_input,
     theories : hhEvalChronology.theory list,
     storage : hhEvalChronology.restart_storage list,
     boundary : hhEvalCheckpoint.boundary option, occurrence : int,
     guard : (string * IntInf.int) option} -> string
  val run_request : {path : string, digest : string} -> unit
  (* Full transport/context validation without opening stores or journals. *)
  val validate_request : {path : string, digest : string} -> unit
end
