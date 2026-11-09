(* ========================================================================= *)
(* FILE          : hhSchedule.sml                                            *)
(* DESCRIPTION   : HolyHammer parallel slice scheduler                       *)
(* ========================================================================= *)

functor hhScheduleCore
  (val fork : (unit -> unit) * Thread.threadAttribute list -> Thread.thread
 val on_running : unit -> unit
 val on_cleanup : unit -> unit
 val reconstruct : hhReconstruct.limits -> bool -> string list ->
                   Abbrev.goal -> string * Abbrev.tactic
 val reconstruct_named : hhReconstruct.limits -> bool ->
                         (string * Thm.thm) list -> Abbrev.goal ->
                         string * Abbrev.tactic) =
struct

open HolKernel boolLib aiLib

datatype event =
    SliceStarted of hhProver.slice
  | SliceDone of hhProver.slice * hhProver.szs * real
  | ProofFound of hhProver.slice * string list
  | Verified of suggestion
  | ScheduleDone of stop_reason
and stop_reason = MaxProofs | Timeout | Exhausted | Interrupted
withtype suggestion =
  {stac : string, tac : tactic, lemmas : string list,
   prover : string, slice : hhProver.slice,
   t_prover : real, t_recon : real}

type result =
  {suggestions : suggestion list,
   slices_run : (hhProver.slice * hhProver.szs * real * bool) list,
   stopped : stop_reason, t_total : real}

type success = hhProver.slice * string list * real

fun join left right = OS.Path.concat (left, right)

val with_mutex = hhProver.with_mutex
val elapsed = hhProver.elapsed

fun real_min left right = if left < right then left else right

fun time_before left right = Time.compare (left, right) = LESS

fun time_min left right = if time_before left right then left else right

val szs_name = hhProver.szs_name

