val p = start_process "/bin/sh"
  ["-c",
    "printf '%s\\n' '# SZS status Theorem' 'fof(axiom_part,axiom,\
    \p).'; exec sleep 20"] 0.3;
val r = #wait p ();
val result = classify_result SzsTheorem
  {exec_failed = #exec_failed r, killed = #killed r,
   deadline_expired = #deadline_expired r, truncated = #truncated r,
   complete = #complete r, status = #status r};
val ax = complete_axioms
  {complete = #complete r, killed = #killed r,
   deadline_expired = #deadline_expired r, truncated = #truncated r,
   status = #status r}
  (SOME ["axiom_part"]);
val _ = if #complete r andalso #killed r andalso #deadline_expired r
           andalso result = SzsTheorem andalso ax = NONE
        then print "killed proof axioms suppressed despite EOF\n"
        else raise Fail "killed proof was not rejected";
