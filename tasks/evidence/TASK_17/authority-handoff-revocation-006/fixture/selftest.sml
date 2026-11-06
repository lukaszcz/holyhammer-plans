val _ = load "hhBoundaryBridge"
open HolKernel boolLib testutils
fun check name b = (tprint name; if b then OK () else die name)
val boot = valOf (TheoryReader.bootstrap_seal ["bool", "coreboolSupport"])
val _ = hhGlobalObserver.start boot
val _ = check "outside-command queue is rejected"
  (not (hhGlobalObserver.after_command hhBoundaryBridge.complete))
val _ = hhGlobalObserver.run "val boundary_saved = TRUTH;"
val _ = check "observed theorem binding can be captured"
  (Option.isSome (hhGlobalObserver.capture "boundary_saved"))
val mode = valOf (OS.Process.getEnv "HH_BOUNDARY_MODE")
val _ = if mode="success" then let
  val _ = hhGlobalObserver.run
    ("val _ = if hhGlobalObserver.after_command hhBoundaryBridge.complete " ^
     "then () else raise Fail \"enqueue\";")
  val _ = check "queued callback runs once at clean boundary"
    (!hhBoundaryBridge.calls = 1 andalso
     Option.isSome (!hhBoundaryBridge.generation))
  val _ = hhGlobalObserver.run "val _ = 1 + 1;"
  val _ = check "next command does not repeat callback"
    (!hhBoundaryBridge.calls = 1)
  in () end
else if mode="failure" then let
  val failed = ((hhGlobalObserver.run
    ("val _ = if hhGlobalObserver.after_command hhBoundaryBridge.complete " ^
     "then raise Fail \"expected\" else (); "); false) handle _ => true)
  val _ = check "failed user command discards queued callback"
    (failed andalso !hhBoundaryBridge.calls = 0 andalso
     not (Option.isSome (hhGlobalObserver.namespace_generation ())))
  in () end
else if mode="exception" then let
  val failed = ((hhGlobalObserver.run
    ("val _ = if hhGlobalObserver.after_command hhBoundaryBridge.fail " ^
     "then () else raise Fail \"enqueue\";"); false) handle Fail _ => true)
  val _ = check "callback exception revokes escaped witness"
    (failed andalso !hhBoundaryBridge.calls = 1 andalso
     not (Option.isSome (hhGlobalObserver.namespace_generation ())) andalso
     (case !hhBoundaryBridge.escaped of
        SOME token => not (hhGlobalObserver.observed_fresh token)
      | NONE => false))
  in () end
else if mode="interrupt" then let
  val interrupted = ((hhGlobalObserver.run
    ("val _ = if hhGlobalObserver.after_command hhBoundaryBridge.interrupt " ^
     "then () else raise Fail \"enqueue\";"); false) handle Interrupt => true)
  val _ = check "callback interrupt revokes escaped witness"
    (interrupted andalso !hhBoundaryBridge.calls = 1 andalso
     not (Option.isSome (hhGlobalObserver.namespace_generation ())) andalso
     (case !hhBoundaryBridge.escaped of
        SOME token => not (hhGlobalObserver.observed_fresh token)
      | NONE => false))
  in () end
else if mode="reenter" then let
  val failed = ((hhGlobalObserver.run
    ("val _ = if hhGlobalObserver.after_command hhBoundaryBridge.reenter " ^
     "then () else raise Fail \"enqueue\";"); false) handle _ => true)
  val _ = check "nested observed command is rejected and dirties observer"
    (failed andalso not (Option.isSome
      (hhGlobalObserver.namespace_generation ())))
  in () end
else die "unknown fixture mode"
