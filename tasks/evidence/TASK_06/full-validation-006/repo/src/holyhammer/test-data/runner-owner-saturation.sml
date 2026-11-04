val config : prover_config =
  {name = "saturation", version_args = ["--version"], parse_version = SOME,
   tested_versions = ["v1"], mk_command = fn path => fn _ => (path, []),
   parse_output = fn _ => (SzsTheorem, SOME [])};
val request : run_request =
  {timeout = 2, format = "fof", problem = "", extra = [], debug_dir = NONE};
val reserved = List.tabulate (63, fn _ => acquire_owned_slot ());
val _ = if List.all (fn b => b) reserved then () else raise Fail "reservation";
val result = #wait (run_async config request) ();
val _ = if #szs result = SzsTheorem andalso !owned_slots = 63 then ()
        else raise Fail "probe-to-run admission failed";
val _ = List.app (fn _ => release_owned_slot ()) reserved;
val _ = if !owned_slots = 0 then print "saturated probe run completed\n"
        else raise Fail "reservation leak";
