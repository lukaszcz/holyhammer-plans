open HolKernel hhLearnUserRestartFixtureTheory

fun required name =
  case OS.Process.getEnv name of
      SOME value => value
    | NONE => raise Fail ("missing " ^ name)

fun write_file path text =
  let
    val output = TextIO.openOut path
    val result = Exn.capture (fn () => TextIO.output (output, text)) ()
    val _ = TextIO.closeOut output
  in Exn.release result end

fun wait_path path =
  let
    (* The parent owns the terminal process-group deadline.  Raising here
       would turn a harness timeout into retryable materialization work. *)
    fun loop () =
      if OS.FileSys.access (path, []) then ()
      else (OS.Process.sleep (Time.fromMilliseconds 10); loop ())
  in loop () end

fun term_resistant_group control =
  Posix.Process.exec
    ("/bin/sh", ["sh", "-c",
     "trap '' TERM; printf '%s\\n' \"$$\" > \"$1.member\"; " ^
     ": > \"$1.member-ready\"; : > \"$1.ready\"; " ^
     "while :; do :; done",
     "sh", control])

fun observation_count evidence = List.foldl (fn (item, count) =>
  count + length (hhLearnData.evidence_observations item)) 0 evidence

fun status_text status =
  case status of
      hhLearnSession.Queued => "queued"
    | hhLearnSession.Running => "running"
    | hhLearnSession.Completed => "completed"
    | hhLearnSession.Failed message => "failed:" ^ message
    | hhLearnSession.Cancelled => "cancelled"

