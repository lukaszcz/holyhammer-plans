open HolKernel boolLib testutils
fun check s b = (tprint s; if b then OK () else die s)
val root = "9b81844bef7d4dc0a4b040a78a186a56d47892547522e07229a80f05bd7df509"
fun interrupted f =
  ((f (); false) handle Interrupt => true | _ => false)
fun rejects f = case Exn.capture f () of Exn.Exn _ => true | Exn.Res _ => false
val _ = NamespaceWitness.test_fail_next_resolve Interrupt
val _ = check "interrupted initialization propagates"
  (interrupted (fn () => NamespaceWitness.initialize root))
val _ = check "interrupted initialization publishes no anchor"
  (not (Option.isSome (NamespaceWitness.resolve "TRUTH")) andalso
   not (Option.isSome (NamespaceWitness.capture "TRUTH")))
val _ = NamespaceWitness.test_fail_next_resolve (Fail "injected")
val _ = check "failed initialization publishes no anchor"
  (rejects (fn () => NamespaceWitness.initialize root) andalso
   not (Option.isSome (NamespaceWitness.resolve "TRUTH")) andalso
   not (Option.isSome (NamespaceWitness.capture "TRUTH")))
val _ = NamespaceWitness.initialize root
val _ = NamespaceWitness.bind "foo" "TRUTH"
val _ = NamespaceWitness.bind "bar" "foo"
val f = valOf (NamespaceWitness.capture "foo")
val b = valOf (NamespaceWitness.capture "bar")
val checkpoint = NamespaceWitness.checkpoint ()
val _ = check "ordinary theorem aliases resolve through scoped compiler"
  (NamespaceWitness.fresh f andalso NamespaceWitness.fresh b andalso
   Option.isSome (NamespaceWitness.resolve "foo"))
val _ = print ("foo=" ^ valOf (NamespaceWitness.lineage f) ^
               " bar=" ^ valOf (NamespaceWitness.lineage b) ^ "\n")
val _ = NamespaceWitness.bind "foo" "TRUTH"
val _ = check "rebinding invalidates only affected receipt"
  (not (NamespaceWitness.fresh f) andalso NamespaceWitness.fresh b)
val f2 = valOf (NamespaceWitness.capture "foo")
val _ = NamespaceWitness.restore checkpoint
val f3 = valOf (NamespaceWitness.capture "foo")
val _ = check "restoration cannot restore old binding lineage"
  (not (NamespaceWitness.fresh f) andalso not (NamespaceWitness.fresh f2)
   andalso NamespaceWitness.fresh f3 andalso NamespaceWitness.fresh b andalso
   NamespaceWitness.lineage f3 <> NamespaceWitness.lineage f)
