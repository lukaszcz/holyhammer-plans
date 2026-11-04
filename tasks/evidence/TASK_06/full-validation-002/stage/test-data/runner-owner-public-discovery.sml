val config : prover_config =
  {name = "fixture", version_args = ["--version"], parse_version = SOME,
   tested_versions = ["v1"], mk_command = fn path => fn _ => (path, []),
   parse_output = fn _ => (RunFailure "no status", NONE)};
val started = Time.now ();
val _ = test_call config;
val _ = if Time.toReal (Time.- (Time.now (), started)) < 1.5 andalso
           !owned_slots = 1
        then print "public blocked discovery was bounded\n"
        else raise Fail "public discovery did not return by deadline";
