val _ = (ignore (start_process "/bin/sh"
  ["-c", "echo $$ > runner-boundary.pid; exec sleep 20"] 0.5);
  raise Fail "missing boundary failure")
  handle Fail "injected handoff failure" => ();
val input = TextIO.openIn "runner-boundary.pid";
val SOME line = TextIO.inputLine input;
val _ = TextIO.closeIn input;
val SOME pid = Int.fromString line;
fun gone () =
  ((Posix.Process.kill
      (Posix.Process.K_PROC (Posix.Process.wordToPid (SysWord.fromInt pid)),
       Posix.Signal.fromWord 0w0); false)
   handle OS.SysErr (_, SOME e) => OS.errorName e = "ESRCH");
fun await 0 = raise Fail "guardian did not reap abandoned child"
  | await n = if gone () then () else
      (OS.Process.sleep (Time.fromMilliseconds 20); await (n-1));
val _ = await 150;
val _ = print "guardian reaped abandoned child\n";
