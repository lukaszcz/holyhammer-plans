open testutils;
val _ = Theory.new_theory "task06_startup";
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
                       | CleanupFailAt of int | CleanupRetryFailAt of int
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
      | CleanupFailAt target => if n <> target then () else
          ((!startup_before_failure) (); raise StartupFailure)
      | CleanupRetryFailAt target => if n <> target then () else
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
val startup_running = Synchronized.var "startup running" false
val startup_cleanup_entered = Synchronized.var "startup cleanup" false
val startup_cleanup_release = Synchronized.var "startup cleanup release" false
val startup_cleanup_gate = Synchronized.var "startup cleanup gate" false
val startup_cleanup_attempts = Synchronized.var "startup cleanup attempts" 0
structure StartupSchedule =
  hhScheduleCore (val fork = startup_fork
                  val on_running = fn () =>
                    Synchronized.change startup_running (fn _ => true)
                  val on_cleanup = fn () =>
                    if (case Synchronized.value startup_fault of
                        CleanupFailAt 3 =>
                          Synchronized.change_result startup_cleanup_attempts
                            (fn n => (n = 0, n + 1))
                      | CleanupRetryFailAt 3 => true | _ => false) then
                      raise Fail "injected cleanup failure"
                    else if not (Synchronized.value startup_cleanup_gate) then ()
                    else
                      (Synchronized.change startup_cleanup_entered (fn _ => true);
                       if wait_until (Time.+ (Time.now (), Time.fromSeconds 5))
                            (fn () => Synchronized.value startup_cleanup_release)
                       then () else raise Fail "cleanup gate timed out")
                  val reconstruct = hhReconstruct.hh_reconstruct_with_limits
                  val reconstruct_named =
                    hhReconstruct.hh_reconstruct_named_with_limits)


fun test_schedule_startup parser =
  let
    val name = "hh-task06-startup"
    val marker = OS.FileSys.tmpName ()
    val _ = OS.FileSys.remove marker handle OS.SysErr _ => ()
    val slices = [fixture_slice name ["10", "e-gave-up.out", marker] 1,
                  fixture_slice name ["10.0", "e-gave-up.out", marker] 1]
    val _ = hhProver.register
      (printer_config name slices (fn _ => ()) parser)
    val options = fixture_options [name] 2 2 5 1 false "" NONE
    fun trial label fault expected_attempts expected_children pending =
      let
        val root = hhSchedule.new_problem_dir (OS.FileSys.getDir ())
        val _ = Synchronized.change startup_fault (fn _ => fault)
        val _ = Synchronized.change startup_attempts (fn _ => 0)
        val _ = Synchronized.change startup_children (fn _ => [])
        val _ = Synchronized.change startup_entered (fn _ => false)
        val _ = Synchronized.change startup_release (fn _ => false)
        val _ = Synchronized.change startup_running (fn _ => false)
        val _ = Synchronized.change startup_cleanup_attempts (fn _ => 0)
        val _ = Synchronized.change startup_cleanup_entered (fn _ => false)
        val _ = Synchronized.change startup_cleanup_release (fn _ => false)
        val _ = Synchronized.change startup_cleanup_gate
          (fn _ => case fault of FailAt 3 => true
                   | PendingAt 1 => true | _ => false)
        val _ = OS.FileSys.remove marker handle OS.SysErr _ => ()
        (* At the third launch, prove a slice really started before failing.
           Cleanup must await that worker and the reconstruction child. *)
        val _ = startup_before_failure := (fn () =>
          if expected_children < 2 then () else
            await_schedule_test "partial launch never started a slice"
              (fn () => Synchronized.value startup_running andalso
                        OS.FileSys.access (marker, [])))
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
        val _ = if not (Synchronized.value startup_cleanup_gate) then () else
          (await_schedule_test "cleanup gate not entered"
             (fn () => Synchronized.value startup_cleanup_entered);
           Thread.interrupt owner;
           Synchronized.change startup_cleanup_release (fn _ => true))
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
          | (CleanupFailAt _, SOME (Exn.Exn (Fail message))) =>
              String.isSubstring "injected cleanup failure" message andalso
              String.isSubstring "StartupFailure" message andalso
              String.isSubstring "ownership drained after retry" message
          | (CleanupRetryFailAt _, SOME (Exn.Exn (Fail message))) =>
              String.isSubstring "injected cleanup failure" message andalso
              String.isSubstring "StartupFailure" message andalso
              String.isSubstring "cleanup retry failed" message andalso
              String.isSubstring "ownership drained" message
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
      (PendingAt 1) 1 1 true;
    trial "scheduler reports cleanup failure and drains children"
      (CleanupFailAt 3) 3 2 false;
    trial "scheduler reports retry failure and drains children"
      (CleanupRetryFailAt 3) 3 2 false;
    OS.FileSys.remove marker handle OS.SysErr _ => ()
  end


