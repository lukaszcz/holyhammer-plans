val config : prover_config =
  {name = "fixture", version_args = ["--version"], parse_version = SOME,
   tested_versions = ["v1"], mk_command = fn path => fn _ => (path, []),
   parse_output = fn _ => (RunFailure "no status", NONE)};
val request : run_request =
  {timeout = 5, format = "fof", problem = "", extra = [], debug_dir = NONE};
val descriptor : probe_info =
  {path = test_executable, version = SOME "v1", tested = true, identity = NONE};
val started = Time.now ();
val job = run_async_command config descriptor request (test_executable, []);
fun await _ 0 = raise Fail "prover did not enter exec handshake"
  | await pred n = if pred () then () else
      (OS.Process.sleep (Time.fromMilliseconds 10); await pred (n-1));
val _ = await (fn () => OS.FileSys.access ("probe-ready", [])) 200;
val _ = #kill job ();
val answer = #wait job ();
val _ = if #szs answer = SzsTimeout andalso
           Time.toReal (Time.- (Time.now (), started)) < 2.0
        then print "prover startup cancelled\n"
        else raise Fail "prover startup cancellation failed";
