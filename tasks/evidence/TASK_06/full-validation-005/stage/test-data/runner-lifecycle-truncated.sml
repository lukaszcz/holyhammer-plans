(* This case checks bounded truncation, not which bound fired. *)
val p = start_process "/bin/sh"
  ["-c", "setsid sleep 2 & exit 0"] 0.3;
val r = #wait p ();
val fields = {exec_failed = #exec_failed r, killed = #killed r,
              deadline_expired = #deadline_expired r,
              truncated = #truncated r, complete = #complete r, status =
                #status r};
val _ = if #truncated r andalso #time r < 2.0 then ()
        else raise Fail "bounded output was not marked truncated";
val _ = case classify_result (RunFailure "no status") fields of
    RunFailure "prover output truncated" => ()
  | _ => raise Fail "truncation was not reported";
val _ = case classify_result SzsTheorem fields of SzsTheorem => ()
  | _ => raise Fail "conclusive status was discarded";
val _ = print "truncation classified\n";
