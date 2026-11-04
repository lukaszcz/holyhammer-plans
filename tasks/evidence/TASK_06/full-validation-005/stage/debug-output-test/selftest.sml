open testutils

fun required name =
  case OS.Process.getEnv name of SOME x => x
    | NONE => raise Fail ("missing environment variable " ^ name)

val root = required "HH_DEBUG_TEST_DIR"
val id = required "HH_DEBUG_TEST_ID"
val failure_test = OS.Process.getEnv "HH_DEBUG_FAILURE" = SOME "1"
val ready = OS.Path.concat (root, "ready-" ^ id)
val start = OS.Path.concat (root, "start")
val _ = if failure_test then () else
  let val out = TextIO.openOut ready in TextIO.closeOut out end
val deadline = Time.+ (Time.now (), Time.fromSeconds 30)
fun wait () =
  if OS.FileSys.access (start, []) then ()
  else if Time.>= (Time.now (), deadline) then die "barrier timeout"
  else (OS.Process.sleep (Time.fromMilliseconds 10); wait ())
val _ = if failure_test then () else wait ()
val config : hhProver.prover_config =
  {name = "writer", exec_names = ["/bin/echo"], env_var = "HH_TEST_WRITER",
   version_args = ["--version"], parse_version = fn _ => SOME "test",
   tested_versions = ["test"], supported_formats = ["fof"],
   mk_command = fn executable => fn _ => (executable, ["writer-" ^ id]),
   parse_output = fn _ => (hhProver.SzsTheorem, NONE), mono_instances = NONE,
   slices = fn () => [], legacy = true}
val request : hhProver.run_request =
  {timeout = 10, format = "fof", problem = "", extra = [],
   debug_dir = SOME root}
val _ = if failure_test then
  let
    val failed =
      case #szs (hhProver.run config request) of
        hhProver.RunFailure _ => true
      | _ => false
    val dir = OS.FileSys.openDir root
    fun has_output () =
      case OS.FileSys.readDir dir of
        NONE => false
      | SOME n => String.isPrefix "writer-" n orelse has_output ()
    val leftover = has_output ()
    val _ = OS.FileSys.closeDir dir
    val _ = tprint "failed debug write removes its reservation"
  in
    if failed andalso not leftover then OK () else die "cleanup failed"
  end
else
  let
    val result = hhProver.run config request
    val _ = tprint "debug output was reserved"
  in
    if #szs result = hhProver.SzsTheorem andalso #output_file result <> ""
    then OK () else die "writer failed"
  end
