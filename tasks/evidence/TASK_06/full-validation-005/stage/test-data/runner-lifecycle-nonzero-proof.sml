val p = start_process "/bin/sh"
  ["-c",
    "printf '%s\\n' '# SZS status Theorem' 'fof(axiom_part,axiom,\
    \p).'; exit 1"] 2.0;
val r = #wait p ();
val fields = {complete = #complete r, killed = #killed r,
              deadline_expired = #deadline_expired r,
              truncated = #truncated r, status = #status r};
val _ = if #complete r andalso #status r = Posix.Process.W_EXITSTATUS 0w1
           andalso complete_axioms fields (SOME ["axiom_part"]) = NONE
        then print "nonzero proof axioms suppressed\n"
        else raise Fail "nonzero exit retained partial axioms";
