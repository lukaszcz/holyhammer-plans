fun main () =
  (hhPhase4Preflight.main (CommandLine.arguments ())
   handle error =>
     (TextIO.output (TextIO.stdErr,
        "phase4-process: " ^ General.exnMessage error ^ "\n");
      OS.Process.exit OS.Process.failure))