val raw = valOf (#lookupVal PolyML.globalNameSpace "TRUTH")
val _ = #enterVal PolyML.globalNameSpace ("foo",raw)
val global_before = valOf (#lookupVal PolyML.globalNameSpace "foo")
val global_other = valOf (#lookupVal PolyML.globalNameSpace "REFL")
val _ = #enterVal PolyML.globalNameSpace ("foo",global_other)
val _ = #enterVal PolyML.globalNameSpace ("foo",global_before)
val _ = check "global bypass and restoration cannot alter scoped receipt"
  (NamespaceWitness.fresh f3 andalso NamespaceWitness.fresh b)
val _ = check "untracked global binding is explicitly ineligible"
  (not (NamespaceWitness.global_eligible "foo") andalso
   not (Option.isSome (NamespaceWitness.capture "untracked")))

val _ = check "untracked source fails closed"
  (rejects (fn () => NamespaceWitness.bind "qux" "external_untracked"))
val _ = check "binding name injection rejected"
  (rejects (fn () => NamespaceWitness.bind "x;val bad" "TRUTH"))
val _ =
  let
    val global = PolyML.globalNameSpace
    val some_value = valOf (#lookupVal global "SOME")
    val assign_value = valOf (#lookupVal global ":=")
    val assign_fixity = valOf (#lookupFix global ":=")
    val other = valOf (#lookupVal global "REFL")
    val other_fixity = valOf (#lookupFix global "+")
    val _ = #enterVal global ("SOME",other)
    val _ = #enterVal global (":=",other)
    val _ = #enterFix global (":=",other_fixity)
    val ok = NamespaceWitness.fresh b andalso NamespaceWitness.fresh f3
    val _ = #enterVal global ("SOME",some_value)
    val _ = #enterVal global (":=",assign_value)
    val _ = #enterFix global (":=",assign_fixity)
  in check "pinned evaluator survives global value/fixity rebinding" ok end
val _ =
  let
    val global = PolyML.globalNameSpace
    val old_thm = valOf (#lookupStruct global "Thm")
    val old_bridge = valOf (#lookupStruct global "NamespaceWitnessBridge")
    val other = valOf (#lookupStruct global "boolTheory")
    val _ = #enterStruct global ("Thm",other)
    val _ = #enterStruct global ("NamespaceWitnessBridge",other)
    val ok = NamespaceWitness.fresh b andalso NamespaceWitness.fresh f3
    val _ = #enterStruct global ("Thm",old_thm)
    val _ = #enterStruct global ("NamespaceWitnessBridge",old_bridge)
  in check "pinned evaluator survives global structure rebinding" ok end

val _ = NamespaceWitness.test_fail_next_resolve Interrupt
val _ = check "capture propagates Interrupt"
  (interrupted (fn () => ignore (NamespaceWitness.capture "foo")))
val _ = NamespaceWitness.test_fail_next_resolve Interrupt
val _ = check "fresh propagates Interrupt"
  (interrupted (fn () => ignore (NamespaceWitness.fresh b)))
val _ = NamespaceWitness.test_fail_next_resolve Interrupt
val _ = check "bind propagates Interrupt"
  (interrupted (fn () => NamespaceWitness.bind "baz" "TRUTH"))
val _ = NamespaceWitness.test_fail_next_resolve (Fail "injected")
val _ = check "ordinary resolve failure remains fail-closed"
  (not (Option.isSome (NamespaceWitness.capture "foo")))
val _ = check "receipts remain usable after interrupted queries"
  (NamespaceWitness.fresh b andalso NamespaceWitness.fresh f3)

val original_id = NamespaceWitness.lineage f3
val _ = NamespaceWitness.test_fail_resolve_after 1 Interrupt
val _ = check "post-entry Interrupt propagates"
  (interrupted (fn () => NamespaceWitness.bind "foo" "TRUTH"))
val _ = check "post-entry Interrupt rolls back binding and lineage"
  (NamespaceWitness.fresh f3 andalso NamespaceWitness.lineage f3=original_id)
val _ = NamespaceWitness.test_fail_resolve_after 1 (Fail "injected")
val _ = check "post-entry failure rolls back newly created binding"
  (rejects (fn () => NamespaceWitness.bind "never_published" "TRUTH") andalso
   not (Option.isSome (NamespaceWitness.capture "never_published")) andalso
   NamespaceWitness.fresh f3)
val _ = NamespaceWitness.test_fail_resolve_after 1 Interrupt
val _ = check "post-entry Interrupt removes newly created binding"
  (interrupted (fn () => NamespaceWitness.bind "never_interrupted" "TRUTH")
   andalso not (Option.isSome (NamespaceWitness.capture "never_interrupted"))
   andalso NamespaceWitness.fresh f3)

val prior_checkpoint = NamespaceWitness.checkpoint ()
val _ = NamespaceWitness.bind "foo" "TRUTH"
val _ = NamespaceWitness.bind "bar" "TRUTH"
val before_restore_foo = valOf (NamespaceWitness.capture "foo")
val before_restore_bar = valOf (NamespaceWitness.capture "bar")
val foo_lineage = NamespaceWitness.lineage before_restore_foo
val bar_lineage = NamespaceWitness.lineage before_restore_bar
val foo_version = NamespaceWitness.test_version "foo"
val bar_version = NamespaceWitness.test_version "bar"
fun unchanged () = NamespaceWitness.fresh before_restore_foo andalso
  NamespaceWitness.fresh before_restore_bar andalso
  NamespaceWitness.lineage before_restore_foo = foo_lineage andalso
  NamespaceWitness.lineage before_restore_bar = bar_lineage andalso
  NamespaceWitness.test_version "foo" = foo_version andalso
  NamespaceWitness.test_version "bar" = bar_version
val _ = NamespaceWitness.test_fail_restore_after 0 Interrupt
val _ = check "partial multi-entry restore propagates Interrupt"
  (interrupted (fn () => NamespaceWitness.restore prior_checkpoint))
val _ = check "interrupted partial restore rolls back entries and versions"
  (NamespaceWitness.test_restore_bumps () = 1 andalso unchanged ())
val _ = NamespaceWitness.test_fail_restore_after 0 (Fail "restore-injected")
val _ = check "partial multi-entry restore propagates failure"
  (rejects (fn () => NamespaceWitness.restore prior_checkpoint))
val _ = check "failed partial restore rolls back entries and versions"
  (NamespaceWitness.test_restore_bumps () = 1 andalso unchanged ())
val _ = NamespaceWitness.restore prior_checkpoint
val _ = check "subsequent full restore invalidates both changed receipts"
  (not (NamespaceWitness.fresh before_restore_foo) andalso
   not (NamespaceWitness.fresh before_restore_bar))
