open HolKernel boolLib testutils
structure D = hhLearnDelta
fun check s b = (tprint s; if b then OK () else die s)
val _ = new_theory "HH16FixtureSession"
val dat = valOf (OS.Process.getEnv "HH_AUTH_DAT")
val path = valOf (OS.Process.getEnv "HH16_PATH")
val mode = valOf (OS.Process.getEnv "HH16_MODE")
val p = FixtureAuthority.prepare dat
val stable = "HH16.fixture.bool.private.v1/" ^
  "0167278cdde9116d528d651135e7dec21b1b8f973f5c3deb2ce0ed656735f48e"
val _ = check "pinned authority has stable scoped descriptor"
  (FixtureAuthority.fresh p andalso FixtureAuthority.descriptor p=stable)
fun refused f = (f (); false) handle FixtureAuthority.Untrusted _ => true
val _ = case mode of
    "save" => let
      val _ = FixtureAuthority.save p path
      val _ = check "trusted fixture observation saved" (OS.FileSys.access
        (path,[OS.FileSys.A_READ]))
      val _ = NamespaceWitness.bind "foo" "TRUTH"
      val _ = check "private alias rebinding revokes permit"
        (not (FixtureAuthority.fresh p) andalso
         refused (fn () => ignore (FixtureAuthority.load p path)))
    in () end
  | "load" => let
      val loaded = FixtureAuthority.load p path
      val view = D.prototype_projection loaded
      val _ = check "fresh process reactivates saved imported observation"
        (#observations (D.usage view)=1 andalso #active (D.usage view)=1 andalso
         D.prototype_inactive_count loaded=0)
      val version = NamespaceWitness.test_version "foo"
      val _ = NamespaceWitness.test_fail_resolve_after 1 Interrupt
      val interrupted_bind =
        ((NamespaceWitness.bind "foo" "TRUTH"; false)
         handle Interrupt => true | _ => false)
      val _ = check "interrupted post-entry bind rolls back permit"
        (interrupted_bind andalso FixtureAuthority.fresh p andalso
         NamespaceWitness.test_version "foo" = version)
      val _ = NamespaceWitness.test_fail_resolve_after 1 (Fail "injected")
      val failed_bind = case Exn.capture
        (fn () => NamespaceWitness.bind "foo" "TRUTH") () of
          Exn.Exn Interrupt => false | Exn.Exn _ => true | Exn.Res _ => false
      val _ = check "failed post-entry bind rolls back permit"
        (failed_bind andalso FixtureAuthority.fresh p andalso
         NamespaceWitness.test_version "foo" = version)
      val _ = NamespaceWitness.test_fail_next_resolve Interrupt
      val interrupted_load =
        ((FixtureAuthority.load p path; false) handle Interrupt => true | _ => false)
      val _ = check "witness interrupt propagates through fixture load"
        (interrupted_load andalso FixtureAuthority.fresh p)
      val _ = NamespaceWitness.test_fail_next_resolve (Fail "injected")
      val failed_load = refused (fn () => ignore (FixtureAuthority.load p path))
      val _ = check "ordinary witness failure closes load and keeps permit"
        (failed_load andalso FixtureAuthority.fresh p andalso
         #active (D.usage (D.prototype_projection
           (FixtureAuthority.load p path)))=1)
      val value = valOf (#lookupVal PolyML.globalNameSpace "TRUTH")
      val _ = #enterVal PolyML.globalNameSpace ("foo",value)
      val _ = check "global same-name value does not change private permit"
        (FixtureAuthority.fresh p andalso
         not (NamespaceWitness.global_eligible "foo"))
      val env = Context.snapshot ()
      val global_ctx = D.context {environment=env,compatibility=stable,
        schema="HH16.private-alias.v1/fixture-features.v1",
        facts=[("namespace_tagTheory.foo",TRUTH)]}
      val obs = case D.human global_ctx
        {subject=D.Saved "namespace_tagTheory.foo",theorem=TRUTH,
         features=["fixture-feature"],dependencies=SOME [],original_count=0,
         definition=false,provenance="global alias"} of
          D.Verified x => x | _ => raise Fail "global observation rejected"
      val empty = D.empty global_ctx
      val tr = D.add {epoch=D.epoch empty,observation=obs} empty
      val other = path ^ ".global"
      val _ = D.prototype_save other (#state tr)
      val global = FixtureAuthority.load p other
      val _ = check "global same-name saved reference stays inactive"
        (D.prototype_inactive_count global=1 andalso
         #observations (D.usage (D.prototype_projection global))=0)
      val _ = OS.FileSys.remove other
      val snapshot = Context.snapshot ()
      val serial_before = Context.mutation_serial ()
      val info = {private=false,loc=DB_dtype.Unknown,class=DB_dtype.Thm}
      val _ = DB.store_local info "fixture-local" TRUTH
      val _ = Context.restore snapshot
      val _ = check "store-local then restore revokes permit"
        (Context.mutation_serial () > serial_before andalso
         PolyML.pointerEq (snapshot,Context.snapshot ()) andalso
         not (FixtureAuthority.fresh p) andalso
         refused (fn () => ignore (FixtureAuthority.load p path)))
    in () end
  | _ => raise Fail "invalid HH16_MODE"
