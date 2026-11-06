val _ = load "GlobalObserver";
val _ = load "LocalWitness";
val _ = load "LocalEvidence";
val _ = load "ExpectedImports";
open HolKernel boolLib testutils
fun check s b = (tprint s; if b then OK () else die s)
fun write path value = let val f=TextIO.openOut path
  in TextIO.output(f,value); TextIO.closeOut f end
fun read path = let val f=TextIO.openIn path val s=TextIO.inputAll f
                in TextIO.closeIn f; s end
val mode=valOf (OS.Process.getEnv "HH_LOCAL_MODE")
val scenario=case OS.Process.getEnv "HH_LOCAL_SCENARIO" of SOME x => x | NONE => ""
val path="/tmp/local-db-lineage.receipt"
val boot=valOf (TheoryReader.bootstrap_seal ExpectedImports.names)
val _=GlobalObserver.start boot
val _=GlobalObserver.run "new_theory \"LocalLineage\";"
val recorder=valOf (LocalWitness.start boot)
val before_context=Context.snapshot ()
val _=GlobalObserver.run
  "val local_saved = save_thm (\"local_saved\", TRUTH);"
val _=GlobalObserver.run
  "val _ = DB.store_local {private=false,loc=DB.Unknown,class=DB.Thm} \"local_public\" TRUTH;"
val _=GlobalObserver.run
  "val _ = DB.store_local {private=true,loc=DB.Unknown,class=DB.Thm} \"local_private\" TRUTH;"
val after=Context.snapshot ()
val _=check "historical local map remains empty"
  (null (DB.local_bindings_in before_context))
val local_entries=DB.local_bindings_in after
val _=check "context inventory contains both public and private local entries"
  (length local_entries=2 andalso
   Option.isSome (DB.local_thm "local_public") andalso
   not (Option.isSome (DB.local_thm "local_private")))
val witness=valOf (LocalWitness.capture recorder)
val _=check "witness resolves actual saved and local proofs"
  (case (LocalWitness.named witness "local_saved",
         LocalWitness.local_thm witness "local_public") of
    (SOME saved,SOME local_value) =>
      PolyML.pointerEq(saved,DB.fetch_in after "-" "local_saved") andalso
      PolyML.pointerEq(local_value,TRUTH)
  | _ => false)
val digest=valOf (LocalWitness.lineage witness)
structure D=hhLearnDelta
val evidence_snapshot="/tmp/local-db-evidence.snapshot"
val evidence_receipt="/tmp/local-db-evidence.receipt"
val saved_proof=valOf (LocalWitness.named witness "local_saved")
val source_compat=if mode="save" then "TASK16/local/source-v1"
                  else "TASK16/local/target-v1"
val proof_ctx=D.context {environment=after,compatibility=source_compat,
  schema="TASK16/local/fixture-v1",
  facts=[("LocalLineageTheory.local_saved",saved_proof),
         ("boolTheory.TRUTH",DB.fetch_in after "bool" "TRUTH")]}
val obs=case D.human proof_ctx
  {subject=D.Saved "LocalLineageTheory.local_saved",theorem=saved_proof,
   features=["local-proof"],dependencies=SOME ["boolTheory.TRUTH"],
   original_count=1,definition=false,provenance="observed local proof"} of
    D.Verified x => x | _ => raise Fail "local observation"
