val p = start_process "/bin/sh" ["-c", "exec sleep 20"] 3.0;
val failed = ((ignore (#wait p ()); false)
              handle ProverReadFailure (OS.SysErr ("injected reader failure",
                _)) => true);
val _ = if failed then print "reader error propagated\n"
        else raise Fail "reader error was swallowed";
