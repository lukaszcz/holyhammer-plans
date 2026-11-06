structure hhCallbackBridge =
struct
  val recorder : hhAuthority.recorder option ref = ref NONE
  val environment : Context.t option ref = ref NONE
  val fence : hhAuthority.namespace_fence option ref = ref NONE
  val witness : hhAuthority.witness option ref = ref NONE
  fun capture () =
    let
      val context = Context.snapshot ()
      val f = valOf (hhAuthority.capture_namespace_fence ())
      val w = valOf (hhAuthority.capture (valOf (!recorder))
        {compatibility="test-session",schema="test-schema"})
    in environment := SOME context; fence := SOME f; witness := SOME w end
  fun fail () = (capture (); raise Fail "callback failure")
  fun interrupt () = (capture (); raise Interrupt)
end
