structure hhFenceBridge =
struct
  val captured : hhGlobalObserver.namespace_fence option ref = ref NONE
  val during : bool option ref = ref NONE
  val delivered : bool option ref = ref NONE
  val can_extend : bool option ref = ref NONE
  val after_aba_extend : bool option ref = ref NONE
  val same_value = ref false
  fun take () =
    (captured := hhGlobalObserver.capture_namespace_fence ();
     during := Option.map hhGlobalObserver.namespace_fence_current (!captured);
     can_extend := Option.map hhGlobalObserver.namespace_fence_extendable
       (!captured))
  fun check_old () =
    (can_extend := Option.map hhGlobalObserver.namespace_fence_extendable
       (!captured);
     during := Option.map hhGlobalObserver.namespace_fence_current (!captured))
  fun finish () =
    delivered := Option.map hhGlobalObserver.namespace_fence_current (!captured)
  fun queue () =
    (take ();
     if hhGlobalObserver.after_command finish then () else raise Fail "queue")
  fun take_aba () =
    let
      val ns = hhGlobalObserver.namespace
      val a = valOf (#lookupVal ns "fence_a")
      val b = valOf (#lookupVal ns "fence_b")
      val _ = take ()
      val _ = #enterVal ns ("fence_a",b)
      val _ = #enterVal ns ("fence_a",a)
      val _ = after_aba_extend :=
        Option.map hhGlobalObserver.namespace_fence_extendable (!captured)
      val result = valOf (#lookupVal ns "fence_a")
    in same_value := PolyML.pointerEq (a,result) end
end
