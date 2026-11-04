(* Deterministic fault injection at the scheduler's thread-launch boundary.
   hhStartupReview is the exact reviewed scheduler body with only its module
   name and Thread.fork call targets changed. No production source is edited. *)
open testutils
local open hhStartupReview hhStartupReviewFork in end

val name = "task06-review-startup-failure"
val slice : hhProver.slice =
  {prover = name, format = "fof", type_enc = "", lam_trans = "",
   nfacts = 0, filter = "none", extra_opts = [], slice_size = 1}
val config : hhProver.prover_config =
  {name = name, exec_names = ["/bin/true"], env_var = "",
   version_args = [], parse_version = fn _ => SOME "test",
   tested_versions = ["test"], supported_formats = ["fof"],
   mk_command = fn executable => fn _ => (executable, []),
   parse_output = fn _ => (hhProver.SzsGaveUp, NONE),
   mono_instances = NONE, slices = fn () => [slice], legacy = false}
val _ = hhProver.register config
val options : hhConfig.hh_options =
  {timeout = 1, max_proofs = 1, provers = [name], slices = 1, cores = 1,
   filter = "none", max_facts = NONE, format = "", type_enc = "",
   lam_trans = "", mono_iters = 3, mono_instances = NONE, minimize = false,
   preplay_timeout = 1.0, minimize_timeout = 1.0, cache = false,
   cache_dir = "unused", cache_max_entries = 100, debug_dir = NONE}
val root = hhStartupReview.new_problem_dir (OS.FileSys.getDir ())
val outcome = Synchronized.var "scheduler launch outcome"
  (NONE : hhStartupReview.result Exn.result option)
val owner = Thread.fork (fn () =>
  let val result = Exn.capture (fn () => hhStartupReview.run_in root
        {options = options, goal = ([], boolSyntax.T),
         rankings = [("none", [])], progress = SOME (fn _ => ())}) ()
  in Synchronized.change outcome (fn _ => SOME result) end, [])
fun wait_until limit condition =
  if condition () then true
  else if Time.> (Time.now (), limit) then false
  else (OS.Process.sleep (Time.fromMilliseconds 10);
        wait_until limit condition)
val finished = wait_until (Time.+ (Time.now (), Time.fromSeconds 5))
  (fn () => not (Thread.isActive owner))
val injected = Synchronized.value hhStartupReviewFork.attempted
val _ = print ("injected first scheduler fork: " ^ Bool.toString injected ^
  "\nreturned within five seconds (execution timeout=1): " ^
  Bool.toString finished ^ "\n")
(* No scheduler child could have launched; stop only this diagnostic owner. *)
val _ = if finished then () else Thread.interrupt owner
val cleaned = wait_until (Time.+ (Time.now (), Time.fromSeconds 2))
  (fn () => not (Thread.isActive owner))
val _ = print ("diagnostic owner joined: " ^ Bool.toString cleaned ^ "\n")
val _ = tprint "scheduler propagates reconstruction launch failure"
val _ = if injected andalso finished andalso cleaned andalso
  (case Synchronized.value outcome of
       SOME (Exn.Exn hhStartupReviewFork.LaunchFailure) => true
     | _ => false)
  then OK () else die "FAILED: scheduler hangs before reconstruction registration"
