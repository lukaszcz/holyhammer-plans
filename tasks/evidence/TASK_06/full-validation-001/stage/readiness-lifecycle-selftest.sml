(* Fresh bounded lifecycle worker. Loading the parent selftest would
   inherit its complete library namespace; this entry loads only the declared
   bool/core dependency closure from hol.state0. Production defaults remain
   the complete namespace visible to their own caller. *)

open testutils

val holyhammer_public_namespace_fixture = boolTheory.TRUTH

fun join a b = OS.Path.concat (a, b)

(* Every fixture write stays below the borrowed parent-owned output. *)
fun fixture_root () =
  join (OS.FileSys.getDir ()) "readiness-lifecycle-fixture"

fun is_dir path = OS.FileSys.isDir path handle OS.SysErr _ => false

fun remove_tree path =
  if is_dir path then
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
  else OS.FileSys.remove path
  handle OS.SysErr _ => ()

fun expect message truth =
  (tprint message; if truth then OK () else die ("FAILED: " ^ message))

(* These dependencies are declared by the minimal entry's compiled module
   closure, before running any fixture. Reject ambient additional theories
   rather than silently selecting an outcome-dependent subset. *)
val declared_core_theories =
  ["Canon_Port_Context", "InductiveDefinitionContext", "bool",
   "boolSimpsContext", "canonContext", "combin", "coreboolSupport",
   "folMappingContext", "folToolsContext", "marker", "mesonLibContext",
   "min", "normalForms", "normalFormsContext", "sat"]

