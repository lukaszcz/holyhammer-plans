val config : prover_config = {name = "fixture", version_args = ["--version"],
  parse_version = SOME, tested_versions = ["v1"]};
val started = Time.now ();
val job = probe_async config 5.0 false;
fun await _ 0 = raise Fail "version probe did not start"
  | await pred n = if pred () then () else
      (OS.Process.sleep (Time.fromMilliseconds 10); await pred (n-1));
val _ = await (fn () => OS.FileSys.access ("probe-ready", [])) 200;
val _ = #kill job ();
val answer = #wait job ();
val _ = if not (Option.isSome answer) andalso
           Time.toReal (Time.- (Time.now (), started)) < 2.0
        then print "running version probe cancelled\n"
        else raise Fail "version probe cancellation failed";
