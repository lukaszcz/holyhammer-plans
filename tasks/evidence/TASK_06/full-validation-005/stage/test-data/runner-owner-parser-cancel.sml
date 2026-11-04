val config : prover_config =
  {name = "fixture", version_args = ["--version"], parse_version = SOME,
   tested_versions = ["v1"], mk_command = fn path => fn _ => (path, []),
   parse_output = fn _ =>
     (let val marker = TextIO.openOut "parser-ready"
      in TextIO.closeOut marker end;
      OS.Process.sleep (Time.fromSeconds 3); (SzsTheorem, SOME []))};
val request : run_request =
  {timeout = 0, format = "fof", problem = "", extra = [], debug_dir = NONE};
val descriptor : probe_info =
  {path = test_executable, version = SOME "v1", tested = true, identity = NONE};
val job = run_async_command config descriptor request (test_executable, []);
fun await _ 0 = raise Fail "parser cancellation test timed out"
  | await pred n = if pred () then () else
      (OS.Process.sleep (Time.fromMilliseconds 10); await pred (n-1));
val _ = await (fn () => OS.FileSys.access ("parser-ready", [])) 200;
val started = Time.now ();
val _ = #kill job ();
val result = #wait job ();
val _ = if #szs result = SzsTimeout andalso
           Time.toReal (Time.- (Time.now (), started)) < 2.0 andalso
           !owned_slots = 1 then ()
        else raise Fail "post-process cancellation did not return boundedly";
val _ = await (fn () => !owned_slots = 0) 400;
val _ = print "post-process cancellation retained owner\n";
