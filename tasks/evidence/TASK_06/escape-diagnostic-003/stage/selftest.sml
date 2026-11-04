open HolKernel boolLib;
val e = valOf (hhProver.lookup "e");
fun fake_config name exec_name args parser : hhProver.prover_config =
  {name = name, exec_names = [exec_name], env_var = "",
   version_args = ["--version"], parse_version = fn _ => SOME "test",
   tested_versions = ["test"], supported_formats = ["fof"],
   mk_command = fn executable => fn _ => (executable, args),
   parse_output = parser, mono_instances = NONE,
   slices = fn () => [],
   legacy = false}


fun diagnose () =
  let
    val escaped = fake_config "runner-escaped" "/bin/sh"
      ["-c", "setsid sh -c 'echo escaped; sleep 5' & exit 0"]
      (#parse_output e)
    val escaped_dir = OS.FileSys.tmpName ()
    val _ = OS.FileSys.remove escaped_dir
    val escaped_request : hhProver.run_request =
      {timeout = 0, format = "fof", problem = "unused", extra = [],
       debug_dir = SOME escaped_dir}
    val escaped_result = hhProver.run escaped escaped_request
    val input = TextIO.openIn (#output_file escaped_result)
    val escaped_output = TextIO.inputAll input
    val _ = TextIO.closeIn input
    val _ = print ("RESULT time=" ^ Real.toString (#time escaped_result) ^
      " szs=" ^ hhProver.szs_name (#szs escaped_result) ^
      " output=" ^ String.toString escaped_output ^ "\n")
  in () end
val _ = diagnose ();
