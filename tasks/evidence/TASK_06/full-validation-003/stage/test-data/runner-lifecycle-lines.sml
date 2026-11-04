fun observe text =
  let
    val p = start_process "/bin/sh"
      ["-c", "printf '%b' '" ^ text ^ "'; setsid sleep 3 & exit 0"] 0.3
  in #wait p () end;
val partial = observe "% SZS status Theorem";
val _ = if not (#complete partial) andalso
           null (output_lines (#output partial) (#complete partial)) then ()
        else raise Fail "unterminated status exposed to parser";
val records = observe "% SZS status Theoremxyz\\n% SZS status Theorem";
val lines = output_lines (#output records) (#complete records);
val _ = if not (#complete records) andalso
           lines = ["% SZS status Theoremxyz"] then ()
        else raise Fail "incomplete record filtering changed complete records";
val complete = start_process "/bin/echo" ["% SZS status Theorem"] 1.0;
val complete_result = #wait complete ();
val _ = if #complete complete_result andalso
           List.exists (fn line => line = "% SZS status Theorem")
             (output_lines (#output complete_result) (#complete
               complete_result))
        then print "output record boundaries preserved\n"
        else raise Fail "complete output was lost";

val captured = SOME ["partial-proof-axiom"];
val _ = if complete_axioms {complete = #complete partial, killed = #killed
  partial,
             deadline_expired = #deadline_expired partial,
             truncated = #truncated partial, status = #status partial}
               captured = NONE andalso
           complete_axioms {complete = #complete complete_result,
             killed = #killed complete_result,
             deadline_expired = #deadline_expired complete_result,
             truncated = #truncated complete_result, status = #status
               complete_result} captured = captured
        then print "incomplete proof axioms suppressed\n"
        else raise Fail "partial proof axioms escaped";
