val _ = load "hhLearnDelta";
val _ = load "GlobalObserver";
val _ = load "NamespaceWitness";
val _ = load "AllBindingAuthority";
val _ = load "ExpectedImports";
open HolKernel boolLib testutils
structure D = hhLearnDelta
structure A = AllBindingAuthority
fun check msg ok = (tprint msg; if ok then OK () else die msg)
fun refused f = (f (); false)
  handle Interrupt => raise Interrupt | _ => true
val mode = valOf (OS.Process.getEnv "HH_ALL_MODE")
val snapshot = "/tmp/all-binding.snapshot"
val receipt = "/tmp/all-binding.receipt"
val _ = print ("BOOT_NAMES=" ^ String.concatWith ","
               (TheoryReader.bootstrap_names ()) ^ "\n")
val boot = case TheoryReader.bootstrap_seal ExpectedImports.names of
    SOME b => b | NONE => raise Fail "bootstrap seal unavailable"
val root = A.establish boot
val _ = GlobalObserver.start boot
val _ = GlobalObserver.run "new_theory \"AllBindingFixture\";"
val _ = GlobalObserver.run "val all_global = TRUTH;"
val _ = NamespaceWitness.initialize (TheoryReader.bootstrap_digest boot)
val _ = NamespaceWitness.bind "all_private" "TRUTH"
val imported = boolTheory.TRUTH
val _ = print "PRIVATE_BOUND\n"
val global = valOf (Option.mapPartial GlobalObserver.resolve
                      (GlobalObserver.capture "all_global"))
val _ = print "GLOBAL_CAPTURED\n"
val private = valOf (NamespaceWitness.resolve "all_private")
val _ = print "PRIVATE_CAPTURED\n"
val facts = [("boolTheory.TRUTH",imported),
             ("namespace_tagTheory.all_global",global),
             ("namespace_scoped_v1Theory.all_private",private)]
val env = Context.snapshot ()
val compatibility = if mode="save" then "save-session" else "load-session"
val ctx = D.context {environment=env,compatibility=compatibility,
                     schema="all-binding-fixture",facts=facts}
fun add ((name,th),state) = let
  val obs = case D.human ctx
    {subject=D.Saved name,theorem=th,features=[name],
     dependencies=SOME ["boolTheory.TRUTH"],original_count=1,
     definition=false,provenance="fixture"} of
       D.Verified x => x | D.Unverified _ => raise Fail "fixture observation"
  val tr = D.add {epoch=D.epoch state,observation=obs} state
  val _ = case #outcome tr of D.Accepted => () | _ => raise Fail "add"
in #state tr end
val state = foldl add (D.empty ctx) facts
val _ = check "fixture has three active observations"
              (#active (D.usage state)=3)
val _ = case mode of
    "save" => let
      val _ = A.save root ctx state snapshot receipt
      val _ = check "all referenced bindings saved"
        (OS.FileSys.access(receipt,[OS.FileSys.A_READ]))
    in () end
  | "load" => let
      val restored = A.restore root ctx snapshot receipt
      val _ = check "fresh replay restores all observations"
        (#active (D.usage restored)=3 andalso #observations (D.usage restored)=3)
      val _ = check "exact entries and provenance match fresh reconstruction"
        (D.prototype_fixture_entries restored = D.prototype_fixture_entries state)
      val scenario = valOf (OS.Process.getEnv "HH_ALL_SCENARIO")
      val _ = case scenario of
          "interrupt" => let
            val published : D.state option ref = ref NONE
            val interrupted =
              ((published := SOME (A.test_interrupt root ctx snapshot receipt);
                false) handle Interrupt => true)
            val _ = check "authority load propagates real interrupt"
              interrupted
            val _ = check "interrupt restores hooks without publication"
              (not (Option.isSome (!published)) andalso A.test_hooks_clean ()
               andalso D.prototype_test_hooks_clean ())
            val again = A.restore root ctx snapshot receipt
          in check "exact entries survive interrupted load"
            (D.prototype_fixture_entries again = D.prototype_fixture_entries state)
          end
        | "missing" => let
            val missing = D.context {environment=env,
              compatibility=compatibility, schema="all-binding-fixture",
              facts=List.take(facts,2)}
          in check "missing scoped binding rejects"
            (refused (fn () => ignore (A.restore root missing snapshot receipt)))
          end
        | "scope" =>
            (NamespaceWitness.bind "all_private" "TRUTH";
             check "equal-looking scoped rebinding rejects"
               ((A.restore root ctx snapshot receipt; false)
                 handle A.Unavailable "binding manifest mismatch" => true))
        | "global" =>
            (GlobalObserver.run "val all_global = TRUTH;";
             check "equal-looking global rebinding rejects"
               ((A.restore root ctx snapshot receipt; false)
                 handle A.Unavailable "command lineage mismatch" => true))
        | "tamper" => let
            val input = BinIO.openIn snapshot
            val bytes = BinIO.inputAll input
            val _ = BinIO.closeIn input
            val changed = Word8Vector.tabulate (Word8Vector.length bytes,
              fn i => if i=Word8Vector.length bytes-1 then Word8.xorb(Word8Vector.sub(bytes,i),0w1)
                      else Word8Vector.sub(bytes,i))
            val output = BinIO.openOut snapshot
            val _ = BinIO.output(output,changed)
            val _ = BinIO.closeOut output
            val rejected = ((A.restore root ctx snapshot receipt; false)
              handle A.Unavailable "snapshot mismatch" => true)
            val output2 = BinIO.openOut snapshot
            val _ = BinIO.output(output2,bytes)
            val _ = BinIO.closeOut output2
          in check "tampered snapshot rejects before decode" rejected end
        | "lineage" =>
            (GlobalObserver.run "val all_integer = 1;";
             check "observed unrelated command changes lineage"
               ((A.restore root ctx snapshot receipt; false)
                 handle A.Unavailable "command lineage mismatch" => true))
        | "unobserved" =>
            (GlobalObserver.note_unobserved ();
             check "known unobserved mutation rejects"
               ((A.restore root ctx snapshot receipt; false)
                 handle A.Unavailable "untrusted closure" => true))
        | "unsealed" => let
            val fake = D.context {environment=env,
              compatibility=compatibility, schema="all-binding-fixture",
              facts=[("NotImportedTheory.fake",TRUTH)]}
            val obs = case D.human fake
              {subject=D.Saved "NotImportedTheory.fake",theorem=TRUTH,
               features=["fake"],dependencies=SOME [],original_count=0,
               definition=false,provenance="fixture"} of
                 D.Verified x => x | _ => raise Fail "fake observation"
            val st = #state (D.add {epoch=D.epoch (D.empty fake),
                                     observation=obs} (D.empty fake))
          in check "unsealed theory rejects"
            ((A.save root fake st "/tmp/forbidden.snapshot"
                                  "/tmp/forbidden.receipt"; false)
              handle A.Unavailable "unsealed theory" => true) end
        | "context" => let
            val old = Context.snapshot ()
            val info = {private=false,loc=DB_dtype.Unknown,class=DB_dtype.Thm}
            val _ = DB.store_local info "unobserved_local" TRUTH
            val _ = Context.restore old
          in check "context change then restore rejects"
             ((A.restore root ctx snapshot receipt; false)
               handle A.Unavailable "untrusted closure" => true) end
        | _ => raise Fail "bad scenario"
    in () end
  | _ => raise Fail "bad mode"
