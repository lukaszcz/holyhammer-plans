fun config parser : prover_config =
  {name = "z3", version_args = ["--version"], parse_version = SOME,
   tested_versions = ["v1"], mk_command = fn path => fn _ => (path, []),
   parse_output = parser};
val builtin = config parse_z3;
val custom = config (fn _ => (SzsTheorem, SOME []));
val request : run_request =
  {timeout = 2, format = "fof", problem = "", extra = [], debug_dir = NONE};
val descriptor : probe_info =
  {path = test_executable, version = SOME "v1", tested = true,
   identity = NONE};
val args = ["-tptp", "DISPLAY_UNSAT_CORE=true", "ELIM_QUANTIFIERS=true",
            "PULL_NESTED_QUANTIFIERS=true", "-T:2", "problem-reject.p"];
val success_args =
  ["-tptp", "DISPLAY_UNSAT_CORE=true", "ELIM_QUANTIFIERS=true",
   "PULL_NESTED_QUANTIFIERS=true", "-T:2", "problem-ok.p"];
val failed = #wait (run_async_command builtin descriptor request
                     (test_executable, args)) ();
val frontend = #wait (run_async_command custom descriptor request
                       (test_executable, ["-c", "problem.p"])) ();
val custom_success = #wait (run_async_command custom descriptor request
                     (test_executable, success_args)) ();
val custom_rejection = #wait (run_async_command custom descriptor request
                               (test_executable, args)) ();
fun result_for message =
  #wait (run_async_command (config (fn _ => (RunFailure message, NONE)))
         descriptor request (test_executable, args)) ();
val custom_failure = result_for "custom explicit failure";
val custom_same = result_for "Z3 executable does not support TPTP input";
val generic_failure = result_for "no SZS status";
val _ = if #szs custom_failure = RunFailure "custom explicit failure" andalso
           #szs custom_same =
             RunFailure "Z3 executable does not support TPTP input" andalso
           #szs generic_failure =
             RunFailure "prover exited unsuccessfully" andalso
           #szs custom_rejection = SzsTheorem andalso
           #szs failed =
             RunFailure "Z3 executable does not support TPTP input" andalso
           #szs frontend = SzsTheorem andalso
           #szs custom_success = SzsTheorem
        then print "Z3 capability checks passed\n"
        else raise Fail "Z3 capability classification failed";
