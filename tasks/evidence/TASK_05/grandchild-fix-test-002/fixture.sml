fun read_lines path =
  let
    val input = TextIO.openIn path
    fun loop lines =
      case TextIO.inputLine input of
          NONE => List.rev lines
        | SOME line => loop (line :: lines)
    val lines = loop []
    val _ = TextIO.closeIn input
  in
    lines
  end

fun process_is_gone pid =
  let
    val signal_zero = Posix.Signal.fromWord 0w0
  in
    ((Posix.Process.kill (Posix.Process.K_PROC pid, signal_zero); false)
     handle OS.SysErr (_, SOME error) => OS.errorName error = "ESRCH")
  end

(* A killed descendant can remain a zombie until an external subreaper waits
   for it.  /proc is optional; unreadable or malformed data never counts as
   proof that a process has stopped. *)
fun proc_stat_zombie text =
  let
    fun find i =
      if i < 0 then false
      else if String.sub (text, i) = #")" then
        i + 3 < size text andalso String.sub (text, i + 1) = #" " andalso
        String.sub (text, i + 2) = #"Z" andalso
        String.sub (text, i + 3) = #" "
      else find (i - 1)
  in
    find (size text - 1)
  end

fun process_not_running pid =
  process_is_gone pid orelse
  ((case read_lines ("/proc/" ^
       SysWord.fmt StringCvt.DEC (Posix.Process.pidToWord pid) ^ "/stat") of
        line :: _ => proc_stat_zombie line
      | [] => false)
   handle IO.Io _ => false | OS.SysErr _ => false)

val args = CommandLine.arguments ();
fun pid s = Posix.Process.wordToPid (SysWord.fromInt (valOf (Int.fromString s)));
val zombie = pid (List.nth (args, 0));
val live = pid (List.nth (args, 1));
val _ = if process_not_running zombie andalso not (process_is_gone zombie)
        andalso not (process_not_running live)
        andalso proc_stat_zombie "123 (a ) name) Z 1 2"
        andalso not (proc_stat_zombie "123 (name) S 1 2")
        andalso not (proc_stat_zombie "malformed")
        then print "PASS: zombie stopped; live process retained\n"
        else raise Fail "process state";