fun test_schedule_deferred_caller parser =
  let
    val name = "hh-task06-deferred-reconstruction"
    val slice = fixture_slice name ["0", "schedule-truth.out"] 1
    val _ = hhProver.register (printer_config name [slice] (fn _ => ()) parser)
    val options = fixture_options [name] 1 1 1 1 false "" NONE
    val entered = Synchronized.var "deferred recon entered" false
    val release = Synchronized.var "deferred recon release" false
    val outcome = Synchronized.var "deferred recon result" NONE
    val root = hhSchedule.new_problem_dir (OS.FileSys.getDir ())
    fun reconstruct _ _ _ _ =
      (Synchronized.change entered (fn _ => true);
       while not (Synchronized.value release) do
         OS.Process.sleep (Time.fromMilliseconds 10);
       raise Fail "released blocked reconstruction")
    val owner = Thread.fork (fn () =>
      let
        val result = Exn.capture (fn () =>
          StartupSchedule.run_in_with StartupSchedule.export_problems
            reconstruct root
            {options = options, goal = ([], boolSyntax.T),
             rankings = [("none", [])], progress = SOME (fn _ => ())}) ()
      in Synchronized.change outcome (fn _ => SOME result) end,
      Thread_Attributes.convert_attributes Thread_Attributes.no_interrupts)
    val started = wait_until (Time.+ (Time.now (), Time.fromSeconds 5))
      (fn () => Synchronized.value entered)
    val finished = wait_until (Time.+ (Time.now (), Time.fromSeconds 5))
      (fn () => not (Thread.isActive owner))
    val _ = Synchronized.change release (fn _ => true)
    val joined = wait_until (Time.+ (Time.now (), Time.fromSeconds 5))
      (fn () => not (Thread.isActive owner))
    val timed_out = case Synchronized.value outcome of
        SOME (Exn.Res result) => #stopped result = StartupSchedule.Timeout
      | _ => false
    val _ = expect "scheduler interrupts reconstruction for deferred caller"
      (started andalso finished andalso joined andalso timed_out)
  in remove_tree root end

val replay_seen = Synchronized.var "replay limit observations"
  ([] : (string * real * real) list)
val replay_release = Synchronized.var "replay limit release" false
val replay_named = Synchronized.var "replay named premises"
  ([] : (string * Thm.thm) list)
val replay_resolutions = Synchronized.var "replay resolver calls" 0
fun record_replay kind ({preplay, minimize} : hhReconstruct.limits) _ _ _ =
  (Synchronized.change replay_seen
     (fn rows => (kind, preplay, minimize) :: rows);
   if wait_until (Time.+ (Time.now (), Time.fromSeconds 8))
        (fn () => Synchronized.value replay_release) then ()
   else raise Fail "replay gate timed out";
   ("fixture", Tactical.ALL_TAC))
structure ReplaySchedule = hhScheduleCore
  (val fork = Thread.fork
   val on_running = fn () => ()
   val on_cleanup = fn () => ()
   val reconstruct = record_replay "string"
   val reconstruct_named = fn limits => fn minimize => fn named => fn goal =>
     (Synchronized.change replay_named (fn _ => named);
      record_replay "named" limits minimize named goal))

