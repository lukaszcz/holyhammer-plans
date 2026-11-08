(* Run in a fresh trusted state0 session, like authority-replay-selftest. *)
val _ = load "hhAuthority"
open HolKernel boolLib testutils
fun check name b = (tprint name; if b then OK () else die name)
val boot = valOf (TheoryReader.bootstrap_seal ["bool", "coreboolSupport"])
val _ = hhAuthority.observe boot
fun writes n = hhAuthority.run
  ("val _ = let val enter = #enterFix hhGlobalObserver.namespace " ^
   "val fixity = valOf (#lookupFix PolyML.globalNameSpace \":=\") " ^
   "in List.app (fn _ => enter (\":=\",fixity)) " ^
   "(List.tabulate (" ^ Int.toString n ^ ",fn i => i)) end;")
val initial = valOf (hhAuthority.namespace_generation ())
val _ = writes 8192
val full = valOf (hhAuthority.namespace_generation ())
val _ = check "observer accepts exactly8192 ordered namespace writes"
  (full = initial + 8192)
val _ = writes 1
val _ = check "observer resets the exact event count for the next command"
  (hhAuthority.namespace_generation () = SOME (full + 1))
val _ = writes 8193
val _ = check "observer rejects8193 writes rather than truncating authority"
  (not (Option.isSome (hhAuthority.namespace_generation ())) andalso
   not (hhGlobalObserver.current ()))
