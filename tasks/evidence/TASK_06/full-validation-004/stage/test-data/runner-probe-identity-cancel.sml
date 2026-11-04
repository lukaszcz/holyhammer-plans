val started = Time.now ();
val job = identity_async "prover" 5.0;
fun await _ 0 = raise Fail "identity fingerprint did not start"
  | await pred n = if pred () then () else
      (OS.Process.sleep (Time.fromMilliseconds 10); await pred (n-1));
val _ = await (fn () => OS.FileSys.access ("hash-ready", [])) 200;
val _ = #kill job ();
val answer = #wait job ();
val _ = if not (Option.isSome answer) andalso
           Time.toReal (Time.- (Time.now (), started)) < 2.0
        then print "identity hash cancelled\n" else raise Fail
          "identity blocked";