val empty=D.empty proof_ctx
val transition=D.add {epoch=D.epoch empty,observation=obs} empty
val _=case #outcome transition of D.Accepted => () | _ => raise Fail "local add"
val expected= #state transition
val _=case mode of
    "save" => (write path digest;
      LocalEvidence.save witness proof_ctx expected evidence_snapshot evidence_receipt;
      check "local lineage and observation saved" true)
  | "load" => let
      val _=check "fresh replay recreates identical local lineage"
        (read path=digest)
      val loaded=LocalEvidence.restore witness proof_ctx evidence_snapshot evidence_receipt
      val _=check "saved local proof reactivates exact observation"
        (#active (D.usage loaded)=1 andalso
         D.prototype_fixture_entries loaded = D.prototype_fixture_entries expected)
      val _=case scenario of
          "rebind" =>
            (GlobalObserver.run "Theory.delete_binding \"local_saved\";";
             GlobalObserver.run
              "val local_saved = save_thm (\"local_saved\", TRUTH);";
             check "old local evidence cannot reactivate after recreation"
               ((LocalEvidence.restore witness proof_ctx evidence_snapshot evidence_receipt;
                 false) handle LocalEvidence.Unavailable => true);
             check "equal-looking recreated local proof changes lineage"
               (not (LocalWitness.fresh witness) andalso
                (case LocalWitness.capture recorder of
                  SOME w => LocalWitness.lineage w <> SOME digest | NONE => false)))
        | "restore" => let
            val snapshot=Context.snapshot ()
            val _=GlobalObserver.run
              "val _ = DB.store_local {private=false,loc=DB.Unknown,class=DB.Thm} \"later\" TRUTH;"
            val _=Context.restore snapshot
          in check "exact context restore invalidates lineage"
            (PolyML.pointerEq(snapshot,Context.snapshot ()) andalso
             not (LocalWitness.fresh witness) andalso
             not (Option.isSome (LocalWitness.capture recorder))) end
        | "bindl" =>
            (GlobalObserver.run
              "val _ = DB.bindl \"LocalLineage\" [(\"unsupported\",TRUTH,{private=false,loc=DB.Unknown,class=DB.Thm})];";
             check "untrusted bindl fails closed"
               (not (Option.isSome (LocalWitness.capture recorder))))
        | "failure" => let
            val _=DB.test_journal_fail_next false
            val rejected=((GlobalObserver.run
              "val _ = DB.store_local {private=false,loc=DB.Unknown,class=DB.Thm} \"partial\" TRUTH;";
              false) handle Fail "injected" => true)
          in check "post-mutation journal failure invalidates authority"
            (rejected andalso Option.isSome (DB.local_thm "partial") andalso
             not (Option.isSome (LocalWitness.capture recorder))) end
        | "interrupt" => let
            val _=DB.test_journal_fail_next true
            val interrupted=((GlobalObserver.run
              "val _ = DB.store_local {private=false,loc=DB.Unknown,class=DB.Thm} \"partial\" TRUTH;";
              false) handle Interrupt => true)
          in check "post-mutation interrupt propagates and invalidates"
            (interrupted andalso Option.isSome (DB.local_thm "partial") andalso
             not (Option.isSome (LocalWitness.capture recorder))) end
        | "weak-forget" =>
            (check "live journal witnesses remain available" (LocalWitness.fresh witness);
             check "test removes a weak referent" (DB.test_journal_forget_first ());
             check "collected journal referent fails closed"
               (not (LocalWitness.fresh witness) andalso
                not (Option.isSome (LocalWitness.capture recorder))))
        | "weak-gc" =>
            (GlobalObserver.run
              "val _ = DB.store_local {private=false,loc=DB.Unknown,class=DB.Thm} \"ephemeral\" (ASSUME boolSyntax.T);";
             GlobalObserver.run
              "val _ = DB.store_local {private=false,loc=DB.Unknown,class=DB.Thm} \"ephemeral\" TRUTH;";
             check "obsolete event remains available before collection"
               (Option.isSome (LocalWitness.capture recorder));
             PolyML.fullGC ();
             check "actually collected obsolete proof fails closed"
               (GlobalObserver.current () andalso
                not (Option.isSome (LocalWitness.capture recorder))))
        | "oversize" =>
            (GlobalObserver.run
              "val _ = DB.store_local {private=false,loc=DB.Located {scriptpath=CharVector.tabulate (16777217,fn _ => #\"x\"),linenum=1,exact=true},class=DB.Thm} \"oversize\" TRUTH;";
             check "journal metadata byte limit fails closed"
               (not (Option.isSome (LocalWitness.capture recorder))))
        | "unobserved" =>
            (GlobalObserver.note_unobserved ();
             check "known unobserved namespace effects fail closed"
               (not (Option.isSome (LocalWitness.capture recorder))))
        | _ => raise Fail "bad scenario"
    in () end
  | _ => raise Fail "bad mode"
