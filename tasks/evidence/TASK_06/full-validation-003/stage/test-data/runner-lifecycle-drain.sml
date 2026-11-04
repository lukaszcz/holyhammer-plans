val p = start_process "/bin/sh"
  ["-c", "printf '%% SZS status Theorem\\n'; yes filling"] 0.3;
val r = #wait p ();
val _ = if String.isSubstring "% SZS status Theorem" (#output r)
           andalso #time r < 1.5
        then print "queued status retained\n"
        else raise Fail "queued status lost or drain unbounded";
