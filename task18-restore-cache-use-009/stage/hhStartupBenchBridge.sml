(* Task-owned bridge executes the public initializer at an observed boundary. *)
structure hhStartupBenchBridge = struct
  structure D = hhLearnDelta
  val path = ref ""
  val methods : string list ref = ref []
  val result : holyHammer.learning_load_result option ref = ref NONE
  val recorder : hhAuthority.recorder option ref = ref NONE
  val context : D.context option ref = ref NONE
  val authority : hhAuthority.witness option ref = ref NONE
  val state : D.state option ref = ref NONE
  val context_time = ref Time.zeroTime
  val authority_time = ref Time.zeroTime
  val load_time = ref Time.zeroTime
  val build_time = ref Time.zeroTime
  val action : (unit -> unit) ref = ref (fn () => raise Fail "missing action")
  val accepted = ref false
  fun request () = accepted := holyHammer.hh_learning_after_command (fn () => (!action) ())
end
