val config : prover_config =
  {name = "fixture", version_args = ["--version"], parse_version = SOME,
   tested_versions = ["v1"], mk_command = fn path => fn _ => (path, []),
   parse_output = fn _ => (SzsTheorem, SOME [])};
val request : run_request =
  {timeout = 0, format = "fof", problem = "", extra = [], debug_dir = SOME "."};
val descriptor : probe_info =
  {path = test_executable, version = SOME "v1", tested = true, identity = NONE};
val started = Time.now ();
val result = #wait (run_async_command config descriptor request
                    (test_executable, [])) ();
val _ = if #szs result = SzsTheorem andalso #output_file result = "debug"
           andalso Time.toReal (Time.- (Time.now (), started)) >= 3.0
        then print "slow debug output preserved completed theorem\n"
        else raise Fail "post-process debug output was timed out";
