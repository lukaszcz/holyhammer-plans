val timed_out =
  ((ignore (start_process "/bin/sleep" ["20"] 0.2); false)
   handle ProverStartTimeout duration => duration >= 0.2);
val _ = if timed_out then print "exec handshake timed out\n"
        else raise Fail "exec handshake timeout misclassified";