fun start root base =
  let
    val service = hhLearnSession.initialize
      {identity = "task19-process-store"}
    val source = hhLearnSession.rescan service
    val store = hhLearnAssemble.store_handle
      {state_root = root, store_id = "task19-process-store"}
    val committed = hhLearnAssemble.read_committed store
    val writer = hhLearnStore.open_writer
      {state_dir = root, store_id = "task19-process-store",
       reset_epoch = #epoch committed,
       snapshot_generation = #generation committed}
    val limits = hhLearnSession.worker_limits
      {commit_interval = Time.zeroTime, max_batch = 4,
       commit_attempts = 1, retry_backoff = Time.zeroTime}
    val _ = hhLearnSession.start_worker service
      {cache = hhLearnAssemble.cache_handle
         {state_root = root, access = hhLearnAssemble.CacheDisabled},
       store = store, writer = writer, base_root = base,
       view = "task19-process", constants = hhLearn.default_constants,
       initial_epoch = #epoch committed, limits = limits}
    val _ = hhLearnSession.start_learning_controls service
      {automatic = false, initial_epoch = #epoch committed,
       graceful_timeout = Time.fromSeconds 120}
  in (service, source) end

fun request source label =
  let
    val variable = Term.mk_var (label, Type.bool)
    val capture = hhLearnSession.capture_anonymous
      {source = source,
       goal = ([], boolSyntax.mk_eq (variable, variable)),
       premises = [], unresolved = []}
  in
    {source = source, theories = ["bool"], allowed = [],
     input = hhLearnSession.CapturedHuman
       {bindings = [], proofs = [capture]}}
  end

fun bool_allowed source = List.mapPartial (fn binding =>
  if hhLearnSession.binding_owner binding <> SOME "bool" then NONE
  else case hhLearnSession.binding_fact_id binding of
      SOME id => SOME
        {id = id, name = hhLearnSession.binding_name binding}
    | NONE => NONE) (hhLearnSession.source_database source)

fun capture_count source label evidence =
  let
    val variable = Term.mk_var (label, Type.bool)
    val goal = ([], boolSyntax.mk_eq (variable, variable))
    val expected = hhLearnData.subject_canonical
      (hhLearnData.goal_subject (hhLearnData.goal_id_in
        (hhLearnSession.source_context source) goal))
    val observations = List.concat
      (map hhLearnData.evidence_observations evidence)
  in
    length (List.filter (fn observation =>
      hhLearnData.subject_canonical
        (hhLearnData.feature_variant_subject
          (hhLearnData.document_variant
            (hhLearnData.observation_document observation))) = expected)
      observations)
  end

fun shutdown service =
  hhLearnSession.learning_shutdown service
    {deadline = Time.+ (Time.now (), Time.fromSeconds 300)}

fun require condition message = if condition then () else raise Fail message
fun bounded_deadline () = Time.+ (Time.now (), Time.fromSeconds 120)
fun await predicate =
  let val deadline = bounded_deadline ()
      fun loop () = if predicate () then ()
        else if Time.<= (deadline, Time.now ()) then
          raise Fail "review regression barrier timed out"
        else (OS.Process.sleep (Time.fromMilliseconds 5); loop ())
  in loop () end
fun latch name = Synchronized.var name false
fun signal variable = Synchronized.change variable (fn _ => true)
fun await_latch variable = await (fn () => Synchronized.value variable)
fun complete outcome = case outcome of
    hhLearnSession.LearningFlushed _ => true | _ => false
fun short_deadline () = Time.+ (Time.now (), Time.fromMilliseconds 40)
fun empty_request source =
  {source = source, theories = [], allowed = [],
   input = hhLearnSession.Refresh}
fun configure root ops =
  let
    val identity = "task19-review-regressions"
    val service = hhLearnSession.initialize {identity = identity}
    val source = hhLearnSession.rescan service
    val store = hhLearnAssemble.store_handle
      {state_root = root, store_id = identity}
    val committed = hhLearnAssemble.read_committed store
    val writer = hhLearnStore.open_writer_with ops
      {state_dir = root, store_id = identity,
       reset_epoch = #epoch committed,
       snapshot_generation = #generation committed}
    val _ = hhLearnSession.start_worker service
      {cache = hhLearnAssemble.cache_handle
         {state_root = root, access = hhLearnAssemble.CacheDisabled},
       store = store, writer = writer, base_root = root ^ "-base",
       view = identity, constants = hhLearn.default_constants,
       initial_epoch = #epoch committed,
       limits = hhLearnSession.worker_limits
         {commit_interval = Time.zeroTime, max_batch = 1,
          commit_attempts = 1, retry_backoff = Time.zeroTime}}
    val _ = hhLearnSession.start_learning_controls service
      {automatic = false, initial_epoch = #epoch committed,
       graceful_timeout = Time.fromSeconds 120}
  in (service, source, writer) end
fun writer_ops lock sync rename =
  let val ordinary = hhLearnStore.default_writer_ops in
    {try_lock = lock, unlock = #unlock ordinary,
     write_vec = #write_vec ordinary, sync = sync,
     truncate = #truncate ordinary, rename = rename,
     sync_directory = #sync_directory ordinary}
  end
fun spawn_external_reset root control =
  let
    val hol = OS.Path.concat (Globals.HOLDIR, "bin/hol")
    val heap = OS.Path.concat (Globals.HOLDIR, "bin/hol.state0")
    val token = hhSelftestDirectory.allocate_child ()
    val registered = Unsynchronized.ref NONE
    val forked = Unsynchronized.ref false
    val result = Exn.capture (fn () =>
      let
        val pid = hhSelftestDirectory.fork_child
          (fn pid => (registered := SOME pid; forked := true)) (fn () =>
            (OS.FileSys.chDir hhSelftestDirectory.repository_directory;
             Posix.Process.exece
              (hol, [hol, "--gcthreads=1", "run", "--holstate=" ^ heap,
                     "learning-process"],
               hhSelftestDirectory.child_environment token @
               ["HHLEARN_ROOT=" ^ root, "HHLEARN_BASE=" ^ root ^ "-base",
                "HHLEARN_CONTROL=" ^ control,
                "HHLEARN_ACTION=external-reset", "HOLDIR=" ^ Globals.HOLDIR,
                "PATH=" ^ valOf (OS.Process.getEnv "PATH")])))
        val _ = hhSelftestDirectory.register_child token
          {pid = pid, pgid = Posix.ProcEnv.getpgrp (),
           action = "external-reset", control = control}
        val deadline = Time.+ (Time.now (), Time.fromSeconds 300)
        fun wait () =
          case hhSelftestDirectory.poll_child pid
              (fn _ => registered := NONE) of
              SOME status => status
            | NONE => if Time.<= (deadline, Time.now ()) then
                raise Fail "nested external reset exceeded deadline"
              else (OS.Process.sleep (Time.fromMilliseconds 20); wait ())
        val status = wait ()
      in require (status = Posix.Process.W_EXITED)
        "external reset failed" end) ()
    (* Nested helpers share the outer PG. Never signal that PG here, and
       retain their subtree until the root parent has reaped the whole PG. *)
    val cleaned = Exn.capture (fn () => case !registered of
        NONE => ()
      | SOME pid =>
          (Posix.Process.kill (Posix.Process.K_PROC pid, Posix.Signal.kill)
             handle OS.SysErr (_, SOME code) =>
               if OS.errorName code = "ESRCH" then () else
                 raise OS.SysErr ("nested helper signal", SOME code);
           case hhSelftestDirectory.drain_child pid
               (fn _ => registered := NONE)
               (Time.+ (Time.now (), Time.fromSeconds 2)) of
                 SOME _ => ()
               | NONE => raise Fail
                   "nested leader did not exit after SIGKILL")) ()
    val _ = if !forked then () else hhSelftestDirectory.release_child token
    val _ = Exn.release cleaned
  in Exn.release result end

fun reset_owner_regressions root control =
  let
    val ordinary = hhLearnStore.default_writer_ops
    fun scenario retained disposition =
      let
        val suffix = (if retained then "retry-" else "initial-") ^ disposition
        val directory = OS.Path.concat (root, suffix)
        val fault = Unsynchronized.ref (if retained then "retryable"
          else disposition)
        fun lock fd = case !fault of
            "retryable" => false
          | "cancelled" => raise Interrupt
          | _ => #try_lock ordinary fd
        val (service, source, _) = configure directory
          (writer_ops lock (#sync ordinary) (#rename ordinary))
        val entered = latch "reset-outcome"
        val release = latch "reset-release"
        fun barrier () = (signal entered; await_latch release)
        val _ = if retained then () else
          hhLearnSession.inject_reset_outcome_action service barrier
        val old = hhLearnSession.hh_relearn_captured service
          (empty_request source)
        val waiter_a = Synchronized.var "reset-waiter-a" NONE
        val waiter_b = Synchronized.var "reset-waiter-b" NONE
        fun waiter variable = ignore (Thread.fork
          (fn () =>
             let val status = hhLearnSession.hh_learning_wait old
             in Synchronized.change variable (fn _ => SOME status) end, []))
        val _ = waiter waiter_a
        val _ = waiter waiter_b
        val flush_done = latch "retry-flush-done"
        val _ = if not retained then () else
          (await (fn () =>
             let val diagnostic = hhLearnSession.learning_diagnostics service
             in #reset_pending diagnostic andalso
                #running_jobs diagnostic = 1 andalso
                isSome (#last_persistence_error diagnostic) end);
           let val diagnostic = hhLearnSession.learning_diagnostics service
           in require (#queued_jobs diagnostic = 0 andalso
                #completed_jobs diagnostic = 0 andalso
                #failed_jobs diagnostic = 0 andalso
                #cancelled_jobs diagnostic = 0)
             "retained reset missing from coherent diagnostics" end;
           hhLearnSession.inject_reset_outcome_action service barrier;
           fault := disposition;
           ignore (Thread.fork (fn () =>
             (ignore (hhLearnSession.learning_flush service
               {deadline = bounded_deadline ()}); signal flush_done), [])))
        val _ = await_latch entered
        val _ = fault := "durable"
        val _ = spawn_external_reset directory (control ^ "-" ^ suffix)
        val _ = hhLearnSession.learning_reload_captured service
          {source = source, theories = [], allowed = []}
        val external = hhLearnStore.replay_file
          (OS.Path.concat (directory, "state"))
        val fresh = hhLearnSession.hh_relearn_captured service
          (empty_request source)
        val _ = require (hhLearnSession.hh_learning_status old =
          hhLearnSession.Cancelled) "external reset did not retire old owner"
        val _ = signal release
        val _ = if retained then await_latch flush_done else ()
        val _ = await (fn () => hhLearnSession.hh_learning_status fresh =
          hhLearnSession.Completed)
        val _ = await (fn () => isSome (Synchronized.value waiter_a) andalso
          isSome (Synchronized.value waiter_b))
        val flushed = hhLearnSession.learning_flush service
          {deadline = bounded_deadline ()}
        val diagnostic = hhLearnSession.learning_diagnostics service
        val replay = hhLearnStore.replay_file
          (OS.Path.concat (directory, "state"))
        val expected_epoch = #current_epoch external + 1
        val _ = require (Synchronized.value waiter_a =
            SOME hhLearnSession.Cancelled andalso
          Synchronized.value waiter_b = SOME hhLearnSession.Cancelled andalso
          #current_epoch replay = expected_epoch andalso
          #reset_epoch diagnostic = expected_epoch andalso
          #queued_jobs diagnostic = 0 andalso #running_jobs diagnostic = 0
          andalso #completed_jobs diagnostic = 1 andalso
          #cancelled_jobs diagnostic = 1 andalso #failed_jobs diagnostic = 0
          andalso not (#reset_pending diagnostic) andalso
          not (isSome (#last_persistence_error diagnostic)) andalso
          complete flushed) ("stale reset outcome: " ^ suffix)
        val _ = require (complete (shutdown service)) "reset shutdown failed"
      in TextIO.print ("reset-owner " ^ suffix ^ " OK\n") end
  in List.app (fn retained => List.app (scenario retained)
    ["cancelled", "retryable", "durable"]) [false, true] end

fun reset_settlement_regressions root =
  let
    val ordinary = hhLearnStore.default_writer_ops
    fun scenario retained disposition =
      let
        val suffix = (if retained then "retry-" else "initial-") ^ disposition
        val fault = Unsynchronized.ref (if retained then "retryable"
          else disposition)
        fun lock fd = case !fault of
            "retryable" => false
          | "cancelled" => raise Interrupt
          | _ => #try_lock ordinary fd
        val (service, source, writer) = configure
          (OS.Path.concat (root, "settlement-" ^ suffix))
          (writer_ops lock (#sync ordinary) (#rename ordinary))
        fun advance () =
          let
            val _ = fault := "durable"
            val result = hhLearnStore.commit writer
              {epoch = 0, operations = [hhLearnStore.reset],
               cancelled = fn () => false, attempts = 1,
               backoff = Time.zeroTime}
          in require (case result of hhLearnStore.Durable _ => true
            | _ => false) "settlement external epoch advance failed" end
        val _ = if not retained andalso disposition = "failed"
          then advance () else ()
        val entered = latch "settlement-entered"
        val release = latch "settlement-release"
        val _ = hhLearnSession.inject_reset_settlement_action service
          (fn () => (signal entered; await_latch release))
        val old = hhLearnSession.hh_unlearn service
        val waiter_a = Synchronized.var "settlement-waiter-a" NONE
        val waiter_b = Synchronized.var "settlement-waiter-b" NONE
        val _ = List.app (fn variable => ignore (Thread.fork (fn () =>
          let val status = hhLearnSession.hh_learning_wait old
          in Synchronized.change variable (fn _ => SOME status) end, [])))
          [waiter_a, waiter_b]
        val done = latch "settlement-retry-done"
        val _ = if not retained then () else
          (await (fn () => isSome (#last_persistence_error
             (hhLearnSession.learning_diagnostics service)));
           if disposition = "failed" then advance () else ();
           fault := disposition;
           ignore (Thread.fork (fn () =>
             (ignore (hhLearnSession.learning_flush service
               {deadline = bounded_deadline ()}); signal done), [])))
        val _ = await_latch entered
        val status = hhLearnSession.hh_learning_status old
        val expected = case disposition of
            "durable" => status = hhLearnSession.Completed
          | "cancelled" => status = hhLearnSession.Cancelled
          | _ => (case status of hhLearnSession.Failed _ => true | _ => false)
        val _ = await (fn () => Synchronized.value waiter_a = SOME status
          andalso Synchronized.value waiter_b = SOME status)
        val settled = hhLearnSession.learning_diagnostics service
        val _ = require (expected andalso not (#reset_pending settled) andalso
          #queued_jobs settled = 0 andalso #running_jobs settled = 0 andalso
          #completed_jobs settled = (if disposition = "durable" then 1 else 0)
          andalso #failed_jobs settled = (if disposition = "failed" then 1
            else 0) andalso #cancelled_jobs settled =
            (if disposition = "cancelled" then 1 else 0))
          ("non-atomic reset settlement: " ^ suffix)
        val _ = if disposition = "failed" then
          hhLearnSession.learning_reload_captured service
            {source = source, theories = [], allowed = []} else ()
        val _ = fault := "retryable"
        val fresh = hhLearnSession.hh_unlearn service
        val successor = hhLearnSession.learning_diagnostics service
        val _ = require (#reset_pending successor andalso
          #queued_jobs successor + #running_jobs successor = 1 andalso
          #completed_jobs successor = #completed_jobs settled andalso
          #failed_jobs successor = #failed_jobs settled andalso
          #cancelled_jobs successor = #cancelled_jobs settled andalso
          hhLearnSession.hh_learning_status old = status)
          "successor reset rewrote settled terminal result or counts"
        val _ = signal release
        val _ = if retained then await_latch done else ()
        val _ = fault := "durable"
        val _ = require (complete (hhLearnSession.learning_flush service
          {deadline = bounded_deadline ()}) andalso
          hhLearnSession.hh_learning_wait fresh = hhLearnSession.Completed
          andalso hhLearnSession.hh_learning_status old = status andalso
          complete (shutdown service)) "settlement successor recovery failed"
      in TextIO.print ("reset-settlement " ^ suffix ^ " OK\n") end
  in List.app (fn retained => List.app (scenario retained)
    ["durable", "cancelled", "failed"]) [false, true] end

fun retained_handoff_successor root =
  let
    val ordinary = hhLearnStore.default_writer_ops
    val unavailable = Unsynchronized.ref true
    fun lock fd = not (!unavailable) andalso #try_lock ordinary fd
    val (service, source, _) = configure
      (OS.Path.concat (root, "retained-handoff-successor"))
      (writer_ops lock (#sync ordinary) (#rename ordinary))
    val old = hhLearnSession.hh_relearn_captured service (empty_request source)
    val waiter_a = Synchronized.var "successor-waiter-a" NONE
    val waiter_b = Synchronized.var "successor-waiter-b" NONE
    val _ = List.app (fn variable => ignore (Thread.fork (fn () =>
      let val status = hhLearnSession.hh_learning_wait old
      in Synchronized.change variable (fn _ => SOME status) end, [])))
      [waiter_a, waiter_b]
    val _ = await (fn () => isSome (#last_persistence_error
      (hhLearnSession.learning_diagnostics service)))
    val entered = latch "successor-handoff-entered"
    val release = latch "successor-handoff-release"
    val done = latch "successor-handoff-done"
    val _ = hhLearnSession.inject_learning_submit_action service
      (fn () => (signal entered; await_latch release))
    val _ = unavailable := false
    val _ = ignore (Thread.fork (fn () =>
      (ignore (hhLearnSession.learning_flush service
        {deadline = bounded_deadline ()}); signal done), []))
    val _ = await_latch entered
    val _ = unavailable := true
    val fresh = hhLearnSession.hh_unlearn service
    val _ = await (fn () => Synchronized.value waiter_a =
      SOME hhLearnSession.Cancelled andalso Synchronized.value waiter_b =
      SOME hhLearnSession.Cancelled)
    val _ = await (fn () => #running_jobs
      (hhLearnSession.learning_diagnostics service) = 1)
    val diagnostic = hhLearnSession.learning_diagnostics service
    val _ = require (hhLearnSession.hh_learning_status old =
      hhLearnSession.Cancelled andalso #reset_pending diagnostic andalso
      #queued_jobs diagnostic = 0 andalso #running_jobs diagnostic = 1 andalso
      #cancelled_jobs diagnostic = 1 andalso #completed_jobs diagnostic = 0
      andalso #failed_jobs diagnostic = 0 andalso
      not (Synchronized.value done))
      "successor lost retained scan job while its resource owner was blocked"
    val _ = signal release
    val _ = await_latch done
    val _ = unavailable := false
    val _ = require (complete (hhLearnSession.learning_flush service
      {deadline = bounded_deadline ()}) andalso
      hhLearnSession.hh_learning_wait fresh = hhLearnSession.Completed andalso
      hhLearnSession.hh_learning_status old = hhLearnSession.Cancelled andalso
      complete (shutdown service)) "retained successor recovery failed"
  in TextIO.print "retained-handoff successor both waiters retired OK\n" end

fun maintenance_recovery_boundary root =
  let
    val ordinary = hhLearnStore.default_writer_ops
    val thresholds = hhLearnStore.maintenance_thresholds
      {max_journal_bytes = 0, size_factor = 0}
    fun scenario reset =
      let
        val suffix = if reset then "reset" else "cancel"
        val directory = OS.Path.concat (root, "recovery-boundary-" ^ suffix)
        val state = OS.Path.concat (directory, "state")
        val entered = latch "recovery-sync-entered"
        val release = latch "recovery-sync-release"
        val blocked = Unsynchronized.ref false
        val unavailable = Unsynchronized.ref false
        val cancelled = Unsynchronized.ref false
        val replacements = Unsynchronized.ref 0
        val parent_synced = Unsynchronized.ref false
        fun lock fd = not (!unavailable) andalso #try_lock ordinary fd
        fun sync_directory path =
          (#sync_directory ordinary path;
           if !blocked andalso OS.Path.file path = "learning-recovery" then
             (blocked := false; signal entered; await_latch release) else ();
           if path = directory then parent_synced := true else ())
        fun rename paths =
          (if #new paths = state then
             (require (!parent_synced) "primary rename preceded recovery root";
              replacements := !replacements + 1) else ();
           #rename ordinary paths)
        val ops : hhLearnStore.writer_ops =
          {try_lock = lock, unlock = #unlock ordinary,
           write_vec = #write_vec ordinary, sync = #sync ordinary,
           truncate = #truncate ordinary, rename = rename,
           sync_directory = sync_directory}
        val (service, _, writer) = configure directory ops
        val seed = hhLearnSession.hh_unlearn service
        val _ = require (hhLearnSession.hh_learning_wait seed =
          hhLearnSession.Completed) "recovery boundary seed failed"
        val _ = write_file state (hhPosixFS.read_text state ^ "TX")
        val original = hhPosixFS.read_text state
        val token = case hhLearnStore.prepare_compaction writer thresholds of
            hhLearnStore.MaintenancePrepared token => token
          | _ => raise Fail "recovery boundary preparation failed"
        val result = Synchronized.var "recovery-result" NONE
        val done = latch "recovery-done"
        val _ = blocked := true
        val _ = if reset then
          (hhLearnSession.configure_learning_maintenance service
             {journal_bytes = 0, snapshot_factor = 0};
           ignore (Thread.fork (fn () =>
             (ignore (hhLearnSession.learning_flush service
               {deadline = bounded_deadline ()}); signal done), [])))
          else ignore (Thread.fork (fn () =>
            let val outcome = hhLearnStore.publish_maintenance writer
              {pending = token, cancelled = fn () => !cancelled,
               attempts = 1, backoff = Time.zeroTime}
            in Synchronized.change result (fn _ => SOME outcome);
               signal done end, []))
        val _ = await_latch entered
        val _ = unavailable := reset
        val successor = if reset then SOME (hhLearnSession.hh_unlearn service)
          else (cancelled := true; NONE)
        val _ = signal release
        val _ = await_latch done
        val _ = require (!parent_synced andalso !replacements = 0 andalso
          hhPosixFS.read_text state = original andalso
          (if reset then hhLearnSession.hh_learning_status
             (valOf successor) = hhLearnSession.Running orelse
             hhLearnSession.hh_learning_status (valOf successor) =
               hhLearnSession.Queued
           else case Synchronized.value result of
               SOME (hhLearnStore.MaintenanceNotDurable
                 {pending, error = hhLearnStore.Cancelled}) =>
                   hhLearnStore.maintenance_pending_equal (pending, token)
             | _ => false)) "recovery sync cancellation replaced primary state"
        val _ = unavailable := false
        val _ = if reset then require (complete
          (hhLearnSession.learning_flush service
            {deadline = bounded_deadline ()})
          andalso hhLearnSession.hh_learning_wait (valOf successor) =
            hhLearnSession.Completed) "recovery reset did not recover" else ()
        val _ = require (complete (shutdown service))
          "recovery boundary shutdown failed"
      in TextIO.print ("maintenance recovery boundary " ^ suffix ^ " OK\n") end
  in scenario false; scenario true end

fun retained_retry_join_regressions root control =
  let
    val ordinary = hhLearnStore.default_writer_ops
    fun timed_out result = case result of
        hhLearnSession.LearningFlushFailed hhLearnSession.LearningTimedOut =>
          true
      | _ => false
    fun followers service =
      let
        val one = Synchronized.var "retry-follower-one" NONE
        val two = Synchronized.var "retry-follower-two" NONE
        val _ = List.app (fn result => ignore (Thread.fork (fn () =>
          let val outcome = hhLearnSession.learning_flush service
            {deadline = short_deadline ()}
          in Synchronized.change result (fn _ => SOME outcome) end, [])))
          [one, two]
        val _ = await (fn () => isSome (Synchronized.value one) andalso
          isSome (Synchronized.value two))
      in require (timed_out (valOf (Synchronized.value one)) andalso
           timed_out (valOf (Synchronized.value two)))
           "retained followers did not join through their deadlines" end
    fun election_gap superseded =
      let
        val suffix = if superseded then "superseded" else "election"
        val directory = OS.Path.concat (root, "retry-join-" ^ suffix)
        val unavailable = Unsynchronized.ref true
        val calls = Unsynchronized.ref 0
        fun lock fd = (calls := !calls + 1;
          not (!unavailable) andalso #try_lock ordinary fd)
        val (service, source, _) = configure directory
          (writer_ops lock (#sync ordinary) (#rename ordinary))
        val old = hhLearnSession.hh_unlearn service
        val _ = await (fn () => isSome (#last_persistence_error
          (hhLearnSession.learning_diagnostics service)))
        val old_entered = latch "retry-election-entered"
        val old_release = latch "retry-election-release"
        val _ = hhLearnSession.inject_reset_retry_launch_action service
          (fn () => (signal old_entered; await_latch old_release))
        val old_result = Synchronized.var "retry-election-result" NONE
        fun flush result =
          let val outcome = hhLearnSession.learning_flush service
            {deadline = bounded_deadline ()}
          in Synchronized.change result (fn _ => SOME outcome) end
        val _ = unavailable := false
        val _ = ignore (Thread.fork (fn () => flush old_result, []))
        val _ = await_latch old_entered
        val _ = followers service
        val _ = require (Synchronized.value old_result = NONE andalso
          hhLearnSession.hh_learning_status old = hhLearnSession.Running
          andalso !calls = 1)
          "followers cancelled or duplicated the elected writer"
        val new_entered = latch "retry-successor-election-entered"
        val new_release = latch "retry-successor-election-release"
        val new_result = Synchronized.var "retry-successor-result" NONE
        val fresh = if not superseded then old else
          let
            val _ = spawn_external_reset directory (control ^ "-retry-join")
            val _ = hhLearnSession.learning_reload_captured service
              {source = source, theories = [], allowed = []}
            val _ = unavailable := true
            val job = hhLearnSession.hh_unlearn service
            val _ = await (fn () => isSome (#last_persistence_error
              (hhLearnSession.learning_diagnostics service)))
            val _ = hhLearnSession.inject_reset_retry_launch_action service
              (fn () => (signal new_entered; await_latch new_release))
            val _ = unavailable := false
            val _ = ignore (Thread.fork (fn () => flush new_result, []))
            val _ = await_latch new_entered
            val _ = signal old_release
            val _ = followers service
            val diagnostic = hhLearnSession.learning_diagnostics service
            val _ = require (Synchronized.value old_result = NONE andalso
              Synchronized.value new_result = NONE andalso !calls = 2 andalso
              hhLearnSession.hh_learning_status old = hhLearnSession.Cancelled
              andalso #running_jobs diagnostic = 1 andalso
              #queued_jobs diagnostic = 0 andalso
              #cancelled_jobs diagnostic = 1 andalso
              #completed_jobs diagnostic = 0)
              "obsolete launch replaced or cancelled its successor owner"
          in job end
        val _ = if superseded then signal new_release else signal old_release
        val _ = await (fn () => isSome (Synchronized.value old_result) andalso
          (not superseded orelse isSome (Synchronized.value new_result)))
        val _ = require (complete (valOf (Synchronized.value old_result))
          andalso (not superseded orelse
            complete (valOf (Synchronized.value new_result))) andalso
          hhLearnSession.hh_learning_wait fresh = hhLearnSession.Completed
          andalso !calls = (if superseded then 3 else 2) andalso
          complete (shutdown service)) "elected retry did not recover once"
      in TextIO.print ("retained-retry join " ^ suffix ^ " OK\n") end
    fun retryable () =
      let
        val unavailable = Unsynchronized.ref true
        val block = Unsynchronized.ref false
        val calls = Unsynchronized.ref 0
        val entered = latch "retryable-join-entered"
        val release = latch "retryable-join-release"
        fun lock fd =
          (calls := !calls + 1;
           if !block then (block := false; signal entered;
             await_latch release) else ();
           not (!unavailable) andalso #try_lock ordinary fd)
        val (service, _, _) = configure
          (OS.Path.concat (root, "retry-join-retryable"))
          (writer_ops lock (#sync ordinary) (#rename ordinary))
        val job = hhLearnSession.hh_unlearn service
        val _ = await (fn () => isSome (#last_persistence_error
          (hhLearnSession.learning_diagnostics service)))
        val owner = Synchronized.var "retryable-join-owner" NONE
        val one = Synchronized.var "retryable-join-one" NONE
        val two = Synchronized.var "retryable-join-two" NONE
        val _ = block := true
        fun flush result =
          let val outcome = hhLearnSession.learning_flush service
            {deadline = bounded_deadline ()}
          in Synchronized.change result (fn _ => SOME outcome) end
        val _ = ignore (Thread.fork (fn () => flush owner, []))
        val _ = await_latch entered
        (* Both followers are forced into the existing resource's wait, not
           a later explicit election after its retryable outcome. *)
        val joined = Synchronized.var "retryable-followers-joined" 0
        val _ = hhLearnSession.inject_reset_retry_join_action service
          (fn () => Synchronized.change joined (fn count => count + 1))
        val _ = List.app (fn result => ignore (Thread.fork
          (fn () => flush result, []))) [one, two]
        val _ = await (fn () => Synchronized.value joined = 2)
        val _ = signal release
        val _ = await (fn () => List.all (fn result =>
          isSome (Synchronized.value result)) [owner, one, two])
        val outcome = valOf (Synchronized.value owner)
        val pending = case outcome of hhLearnSession.LearningFlushFailed
            (hhLearnSession.LearningPending _) => true | _ => false
        val diagnostic = hhLearnSession.learning_diagnostics service
        val _ = require (pending andalso Synchronized.value one = SOME outcome
          andalso Synchronized.value two = SOME outcome andalso !calls = 2
          andalso #reset_pending diagnostic andalso
          #running_jobs diagnostic = 1 andalso #queued_jobs diagnostic = 0)
          "joined retry failure lost pending work or elected extra writers"
        val _ = unavailable := false
        val _ = require (complete (hhLearnSession.learning_flush service
          {deadline = bounded_deadline ()}) andalso !calls = 3 andalso
          hhLearnSession.hh_learning_wait job = hhLearnSession.Completed
          andalso complete (shutdown service)) "joined failure recovery failed"
      in TextIO.print "retained-retry join shared retryable outcome OK\n" end
    fun launch_interrupt () =
      let
        val unavailable = Unsynchronized.ref true
        val calls = Unsynchronized.ref 0
        fun lock fd = (calls := !calls + 1;
          not (!unavailable) andalso #try_lock ordinary fd)
        val directory = OS.Path.concat (root, "retry-join-launch-interrupt")
        val state = OS.Path.concat (directory, "state")
        fun present () = OS.FileSys.access (state, [])
        val (service, _, _) = configure directory
          (writer_ops lock (#sync ordinary) (#rename ordinary))
        val job = hhLearnSession.hh_unlearn service
        val _ = await (fn () => isSome (#last_persistence_error
          (hhLearnSession.learning_diagnostics service)))
        val existed = present ()
        val bytes = if existed then hhPosixFS.read_text state else ""
        val _ = hhLearnSession.inject_reset_retry_launch_action service
          (fn () => raise Interrupt)
        val interrupted = Exn.capture (fn () =>
          hhLearnSession.learning_flush service
            {deadline = bounded_deadline ()}) ()
        val diagnostic = hhLearnSession.learning_diagnostics service
        val _ = require ((case interrupted of
            Exn.Exn error => Exn.is_interrupt error | _ => false) andalso
          !calls = 1 andalso present () = existed andalso
          (not existed orelse hhPosixFS.read_text state = bytes) andalso
          #reset_pending diagnostic andalso #running_jobs diagnostic = 1
          andalso #queued_jobs diagnostic = 0 andalso
          #cancelled_jobs diagnostic = 0 andalso #failed_jobs diagnostic = 0
          andalso #completed_jobs diagnostic = 0)
          "launch interruption was swallowed or lost exact pending ownership"
        val _ = unavailable := false
        val _ = require (complete (hhLearnSession.learning_flush service
          {deadline = bounded_deadline ()}) andalso !calls = 2 andalso
          hhLearnSession.hh_learning_wait job = hhLearnSession.Completed
          andalso complete (shutdown service))
          "interrupted election was not released for bounded recovery"
      in TextIO.print
        "retained-retry launch interrupt unwinds and recovers OK\n"
      end
    fun registered_interrupt () =
      let
        val unavailable = Unsynchronized.ref true
        val block = Unsynchronized.ref false
        val calls = Unsynchronized.ref 0
        val entered = latch "registered-retry-entered"
        val release = latch "registered-retry-release"
        fun lock fd =
          (calls := !calls + 1;
           if !block then (block := false; signal entered;
             await_latch release) else ();
           not (!unavailable) andalso #try_lock ordinary fd)
        val (service, _, _) = configure
          (OS.Path.concat (root, "retry-join-registered-interrupt"))
          (writer_ops lock (#sync ordinary) (#rename ordinary))
        val job = hhLearnSession.hh_unlearn service
        val _ = await (fn () => isSome (#last_persistence_error
          (hhLearnSession.learning_diagnostics service)))
        val result = Synchronized.var "registered-retry-caller-result" NONE
        val _ = unavailable := false
        val _ = block := true
        val caller = Thread.fork (fn () =>
          let val outcome = Exn.capture (fn () =>
            hhLearnSession.learning_flush service
              {deadline = bounded_deadline ()}) ()
          in Synchronized.change result (fn _ => SOME outcome) end, [])
        val _ = await_latch entered
        val _ = Thread.interrupt caller
        val _ = await (fn () => isSome (Synchronized.value result))
        val interrupted = case Synchronized.value result of
            SOME (Exn.Exn error) => Exn.is_interrupt error | _ => false
        val _ = followers service
        val _ = require (interrupted andalso !calls = 2 andalso
          hhLearnSession.hh_learning_status job = hhLearnSession.Running)
          "caller interruption detached or cancelled its registered writer"
        val _ = signal release
        val _ = require (complete (hhLearnSession.learning_flush service
          {deadline = bounded_deadline ()}) andalso !calls = 2 andalso
          hhLearnSession.hh_learning_wait job = hhLearnSession.Completed
          andalso complete (shutdown service))
          "registered retry resource did not finish after caller interruption"
      in TextIO.print
        "retained-retry interrupted caller keeps owned writer OK\n"
      end
  in
    election_gap false; election_gap true; retryable (); launch_interrupt ();
    registered_interrupt ()
  end

fun maintenance_regressions root =
  let
    val ordinary = hhLearnStore.default_writer_ops
    val directory = OS.Path.concat (root, "maintenance")
    val after_lock_cancel = Unsynchronized.ref false
    val cancel = Unsynchronized.ref false
    val failing_rename = Unsynchronized.ref false
    val block_sync = Unsynchronized.ref false
    val sync_entered = latch "maintenance-sync"
    val sync_release = latch "maintenance-sync-release"
    fun lock fd =
      let val acquired = #try_lock ordinary fd
          val _ = if acquired andalso !after_lock_cancel
            then cancel := true else ()
      in acquired end
    fun sync fd =
      (if !block_sync then
         (block_sync := false; signal sync_entered; await_latch sync_release)
       else (); #sync ordinary fd)
    fun rename fields = if !failing_rename then
        raise Fail "review maintenance rename failure"
      else #rename ordinary fields
    val (service, source, writer) = configure directory
      (writer_ops lock sync rename)
    val seed = hhLearnSession.hh_unlearn service
    val _ = require (hhLearnSession.hh_learning_wait seed =
      hhLearnSession.Completed) "maintenance seed reset failed"
    val state = OS.Path.concat (directory, "state")
    val original_bytes = hhPosixFS.read_text state
    val thresholds = hhLearnStore.maintenance_thresholds
      {max_journal_bytes = 0, size_factor = 0}
    val token = case hhLearnStore.prepare_compaction writer thresholds of
        hhLearnStore.MaintenancePrepared token => token
      | _ => raise Fail "maintenance preparation failed"
    val _ = after_lock_cancel := true
    val cancelled = hhLearnStore.publish_maintenance writer
      {pending = token, cancelled = fn () => !cancel,
       attempts = 1, backoff = Time.zeroTime}
    val _ = require (case cancelled of
        hhLearnStore.MaintenanceNotDurable
          {pending, error = hhLearnStore.Cancelled} =>
            hhLearnStore.maintenance_pending_equal (pending, token)
      | _ => false) "after-lock cancellation published maintenance"
    val _ = require (original_bytes = hhPosixFS.read_text state)
      "after-lock cancellation changed source bytes"
    val _ = after_lock_cancel := false
    val _ = cancel := false
    val _ = hhLearnSession.configure_learning_maintenance service
      {journal_bytes = 0, snapshot_factor = 0}
    val _ = failing_rename := true
    val failed = hhLearnSession.learning_flush service
      {deadline = bounded_deadline ()}
    val _ = require (not (complete failed) andalso
      #maintenance_pending (hhLearnSession.learning_diagnostics service))
      "maintenance failure did not retain token"
    val append = hhLearnSession.hh_learn_captured service
      let val {source, input, ...} =
        request source "task19-maintenance-append"
      in {source = source, theories = [], allowed = [], input = input} end
    val _ = require (hhLearnSession.hh_learning_wait append =
      hhLearnSession.Completed) "source advancement failed"
    val advanced = hhLearnStore.replay_file state
    val _ = failing_rename := false
    val recovered = hhLearnSession.learning_flush service
      {deadline = bounded_deadline ()}
    val compacted = hhLearnStore.replay_file state
    val _ = TextIO.print (String.concat
      ["append-recovery complete=", Bool.toString (complete recovered),
       " advanced=", IntInf.toString (#sequence advanced),
       " compacted=", IntInf.toString (#sequence compacted),
       " epoch=", IntInf.toString (#current_epoch compacted),
       " observations=", Int.toString (observation_count (#evidence compacted)),
       " exact=", Bool.toString (hhLearnData.encode_retained_snapshot
         (#evidence compacted) = hhLearnData.encode_retained_snapshot
           (#evidence advanced)), "\n"])
    val _ = require (complete recovered andalso
      #current_epoch compacted = #current_epoch advanced andalso
      #sequence compacted = #sequence advanced + 1 andalso
      observation_count (#evidence compacted) = 1 andalso
      hhLearnData.encode_retained_snapshot (#evidence compacted) =
        hhLearnData.encode_retained_snapshot (#evidence advanced))
      "advanced-source maintenance did not recover exact history"
    (* A failed old-epoch token is explicitly superseded by reset. *)
    val _ = failing_rename := true
    val _ = ignore (hhLearnSession.learning_flush service
      {deadline = bounded_deadline ()})
    val _ = failing_rename := false
    val reset = hhLearnSession.hh_unlearn service
    val _ = require (hhLearnSession.hh_learning_wait reset =
      hhLearnSession.Completed) "reset failed to supersede maintenance"
    val _ = require (complete (hhLearnSession.learning_flush service
      {deadline = bounded_deadline ()})) "old-epoch maintenance stayed pending"
    (* A pre-publication temporary sync is allowed to finish after the short
       deadline, but its owner must retain all resources and cancellation. *)
    val _ = block_sync := true
    val background_done = latch "maintenance-background-done"
    val _ = ignore (Thread.fork (fn () =>
      (ignore (hhLearnSession.learning_flush service
        {deadline = bounded_deadline ()}); signal background_done), []))
    val _ = await_latch sync_entered
    val unchanged = hhPosixFS.read_text state
    val started = Time.now ()
    val stopped = hhLearnSession.learning_shutdown service
      {deadline = short_deadline ()}
    val elapsed = Time.- (Time.now (), started)
    val _ = require (not (complete stopped) andalso
      Time.< (elapsed, Time.fromSeconds 1) andalso
      unchanged = hhPosixFS.read_text state andalso
      #maintenance_pending (hhLearnSession.learning_diagnostics service))
      "blocked reversible maintenance made shutdown unbounded"
    val _ = signal sync_release
    val _ = await_latch background_done
    val _ = require (unchanged = hhPosixFS.read_text state)
      "cancelled staging published after shutdown deadline"
    val _ = require (complete (hhLearnSession.learning_flush service
      {deadline = bounded_deadline ()})) "staging cancellation did not recover"
    (* Delay an already durable receipt across a newer reset. *)
    val receipt_entered = latch "maintenance-receipt"
    val receipt_release = latch "maintenance-receipt-release"
    val receipt_done = latch "maintenance-receipt-done"
    val _ = hhLearnSession.inject_maintenance_receipt_action service
      (fn () => (signal receipt_entered; await_latch receipt_release))
    val _ = ignore (Thread.fork (fn () =>
      (ignore (hhLearnSession.learning_flush service
        {deadline = bounded_deadline ()}); signal receipt_done), []))
    val _ = await_latch receipt_entered
    val _ = spawn_external_reset directory (root ^ "-maintenance-reset")
    val _ = hhLearnSession.learning_reload_captured service
      {source = source, theories = [], allowed = []}
    val newest = hhLearnSession.learning_diagnostics service
    val _ = signal receipt_release
    val _ = await_latch receipt_done
    val final = hhLearnSession.learning_diagnostics service
    val flushed = hhLearnSession.learning_flush service
      {deadline = bounded_deadline ()}
    val _ = require (#reset_epoch final = #reset_epoch newest andalso
      #committed_generation final >= #committed_generation newest andalso
      (case flushed of hhLearnSession.LearningFlushed
          {epoch, committed_generation} =>
            epoch = #reset_epoch final andalso
            committed_generation >= #committed_generation final
        | _ => false)) "delayed maintenance receipt regressed acknowledgment"
    val _ = require (complete (shutdown service)) "maintenance shutdown failed"
  in TextIO.print "maintenance-owner recovery deadline receipt OK\n" end

fun maintenance_large_cancellation root =
  let
    val directory = OS.Path.concat (root, "large-cancellation")
    val writer = hhLearnStore.open_writer
      {state_dir = directory, store_id = "task19-large-maintenance-" ^
         CharVector.tabulate (1024 * 1024, fn _ => #"x"),
       reset_epoch = 0, snapshot_generation = 0}
    val seeded = hhLearnStore.commit writer
      {epoch = 0, operations = [hhLearnStore.reset],
       cancelled = fn () => false, attempts = 1, backoff = Time.zeroTime}
    val _ = require (case seeded of hhLearnStore.Durable _ => true
      | _ => false) "large maintenance seed failed"
    val state = OS.Path.concat (directory, "state")
    val original_bytes = hhPosixFS.read_text state
    val thresholds = hhLearnStore.maintenance_thresholds
      {max_journal_bytes = 0, size_factor = 0}
    val calls = Unsynchronized.ref 0
    val prepared = hhLearnStore.prepare_compaction_with_checkpoint
      (fn () => calls := !calls + 1) writer thresholds
    val token = case prepared of
        hhLearnStore.MaintenancePrepared token => token
      | _ => raise Fail "large maintenance preparation failed"
    val total = !calls
    fun cancelled_prepare cutoff =
      let
        val count = Unsynchronized.ref 0
        fun poll () = (count := !count + 1;
          if !count >= cutoff then raise Interrupt else ())
        val outcome = hhLearnStore.prepare_compaction_with_checkpoint
          poll writer thresholds
      in require (case outcome of
          hhLearnStore.MaintenancePreparationFailed hhLearnStore.Cancelled =>
            original_bytes = hhPosixFS.read_text state andalso !count = cutoff
        | _ => false) "large preparation cancellation ignored" end
    (* Read/replay consumes the earlier part of the calibrated traversal;
       the final traversal hashes all source bytes, followed by a final poll. *)
    val _ = require (total > 1024) "large source did not exercise checkpoints"
    val _ = List.app cancelled_prepare [32, total div 2, total - 2, total]
    val validation_calls = Unsynchronized.ref 0
    val outcome = hhLearnStore.publish_maintenance writer
      {pending = token, cancelled = fn () =>
         (validation_calls := !validation_calls + 1;
          !validation_calls >= 128), attempts = 1, backoff = Time.zeroTime}
    val _ = require (case outcome of
        hhLearnStore.MaintenanceNotDurable
          {pending, error = hhLearnStore.Cancelled} =>
            hhLearnStore.maintenance_pending_equal (pending, token) andalso
            original_bytes = hhPosixFS.read_text state
      | _ => false) "large under-lock validation cancellation ignored"
  in TextIO.print "maintenance-large read replay hash validation OK\n" end

fun retained_retry_deadline root =
  let
    val ordinary = hhLearnStore.default_writer_ops
    val fault = Unsynchronized.ref true
    val block = Unsynchronized.ref false
    val entered = latch "retry-deadline-entered"
    val release = latch "retry-deadline-release"
    fun lock fd = if !fault then false else
      (if !block then
         (block := false; signal entered; await_latch release) else ();
       #try_lock ordinary fd)
    val (service, _, _) = configure
      (OS.Path.concat (root, "retry-deadline"))
      (writer_ops lock (#sync ordinary) (#rename ordinary))
    val job = hhLearnSession.hh_unlearn service
    val _ = await (fn () => isSome (#last_persistence_error
      (hhLearnSession.learning_diagnostics service)))
    val _ = fault := false
    val _ = block := true
    val flush_done = latch "retry-deadline-flush-done"
    val _ = ignore (Thread.fork (fn () =>
      (ignore (hhLearnSession.learning_flush service
        {deadline = bounded_deadline ()}); signal flush_done), []))
    val _ = await_latch entered
    val started = Time.now ()
    val stopped = hhLearnSession.learning_shutdown service
      {deadline = short_deadline ()}
    val _ = require (not (complete stopped) andalso
      Time.< (Time.- (Time.now (), started), Time.fromSeconds 1) andalso
      hhLearnSession.hh_learning_status job = hhLearnSession.Running andalso
      #running_jobs (hhLearnSession.learning_diagnostics service) = 1)
      "blocked retained retry made shutdown unbounded or lied about ownership"
    val _ = signal release
    val _ = await_latch flush_done
    val _ = require (hhLearnSession.hh_learning_wait job =
      hhLearnSession.Cancelled andalso complete (shutdown service))
      "retained owner did not finish truthful pre-publication cancellation"
  in TextIO.print "retained-retry bounded join truthful cancellation OK\n" end

fun retained_handoff_and_read_receipt root =
  let
    val ordinary = hhLearnStore.default_writer_ops
    val unavailable = Unsynchronized.ref true
    fun lock fd = not (!unavailable) andalso #try_lock ordinary fd
    val directory = OS.Path.concat (root, "retained-handoff")
    val (service, source, _) = configure directory
      (writer_ops lock (#sync ordinary) (#rename ordinary))
    val job = hhLearnSession.hh_relearn_captured service (empty_request source)
    val waiter_a = Synchronized.var "handoff-waiter-a" NONE
    val waiter_b = Synchronized.var "handoff-waiter-b" NONE
    val _ = List.app (fn variable => ignore (Thread.fork
      (fn () =>
        let val status = hhLearnSession.hh_learning_wait job
        in Synchronized.change variable (fn _ => SOME status) end, [])))
      [waiter_a, waiter_b]
    val _ = await (fn () => isSome (#last_persistence_error
      (hhLearnSession.learning_diagnostics service)))
    val handoff_entered = latch "retained-handoff-entered"
    val handoff_release = latch "retained-handoff-release"
    val done = latch "retained-handoff-done"
    val _ = hhLearnSession.inject_learning_submit_action service
      (fn () => (signal handoff_entered; await_latch handoff_release))
    val _ = unavailable := false
    val _ = ignore (Thread.fork (fn () =>
      (ignore (hhLearnSession.learning_flush service
        {deadline = bounded_deadline ()}); signal done), []))
    val _ = await_latch handoff_entered
    val diagnostic = hhLearnSession.learning_diagnostics service
    val _ = require (#queued_jobs diagnostic = 0 andalso
      #running_jobs diagnostic = 1 andalso #completed_jobs diagnostic = 0
      andalso #failed_jobs diagnostic = 0 andalso
      #cancelled_jobs diagnostic = 0 andalso not (#reset_pending diagnostic)
      andalso Synchronized.value waiter_a = NONE andalso
      Synchronized.value waiter_b = NONE)
      "durable retained scan handoff disappeared or counted twice"
    val _ = signal handoff_release
    val _ = await_latch done
    val _ = await (fn () => Synchronized.value waiter_a =
      SOME hhLearnSession.Completed andalso
      Synchronized.value waiter_b = SOME hhLearnSession.Completed)
    val retired = hhLearnSession.learning_diagnostics service
    val _ = require (#running_jobs retired = 0 andalso
      #queued_jobs retired = 0 andalso #completed_jobs retired = 1)
      "terminal retained scan diagnostics differ from both waiters"
    val read_entered = latch "read-receipt-entered"
    val read_release = latch "read-receipt-release"
    val read_done = latch "read-receipt-done"
    val _ = hhLearnSession.inject_reload_receipt_action service
      (fn () => (signal read_entered; await_latch read_release))
    val _ = ignore (Thread.fork (fn () =>
      (hhLearnSession.learning_reload_captured service
        {source = source, theories = [], allowed = []}; signal read_done), []))
    val _ = await_latch read_entered
    val reset = hhLearnSession.hh_unlearn service
    val _ = require (hhLearnSession.hh_learning_wait reset =
      hhLearnSession.Completed) "newer reset failed across read receipt"
    val newest = hhLearnSession.learning_diagnostics service
    val _ = signal read_release
    val _ = await_latch read_done
    val final = hhLearnSession.learning_diagnostics service
    val _ = require (#reset_epoch final = #reset_epoch newest andalso
      #committed_generation final >= #committed_generation newest andalso
      not (#reset_pending final) andalso complete (shutdown service))
      "older coherent read regressed epoch/generation or fence"
  in TextIO.print
    "retained-handoff both waiters exact diagnostics read receipt OK\n"
  end

fun inflight_maintenance_reset root =
  let
    val ordinary = hhLearnStore.default_writer_ops
    val blocking = Unsynchronized.ref false
    val entered = latch "inflight-maintenance-entered"
    val release = latch "inflight-maintenance-release"
    fun sync fd =
      (if !blocking then
         (blocking := false; signal entered; await_latch release) else ();
       #sync ordinary fd)
    val directory = OS.Path.concat (root, "inflight-maintenance")
    val (service, _, _) = configure directory
      (writer_ops (#try_lock ordinary) sync (#rename ordinary))
    val seed = hhLearnSession.hh_unlearn service
    val _ = require (hhLearnSession.hh_learning_wait seed =
      hhLearnSession.Completed) "inflight seed failed"
    val _ = hhLearnSession.configure_learning_maintenance service
      {journal_bytes = 0, snapshot_factor = 0}
    val _ = blocking := true
    val done = latch "inflight-maintenance-done"
    val _ = ignore (Thread.fork (fn () =>
      (ignore (hhLearnSession.learning_flush service
        {deadline = bounded_deadline ()}); signal done), []))
    val _ = await_latch entered
    val state = OS.Path.concat (directory, "state")
    val original = hhPosixFS.read_text state
    val reset = hhLearnSession.hh_unlearn service
    val _ = await (fn () => #reset_pending
      (hhLearnSession.learning_diagnostics service))
    val _ = signal release
    val _ = await_latch done
    val _ = require (original = hhPosixFS.read_text state)
      "superseded in-flight maintenance published an old epoch"
    val recovered = hhLearnSession.learning_flush service
      {deadline = bounded_deadline ()}
    val _ = require (complete recovered andalso
      hhLearnSession.hh_learning_wait reset = hhLearnSession.Completed)
      "in-flight maintenance reset did not recover boundedly"
    val replay = hhLearnStore.replay_file state
    val diagnostic = hhLearnSession.learning_diagnostics service
    val _ = require (#current_epoch replay = 2 andalso
      #reset_epoch diagnostic = 2 andalso null (#evidence replay) andalso
      not (#maintenance_pending diagnostic) andalso
      complete (shutdown service)) "old maintenance token was resurrected"
  in TextIO.print
    "inflight-maintenance reset exact epoch bounded recovery OK\n" end

fun user_restart root base control learn =
  let
    val owner = "hhLearnUserRestartFixture"
    val directory = OS.Path.concat (root, "user-theory")
    val (service, source) = start directory base
    val context = hhLearnSession.source_context source
    val fixture_bindings = List.filter (fn binding =>
      hhLearnSession.binding_owner binding = SOME owner andalso
      isSome (hhLearnSession.binding_fact_id binding))
      (hhLearnSession.source_database source)
    val _ = require (length fixture_bindings = 2)
      "sealed fixture must expose exactly two named human facts"
    fun binding name = valOf (List.find (fn item =>
      hhLearnSession.binding_local_name item = name) fixture_bindings)
    val premise = valOf (hhLearnSession.binding_fact_id (binding "premise"))
    val dependent = valOf
      (hhLearnSession.binding_fact_id (binding "dependent"))
    val revision = hhLearnData.theory_revision_in context owner
    val _ = require (not (OS.FileSys.access
      (OS.Path.concat (base, "manifest"), [])))
      "user fixture must have no generated base rows"
    val state = OS.Path.concat (directory, "state")
    val original_bytes = if learn then "" else hhPosixFS.read_text state
    val _ = if learn then
      let val job = hhLearnSession.hh_learn service in
        require (hhLearnSession.hh_learning_wait job =
          hhLearnSession.Completed) "production hh_learn failed user fixture"
      end else ();
    val _ = hhLearnSession.learning_reload_captured service
        {source = source, theories = [owner], allowed =
         map (fn item =>
           {id = valOf (hhLearnSession.binding_fact_id item),
            name = hhLearnSession.binding_name item}) fixture_bindings}
    val replay = hhLearnStore.replay_file state
    val facts = List.concat (map hhLearnData.evidence_facts (#evidence replay))
    val proofs = List.concat
      (map hhLearnData.evidence_source_proofs (#evidence replay))
    fun selected id = hhLearnData.fact_id_equal (id, premise) orelse
      hhLearnData.fact_id_equal (id, dependent)
    val selected_facts = List.filter
      (selected o hhLearnData.fact_record_id) facts
    val selected_proofs = List.filter
      (selected o hhLearnData.source_proof_owner) proofs
    val dependent_proof = valOf (List.find (fn proof =>
      hhLearnData.fact_id_equal
        (dependent, hhLearnData.source_proof_owner proof)) selected_proofs)
    val witnesses = hhLearnData.source_proof_witnesses dependent_proof
    val _ = require (length selected_facts = 2 andalso
      length selected_proofs = 2 andalso length witnesses = 1 andalso
      List.all (fn witness =>
        hhLearnData.source_witness_provenance witness = hhLearnData.HumanProof
        andalso hhLearnData.source_witness_source witness =
          "kernel:" ^ hhLearnSession.binding_name (binding "dependent")
        andalso List.exists (fn id => hhLearnData.fact_id_equal (id, premise))
          (hhLearnData.dependency_resolved
            (hhLearnData.source_witness_evidence witness))) witnesses)
      "named user proof identities or human dependency provenance differ"
    val diagnostic = hhLearnSession.learning_diagnostics service
    val invocation = hhLearnSession.acquire_generation service source
    val generation = valOf (hhLearnSession.invocation_generation invocation)
    val result = hhLearnSession.generation_result generation
    val model = hhLearn.nb_integer_model_counts (#model result)
    val canonical = hhLearn.nb_integer_model_counts
      (hhLearn.train_nb_from_views hhLearn.default_constants (#views result))
    val _ = require (model = canonical andalso
      #active_facts diagnostic >= 2 andalso #delta_facts diagnostic >= 2
      andalso #observations diagnostic >= 2 andalso
      #documents diagnostic >= 2 andalso not (#automatic diagnostic))
      "compatible user recovery model/evidence counts differ"
    fun integers values = String.concatWith "," (map Int.toString values)
    fun frequencies values = String.concatWith ","
      (map (fn (feature, count) => Int.toString feature ^ ":" ^
         Int.toString count) values)
    val exact_model = String.concat
      (map (fn {document, features} => "D:" ^ document ^ ":" ^
         integers features ^ "\n") (#documents model) @
       map (fn (document, count) => "R:" ^ document ^ ":" ^
         Int.toString count ^ "\n") (#references model) @
       map (fn {fact, name, total, frequencies = values} =>
         "C:" ^ fact ^ ":" ^ name ^ ":" ^ Int.toString total ^ ":" ^
         frequencies values ^ "\n") (#candidates model) @
       map (fn {observation, active, effective, features} =>
         "O:" ^ observation ^ ":" ^ Bool.toString active ^ ":" ^
         String.concatWith "," effective ^ ":" ^ integers features ^ "\n")
         (#observations model))
    val signature_text = String.concat
      [hhLearnData.theory_revision_canonical revision, "\n",
       hhLearnData.fact_id_canonical premise, "\n",
       hhLearnData.fact_id_canonical dependent, "\n",
       hhLearnData.document_canonical
         (hhLearnData.source_proof_document dependent_proof), "\n",
       hhLearnData.source_witness_canonical (hd witnesses), "\n",
       "facts=2\nproofs=2\nwitnesses=1\ndependencies=1\n",
       "active=", Int.toString (#active_facts diagnostic), "\n",
       "delta=", Int.toString (#delta_facts diagnostic), "\n",
       "documents=", Int.toString (#documents diagnostic), "\n",
       "observations=", Int.toString (#observations diagnostic), "\n",
       "model-documents=", Int.toString (length (#documents model)), "\n",
       "model-observations=", Int.toString (length (#observations model)),
       "\nmodel-candidates=", Int.toString (length (#candidates model)), "\n",
       exact_model]
    val signature_path = root ^ "-user-signature"
    val _ = if learn then write_file signature_path signature_text else
      require (signature_text = hhPosixFS.read_text signature_path andalso
        original_bytes = hhPosixFS.read_text state)
        "fresh named user revision/evidence restart changed state or identity"
    val _ = require (complete (shutdown service)) "user fixture shutdown failed"
  in write_file control "user-theory identities dependency model restart OK\n"
  end

fun run () =
  let
    val root = required "HHLEARN_ROOT"
    val base = required "HHLEARN_BASE"
    val control = required "HHLEARN_CONTROL"
    val action = required "HHLEARN_ACTION"
  in
    if action = "task21-abrupt" then
      let
        val service = hhLearnSession.initialize
          {identity = "task19-process-store"}
        val source = valOf (hhLearnSession.current_source service)
        val options : hhConfig.learning_options =
          {automatic = false, state_dir = root, base_dir = base,
           commit_interval = Time.fromSeconds 30,
           compaction_journal_bytes = 67108864,
           compaction_snapshot_factor = 4, derived_cache = false}
        val limits = hhLearnSession.worker_limits
          {commit_interval = Time.fromSeconds 30, max_batch = 4,
           commit_attempts = 1, retry_backoff = Time.zeroTime}
        val _ = hhLearnSession.start_learning_captured service
          {options = options, view = "task21-abrupt",
           constants = hhLearn.default_constants, limits = limits,
           graceful_timeout = Time.fromSeconds 120, source = source,
           theories = ["bool"], allowed = bool_allowed source}
        val seeded = hhLearnSession.hh_unlearn service
        val seeded_flush = hhLearnSession.learning_flush service
          {deadline = Time.+ (Time.now (), Time.fromSeconds 120)}
        val _ = require
          (hhLearnSession.hh_learning_status seeded =
             hhLearnSession.Completed andalso
           complete seeded_flush) "task21 abrupt seed reset failed"
        val ready = control ^ ".ready"
        val release = control ^ ".release"
        val _ = hhLearnSession.inject_materialize_action service (fn () =>
          (write_file ready "ready\n"; wait_path release))
        val _ = ignore (hhLearnSession.hh_learn_captured service
          (request source "task21-abrupt-uncommitted"))
        val _ = wait_path ready
      in Posix.Process.exit 0w23 end
    else if action = "external-reset" then
      let
        val committed = hhLearnAssemble.read_committed
          (hhLearnAssemble.store_handle
            {state_root = root, store_id = "task19-review-regressions"})
        val writer = hhLearnStore.open_writer
          {state_dir = root, store_id = "task19-review-regressions",
           reset_epoch = #epoch committed,
           snapshot_generation = #generation committed}
        val outcome = hhLearnStore.commit writer
          {epoch = #epoch committed, operations = [hhLearnStore.reset],
           cancelled = fn () => false, attempts = 1, backoff = Time.zeroTime}
      in require (case outcome of hhLearnStore.Durable _ => true
        | _ => false) "external reset failed" end
    else if action = "review-regressions" then
      (reset_owner_regressions root control;
       reset_settlement_regressions root;
       retained_handoff_successor root;
       retained_retry_join_regressions root control;
       maintenance_recovery_boundary root;
       maintenance_large_cancellation root;
       retained_retry_deadline root;
       retained_handoff_and_read_receipt root;
       inflight_maintenance_reset root;
       maintenance_regressions root;
       write_file control "review-regressions complete OK\n")
    else if action = "user-learn" orelse action = "user-readonly" then
      user_restart root base control (action = "user-learn")
    else if action = "hang" orelse action = "hang-kill" then
      (Feedback.quiet_messages Theory.new_theory "hhSelftestKilledOutput";
       ignore (Theory.save_thm ("killed_output", Thm.REFL
         (Term.mk_thy_const {Thy = "bool", Name = "T", Ty = Type.bool})));
       Theory.export_theory ();
       write_file (control ^ ".ready") "ready\n";
       wait_path (control ^ ".release"))
    else if action = "hang-resistant" then
      term_resistant_group control
    else if action = "inspect" then
      let
        val replay = hhLearnStore.replay_file (OS.Path.concat (root, "state"))
      in
        write_file control (String.concat
          ["epoch=", IntInf.toString (#current_epoch replay), "\nsequence=",
           IntInf.toString (#sequence replay), "\nobservations=",
           Int.toString (observation_count (#evidence replay)), "\n"])
      end
    else if action = "production-readonly" then
      let
        val state_root = OS.Path.concat (root, "production-readonly")
        val identity = "task19-production-readonly"
        val seed = hhLearnStore.open_writer
          {state_dir = state_root, store_id = identity,
           reset_epoch = 0, snapshot_generation = 0}
        val seeded = hhLearnStore.commit seed
          {epoch = 0, operations = [hhLearnStore.reset],
           cancelled = fn () => false, attempts = 1,
           backoff = Time.zeroTime}
        val state = OS.Path.concat (state_root, "state")
        val bytes_before = hhPosixFS.read_text state
        val service = hhLearnSession.initialize {identity = identity}
        val options : hhConfig.learning_options =
          {automatic = false, state_dir = state_root, base_dir = base,
           commit_interval = Time.zeroTime,
           compaction_journal_bytes = 0,
           compaction_snapshot_factor = 0, derived_cache = false}
        val _ = hhLearnSession.start_learning service
          {options = options, view = "task19-production-readonly",
           constants = hhLearn.default_constants,
           limits = hhLearnSession.default_worker_limits,
           graceful_timeout = Time.fromSeconds 120}
        val stopped = shutdown service
        val after = hhPosixFS.read_text state
      in
        write_file control (String.concat
          ["seeded=", Bool.toString (case seeded of
               hhLearnStore.Durable _ => true | _ => false),
           "\nunchanged=", Bool.toString (bytes_before = after), "\n",
           case stopped of
               hhLearnSession.LearningFlushed _ => "shutdown=complete\n"
             | _ => "shutdown=failed\n"])
      end
    else if action = "dual-exit" then
      let
        val root_a = OS.Path.concat (root, "exit-a")
        val root_b = OS.Path.concat (root, "exit-b")
        val (service_a, source_a) = start root_a base
        val (service_b, source_b) = start root_b base
        val job_a = hhLearnSession.hh_learn_captured service_a
          (request source_a "task19-exit-a")
        val job_b = hhLearnSession.hh_learn_captured service_b
          (request source_b "task19-exit-b")
      in
        write_file control
          (status_text (hhLearnSession.hh_learning_status job_a) ^ "," ^
           status_text (hhLearnSession.hh_learning_status job_b) ^ "\n")
      end
    else
      let
        val (service, source) = start root base
      in
        if action = "readonly" orelse action = "task21-readonly" then
          let
            val state = OS.Path.concat (root, "state")
            val state_before = hhPosixFS.read_text state
            val _ = hhLearnSession.learning_reload_captured service
              {source = source,
               theories = ["bool"],
               allowed = if action = "task21-readonly" then
                   bool_allowed source else []}
            val after = hhPosixFS.read_text state
            val invocation = hhLearnSession.acquire_generation service source
            val diagnostic = hhLearnSession.learning_diagnostics service
            val stopped = shutdown service
          in
            write_file control (String.concat
              ["unchanged=", Bool.toString (state_before = after),
               "\nmodel=",
               Bool.toString (isSome
                 (hhLearnSession.invocation_generation invocation)),
               "\nautomatic=", Bool.toString (#automatic diagnostic), "\n",
               case stopped of
                   hhLearnSession.LearningFlushed _ => "shutdown=complete\n"
                 | _ => "shutdown=failed\n"])
          end
        else if action = "learn" orelse action = "task21-learn" then
          let
            val captured = request source "task19-process-learn"
            val selected = if action = "task21-learn" then
                {source = #source captured, theories = ["bool"],
                 allowed = bool_allowed source, input = #input captured}
              else captured
            val job = hhLearnSession.hh_learn_captured service
              selected
            val status = hhLearnSession.hh_learning_wait job
            val stopped = shutdown service
          in
            write_file control (status_text status ^ "\n" ^
              (case stopped of
                   hhLearnSession.LearningFlushed _ => "shutdown=complete\n"
                 | _ => "shutdown=failed\n"))
          end
        else if action = "reset" then
          let
            val job = hhLearnSession.hh_unlearn service
            val status = hhLearnSession.hh_learning_wait job
            val stopped = shutdown service
          in
            write_file control (status_text status ^ "\n" ^
              (case stopped of
                   hhLearnSession.LearningFlushed _ => "shutdown=complete\n"
                 | _ => "shutdown=failed\n"))
          end
        else if action = "relearn" then
          let
            val state = OS.Path.concat (root, "state")
            val backup = OS.Path.concat (root, "state.relearn-saved")
            fun stage text = write_file (control ^ ".stage") text
            val captured_token = hhLearnSession.source_token source
            val _ = stage "started\n"
            val _ = OS.FileSys.rename {old = state, new = backup}
            val _ = OS.FileSys.mkDir state
            val job = hhLearnSession.hh_relearn_captured service
              (request source "task19-process-relearn")
            val _ = stage "queued\n"
            val _ = OS.Process.sleep (Time.fromMilliseconds 100)
            val pending = hhLearnSession.hh_learning_status job
            val _ = Feedback.quiet_messages Theory.new_theory
              "hhLearnSessionTask19ProcessRelearn"
            val _ = Theory.new_constant
              ("after_relearn_capture", Type.bool)
            val changed = hhLearnSession.rescan service
            val changed_context = not (hhLearnSession.view_token_equal
              (captured_token, hhLearnSession.source_token changed))
            val _ = OS.FileSys.rmDir state
            val _ = OS.FileSys.rename {old = backup, new = state}
            val _ = stage "restored-state\n"
            val flushed = hhLearnSession.learning_flush service
              {deadline = Time.+ (Time.now (), Time.fromSeconds 300)}
            val _ = stage "flushed\n"
            val final = hhLearnSession.hh_learning_wait job
            val _ = stage "settled\n"
            val replay = hhLearnStore.replay_file state
            val captured = capture_count source
              "task19-process-relearn" (#evidence replay)
            val stopped = shutdown service
          in
            write_file control (String.concat
              ["pending=", status_text pending, "\nfinal=",
               status_text final, "\nchanged=", Bool.toString changed_context,
               "\ncaptured=", Int.toString captured, "\nepoch=",
               IntInf.toString (#current_epoch replay), "\nobservations=",
               Int.toString (observation_count (#evidence replay)), "\n",
               case (flushed, stopped) of
                   (hhLearnSession.LearningFlushed _,
                    hhLearnSession.LearningFlushed _) =>
                      "recovery=complete\n"
                 | _ => "recovery=failed\n"])
          end
        else if action = "old" then
          let
            val ready = control ^ ".ready"
            val release = control ^ ".release"
            val _ = hhLearnSession.inject_worker_checkpoint service
              (fn point => case point of
                   hhLearnSession.AfterModelConstruction =>
                     (write_file ready "ready\n"; wait_path release)
                 | _ => ())
            val job = hhLearnSession.hh_learn_captured service
              (request source "task19-process-old")
            val _ = write_file (control ^ ".stage") "waiting\n"
            val status = hhLearnSession.hh_learning_wait job
            val _ = write_file (control ^ ".stage") "status\n"
            val replay = hhLearnStore.replay_file
              (OS.Path.concat (root, "state"))
            val _ = hhLearnSession.learning_reload_captured service
              {source = source, theories = ["bool"], allowed = []}
            val diagnostic = hhLearnSession.learning_diagnostics service
            val invocation = hhLearnSession.acquire_generation service source
            val _ = write_file (control ^ ".stage") "refreshed\n"
            val stopped = shutdown service
            val _ = write_file (control ^ ".stage") "shutdown\n"
          in
            write_file control (String.concat
              [status_text status, "\nepoch=",
               IntInf.toString (#current_epoch replay), "\nerror=",
               Option.getOpt (#last_persistence_error diagnostic, "none"),
               "\ndiag-epoch=", IntInf.toString (#reset_epoch diagnostic),
               "\nmodel=", Bool.toString (isSome
                 (hhLearnSession.invocation_generation invocation)),
               "\n", case stopped of
                    hhLearnSession.LearningFlushed _ => "shutdown=complete\n"
                  | _ => "shutdown=failed\n"])
          end
        else raise Fail ("unknown action " ^ action)
      end
  end

val result = Exn.capture
  (fn () => hhSelftestDirectory.with_child_directory run) ()
val _ = case result of
    Exn.Res () => ()
  | Exn.Exn error => TextIO.output
      (TextIO.stdErr, General.exnMessage error ^ "\n")
val _ = OS.Process.exit
  (case result of Exn.Res () => OS.Process.success | Exn.Exn _ =>
     OS.Process.failure)
