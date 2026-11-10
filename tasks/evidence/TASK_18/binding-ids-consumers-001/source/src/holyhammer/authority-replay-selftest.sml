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
val _ = hhAuthority.run
  ("val _ = DB.store_local {private=false,loc=DB.Unknown,class=DB.Thm} " ^
   "\"later\" TRUTH;")
val _ = check "mutation revokes captured authority"
  (not (Option.isSome (hhAuthority.descriptor witness)))
val _ = hhAuthority.run "Theory.delete_binding \"test_saved\";"
val _ = hhAuthority.run "val test_saved = save_thm (\"test_saved\", TRUTH);"
val recreated = valOf (hhAuthority.capture recorder
  {compatibility="session",schema="test-v1"})
val _ = check "delete and recreate changes lineage"
  (hhAuthority.descriptor recreated <> SOME descriptor)
val _ = hhAuthority.run
  "val observer_batch_a = TRUTH and observer_batch_b = FALSITY;"
val batch_a = valOf (hhGlobalObserver.capture "observer_batch_a")
val batch_b = valOf (hhGlobalObserver.capture "observer_batch_b")
val batch_a_identity = hhGlobalObserver.lineage batch_a
val batch_b_identity = hhGlobalObserver.lineage batch_b
val _ = check "observer indexes every value from a multi-binding command"
  (hhGlobalObserver.observed_fresh batch_a andalso
   hhGlobalObserver.observed_fresh batch_b)
val _ = hhAuthority.run
  ("val _ = let val enter = #enterVal hhGlobalObserver.namespace " ^
   "val lookup = #lookupVal PolyML.globalNameSpace in " ^
   "enter (\"observer_batch_a\",valOf (lookup \"FALSITY\")); " ^
   "enter (\"observer_batch_a\",valOf (lookup \"TRUTH\")) end;")
val batch_a_after = valOf (hhGlobalObserver.capture "observer_batch_a")
val _ = check "observer same-command ABA revokes the old value token"
  (not (hhGlobalObserver.observed_fresh batch_a) andalso
   hhGlobalObserver.lineage batch_a_after <> batch_a_identity)
val _ = check "observer replacement preserves other indexed bindings"
  (hhGlobalObserver.observed_fresh batch_b andalso
   hhGlobalObserver.lineage batch_b = batch_b_identity)
val _ = let
  val prior=Context.snapshot()
  val thy=Theory.current_theory_in prior
  val old_id=valOf(DB.binding_id_in prior {Thy=thy,Name="test_saved"})
  val before_capture=hhAuthority.capture recorder
    {compatibility="binding-ids",schema="test-v1"}
  (* This trusted-reader primitive deliberately bypasses the local journal.
     The exact same theorem/info still replace the named binding's ID. *)
  val _=hhAuthority.run
    ("val _ = let val ((thy,name),(th,inf)) = valOf (List.find " ^
     "(fn ((_,name),_) => name=\"test_saved\") (DB.thy \"-\")) " ^
     "in DB.bindl_import thy [(name,th,inf)] end;")
  val new_id=valOf(DB.binding_id_in (Context.snapshot())
    {Thy=thy,Name="test_saved"})
  val after_capture=hhAuthority.capture recorder
    {compatibility="binding-ids",schema="test-v1"}
in check "local witness: unjournaled same-value replacement fails closed"
  (Option.isSome before_capture andalso
   not(DB.same_binding_id(old_id,new_id)) andalso
   not(Option.isSome after_capture)) end
val _ = hhGlobalObserver.note_unobserved ()
val _ = check "unobserved mutation makes namespace generation unavailable"
  (not (Option.isSome (hhAuthority.namespace_generation ())))
