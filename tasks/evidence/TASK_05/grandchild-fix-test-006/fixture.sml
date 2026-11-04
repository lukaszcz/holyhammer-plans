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
   proof that a process has stopped.  Like the fixture's signal-zero check,
   this PID-based observation cannot exclude PID reuse. *)
fun proc_stat_zombie pid_text text =
  let
    val prefix = pid_text ^ " ("
    fun decimal s =
      size s > 0 andalso List.all Char.isDigit (String.explode s)
    fun integer s =
      decimal s orelse
      (size s > 1 andalso String.sub (s, 0) = #"-" andalso
       decimal (String.extract (s, 1, NONE)))
    fun find i =
      if i < size prefix then false
      else if String.sub (text, i) = #")" then
        let
          val fields = String.tokens Char.isSpace
            (String.extract (text, i + 1, NONE))
        in
          case fields of
              "Z" :: rest => i + 3 < size text andalso
                String.sub (text, i + 1) = #" " andalso
                String.sub (text, i + 2) = #"Z" andalso
                String.sub (text, i + 3) = #" " andalso
                length rest >= 19 andalso
                List.all integer (List.take (rest, 19))
            | _ => false
        end
      else find (i - 1)
  in
    decimal pid_text andalso String.isPrefix prefix text andalso
    find (size text - 1)
  end

fun process_not_running pid =
  process_is_gone pid orelse
  (let val pid_text = SysWord.fmt StringCvt.DEC (Posix.Process.pidToWord pid)
    in case read_lines ("/proc/" ^ pid_text ^ "/stat") of
        line :: _ => proc_stat_zombie pid_text line
      | [] => false
    end
   handle IO.Io _ => false | OS.SysErr _ => false)

val args = CommandLine.arguments ();
fun pid s = Posix.Process.wordToPid (SysWord.fromInt (valOf (Int.fromString s)));
val zombie = pid (List.nth (args, 2)); val live = pid (List.nth (args, 3));
val fields = String.concat (List.tabulate (19, fn _ => " 1"));
val _ = if process_not_running zombie andalso not (process_is_gone zombie)
        andalso not (process_not_running live)
        andalso proc_stat_zombie "123" ("123 (a ) name) Z" ^ fields)
        andalso not (proc_stat_zombie "123" ("124 (name) Z" ^ fields))
        andalso not (proc_stat_zombie "123" ("garbage) Z" ^ fields))
        andalso not (proc_stat_zombie "123" ("123 (name)Z" ^ fields))
        andalso not (proc_stat_zombie "123" "123 (name) Z 1")
        andalso not (proc_stat_zombie "123" ("123 (name) S" ^ fields))
        then print "PASS: zombie stopped; live and malformed rejected\n"
        else raise Fail "process state";
