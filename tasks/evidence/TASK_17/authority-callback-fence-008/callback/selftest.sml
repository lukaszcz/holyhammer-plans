val _ = load "hhCallbackBridge"
open HolKernel boolLib testutils
fun check name b = (tprint name; if b then OK () else die name)
val boot = valOf (TheoryReader.bootstrap_seal ["bool", "coreboolSupport"])
val _ = hhAuthority.observe boot
val _ = hhAuthority.run "new_theory \"CallbackFence\";"
val recorder = valOf (hhAuthority.start boot)
val _ = hhCallbackBridge.recorder := SOME recorder
val _ = hhAuthority.run "val callback_saved = save_thm (\"foo\", TRUTH);"
val mode = valOf (OS.Process.getEnv "HH_CALLBACK_MODE")
fun live () =
  case (!hhCallbackBridge.environment,!hhCallbackBridge.fence,
        !hhCallbackBridge.witness) of
    (SOME c,SOME f,SOME w) =>
      PolyML.pointerEq (c,Context.snapshot ()) andalso
      hhAuthority.namespace_fence_current f andalso
      Option.isSome (hhAuthority.descriptor w)
  | _ => false
val _ = if mode="success" then let
  val _ = hhAuthority.run
    ("val _ = if hhAuthority.after_command hhCallbackBridge.capture " ^
     "then () else raise Fail \"enqueue\";")
  val _ = check "boundary callback captured live context and witness" (live ())
  in () end
else if mode="failure" then let
  val failed = ((hhAuthority.run
    ("val _ = if hhAuthority.after_command hhCallbackBridge.fail " ^
     "then () else raise Fail \"enqueue\";"); false) handle Fail _ => true)
  val _ = check "failed callback revokes captured context and witness"
    (failed andalso Option.isSome (!hhCallbackBridge.witness) andalso
     Option.isSome (!hhCallbackBridge.fence) andalso not (live ()))
  in () end
else if mode="interrupt" then let
  val interrupted = ((hhAuthority.run
    ("val _ = if hhAuthority.after_command hhCallbackBridge.interrupt " ^
     "then () else raise Fail \"enqueue\";"); false) handle Interrupt => true)
  val _ = check "interrupted callback revokes captured context and witness"
    (interrupted andalso Option.isSome (!hhCallbackBridge.witness) andalso
     Option.isSome (!hhCallbackBridge.fence) andalso not (live ()))
  in () end
else die "unknown fixture mode"
