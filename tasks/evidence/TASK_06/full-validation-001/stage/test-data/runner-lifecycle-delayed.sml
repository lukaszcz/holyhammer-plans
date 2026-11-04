val p = start_process "/bin/sh"
  ["-c", "setsid sh -c 'sleep 1; echo late' & exit 0"] 0.3;
val r = #wait p ();
val result = classify_result (RunFailure "no status")
  {exec_failed = #exec_failed r, killed = #killed r,
   deadline_expired = #deadline_expired r, truncated = #truncated r, complete
     = #complete r,
   status = #status r};
val _ = case result of SzsTimeout => print "delayed output timed out\n"
          | _ => raise Fail "delayed output did not time out";
