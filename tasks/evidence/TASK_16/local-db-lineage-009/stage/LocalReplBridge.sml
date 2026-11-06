(* Fixture bridge: action after the real observed top-level command completes. *)
structure LocalReplBridge =
struct
  val request=ref 0
  val recorder : LocalWitness.recorder option ref=ref NONE
  val first : LocalWitness.witness option ref=ref NONE
  val path="/tmp/local-repl.receipt"
  val boot : TheoryReader.bootstrap_receipt option ref=ref NONE
  fun after err = let
    val _=GlobalObserver.end_command err
    val wanted= !request
    val _=request:=0
  in case wanted of
    1 => (recorder:=LocalWitness.start (valOf (!boot));
          if Option.isSome (!recorder) then print "REPL_JOURNAL_READY\n"
          else raise Fail "journal unavailable")
  | 2 => let
      val w=valOf (LocalWitness.capture (valOf (!recorder)))
      val digest=valOf (LocalWitness.lineage w)
      val _=if Option.isSome (LocalWitness.named w "local_saved") andalso
               Option.isSome (LocalWitness.local_thm w "script_local") then ()
            else raise Fail "local proof unavailable"
      val mode=valOf (OS.Process.getEnv "HH_LOCAL_REPL_MODE")
      val _=case mode of
          "save" => let val f=TextIO.openOut path
                    in TextIO.output(f,digest); TextIO.closeOut f end
        | "load" => let val f=TextIO.openIn path
                        val saved=TextIO.inputAll f
                        val _=TextIO.closeIn f
                    in if saved=digest then () else raise Fail "lineage mismatch" end
        | _ => raise Fail "bad mode"
      val _=first:=SOME w
    in print "REPL_LOCAL_LINEAGE_OK\n" end
  | 3 => let
      val old=valOf (!first)
      val fresh=LocalWitness.capture (valOf (!recorder))
      val _=if not (LocalWitness.fresh old) andalso Option.isSome fresh
            then () else raise Fail "rebind not detected"
    in print "REPL_REBIND_REJECTED\n" end
  | _ => () end
end
