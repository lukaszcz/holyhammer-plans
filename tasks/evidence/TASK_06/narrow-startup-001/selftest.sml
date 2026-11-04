open HolKernel boolLib;
val _ = new_theory "task06_startup";
fun join a b = OS.Path.concat (a,b);
fun expect msg ok = if ok then print (msg ^ " OK\n") else raise Fail msg;
fun remove_tree _ = ();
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

fun wait_until deadline predicate =
  if predicate () then true
  else if Time.> (Time.now (), deadline) then false
  else
    (OS.Process.sleep (Time.fromMilliseconds 20);
     wait_until deadline predicate)

fun await_schedule_test message ready =
  let
    val deadline = Time.+ (Time.now (), Time.fromSeconds 10)
    fun loop () =
      if ready () then ()
      else if Time.compare (Time.now (), deadline) <> LESS then
        raise Fail message
      else (OS.Process.sleep (Time.fromMilliseconds 10); loop ())
  in
    loop ()
  end

(* Fault injection is confined to a separate instance of the production
   scheduler functor; no source rewriting or public mutable hook is needed. *)
exception StartupFailure
datatype startup_fault = FailAt of int | InterruptAt of int | PendingAt of int
val startup_fault = Synchronized.var "startup fault" (FailAt 1)
val startup_attempts = Synchronized.var "startup attempts" 0
val startup_children = Synchronized.var "startup children"
  ([] : Thread.thread list)
val startup_entered = Synchronized.var "startup entered" false
val startup_release = Synchronized.var "startup release" false
val startup_before_failure = ref (fn () => ())
fun startup_fork request =
  let
    val n = Synchronized.change_result startup_attempts
      (fn n => (n + 1, n + 1))
    val _ = case Synchronized.value startup_fault of
        FailAt target => if n <> target then () else
          ((!startup_before_failure) (); raise StartupFailure)
      | InterruptAt target => if n <> target then () else raise Interrupt
      | PendingAt target => if n <> target then () else
          (Synchronized.change startup_entered (fn _ => true);
           if wait_until (Time.+ (Time.now (), Time.fromSeconds 5))
                (fn () => Synchronized.value startup_release) then ()
           else raise Fail "startup interrupt gate was not released")
    val child = Thread.fork request
    val _ = Synchronized.change startup_children (fn rows => child :: rows)
  in child end
structure StartupSchedule :> hhSchedule =
  hhScheduleCore (val fork = startup_fork)


fun test_schedule_startup parser =
  let
    val name = "hh-task06-startup"
    val slices = [fixture_slice name ["1", "e-gave-up.out"] 1,
                  fixture_slice name ["1.0", "e-gave-up.out"] 1]
    val _ = hhProver.register
      (printer_config name slices (fn _ => ()) parser)
    val options = fixture_options [name] 2 2 1 1 false "" NONE
    fun trial label fault expected_attempts expected_children pending =
      let
        val root = hhSchedule.new_problem_dir (OS.FileSys.getDir ())
        val _ = Synchronized.change startup_fault (fn _ => fault)
        val _ = Synchronized.change startup_attempts (fn _ => 0)
        val _ = Synchronized.change startup_children (fn _ => [])
        val _ = Synchronized.change startup_entered (fn _ => false)
        val _ = Synchronized.change startup_release (fn _ => false)
        val _ = hhProver.reset_spawn_count ()
        (* At the third launch, prove a slice really started before failing.
           Cleanup must await that worker and the reconstruction child. *)
        val _ = startup_before_failure := (fn () =>
          if expected_children < 2 then () else
            await_schedule_test "partial launch never started a slice"
              (fn () => hhProver.spawn_count () > 0))
        val result = Synchronized.var "startup result" NONE
        val owner = Thread.fork (fn () =>
          let val outcome = Exn.capture (fn () => StartupSchedule.run_in root
                {options = options, goal = ([], boolSyntax.T),
                 rankings = [("none", [])], progress = SOME (fn _ => ())}) ()
          in Synchronized.change result (fn _ => SOME outcome) end,
          Thread_Attributes.convert_attributes
            Thread_Attributes.private_interrupts)
        val entered = if not pending then true else
          wait_until (Time.+ (Time.now (), Time.fromSeconds 5))
            (fn () => Synchronized.value startup_entered)
        val _ = if not pending then () else
          (Thread.interrupt owner;
           Synchronized.change startup_release (fn _ => true))
        val finished = wait_until (Time.+ (Time.now (), Time.fromSeconds 5))
          (fn () => not (Thread.isActive owner))
        (* A regression must fail boundedly, rather than hang the selftest.
           No child exists in the original failing first-launch case. *)
        val _ = if finished then () else Thread.interrupt owner
        val joined = wait_until (Time.+ (Time.now (), Time.fromSeconds 5))
          (fn () => not (Thread.isActive owner) andalso
            List.all (not o Thread.isActive)
              (Synchronized.value startup_children))
        val correct = case (fault, Synchronized.value result) of
            (FailAt _, SOME (Exn.Exn StartupFailure)) => true
          | (InterruptAt _, SOME (Exn.Res value)) =>
              #stopped value = StartupSchedule.Interrupted andalso
              null (#suggestions value)
          | (PendingAt _, SOME (Exn.Res value)) =>
              #stopped value = StartupSchedule.Interrupted andalso
              null (#suggestions value)
          | _ => false
        val _ = expect label
          (entered andalso finished andalso joined andalso correct andalso
           Synchronized.value startup_attempts = expected_attempts andalso
           length (Synchronized.value startup_children) = expected_children)
      in remove_tree root end
  in
    trial "scheduler propagates first reconstruction launch failure"
      (FailAt 1) 1 0 false;
    trial "scheduler interruption before reconstruction registration returns"
      (InterruptAt 1) 1 0 false;
    trial "scheduler joins reconstruction after first slice launch failure"
      (FailAt 2) 2 1 false;
    trial "scheduler joins launched slice after partial launch failure"
      (FailAt 3) 3 2 false;
    trial "scheduler pending registration interrupt retains and joins child"
      (PendingAt 1) 1 1 true
  end


val _ = test_schedule_startup (#parse_output (valOf (hhProver.lookup "e")));
