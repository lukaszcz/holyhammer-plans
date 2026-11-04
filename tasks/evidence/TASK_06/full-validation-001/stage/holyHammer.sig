signature holyHammer =
sig

  include Abbrev

  val set_timeout : int -> unit
  val holyhammer  : term -> thm
  val hh          : tactic
  val hh_fork     : goal -> Thread.thread
  (* string list is a list of premises of the form "fooTheory.bar" *)
  val hh_pb  : string -> string list -> string list -> goal -> tactic

  (* For developers *)
  (* same as hh_pb but with all atps and premise selection *)
  val main_hh : string -> mlThmData.thmdata -> goal -> tactic
  val main_hh_lemmas : string -> mlThmData.thmdata -> goal -> string list option

  (* Public learning controls use the process's lazily initialized service.
     The service-backed implementation remains asynchronous; callers use
     status/wait when they need a completion barrier. *)
  type learning_job = hhLearnSession.learning_job
  datatype learning_status =
      Queued
    | Running
    | Completed
    | Failed of string
    | Cancelled
  val hh_learn : unit -> learning_job
  val hh_unlearn : unit -> learning_job
  val hh_relearn : unit -> learning_job
  val hh_learning_status : learning_job -> learning_status
  val hh_learning_wait : learning_job -> learning_status
  (* evaluation of holyhammer (with premise selection).
     This function is used inside the tactictoe evaluation framework. *)
  (* val hh_eval : mlThmData.thmdata * mlTacticData.tacdata -> goal -> unit *)

end
