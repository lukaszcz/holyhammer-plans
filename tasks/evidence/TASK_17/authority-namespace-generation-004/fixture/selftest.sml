val _ = load "hhAuthority"
open HolKernel boolLib testutils
fun check name b = (tprint name; if b then OK () else die name)
val boot = valOf (TheoryReader.bootstrap_seal ["bool", "coreboolSupport"])
val _ = hhAuthority.observe boot
val initial_generation = hhAuthority.namespace_generation ()
val _ = hhAuthority.run "val _ = 1 + 1;"
val _ = check "observed read-only command leaves generation unchanged"
  (Option.isSome initial_generation andalso
   initial_generation = hhAuthority.namespace_generation ())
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
val generation_before_capture = hhAuthority.namespace_generation ()
val witness = valOf (hhAuthority.capture recorder
  {compatibility="session",schema="test-v1"})
val descriptor = valOf (hhAuthority.descriptor witness)
val _ = check "authority reads leave namespace generation unchanged"
  (Option.isSome generation_before_capture andalso
   generation_before_capture = hhAuthority.namespace_generation ())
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
val generation_a = valOf (hhAuthority.namespace_generation ())
val _ = hhAuthority.run "val authority_aba = TRUTH;"
val generation_b = valOf (hhAuthority.namespace_generation ())
val _ = hhAuthority.run "val authority_aba = FALSITY;"
val generation_c = valOf (hhAuthority.namespace_generation ())
val _ = hhAuthority.run "val authority_aba = TRUTH;"
val generation_d = valOf (hhAuthority.namespace_generation ())
val _ = check "namespace generation detects A to B to A"
  (generation_a < generation_b andalso generation_b < generation_c andalso
   generation_c < generation_d)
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
val _ = hhGlobalObserver.note_unobserved ()
val _ = check "unobserved mutation makes namespace generation unavailable"
  (not (Option.isSome (hhAuthority.namespace_generation ())))
