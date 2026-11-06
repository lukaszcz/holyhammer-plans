val _ = load "hhAuthority"
open HolKernel boolLib testutils
fun check name b = (tprint name; if b then OK () else die name)
val boot = valOf (TheoryReader.bootstrap_seal ["bool", "coreboolSupport"])
val _ = hhAuthority.observe boot
val _ = hhAuthority.run "new_theory \"LocalLineage\";"
val _ = hhLocalWitness.test_fail_start (SOME false)
val _ = check "failed journal acquisition can be retried"
  (not (Option.isSome (hhAuthority.start boot)))
val _ = hhLocalWitness.test_fail_start (SOME true)
val interrupted = ((hhAuthority.start boot; false) handle Interrupt => true)
val _ = check "interrupted journal acquisition rolls back" interrupted
val _ = hhLocalWitness.test_interrupt_after_start ()
val interrupted_handoff =
  ((hhAuthority.start boot; false) handle Interrupt => true)
val _ = check "interrupted recorder handoff can be retried" interrupted_handoff
val recorder = valOf (hhAuthority.start boot)
val _ = hhAuthority.run "val test_saved = save_thm (\"test_saved\", TRUTH);"
val _ = mlThmData.set [("test_saved", DB.fetch "-" "test_saved")]
val witness = valOf (hhAuthority.capture recorder
  {compatibility="session",schema="test-v1"})
val descriptor = valOf (hhAuthority.descriptor witness)
val _ = check "observed local lineage certifies its descriptor"
  (hhAuthority.certify witness {compatibility="session",schema="test-v1",
                                witness=descriptor})
val _ = print ("AUTH=" ^ descriptor ^ "\n")
val _ = check "different compatibility is denied"
  (not (hhAuthority.certify witness {compatibility="other",schema="test-v1",
                                     witness=descriptor}))
val next = valOf (hhAuthority.capture recorder
  {compatibility="next-session",schema="test-v1"})
val _ = check "current certificate cannot authorize another source descriptor"
  (not (hhAuthority.certify next
    {compatibility="session",schema="test-v1",
     witness=valOf (hhAuthority.descriptor next)}))
val _ = check "saved compatibility certifies under matching portable lineage"
  (hhAuthority.certify next {compatibility="session",schema="test-v1",
                             witness=descriptor})
val _ = check "different schema is denied"
  (not (hhAuthority.certify witness {compatibility="session",schema="other",
                                     witness=descriptor}))
val _ = mlThmData.set [("changed", TRUTH)]
val _ = check "namespace change revokes captured authority"
  (not (Option.isSome (hhAuthority.descriptor witness)))
val _ = mlThmData.set [("test_saved", DB.fetch "-" "test_saved")]
val _ = hhAuthority.run
  ("val _ = DB.store_local {private=false,loc=DB.Unknown,class=DB.Thm} " ^
   "\"later\" TRUTH;")
val _ = check "mutation revokes captured authority"
  (not (Option.isSome (hhAuthority.descriptor witness)))
val _ = hhAuthority.run "Theory.delete_binding \"test_saved\";"
val _ = hhAuthority.run "val test_saved = save_thm (\"test_saved\", TRUTH);"
val _ = mlThmData.set [("test_saved", DB.fetch "-" "test_saved")]
val recreated = valOf (hhAuthority.capture recorder
  {compatibility="session",schema="test-v1"})
val _ = check "delete and recreate changes lineage"
  (hhAuthority.descriptor recreated <> SOME descriptor)
