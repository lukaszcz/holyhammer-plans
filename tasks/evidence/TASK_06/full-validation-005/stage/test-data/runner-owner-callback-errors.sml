fun config version_parser output_parser : prover_config =
  {name = "fixture", version_args = ["--version"],
   parse_version = version_parser, tested_versions = ["v1"],
   mk_command = fn path => fn _ => (path, []), parse_output = output_parser};
val good_output = fn _ => (SzsTheorem, SOME []);
val request : run_request =
  {timeout = 2, format = "fof", problem = "", extra = [], debug_dir = NONE};
fun fail_version _ = raise Fail "version parser failure";
fun interrupt_version _ = raise Thread.Interrupt;
val version_fail = ((ignore (probe (config fail_version good_output)); false)
                    handle Fail "version parser failure" => true);
val version_interrupt = ((ignore (probe (config interrupt_version
  good_output)); false)
                         handle Thread.Interrupt => true);
val descriptor : probe_info =
  {path = test_executable, version = SOME "v1", tested = true, identity = NONE};
fun try_output parser =
  let val job = run_async_command (config SOME parser) descriptor request
                  (test_executable, [])
  in ignore (#wait job ()) end;
val output_fail = ((try_output (fn _ => raise Fail "output parser failure");
  false)
                   handle Fail "output parser failure" => true);
val output_interrupt = ((try_output (fn _ => raise Thread.Interrupt); false)
                        handle Thread.Interrupt => true);
val repeated = run_async_command
  (config SOME (fn _ => raise Fail "repeated parser failure")) descriptor
    request
  (test_executable, []);
fun sees_failure () = ((ignore (#wait repeated ()); false)
                       handle Fail "repeated parser failure" => true);
val repeat_failures = sees_failure () andalso sees_failure ();
fun await 0 = raise Fail "worker slot not released"
  | await n = if !owned_slots = 0 then () else
      (OS.Process.sleep (Time.fromMilliseconds 10); await (n-1));
val _ = await 200;
val _ = if version_fail andalso version_interrupt andalso output_fail andalso
           output_interrupt andalso repeat_failures then print
             "callback exceptions propagated\n"
        else raise Fail "callback exception was swallowed";
