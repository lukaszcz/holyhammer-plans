fun count_fds () =
  let
    val dir = OS.FileSys.openDir "/proc/self/fd"
    fun count n =
      case OS.FileSys.readDir dir of NONE => n | SOME _ => count (n + 1)
    val result = count 0 before OS.FileSys.closeDir dir
  in result end;
val original_fds = count_fds ();
val _ = (ignore (start_process "/bin/sh" ["-c",
  "echo $$ > runner-fault.pid; exec sleep 20"] 3.0); raise Fail
  "missing failure") handle Fail "injected watchdog fork failure" => ();
val input = TextIO.openIn "runner-fault.pid";
val SOME line = TextIO.inputLine input;
val _ = TextIO.closeIn input;
val SOME pid = Int.fromString line;
val gone = ((Posix.Process.kill (Posix.Process.K_PROC (Posix.Process.wordToPid
  (SysWord.fromInt pid)), Posix.Signal.fromWord 0w0); false) handle OS.SysErr
  (_, SOME e) => OS.errorName e = "ESRCH");
val _ = if gone then print "setup failure reaped leader\n" else raise Fail
  "leader survived";

val _ = if count_fds () = original_fds then () else raise Fail "fd leak";
