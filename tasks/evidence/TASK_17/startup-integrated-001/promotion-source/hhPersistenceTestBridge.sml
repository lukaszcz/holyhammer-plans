(* A separate structure makes the callback reachable to an actual observed
   command, without publishing the fixture's local values in the namespace. *)
structure hhPersistenceTestBridge = struct
  val recorder : hhAuthority.recorder option ref = ref NONE
  val context : hhLearnDelta.context option ref = ref NONE
  val witness : hhAuthority.witness option ref = ref NONE
  val compatibility = ref ""
  val name = ref ""
  val theorem : Thm.thm option ref = ref NONE
  val extra_name = ref ""
  val extra_theorem : Thm.thm option ref = ref NONE
  val third_name = ref ""
  val third_theorem : Thm.thm option ref = ref NONE
  val fourth_name = ref ""
  val fourth_theorem : Thm.thm option ref = ref NONE
  val accepted = ref false
  val completed = ref false
  val invoked = ref false
  val inside_promoted = ref false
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
  fun build_ordinary () = let
    val c = hhLearnDelta.context {environment=Context.snapshot (),
      compatibility= !compatibility, schema="restart-v1",
      facts=[(!name,valOf (!theorem))]}
  in
    context := SOME c;
    inside_promoted := Option.isSome (hhLearnDelta.persistence_context_of c)
  end
  fun build_and_extend () = let
    val c = hhLearnDelta.context {environment=Context.snapshot (),
      compatibility= !compatibility, schema="restart-v1",
      facts=[(!name,valOf (!theorem))]}
    val extended = hhLearnDelta.extend_context c
      [(!extra_name,valOf (!extra_theorem))]
  in
    context := SOME extended;
    inside_promoted := Option.isSome
      (hhLearnDelta.persistence_context_of extended)
  end
  fun extend_committed () = let
    val c = hhLearnDelta.extend_context (valOf (!context))
      [(!third_name,valOf (!third_theorem))]
  in
    context := SOME c;
    inside_promoted := Option.isSome (hhLearnDelta.persistence_context_of c)
  end
  fun extend_promoted () = let
    val c = hhLearnDelta.extend_context (valOf (!context))
      [(!fourth_name,valOf (!fourth_theorem))]
  in
    context := SOME c;
    inside_promoted := Option.isSome
      (hhLearnDelta.capture_authority (valOf (!recorder)) c)
  end
  fun request () = accepted := hhAuthority.after_command capture
  fun request_failure () = accepted := hhAuthority.after_command
    (fn () => invoked := true)
  fun request_callback_failure () = accepted := hhAuthority.after_command
    (fn () => (capture (); raise Fail "after publishing witness"))
end
