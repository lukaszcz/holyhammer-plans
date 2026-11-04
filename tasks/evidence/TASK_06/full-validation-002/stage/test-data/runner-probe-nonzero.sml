val config : prover_config = {name = "fixture", version_args = ["--version"],
  parse_version = SOME, tested_versions = ["v1"]};
val job = probe_async config 2.0 false;
val answer = #wait job ();
val _ = case answer of
    SOME {version = SOME "v1\n", tested = true, ...} => print
      "nonzero version parsed\n"
  | _ => raise Fail "nonzero version was discarded";
