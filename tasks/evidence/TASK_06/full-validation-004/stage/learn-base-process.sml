(* Headless entry point used by tools/hammer-learn-base.  The command
   implementation remains a compiled HolyHammer module so hhEval can call
   the same interface without shelling out. *)
fun main () = hhLearnBaseCommand.main (CommandLine.arguments())
