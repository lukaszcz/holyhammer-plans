val config : prover_config = {name = "fixture", version_args = ["--version"],
  parse_version = SOME, tested_versions = ["v1"]};
val started = Time.now ();
val job = probe_async config 0.3 false;
val answer = #wait job ();
val _ = if not (Option.isSome answer) andalso
           Time.toReal (Time.- (Time.now (), started)) < 1.5 andalso
           !owned_slots = 1
        then print "blocked discovery returned by deadline\n"
        else raise Fail "blocked discovery did not release caller";
