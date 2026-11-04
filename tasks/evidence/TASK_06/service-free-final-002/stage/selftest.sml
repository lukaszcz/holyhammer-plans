open HolKernel boolLib;
val _ = new_theory "task06_resolver_final";
fun expect msg ok = if ok then print (msg ^ " OK\n") else raise Fail msg;
fun join a b = OS.Path.concat (a, b)

fun write_file path contents =
  let
    val output = TextIO.openOut path
    val _ = TextIO.output (output, contents)
  in
    TextIO.closeOut output
  end

fun is_dir path = OS.FileSys.isDir path handle OS.SysErr _ => false

val mkdir = hhConfig.ensure_dir
val mkdirs = hhConfig.ensure_dir

fun remove_tree path =
  (if OS.FileSys.isLink path then OS.FileSys.remove path
  else if OS.FileSys.isDir path then
    let
      val stream = OS.FileSys.openDir path
      fun loop () =
        case OS.FileSys.readDir stream of
            NONE => ()
          | SOME name => (remove_tree (join path name); loop ())
      val result = Exn.capture loop ()
      val closed = Exn.capture OS.FileSys.closeDir stream
      val _ = case (result, closed) of
          (Exn.Res (), Exn.Res ()) => ()
        | (Exn.Exn error, _) => Exn.reraise error
        | (_, Exn.Exn error) => Exn.reraise error
    in
      OS.FileSys.rmDir path
    end
  else OS.FileSys.remove path)
  handle (error as OS.SysErr (_, SOME code)) =>
    if OS.errorName code = "ENOENT" then () else raise error

val schedule_printer = "/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task05-integration-002/src/holyhammer/test-data/runner-print-e.sh";
fun fixture_slice name extra size : hhProver.slice =
  {prover = name, format = "fof", type_enc = "", lam_trans = "",
   nfacts = 0, filter = "none", extra_opts = extra, slice_size = size}

fun printer_config name slices note parser : hhProver.prover_config =
  {name = name, exec_names = [schedule_printer], env_var = "",
   version_args = ["--version"], parse_version = fn _ => SOME "test",
   tested_versions = ["test"], supported_formats = ["fof"],
   mk_command = fn executable => fn request =>
     (note request; (executable, #extra request)),
   parse_output = parser, mono_instances = NONE,
   slices = fn () => slices, legacy = false}

fun fixture_options provers slices cores timeout max_proofs cache cache_dir
    debug_dir : hhConfig.hh_options =
  {timeout = timeout, max_proofs = max_proofs, provers = provers,
   slices = slices, cores = cores, filter = "none", max_facts = NONE,
   format = "", type_enc = "", lam_trans = "", mono_iters = 3,
   mono_instances = NONE, minimize = true, preplay_timeout = 1.0,
   minimize_timeout = 1.0,
   cache = cache, cache_dir = cache_dir, cache_max_entries = 100,
   debug_dir = debug_dir}

fun without_minimization (options : hhConfig.hh_options)
    : hhConfig.hh_options =
  {timeout = #timeout options, max_proofs = #max_proofs options,
   provers = #provers options, slices = #slices options,
   cores = #cores options, filter = #filter options,
   max_facts = #max_facts options, format = #format options,
   type_enc = #type_enc options, lam_trans = #lam_trans options,
   mono_iters = #mono_iters options, mono_instances = #mono_instances options,
   minimize = false, preplay_timeout = #preplay_timeout options,
   minimize_timeout = #minimize_timeout options, cache = #cache options,
   cache_dir = #cache_dir options,
   cache_max_entries = #cache_max_entries options,
   debug_dir = #debug_dir options}

fun test_schedule_supplied_resolver () =
  let
    val name = "hh-schedule-supplied-resolver"
    val premise = "boolTheory.TRUTH"
    val slice = fixture_slice name ["0", "schedule-truth.out"] 1
    val config = printer_config name [slice] (fn _ => ())
      (fn _ => (hhProver.SzsTheorem, SOME [premise]))
    val _ = hhProver.register config
    val options = without_minimization
      (fixture_options [name] 1 1 5 1 false "" NONE)
    val root = hhSchedule.new_problem_dir (hhConfig.state_dir ())
    val requests = ref ([] : string list list)
    fun resolve names =
      (requests := names :: !requests;
       map (fn n => if n = premise then (n, boolTheory.TRUTH)
                    else raise Fail "unexpected resolver request") names)
    val result = hhSchedule.run_in_resolved root
      {options = options, goal = ([], boolSyntax.T),
       rankings = [("none", [premise])], resolve = resolve, progress = NONE}
    val _ = expect "supplied resolver exports and replays without a service"
      (#stopped result = hhSchedule.MaxProofs andalso
       length (#suggestions result) = 1 andalso
       !requests = [[premise]])
  in
    remove_tree root
  end


val _ = test_schedule_supplied_resolver ();
