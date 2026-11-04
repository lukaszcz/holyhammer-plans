open HolKernel boolTheory hhLearnBaseFixtureTheory

fun join left right = OS.Path.concat (left, right)
fun write path text =
  let val output = TextIO.openOut path
  in TextIO.output (output, text); TextIO.closeOut output end
fun readable path = OS.FileSys.access (path, [OS.FileSys.A_READ])
  handle OS.SysErr _ => false
fun wait deadline path =
  if readable path then true
  else if Time.> (Time.now (), deadline) then false
  else (OS.Process.sleep (Time.fromMilliseconds 20); wait deadline path)

fun run () =
  case (OS.Process.getEnv "HHBASE_ROOT", OS.Process.getEnv "HHBASE_CONTROL",
        OS.Process.getEnv "HHBASE_THEORY", OS.Process.getEnv "HHBASE_EXTRA") of
      (SOME root, SOME control, SOME theory, SOME extra) =>
        let
          val _ = if extra = "-" then () else
            (Feedback.quiet_messages Theory.new_theory "hhLearnBaseProcess";
             Theory.new_constant (extra, Type.bool))
          val _ = write (join control ("ready-" ^ theory ^ "-" ^ extra))
            "ready"
          val released = wait (Time.+ (Time.now (), Time.fromSeconds 15))
            (join control "go")
          val generated = if released then SOME (hhLearnBase.generate
            {context = Context.snapshot (), theories = [theory],
             output_root = root}) else NONE
          val _ = case generated of NONE => () | SOME value => List.app
            (fn hhLearnBase.Failed {reason, ...} =>
                  TextIO.output (TextIO.stdErr, reason ^ "\n")
              | _ => ()) (#statuses value)
        in case generated of SOME value => #complete value | NONE => false end
    | _ => false

val result = hhSelftestDirectory.with_child_directory run

val _ = OS.Process.exit
  (if result then OS.Process.success else OS.Process.failure)
