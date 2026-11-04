val finished = ref false;
val interrupted = ref false;
val t = Thread.fork (fn () =>
  ((let val p = start_process "/bin/sh" ["-c",
    "echo $$ > runner-interrupt.pid; exec sleep 20"] 5.0
    in ignore (#wait p ()) end)
   handle Thread.Interrupt => interrupted := true;
   finished := true), []);
val _ = OS.Process.sleep (Time.fromMilliseconds 300);
val _ = Thread.interrupt t;
fun await 0 = raise Fail "interrupt cleanup hung" | await n =
  if !finished then () else (OS.Process.sleep (Time.fromMilliseconds 20);
    await (n-1));
val _ = await 150;
val input = TextIO.openIn "runner-interrupt.pid";
val SOME line = TextIO.inputLine input;
val _ = TextIO.closeIn input;
val SOME pid = Int.fromString line;
val gone = ((Posix.Process.kill (Posix.Process.K_PROC (Posix.Process.wordToPid
  (SysWord.fromInt pid)), Posix.Signal.fromWord 0w0); false) handle OS.SysErr
  (_, SOME e) => OS.errorName e = "ESRCH");
val _ = if gone andalso !interrupted then print "interrupt reaped leader\n"
  else raise Fail "interrupt failed";
