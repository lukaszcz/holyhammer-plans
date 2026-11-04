val finished = ref false;
val interrupted = ref false;
val t = Thread.fork (fn () =>
  ((Thread.setAttributes [Thread.InterruptState Thread.InterruptAsynch];
    ignore (start_process "/bin/sh"
      ["-c", "echo $$ > runner-handoff-pid; exec sleep 20"] 0.5))
   handle Thread.Interrupt => interrupted := true;
   finished := true), []);
fun wait_for _ 0 = raise Fail "handoff test timed out"
  | wait_for pred n = if pred () then () else
      (OS.Process.sleep (Time.fromMilliseconds 20); wait_for pred (n-1));
val _ = wait_for (fn () => OS.FileSys.access ("runner-handoff-marker", [])) 100;
val _ = Thread.interrupt t;
val _ = wait_for (fn () => !finished) 100;
val _ = if !interrupted then () else raise Fail "interrupt was not delivered";
val input = TextIO.openIn "runner-handoff-pid";
val SOME line = TextIO.inputLine input;
val _ = TextIO.closeIn input;
val SOME pid = Int.fromString line;
fun gone () =
  ((Posix.Process.kill
      (Posix.Process.K_PROC (Posix.Process.wordToPid (SysWord.fromInt pid)),
       Posix.Signal.fromWord 0w0); false)
   handle OS.SysErr (_, SOME e) => OS.errorName e = "ESRCH");
val _ = wait_for gone 150;
val _ = print "asynchronous handoff interrupt reaped child\n";
