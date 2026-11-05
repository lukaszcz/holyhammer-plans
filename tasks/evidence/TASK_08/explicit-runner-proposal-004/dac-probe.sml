(* Diagnostic only: report capabilities after the actual HOL executable loads. *)
val task07_status = TextIO.openIn "/proc/self/status";
fun task07_caps () =
  case TextIO.inputLine task07_status of
      NONE => TextIO.closeIn task07_status
    | SOME line =>
        (if String.isPrefix "CapEff:" line orelse String.isPrefix "CapBnd:" line
         then print ("TASK07 HOL " ^ line) else ();
         task07_caps ());
val _ = task07_caps ();
