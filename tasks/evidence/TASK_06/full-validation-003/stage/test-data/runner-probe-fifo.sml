val started = Time.now ();
val job = identity_async "prover" 1.0;
val answer = #wait job ();
val _ = if not (Option.isSome answer) andalso
           Time.toReal (Time.- (Time.now (), started)) < 2.0
        then print "fifo rejected\n" else raise Fail "fifo fingerprint blocked";
