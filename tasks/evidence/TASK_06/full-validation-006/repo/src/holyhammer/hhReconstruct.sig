signature hhReconstruct =
sig

  include Abbrev

  (* Settings *)
  val reconstruct_flag : bool ref
  val minimization_timeout : real ref
  val reconstruction_timeout : real ref

  (* Scheduled calls capture their own limits; legacy callers use the refs. *)
  type limits = {preplay : real, minimize : real}
  val hh_reconstruct_with_limits :
    limits -> bool -> string list -> goal -> (string * tactic)
  val hh_reconstruct_named_with_limits :
    limits -> bool -> (string * thm) list -> goal -> (string * tactic)

  (* Reconstruction *)
  val hh_reconstruct_with : bool -> string list -> goal -> (string * tactic)
  val hh_reconstruct : string list -> goal -> (string * tactic)
  val hh_reconstruct_named_with :
    bool -> (string * thm) list -> goal -> (string * tactic)

  (* A checked replay owns the premise list used to produce its theorem.  The
     abstract result is the only value accepted by the Phase 4 learning
     boundary; callers cannot replace its theorem or premises afterwards. *)
  type minimization
  val minimize : string list -> goal -> minimization
  type checked_result
  val checked_reconstruct : minimization -> checked_result
  val checked_result_goal : checked_result -> goal
  val checked_result_premises : checked_result -> (string * thm) list
  val checked_result_theorem : checked_result -> thm
  val checked_result_background_oracles : checked_result -> string list

end
