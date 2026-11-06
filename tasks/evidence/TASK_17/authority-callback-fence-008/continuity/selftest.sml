val _ = load "hhFenceBridge"
open HolKernel boolLib testutils
fun check name b = (tprint name; if b then OK () else die name)
val boot = valOf (TheoryReader.bootstrap_seal ["bool", "coreboolSupport"])
val _ = hhGlobalObserver.start boot
val mode = valOf (OS.Process.getEnv "HH_FENCE_MODE")
fun valid () = case !hhFenceBridge.captured of
    NONE => false | SOME f => hhGlobalObserver.namespace_fence_current f
val _ = if mode="commit" then let
  val _ = hhGlobalObserver.run "val _ = hhFenceBridge.take ();"
  val _ = check "in-command fence is pending then committed"
    (!hhFenceBridge.during = SOME false andalso
     !hhFenceBridge.can_extend = SOME true andalso valid ())
  val _ = hhGlobalObserver.run "val _ = hhFenceBridge.check_old ();"
  val _ = check "later clean command can extend committed fence"
    (!hhFenceBridge.can_extend = SOME true andalso
     !hhFenceBridge.during = SOME false andalso valid ())
  val _ = hhGlobalObserver.run "val _ = 1 + 1;"
  val _ = check "committed fence survives read-only command" (valid ())
  val _ = hhGlobalObserver.run "val fence_new = 42;"
  val _ = check "later namespace write invalidates fence" (not (valid ()))
  in () end
else if mode="aba" then let
  val _ = hhGlobalObserver.run "val fence_a = TRUTH;"
  val _ = hhGlobalObserver.run "val fence_b = FALSITY;"
  val _ = hhGlobalObserver.run "val _ = hhFenceBridge.take_aba ();"
  val _ = check "A to B to identical A invalidates command fence"
    (!hhFenceBridge.during = SOME false andalso
     !hhFenceBridge.can_extend = SOME true andalso
     !hhFenceBridge.after_aba_extend = SOME false andalso !hhFenceBridge.same_value
     andalso not (valid ()))
  in () end
else if mode="failure" then let
  val failed = ((hhGlobalObserver.run
    "val _ = (hhFenceBridge.take (); raise Fail \"expected\");"; false)
    handle Fail _ => true)
  val _ = check "failed command never commits its fence"
    (failed andalso Option.isSome (!hhFenceBridge.captured) andalso
     !hhFenceBridge.during = SOME false andalso not (valid ()) andalso
     not (hhGlobalObserver.namespace_fence_extendable
       (valOf (!hhFenceBridge.captured))))
  in () end
else if mode="handoff" then let
  val _ = hhGlobalObserver.run "val _ = hhFenceBridge.queue ();"
  val _ = check "handoff sees committed in-command fence"
    (!hhFenceBridge.during = SOME false andalso
     !hhFenceBridge.delivered = SOME true andalso valid ())
  in () end
else if mode="outside" then let
  val fence = valOf (hhGlobalObserver.capture_namespace_fence ())
  val _ = check "outside-command fence starts valid"
    (hhGlobalObserver.namespace_fence_current fence)
  val _ = hhGlobalObserver.run "val _ = 1 + 1;"
  val _ = check "outside fence survives read-only command"
    (hhGlobalObserver.namespace_fence_current fence)
  val _ = hhGlobalObserver.run "val fence_change = 42;"
  val _ = check "outside fence rejects later namespace write"
    (not (hhGlobalObserver.namespace_fence_current fence))
  in () end
else die "unknown fixture mode"
