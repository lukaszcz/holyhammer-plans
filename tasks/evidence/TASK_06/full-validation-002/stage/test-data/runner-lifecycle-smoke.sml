val p = start_process "/bin/sh" ["-c",
  "setsid sh -c 'echo escaped; sleep 3' & exit 0"] 0.3;
val r = #wait p ();
val _ = if #time r < 1.5 andalso #output r = "escaped\n" then () else raise
  Fail "drain exceeded deadline";
val p2 = start_process "/bin/echo" ["hello"] 1.0;
val r2 = #wait p2 ();
val _ = if #output r2 = "hello\n" then print "output OK\n" else raise Fail
  "output";
val classification = classify_result (RunFailure "no status")
  {exec_failed = #exec_failed r, killed = #killed r,
   deadline_expired = #deadline_expired r, truncated = #truncated r, complete
     = #complete r,
   status = #status r};
val _ = case classification of SzsTimeout => print "timeout classified\n"
          | _ => raise Fail "expired deadline was not a timeout";
