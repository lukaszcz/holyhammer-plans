val p = start_process "/bin/sh"
  ["-c",
    "printf '%s\\n' '# SZS status Theorem' 'fof(axiom_part,axiom,\
    \p).'; kill -TERM $$"] 2.0;
val r = #wait p ();
val fields = {complete = #complete r, killed = #killed r,
              deadline_expired = #deadline_expired r,
              truncated = #truncated r, status = #status r};
val signalled = case #status r of Posix.Process.W_SIGNALED _ => true | _ =>
  false;
val _ = if #complete r andalso not (#killed r) andalso
           not (#deadline_expired r) andalso signalled andalso
           complete_axioms fields (SOME ["axiom_part"]) = NONE
        then print "signal proof axioms suppressed\n"
        else raise Fail "signal proof was not rejected";
val normal_nonzero = {complete = true, killed = false,
                      deadline_expired = false, truncated = false,
                      status = Posix.Process.W_EXITSTATUS 0w1};
val _ = if complete_axioms normal_nonzero (SOME ["axiom_part"]) = NONE
        then () else raise Fail "nonzero exit retained partial axioms";
