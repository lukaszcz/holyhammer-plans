(* A separate structure makes the callback reachable to an actual observed
   command, without publishing the fixture's local values in the namespace. *)
structure hhPersistenceTestBridge = struct
  val recorder : hhAuthority.recorder option ref = ref NONE
  val context : hhLearnDelta.context option ref = ref NONE
  val witness : hhAuthority.witness option ref = ref NONE
  val compatibility = ref ""
  val name = ref ""
  val theorem : Thm.thm option ref = ref NONE
  val accepted = ref false
  val completed = ref false
  val invoked = ref false
  fun capture () =
    let
      val c = hhLearnDelta.persistence_context {environment=Context.snapshot (),
        compatibility= !compatibility, schema="restart-v1",
        facts=[(!name,valOf (!theorem))]}
    in
      context := SOME c;
      witness := hhLearnDelta.capture_authority (valOf (!recorder)) c;
      completed := true
    end
  fun request () = accepted := hhAuthority.after_command capture
  fun request_failure () = accepted := hhAuthority.after_command
    (fn () => invoked := true)
  fun request_callback_failure () = accepted := hhAuthority.after_command
    (fn () => (capture (); raise Fail "after publishing witness"))
end