fun default_progress (SliceStarted slice) =
      print_endline
        ("  starting " ^ #prover slice ^ " slice (" ^
         Int.toString (#nfacts slice) ^ " facts)")
  | default_progress (SliceDone (slice, szs, time)) =
      print_endline
        ("  " ^ #prover slice ^ " slice: " ^ szs_name szs ^ " (" ^
         Real.toString time ^ " s)")
  | default_progress (ProofFound (slice, lemmas)) =
      (print_endline ("  proof found by " ^ #prover slice ^ ":");
       print_endline ("    " ^ mlThmData.mk_metis_call lemmas))
  | default_progress (Verified suggestion) =
      print_endline ("  verified proof:  \n    " ^ #stac suggestion)
  | default_progress (ScheduleDone _) = ()

fun problem_key (slice : hhProver.slice) =
  String.concatWith "."
    (map aiLib.escape [#prover slice, #filter slice, #format slice,
                       #type_enc slice, #lam_trans slice,
                       Int.toString (#nfacts slice)])

(* mkdir reserves each invocation even across processes and saved heaps. *)
val directory_mutex = Mutex.mutex ()
val directory_counter = ref 0

fun new_problem_dir parent =
  let
    val _ = hhConfig.ensure_dir parent
    fun reserve () =
      let
        val serial = with_mutex directory_mutex (fn () =>
          (directory_counter := !directory_counter + 1; !directory_counter))
        val directory = join parent
          (Portable.unique_tmp_suffix () ^ "." ^ Int.toString serial)
      in
        (OS.FileSys.mkDir directory; directory)
        handle error as OS.SysErr _ =>
          if (OS.FileSys.isDir directory handle OS.SysErr _ => false) then
            reserve ()
          else raise error
      end
  in
    reserve ()
  end

fun problem_dir root (slice : hhProver.slice) =
  join root (problem_key slice)

fun problem_path root slice = join (problem_dir root slice) "atp_in"

fun same_problem_key (left : hhProver.slice) (right : hhProver.slice) =
  #prover left = #prover right andalso #filter left = #filter right andalso
  #format left = #format right andalso
  #type_enc left = #type_enc right andalso
  #lam_trans left = #lam_trans right andalso #nfacts left = #nfacts right

fun distinct_problem_slices slices =
  let
    fun collect _ [] = []
      | collect seen (slice :: rest) =
          if List.exists (same_problem_key slice) seen then collect seen rest
          else slice :: collect (slice :: seen) rest
  in
    collect [] slices
  end

fun mono_instances options config =
  case #mono_instances options of
      SOME value => value
    | NONE =>
        (case #mono_instances config of SOME value => value | NONE => 100)

(* This function is called before any scheduler thread is created.  Both
   thml_of_namel and the exporters touch HOL process-global state. *)
fun exact_resolution names named =
  if length names = length named andalso
    ListPair.allEq (fn (name, (resolved, _)) => name = resolved)
      (names, named) then named
  else raise Fail "HolyHammer: premise resolution is incomplete or rebound"

fun export_problems_using resolve ranking_for root options goal schedule =
  let
    val slices = distinct_problem_slices (map #2 schedule)
    val conjecture = list_mk_imp goal
    val memo = hhProblemGen.new_export_memo ()
    val named_memo = ref []
    (* Check every ranking before creating a directory or problem file. *)
    val _ = List.app (ignore o ranking_for) slices
    fun named_for (slice : hhProver.slice) =
      let
        val filter = #filter slice
        val nfacts = #nfacts slice
        val premises = ranking_for slice
        val count =
          if filter = "none" then
            (case #max_facts options of
                 NONE => length premises
               | SOME maximum => Int.min (maximum, length premises))
          else nfacts
      in
      case List.find (fn (old_slice, _) => same_problem_key slice old_slice)
          (!named_memo) of
          SOME (_, named) => named
        | NONE =>
            let
              val selected = first_n count premises
              val named = resolve slice selected
            in
              named_memo := (slice, named) :: !named_memo;
              named
            end
      end
    fun config_for slice =
      case List.find
          (fn (config, other) => same_problem_key slice other) schedule of
          SOME (config, _) => config
        | NONE => raise Fail "HolyHammer: missing config for problem slice"
    fun export slice =
      let
        val config = config_for slice
        val directory = problem_dir root slice
        val named = named_for slice
        val _ = hhConfig.ensure_dir directory
      in
        if #format slice = "fof" andalso #type_enc slice = "" then
          hhExportFof.fof_export_pb directory (conjecture, named)
        else
          hhProblemGen.export_pb_in memo
            {format = hhTypeEnc.format_of_string (#format slice),
             type_enc = hhTypeEnc.adjust_type_enc
               (hhTypeEnc.format_of_string (#format slice))
               (hhTypeEnc.of_string (#type_enc slice)),
             lam_trans = #lam_trans slice, mono_iters = #mono_iters options,
             mono_instances = mono_instances options config}
            (problem_path root slice) (conjecture, named)
      end
  in
    List.app export slices
  end

fun export_problems_with resolve root options goal rankings schedule =
  let
    fun ranking_for (slice : hhProver.slice) =
      case List.find (fn (name, _) => name = #filter slice) rankings of
          SOME (_, ranking) => ranking
        | NONE => raise Fail
            ("HolyHammer: missing premise ranking for filter '" ^
             #filter slice ^ "'")
  in export_problems_using resolve ranking_for root options goal schedule end

fun export_problems_counted resolve root options goal rankings schedule =
  let
    fun ranking_for (slice : hhProver.slice) =
      case List.find (fn (filter, n, _) =>
          filter = #filter slice andalso n = #nfacts slice) rankings of
          SOME (_, _, ranking) => ranking
        | NONE => raise Fail
            ("HolyHammer: missing premise ranking for filter '" ^
             #filter slice ^ "' and count " ^ Int.toString (#nfacts slice))
  in export_problems_using resolve ranking_for root options goal schedule end

fun export_problems root options goal rankings schedule =
  export_problems_with
    (fn _ => smlRedirect.hidef mlThmData.thml_of_namel)
    root options goal rankings schedule

fun export_problems_resolved root options goal rankings schedule resolve =
  export_problems_with
    (fn _ => fn names => exact_resolution names (resolve names))
    root options goal rankings schedule

fun sorted_lemmas lemmas =
  Portable.sort
    (fn left => fn right => String.compare (left, right) <> GREATER) lemmas

fun lemma_key lemmas =
  String.concat
    (map (fn lemma => Int.toString (String.size lemma) ^ ":" ^ lemma)
      (sorted_lemmas lemmas))

fun distinct_configs schedule =
  let
    fun collect _ [] = []
      | collect seen (((config : hhProver.prover_config), _) :: rest) =
          if List.exists (fn name => #name config = name) seen then
            collect seen rest
          else config :: collect (#name config :: seen) rest
  in
    collect [] schedule
  end

fun run_in_with export reconstruct_lemmas root
    {options, goal, rankings, progress} =
  let
    val started = Time.now ()
    val protected = Thread_Attributes.convert_attributes
      Thread_Attributes.no_interrupts
    fun interruptible action =
      Thread_Attributes.with_attributes Thread_Attributes.private_interrupts
        (fn _ => action ())
    val schedule = hhSlice.mk_schedule options
    val schedule_length = length schedule
    val report = case progress of NONE => default_progress | SOME f => f
    val report_mutex = Mutex.mutex ()
    fun emit event =
      (with_mutex report_mutex (fn () => report event)
       handle Interrupt => () | error =>
         TextIO.output (TextIO.stdErr,
           "HolyHammer progress callback failed: " ^
           General.exnMessage error ^ "\n"))
    val _ = export root options goal rankings schedule
    val _ = if #cache options then hhCache.prune options else ()
    val execution_started = Time.now ()
    val deadline = Time.+
      (execution_started, Time.fromReal (Real.fromInt (#timeout options)))
    val hard_deadline = Time.+ (deadline, Time.fromSeconds 2)
    val state_mutex = Mutex.mutex ()
    val state_changed = ConditionVar.conditionVar ()
    val work = ref schedule
    val recon = ref ([] : success list)
    val slices_run = ref
      ([] : (hhProver.slice * hhProver.szs * real * bool) list)
    val suggestions = ref ([] : suggestion list)
    val verified_keys = ref ([] : string list)
    val verified = ref 0
    val stopping = ref false
    val reason = ref (NONE : stop_reason option)
    val running = ref ([] : (int * bool ref * (unit -> unit)) list)
    val next_running = ref 0
    val worker_count = Int.min (#cores options, schedule_length)
    val workers_left = ref 0
    val launch_done = ref false
    val recon_done = ref false
    val recon_thread = ref (NONE : Thread.thread option)

    fun signal () = ConditionVar.broadcast state_changed

    fun get_work () =
      with_mutex state_mutex (fn () =>
        if !stopping orelse not (time_before (Time.now ()) deadline) then
          NONE
        else
          case !work of
              [] => NONE
            | item :: rest => (work := rest; SOME item))

    fun worker_finished () =
      with_mutex state_mutex (fn () =>
        (workers_left := !workers_left - 1; signal ()))

    fun launching_worker () =
      with_mutex state_mutex (fn () => workers_left := !workers_left + 1)

    fun finished_launching () =
      with_mutex state_mutex (fn () => (launch_done := true; signal ()))

    fun register_running kill =
      with_mutex state_mutex (fn () =>
        if !stopping then NONE
        else
          let val id = !next_running in
            next_running := id + 1;
            running := (id, ref false, kill) :: !running;
            SOME id
          end)

    (* Removal and cancellation marking share the mutex, so a completed
       slice cannot race a stop into caching a prematurely killed result. *)
    fun unregister_running id =
      with_mutex state_mutex (fn () =>
        let
          val cancelled =
            case List.find (fn (other, _, _) => id = other) (!running) of
                SOME (_, flag, _) => !flag
              | NONE => true
          val _ = running :=
            List.filter (fn (other, _, _) => id <> other) (!running)
        in
          cancelled
        end)

    fun kill_all stop_reason =
      let
        val kills = with_mutex state_mutex (fn () =>
          let
            val _ =
              case !reason of
                  NONE => reason := SOME stop_reason
                | SOME _ => ()
            val _ = stopping := true
            val _ = work := []
            val _ = recon := []
            val kills = map (fn (_, cancelled, kill) =>
              (cancelled := true; kill)) (!running)
            val _ = signal ()
          in
            kills
          end)
      in
        List.app (fn kill => kill () handle _ => ()) kills
      end

    (* A cache entry is usable only when a fresh version is known and the
       command's bytes match the probed executable.  These
       checks detect observed drift, not transient changes or mutable script
       and library dependencies. *)
    fun cache_parts (config : hhProver.prover_config)
        (request : hhProver.run_request) (descriptor : hhProver.probe_info)
        (path, argv) =
      case (#identity descriptor, #version descriptor) of
          (SOME identity, SOME _) =>
            let
              val name = #name config
              val absolute = OS.Path.mkAbsolute
                {path = path, relativeTo = OS.FileSys.getDir ()}
            in
              SOME ({prover = Int.toString (size name) ^ ":" ^ name ^
                                ":" ^ Int.toString (size path) ^ ":" ^ path ^
                                ":" ^ Int.toString (size absolute) ^ ":" ^
                                  absolute ^
                                ":" ^ identity,
                       version = #version descriptor, argv = argv,
                       problem = #problem request} : hhCache.key_parts)
            end
        | _ => NONE

    fun identity_matches (descriptor : hhProver.probe_info) command_path =
      case #identity descriptor of NONE => false | SOME expected =>
        let
          fun check path =
            let val remaining = Time.toReal (Time.- (deadline, Time.now ())) in
              if remaining <= 0.0 then false else
              let val job = hhProver.identity_async path remaining in
                case register_running (#kill job) of
                    NONE => (#kill job (); false)
                  | SOME id =>
                      let
                        val value = (#wait job () handle error =>
                          (ignore (unregister_running id); raise error))
                        val cancelled = unregister_running id
                      in not cancelled andalso value = SOME expected end
              end
            end
        in
          check (#path descriptor) andalso
          (command_path = #path descriptor orelse check command_path)
        end

    fun cacheable (result : hhProver.run_result) =
      case (#szs result, #used_axioms result) of
          (hhProver.SzsTheorem, NONE) => false
        | _ => true

    fun note_result slice cached result =
      let
        val axioms =
          case (#szs result, #used_axioms result) of
              (hhProver.SzsTheorem, SOME values) => SOME values
            | _ => NONE
        val _ = with_mutex state_mutex (fn () =>
          slices_run :=
            (slice, #szs result, #time result, cached) :: !slices_run)
        val _ = emit (SliceDone (slice, #szs result, #time result))
      in
        case axioms of
            NONE => ()
          | SOME values =>
              (emit (ProofFound (slice, values));
               with_mutex state_mutex (fn () =>
                 (recon := !recon @ [(slice, values, #time result)];
                  signal ())))
      end

    fun run_slice (config, slice) =
      let
        val _ = emit (SliceStarted slice)
        val remaining = Time.toReal (Time.- (deadline, Time.now ()))
        val probe = hhProver.probe_async config (Real.max (0.001, remaining))
          (#cache options)
        val acquired = register_running (#kill probe)
        val descriptor =
          case acquired of
              NONE => (#kill probe (); ignore (#wait probe ()); NONE)
            | SOME id =>
                let
                  val result = (#wait probe () handle error =>
                    (ignore (unregister_running id); raise error))
                  val cancelled = unregister_running id
                in if cancelled then NONE else result end
        val active = with_mutex state_mutex (fn () => not (!stopping))
      in
        case descriptor of
            NONE =>
              if active andalso time_before (Time.now ()) deadline then
                note_result slice false
                  {szs = hhProver.RunFailure "prover probe failed",
                   used_axioms = NONE, time = 0.0, version = NONE,
                   output_file = ""}
              else ()
          | SOME selected =>
              if not active orelse not (time_before (Time.now ()) deadline)
                then ()
              else
              let
                val remaining = Time.toReal (Time.- (deadline, Time.now ())) +
                  2.0
                val wanted = hhSlice.slice_budget schedule_length options slice
                val budget = Real.max (0.001, real_min wanted remaining)
                val request : hhProver.run_request =
                  {timeout = Real.ceil budget, format = #format slice,
                   problem = problem_path root slice, extra = #extra_opts slice,
                   debug_dir = #debug_dir options}
                val command = #mk_command config (#path selected) request
                val parts = if #cache options then
                  cache_parts config request selected command else NONE
                val cached = case parts of NONE => NONE | SOME key =>
                  if identity_matches selected (#1 command) then
                    hhCache.lookup options key else NONE
                val cached = case cached of SOME result =>
                  if cacheable result andalso
                     identity_matches selected (#1 command) then SOME result
                  else NONE | NONE => NONE
              in
                if not (time_before (Time.now ()) deadline) orelse
                   with_mutex state_mutex (fn () => !stopping) then ()
                else let
                val result = case cached of
                    SOME value => value
                  | NONE =>
                      let
                        val process = hhProver.run_async_command config
                          selected request command
                      in
                        case register_running (#kill process) of
                            NONE => (#kill process (); #wait process ())
                          | SOME id =>
                              let
                                val result = ((on_running (); #wait process ())
                                  handle error =>
                                  (ignore (unregister_running id); raise error))
                                val cancelled = unregister_running id
                                val _ = if cancelled orelse not (cacheable
                                  result) orelse
                                           not (identity_matches selected (#1
                                        command))
                                        then () else
                                  case parts of NONE => ()
                                    | SOME key => hhCache.store options key
                                      result
                              in result end
                      end
                in note_result slice (Option.isSome cached) result end
              end
      end

    fun worker_loop () =
      case get_work () of
          NONE => ()
        | SOME item =>
            ((run_slice item
              handle Interrupt => ()
                   | error =>
                     TextIO.output (TextIO.stdErr,
                       "HolyHammer slice failed: " ^
                       General.exnMessage error ^ "\n"));
             worker_loop ())

    fun worker () =
      (ignore (Exn.capture interruptible worker_loop); worker_finished ())

    fun take_success () =
      let
        fun wait () =
          if !stopping then NONE
          else
            case !recon of
                item :: rest => (recon := rest; SOME item)
              | [] =>
                  if !launch_done andalso !workers_left = 0 then NONE
                  else
                    (ConditionVar.wait (state_changed, state_mutex); wait ())
        val _ = Mutex.lock state_mutex
        val result = wait ()
        val _ = Mutex.unlock state_mutex
      in
        result
      end
      handle exn => (Mutex.unlock state_mutex handle _ => (); raise exn)

    fun reconstruct (slice, lemmas, t_prover) =
      let
        val key = lemma_key lemmas
        val duplicate = with_mutex state_mutex (fn () =>
          List.exists (fn other => key = other) (!verified_keys))
      in
        if duplicate then ()
        else
          ((let
              val ((stac, tac), t_recon) =
                add_time
                  (smlRedirect.hidef
                    (reconstruct_lemmas slice (#minimize options) lemmas))
                  goal
              val suggestion : suggestion =
                {stac = stac, tac = tac, lemmas = lemmas,
                 prover = #prover slice, slice = slice,
                 t_prover = t_prover, t_recon = t_recon}
              val reached = with_mutex state_mutex (fn () =>
                (suggestions := suggestion :: !suggestions;
                 verified_keys := key :: !verified_keys;
                 verified := !verified + 1;
                 !verified >= #max_proofs options))
              val _ = emit (Verified suggestion)
            in
              if reached then kill_all MaxProofs else ()
            end)
           handle Interrupt => raise Interrupt
                | error =>
                    TextIO.output (TextIO.stdErr,
                      "HolyHammer reconstruction failed: " ^
                      General.exnMessage error ^ "\n"))
      end

    fun recon_loop () =
      case take_success () of
          NONE => ()
        | SOME success => (reconstruct success; recon_loop ())

    fun reconstruction_worker () =
      (ignore (Exn.capture interruptible recon_loop);
       with_mutex state_mutex (fn () => (recon_done := true; signal ())))

    fun reconstruction_completed () =
      case !recon_thread of NONE => true | SOME _ => !recon_done

    fun completed () =
      with_mutex state_mutex
        (fn () => !launch_done andalso !workers_left = 0 andalso
                  reconstruction_completed ())

    fun await () =
      if completed () then ()
      else if not (time_before (Time.now ()) hard_deadline) then
        (kill_all Timeout;
         case !recon_thread of
             NONE => ()
           | SOME thread => Thread.interrupt thread handle Thread _ => ();
         OS.Process.sleep (Time.fromMilliseconds 10);
         await ())
      else
        let
          val wake = time_min hard_deadline
            (Time.+ (Time.now (), Time.fromMilliseconds 100))
          val _ = Mutex.lock state_mutex
          val _ =
            if !launch_done andalso !workers_left = 0 andalso
               reconstruction_completed ()
            then ()
            else ignore (ConditionVar.waitUntil (state_changed, state_mutex,
                                                  wake))
          val _ = Mutex.unlock state_mutex
        in
          await ()
        end
        handle exn => (Mutex.unlock state_mutex handle _ => (); raise exn)

    fun finish stopped =
      let
        val result : result =
          {suggestions = List.rev (!suggestions),
           slices_run = List.rev (!slices_run), stopped = stopped,
           t_total = elapsed started}
        val _ = emit (ScheduleDone stopped)
      in
        result
      end
  in
    if schedule_length = 0 then finish Exhausted
    else
      let
        fun launch () =
          let
            val _ = hhPreparation.register (fn () =>
              recon_thread := SOME (fork (reconstruction_worker, protected)))
            fun start_worker _ = hhPreparation.register (fn () =>
              let
                val _ = launching_worker ()
              in
                fork (worker, protected)
                handle error => (worker_finished (); raise error)
              end)
            val _ = List.tabulate (worker_count, start_worker)
            val _ = finished_launching ()
          in
            await ()
          end
        fun interrupt () =
          (finished_launching ();
           kill_all Interrupted;
           on_cleanup ();
           case !recon_thread of
               NONE => ()
             | SOME thread =>
                 Thread.interrupt thread handle Thread _ => ();
           await ())
        fun cleanup error =
          hhPreparation.register
            (fn () =>
              (case Exn.capture interrupt () of
                   Exn.Res () =>
                     (case error of Interrupt => true | _ => Exn.reraise error)
                 | Exn.Exn cleanup_error =>
                     let
                       val retry = Exn.capture interrupt ()
                       val detail = case retry of
                           Exn.Res () => "ownership drained after retry"
                         | Exn.Exn retry_error =>
                             let val drained = Exn.capture await ()
                             in "cleanup retry failed: " ^
                               General.exnMessage retry_error ^
                               (case drained of
                                    Exn.Res () => "; ownership drained"
                                  | Exn.Exn drain_error =>
                                      "; drain failed: " ^
                                      General.exnMessage drain_error)
                             end
                     in
                       raise Fail ("HolyHammer: scheduler cleanup failed: " ^
                         General.exnMessage cleanup_error ^ "; original: " ^
                         General.exnMessage error ^ "; " ^ detail)
                     end))
        val interrupted = ((launch (); false) handle error => cleanup error)
        val stopped =
          if interrupted then Interrupted
          else
            case !reason of
                SOME value => value
              | NONE =>
                  if time_before (Time.now ()) deadline then Exhausted
                  else Timeout
      in
        finish stopped
      end
  end

fun run_in root (request as {options, goal, rankings, progress}) =
  let
    val limits : hhReconstruct.limits =
      {preplay = #preplay_timeout options, minimize = #minimize_timeout options}
  in
    run_in_with export_problems
      (fn _ => reconstruct limits) root request
  end

fun run_in_counted root (request as {options, goal, rankings, progress}) =
  let
    val limits : hhReconstruct.limits =
      {preplay = #preplay_timeout options, minimize = #minimize_timeout options}
    fun export root' options' goal' rankings' schedule =
      export_problems_counted
        (fn _ => smlRedirect.hidef mlThmData.thml_of_namel)
        root' options' goal' rankings' schedule
  in
    run_in_with export (fn _ => reconstruct limits) root request
  end

type name_resolver =
  {capture : string list -> (string * thm) list,
   lookup : string -> (string * thm)}

fun make_name_resolver before_check empty_check resolve =
  let
    val bindings = ref ([] : (string * thm) list)
    fun lookup name =
      case List.find (fn (other, _) => name = other) (!bindings) of
          SOME pair => pair
        | NONE => raise Fail "HolyHammer: replay premise was not exported"
    fun capture names =
      let
        val _ = before_check ()
        fun missing [] seen = List.rev seen
          | missing (name :: rest) seen =
              if List.exists (fn (other, _) => name = other) (!bindings) orelse
                 List.exists (fn other => name = other) seen then
                missing rest seen
              else missing rest (name :: seen)
        val needed = missing names []
        val fresh = if null needed then (empty_check (); []) else
          exact_resolution needed (resolve needed)
        val _ = bindings := fresh @ !bindings
      in map lookup names end
  in {capture = capture, lookup = lookup} end

fun new_name_resolver freshness resolve =
  make_name_resolver freshness (fn () => ()) resolve

(* The token checks before and after nonempty resolution.  Empty or cached
   requests instead check the captured view after the pure deduplication. *)
fun new_direct_name_resolver token =
  make_name_resolver (fn () => ()) (fn () => hhDirectKnn.checked_fresh token)
    (hhDirectKnn.checked_resolve token)

fun resolve_selected (resolver : name_resolver) names = #capture resolver names

fun run_in_prepared_using exporter root
    {options, goal, rankings, resolver : name_resolver, progress} =
  let
    val allowed = ref ([] : (hhProver.slice * string list) list)
    fun lookup name = #lookup resolver name
    fun capture slice names =
      let
        val named = resolve_selected resolver names
        val _ = allowed := (slice, names) :: !allowed
      in named end
    fun export root' options' goal' rankings' schedule =
      exporter capture root' options' goal' rankings' schedule
    val limits : hhReconstruct.limits =
      {preplay = #preplay_timeout options, minimize = #minimize_timeout options}
    fun reconstruct slice minimize names goal' =
      let
        val permitted = case List.find
          (fn (other, _) => same_problem_key slice other) (!allowed) of
            SOME (_, selected) => selected
          | NONE => raise Fail "HolyHammer: replay problem was not exported"
        val _ = if List.all (fn name => List.exists (fn item => item = name)
          permitted) names then ()
          else raise Fail "HolyHammer: replay premise was not in this problem"
      in reconstruct_named limits minimize (map lookup names) goal' end
  in
    run_in_with export reconstruct root
      {options = options, goal = goal, rankings = rankings,
       progress = progress}
  end

fun run_in_resolved_using exporter root
    {options, goal, rankings, resolve, progress} =
  run_in_prepared_using exporter root
    {options = options, goal = goal, rankings = rankings,
     resolver = new_name_resolver (fn () => ()) resolve,
     progress = progress}

fun run_in_resolved root request =
  run_in_resolved_using export_problems_with root request

fun run_in_counted_resolved root request =
  run_in_resolved_using export_problems_counted root request

fun run_in_counted_prepared root request =
  run_in_prepared_using export_problems_counted root request

fun run request =
  run_in (new_problem_dir (join (hhConfig.state_dir ()) "problems")) request

fun run_resolved request =
  run_in_resolved
    (new_problem_dir (join (hhConfig.state_dir ()) "problems")) request

end