fun check_fixture_context () =
  let
    fun emit text =
      (TextIO.output (TextIO.stdOut, text ^ "\n");
       TextIO.flushOut TextIO.stdOut)
    val context = Context.snapshot ()
    val current = case Context.current_thy context of
        NONE => [] | SOME name => [name]
    val inventory = hhTheoryInventory.capture_runtime context
      (Theory.ancestry_in context "-" @ current)
    val sealed = List.mapPartial (fn {name, revision} =>
      case revision of hhTheoryInventory.Sealed {hash, ...} =>
          SOME (name, hash)
        | _ => NONE) (#entries inventory)
    fun names values = Binaryset.listItems
      (Binaryset.addList (Binaryset.empty String.compare, values))
    val _ = emit ("lifecycle fixture sealed core: " ^
      String.concatWith "," (names (map #1 sealed)))
    val _ = List.app (fn (name, hash) =>
      emit ("lifecycle fixture certified revision " ^ name ^ "=" ^ hash))
      sealed
  in expect "lifecycle fixture has the declared sealed bool/core context"
    (names (map #1 sealed) = names declared_core_theories)
  end

fun task18_allowed source = List.mapPartial (fn binding =>
  if hhLearnSession.binding_owner binding <> SOME "bool" then NONE
  else case hhLearnSession.binding_fact_id binding of
      SOME id => SOME
        {id = id, name = hhLearnSession.binding_name binding}
    | NONE => NONE) (hhLearnSession.source_database source)

fun test_hhReadiness_service_boundaries () =
  let
    exception ServiceBody of unit ref
    exception ServiceClock of unit ref
    val body_token = ref ()
    val clock_token = ref ()
    val root = fixture_root ()
    val _ = remove_tree root
    val _ = hhPosixFS.ensure_directory root
    val base = join root "base"
    val state = join root "state"
    val identity = "readiness-service-boundaries"
    val preparation = {base_root = base, state_root = state,
                       store_id = identity}
    val _ = ignore (hhReadiness.prepare_fixture preparation)
    val original = hhReadiness.check_setup hhReadiness.CachedDelta
      {state_root = state, store_id = identity}
    val _ = hhReadiness.prepare_cache preparation
    val prepared_service = hhLearnSession.public_service ()
    val _ = expect "boundary cache preparation publishes without a worker"
      (#phase (hhLearnSession.worker_diagnostics prepared_service) =
         hhLearnSession.WorkerNotStarted andalso
       #active_threads (hhLearnSession.heap_diagnostics prepared_service) = 0
       andalso not (isSome (hhLearnSession.managed_service identity)) andalso
       hhReadiness.check_setup hhReadiness.CachedDelta
         {state_root = state, store_id = identity} = original)
    fun queries () : hhReadiness.query list =
      [{identity = "boundary-truth", filter = "mesh", goal = ([], ``T``),
        n = 1}]
    fun retired service =
      #active_threads (hhLearnSession.heap_diagnostics service) = 0 andalso
      not (isSome (hhLearnSession.managed_service identity))
    fun clean label =
      let
        val notified = ref 0
        val sample = hhReadiness.measure
          {condition = hhReadiness.CachedDelta, base_root = base,
           state_root = state, store_id = identity, queries = queries,
           cancelled = fn () => false, post_load_clock = Time.now,
           on_ready = fn _ => notified := !notified + 1}
        val service = hhLearnSession.public_service ()
      in expect ("boundary service clean successor " ^ label)
        (#outcome sample = hhReadiness.Ready andalso !notified = 1 andalso
         #post_load_valid sample andalso
         hhReadinessMetrics.valid_report (#metrics sample) andalso
         #shutdown sample = "complete" andalso retired service andalso
         isSome (#model sample) andalso not (null (#rankings sample)))
      end
    val _ = clean "initial cache publication"
    fun persistent first clock_first =
      let
        val acquired = ref NONE
        val armed = ref false
        val notified = ref 0
        fun owned () = case hhLearnSession.managed_service identity of
            NONE => false
          | SOME service =>
              (acquired := SOME service;
               #active_threads (hhLearnSession.heap_diagnostics service) > 0)
        fun cancelled () =
          if not clock_first andalso owned () then
            (armed := true; raise first) else false
        fun clock () = if !armed orelse owned () then
            (armed := true;
             if clock_first then raise first
             else raise ServiceClock clock_token)
          else Time.now ()
        val sample = hhReadiness.measure
          {condition = hhReadiness.CachedDelta, base_root = base,
           state_root = state, store_id = identity, queries = queries,
           cancelled = cancelled, post_load_clock = clock,
           on_ready = fn _ => notified := !notified + 1}
        val exact = case (#outcome sample, first) of
            (hhReadiness.Cancelled, hhReadinessMetrics.Cancelled) => true
          | (hhReadiness.Failed message, error) =>
              message = General.exnMessage error
          | _ => false
      in
        expect "boundary acquired service retires after persistent diagnostics"
          (!armed andalso isSome (!acquired) andalso exact andalso
           !notified = 0 andalso not (#post_load_valid sample) andalso
           not (hhReadinessMetrics.valid_report (#metrics sample)) andalso
           #shutdown sample = "complete" andalso retired (valOf (!acquired)));
        clean "persistent clock/body"
      end
    val _ = persistent (ServiceClock clock_token) true
    val _ = persistent Interrupt true
    val _ = persistent (ServiceBody body_token) false
    val _ = persistent hhReadinessMetrics.Cancelled false
    (* A real earlier shutdown receipt is not an owner receipt. Its later
       typed NotRunning/WorkerStopped result must not be called a successful
       never-started retirement. Both selection success and earlier body
       error orders use the actual started service and actual shutdown. *)
    fun stopped_before_owner fail_body =
      let
        val observed = ref NONE
        val receipt = ref false
        val sample = hhReadiness.measure
          {condition = hhReadiness.CachedDelta, base_root = base,
           state_root = state, store_id = identity, queries = queries,
           cancelled = fn () => false, post_load_clock = Time.now,
           on_ready = fn _ =>
             let
               val service = hhLearnSession.public_service ()
               val _ = observed := SOME service
               val actual = hhLearnSession.learning_shutdown service
                 {deadline = Time.+ (Time.now (), Time.fromSeconds 30)}
               val _ = receipt := (case actual of
                   hhLearnSession.LearningFlushed _ => true | _ => false)
             in if fail_body then raise ServiceBody body_token else () end}
        val exact = case #outcome sample of hhReadiness.Failed message =>
            if fail_body then message = General.exnMessage
              (ServiceBody body_token) else true
          | _ => false
      in
        expect "boundary started shutdown rejection remains failed and retired"
          (!receipt andalso exact andalso #shutdown sample <> "complete"
           andalso isSome (!observed) andalso retired (valOf (!observed)));
        clean "typed started shutdown rejection"
      end
    val _ = stopped_before_owner false
    val _ = stopped_before_owner true
    val (cache_cancelled, _) = hhReadinessMetrics.capture
      {clock = Time.now, cancelled = fn () =>
         hhReadinessMetrics.current_counter "bytes_read" > 0}
      (fn () => hhReadiness.prepare_cache preparation)
    val cache_service = hhLearnSession.public_service ()
    val _ = expect "boundary failed cache preparation retires its real service"
      ((case cache_cancelled of Exn.Exn hhReadinessMetrics.Cancelled => true
          | _ => false) andalso retired cache_service andalso
       hhReadiness.check_setup hhReadiness.CachedDelta
         {state_root = state, store_id = identity} = original)
    val _ = hhReadiness.prepare_cache preparation
    val _ = clean "cache preparation recovery"
    val failed_preparation =
      {base_root = join root "failed-base",
       state_root = join root "failed-state",
       store_id = "readiness-failed-preparation"}
    val (fixture_cancelled, _) = hhReadinessMetrics.capture
      {clock = Time.now, cancelled = fn () =>
         hhReadinessMetrics.current_counter "base_feature_rows" > 0}
      (fn () => hhReadiness.prepare_fixture failed_preparation)
    val fixture_service = hhLearnSession.public_service ()
    val _ = expect "boundary failed base preparation retires unstarted service"
      ((case fixture_cancelled of Exn.Exn hhReadinessMetrics.Cancelled => true
          | _ => false) andalso
       #active_threads (hhLearnSession.heap_diagnostics fixture_service) = 0
       andalso #phase (hhLearnSession.worker_diagnostics fixture_service) =
         hhLearnSession.WorkerNotStarted)
    val _ = ignore (hhReadiness.prepare_fixture failed_preparation)
    val _ = hhReadiness.prepare_cache failed_preparation
    val _ = expect "boundary failed fixture preparation has clean successor"
      (#generation (hhReadiness.check_setup hhReadiness.CachedDelta
        {state_root = #state_root failed_preparation,
         store_id = #store_id failed_preparation}) > 0 andalso
       #active_threads (hhLearnSession.heap_diagnostics
         (hhLearnSession.public_service ())) = 0)
    val _ = remove_tree root
  in () end


fun test_hhReadiness_retirement_causes () =
  let
    exception RetirementCause of unit ref
    exception RetirementDiagnostic of unit ref
    val first_token = ref ()
    val later_token = ref ()
    val root = fixture_root ()
    val _ = remove_tree root
    val _ = hhPosixFS.ensure_directory root
    val base = join root "base"
    val state = join root "state"
    val identity = "readiness-retirement-causes"
    val preparation = {base_root = base, state_root = state,
                       store_id = identity}
    val _ = ignore (hhReadiness.prepare_fixture preparation)
    val _ = hhReadiness.prepare_cache preparation
    fun exact (RetirementCause a, RetirementCause b) = a = b
      | exact (RetirementDiagnostic a, RetirementDiagnostic b) = a = b
      | exact (Interrupt, Interrupt) = true
      | exact (hhReadinessMetrics.Cancelled,
               hhReadinessMetrics.Cancelled) = true
      | exact _ = false
    fun clean label =
      let
        val sample = hhReadiness.measure
          {condition = hhReadiness.CachedDelta, base_root = base,
           state_root = state, store_id = identity,
           queries = fn () => [{identity = "retirement-truth", filter = "mesh",
             goal = ([], ``T``), n = 1}], cancelled = fn () => false,
           post_load_clock = Time.now, on_ready = fn _ => ()}
      in expect ("retirement actual clean successor " ^ label)
        (#outcome sample = hhReadiness.Ready andalso
         #shutdown sample = "complete" andalso
         #post_load_valid sample andalso
         hhReadinessMetrics.valid_report (#metrics sample)) end
    fun exercise first earlier_body diagnostic_fails =
      let
        val acquired = ref NONE
        val actual_receipt = ref false
        val diagnostic = ref "not-started"
        fun release service =
          let
            val _ = diagnostic := "pending"
            fun operation () =
              let
                val receipt = hhLearnSession.learning_shutdown service
                  {deadline = Time.+ (Time.now (), Time.fromSeconds 30)}
                val _ = actual_receipt := (case receipt of
                    hhLearnSession.LearningFlushed _ => true | _ => false)
                val _ = expect
                  "retirement actual shutdown receipt before fault"
                  (!actual_receipt andalso #active_threads
                    (hhLearnSession.heap_diagnostics service) = 0)
              in raise first end
            fun record _ =
              (diagnostic := "failed";
               if diagnostic_fails then
                 raise RetirementDiagnostic later_token else ())
          in ignore (hhReadinessMetrics.retire
               {operation = operation, record = record}) end
        val outcome = Exn.capture (fn () => hhReadinessMetrics.with_owner
          release (fn (register, _) =>
            let
              val service = register (fn () =>
                hhLearnSession.initialize {identity = identity})
              val _ = acquired := SOME service
              val source = valOf (hhLearnSession.current_source service)
              val options : hhConfig.learning_options =
                {automatic = false, state_dir = state, base_dir = base,
                 derived_cache = true, commit_interval = Time.fromSeconds 30,
                 compaction_journal_bytes = 64 * 1024 * 1024,
                 compaction_snapshot_factor = 4}
              val _ = hhLearnSession.start_learning_captured service
                {options = options, view = "public",
                 constants = hhLearn.default_constants,
                 limits = hhLearnSession.default_worker_limits,
                 graceful_timeout = Time.fromSeconds 30, source = source,
                 theories = ["bool"], allowed = task18_allowed source}
              val _ = expect
                "retirement real started worker before owner close"
                (#active_threads
                  (hhLearnSession.heap_diagnostics service) > 0)
            in if earlier_body then raise RetirementCause first_token
               else () end)) ()
        val expected = if earlier_body then RetirementCause first_token
                       else first
      in
        expect "retirement original cleanup or earlier body exception survives"
          ((case outcome of Exn.Exn error => exact (error, expected)
              | _ => false) andalso !actual_receipt andalso
           !diagnostic = "failed" andalso isSome (!acquired) andalso
           #active_threads
             (hhLearnSession.heap_diagnostics (valOf (!acquired))) = 0 andalso
           not (isSome (hhLearnSession.managed_service identity)));
        clean "first/converse"
      end
    val _ = List.app (fn first =>
      (exercise first false false; exercise first false true;
       exercise first true true))
      [RetirementCause first_token, Interrupt, hhReadinessMetrics.Cancelled]
    (* A diagnostic fault after actual successful shutdown is itself first. *)
    val diagnostic_receipt = ref false
    val diagnostic_outcome = Exn.capture (fn () =>
      hhReadinessMetrics.with_owner
        (fn service => ignore (hhReadinessMetrics.retire
          {operation = fn () =>
             let val receipt = hhLearnSession.learning_shutdown service
               {deadline = Time.+ (Time.now (), Time.fromSeconds 30)}
             in diagnostic_receipt := (case receipt of
                  hhLearnSession.LearningFlushFailed
                    hhLearnSession.LearningNotRunning =>
                    #phase (hhLearnSession.worker_diagnostics service) =
                      hhLearnSession.WorkerNotStarted andalso
                    #active_threads
                      (hhLearnSession.heap_diagnostics service) = 0
                | _ => false); receipt end,
           record = fn _ => raise RetirementDiagnostic later_token}))
        (fn (register, _) => ignore (register (fn () =>
          hhLearnSession.initialize {identity = identity})))) ()
    val _ = expect "retirement successful actual receipt then diagnostic fault"
      (!diagnostic_receipt andalso (case diagnostic_outcome of
        Exn.Exn (RetirementDiagnostic token) => token = later_token
      | _ => false))
    val _ = clean "successful receipt diagnostic failure"
    val _ = remove_tree root
  in () end


fun main () =
  (hhSelftestDirectory.with_child_directory (fn () =>
    let
      val _ = check_fixture_context ()
      val _ = case CommandLine.arguments () of
          ["service-boundaries"] => test_hhReadiness_service_boundaries ()
        | ["retirement-causes"] => test_hhReadiness_retirement_causes ()
        | _ => raise Fail "unknown readiness lifecycle fixture"
    in () end)
   handle error =>
     (ignore (Exn.capture (fn () =>
        let
          val message = General.exnMessage error
          val bounded = String.substring
            (message, 0, Int.min (String.size message, 4096))
          val _ = TextIO.output
            (TextIO.stdErr, "readiness lifecycle exception: " ^
             bounded ^ "\n")
        in TextIO.flushOut TextIO.stdErr end) ());
      Exn.reraise error))
