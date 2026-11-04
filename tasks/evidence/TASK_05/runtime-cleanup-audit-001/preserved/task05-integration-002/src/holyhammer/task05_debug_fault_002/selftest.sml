(* Instrumented derivative only. The production hhProver API is unchanged. *)
open testutils
fun required name = case OS.Process.getEnv name of
    SOME value => value | NONE => raise Fail ("missing " ^ name)
val root = required "HH_DEBUG_FAULT_DIR"
val mode = required "HH_DEBUG_FAULT_MODE"
val config : hhProver.prover_config =
  {name = "fault", exec_names = ["/bin/echo"], env_var = "HH_FAULT_EXEC",
   version_args = ["--version"], parse_version = fn _ => SOME "test",
   tested_versions = ["test"], supported_formats = ["fof"],
   mk_command = fn executable => fn _ => (executable, ["complete-output"]),
   parse_output = fn _ => (hhProver.SzsTheorem, NONE), mono_instances = NONE,
   slices = fn () => [], legacy = true}
val request : hhProver.run_request =
  {timeout = 5, format = "fof", problem = "unused", extra = [],
   debug_dir = SOME root}
val _ = hhDebugFault.configure mode
val outcome = ref (NONE : unit Exn.result option)
val thread = Thread.fork (fn () =>
  let
    val _ = Thread.setAttributes
      [Thread.InterruptState Thread.InterruptAsynchOnce]
    val result = Exn.capture (fn () =>
      (ignore (hhProver.run config request); Thread.testInterrupt ())) ()
  in outcome := SOME result end, [])
val deadline = Time.+ (Time.now (), Time.fromSeconds 20)
fun wait predicate =
  if predicate () then true
  else if Time.>= (Time.now (), deadline) then false
  else (OS.Process.sleep (Time.fromMilliseconds 10); wait predicate)
val interrupted = List.exists (fn x => mode = x)
  ["before", "reserved", "writing", "written"]
fun barrier_failure result = case result of
    SOME (Exn.Exn error) =>
      raise Fail ("fault worker raised before barrier: " ^
                  General.exnMessage error)
  | SOME _ => raise Fail "fault worker returned before barrier"
  | NONE => raise Fail "fault barrier was not reached"
val _ = if interrupted then
  if wait (fn () => hhDebugFault.seen () orelse not (Thread.isActive thread))
     andalso hhDebugFault.seen () then
    (hhDebugFault.interrupt_owner ();
     if mode = "before" andalso not (wait hhDebugFault.ack) then
       die "interrupt was not acknowledged at barrier"
     else hhDebugFault.release ())
  else barrier_failure (!outcome)
  else ()
val _ = if wait (fn () => not (Thread.isActive thread)) then ()
        else die "fault worker did not terminate"
val dir = OS.FileSys.openDir root
fun files acc = case OS.FileSys.readDir dir of
    NONE => rev acc
  | SOME name => files (if String.isPrefix "fault-" name then name :: acc
                        else acc)
val outputs = files []
val _ = OS.FileSys.closeDir dir
fun contents name = let
  val input = TextIO.openIn (OS.Path.concat (root, name))
  in TextIO.inputAll input before TextIO.closeIn input end
val _ = tprint ("instrumented debug fault " ^ mode)
val _ = case (!outcome, mode, outputs) of
    (SOME (Exn.Exn Interrupt), "before", []) => OK ()
  | (SOME (Exn.Exn (Fail message)), "writefail", []) =>
      if message = "injected debug write failure" then OK () else die message
  | (SOME (Exn.Exn (Fail message)), "closefail", []) =>
      if message = "injected debug close failure" then OK () else die message
  | (SOME (Exn.Exn Interrupt), _, [name]) =>
      if interrupted andalso contents name = "complete-output\n" then OK ()
      else die "interrupt left partial output"
  | _ => die "unexpected fault result or output"