fun replay_options name preplay minimize : hhConfig.hh_options =
  let val o' = fixture_options [name] 1 1 8 1 false "" NONE in
    {timeout = #timeout o', max_proofs = #max_proofs o',
     provers = #provers o', slices = #slices o', cores = #cores o',
     filter = #filter o', max_facts = #max_facts o', format = #format o',
     type_enc = #type_enc o', lam_trans = #lam_trans o',
     mono_iters = #mono_iters o', mono_instances = #mono_instances o',
     minimize = #minimize o', preplay_timeout = preplay,
     minimize_timeout = minimize, cache = #cache o',
     cache_dir = #cache_dir o', cache_max_entries = #cache_max_entries o',
     debug_dir = #debug_dir o'}
  end

fun test_schedule_replay_limits parser =
  let
    val name = "hh-task06-replay-limits"
    val hide_before = !smlRedirect.hide_flag
    val _ = smlRedirect.hide_flag := false
    val slice = fixture_slice name ["0", "schedule-truth.out"] 1
    val _ = hhProver.register (printer_config name [slice] (fn _ => ()) parser)
    val _ = Synchronized.change replay_seen (fn _ => [])
    val _ = Synchronized.change replay_release (fn _ => false)
    val _ = Synchronized.change replay_named (fn _ => [])
    val _ = Synchronized.change replay_resolutions (fn _ => 0)
    val root1 = hhSchedule.new_problem_dir (OS.FileSys.getDir ())
    val root2 = hhSchedule.new_problem_dir (OS.FileSys.getDir ())
    fun request options = {options = options, goal = ([], boolSyntax.T),
      rankings = [("none", [])], progress = SOME (fn _ => ())}
    val result1 = Synchronized.var "string replay result" NONE
    val result2 = Synchronized.var "named replay result" NONE
    fun run1 () = Synchronized.change result1 (fn _ => SOME (Exn.capture
      (fn () => ReplaySchedule.run_in root1
        (request (replay_options name 1.25 2.5))) ()))
    fun run2 () = Synchronized.change result2 (fn _ => SOME (Exn.capture
      (fn () => ReplaySchedule.run_in_resolved root2
        {options = replay_options name 3.5 4.75, goal = ([], boolSyntax.T),
         rankings = [("none", ["boolTheory.TRUTH"])],
         resolve = fn names =>
           let val count = Synchronized.change_result replay_resolutions
                 (fn n => (n + 1, n + 1))
               val theorem = DB.fetch "bool" (if count = 1 then "TRUTH"
                                               else "T_DEF")
           in map (fn n => (n, theorem)) names end,
         progress = SOME (fn _ => ())}) ()))
    val attrs = Thread_Attributes.convert_attributes
      Thread_Attributes.private_interrupts
    val t1 = Thread.fork (run1, attrs)
    val first = wait_until (Time.+ (Time.now (), Time.fromSeconds 6))
      (fn () => length (Synchronized.value replay_seen) = 1)
    val t2 = Thread.fork (run2, attrs)
    val both = wait_until (Time.+ (Time.now (), Time.fromSeconds 6))
      (fn () => length (Synchronized.value replay_seen) = 2)
    val rows = Synchronized.value replay_seen
    val _ = Synchronized.change replay_release (fn _ => true)
    val joined = wait_until (Time.+ (Time.now (), Time.fromSeconds 10))
      (fn () => not (Thread.isActive t1) andalso not (Thread.isActive t2))
    fun has kind pre minimize = List.exists (fn (k, p, m) =>
      k = kind andalso Real.== (p, pre) andalso Real.== (m, minimize)) rows
    val _ = smlRedirect.hide_flag := hide_before
    val _ = expect "overlapping scheduler replay limits reach both paths"
      (first andalso both andalso joined andalso
       has "string" 1.25 2.5 andalso has "named" 3.5 4.75)
    val _ = expect "named replay retains exported theorem binding"
      (Synchronized.value replay_resolutions = 1 andalso
       case Synchronized.value replay_named of
           [(name, theorem)] => name = "boolTheory.TRUTH" andalso
             Term.aconv (Thm.concl theorem) (Thm.concl (DB.fetch "bool" "TRUTH"))
         | _ => false)
  in remove_tree root1; remove_tree root2 end

fun test_schedule_cross_slice_replay () =
  let
    val name = "hh-task06-cross-slice-replay"
    val a = fixture_slice name ["0", "schedule-truth.out"] 1
    fun filtered filter : hhProver.slice =
      {prover = #prover a, format = #format a, type_enc = #type_enc a,
       lam_trans = #lam_trans a, nfacts = 1, filter = filter,
       extra_opts = #extra_opts a, slice_size = #slice_size a}
    val parser = fn _ => (hhProver.SzsTheorem, SOME ["boolTheory.T_DEF"])
    val _ = hhProver.register
      (printer_config name [filtered "knn", filtered "mepo"] (fn _ => ()) parser)
    val _ = Synchronized.change replay_release (fn _ => true)
    val _ = Synchronized.change replay_named (fn _ => [])
    val options : hhConfig.hh_options =
      {timeout = 5, max_proofs = 2, provers = [name], slices = 2, cores = 2,
       filter = "", max_facts = NONE, format = "", type_enc = "",
       lam_trans = "", mono_iters = 3, mono_instances = NONE,
       minimize = true, preplay_timeout = 1.0, minimize_timeout = 1.0,
       cache = false, cache_dir = "", cache_max_entries = 100, debug_dir = NONE}
    val root = hhSchedule.new_problem_dir (OS.FileSys.getDir ())
    val result = ReplaySchedule.run_in_resolved root
      {options = options, goal = ([], boolSyntax.T),
       rankings = [("knn", ["boolTheory.TRUTH"]),
                   ("mepo", ["boolTheory.T_DEF"])],
       resolve = fn names => map (fn n =>
         (n, DB.fetch "bool" (if n = "boolTheory.TRUTH" then "TRUTH"
                               else "T_DEF"))) names,
       progress = SOME (fn _ => ())}
    val valid = case #suggestions result of
        [suggestion] => #filter (#slice suggestion) = "mepo"
      | _ => false
    val _ = expect "named replay rejects premise from a different slice" valid
  in remove_tree root end


val parser = #parse_output (valOf (hhProver.lookup "e"));
val _ = test_schedule_startup parser;
val _ = test_schedule_deferred_caller parser;
val _ = test_schedule_replay_limits parser;
val _ = test_schedule_cross_slice_replay ();
