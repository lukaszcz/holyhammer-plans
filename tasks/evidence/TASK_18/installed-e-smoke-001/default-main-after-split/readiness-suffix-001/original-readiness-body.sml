fun test_hhReadiness_contracts () =
  let
    val tick = ref (0 : IntInf.int)
    fun clock () = readiness_fixture_time (!tick)
    fun advance amount = tick := !tick + amount
    val (_, nested) = hhReadinessMetrics.capture
      {clock = clock, cancelled = fn () => false} (fn () =>
        hhReadinessMetrics.measure hhReadinessMetrics.Selector (fn () =>
          (advance 1;
           hhReadinessMetrics.measure hhReadinessMetrics.Conversion
             (fn () => advance 3);
           hhReadinessMetrics.measure hhReadinessMetrics.Ranking
             (fn () => advance 4))))
    fun timing report phase = valOf (List.find
      (fn (value : hhReadinessMetrics.timing) => #phase value = phase)
      (#timings (report : hhReadinessMetrics.report)))
    val selected = timing nested hhReadinessMetrics.Selector
    val _ = expect "readiness nested spans preserve total/exclusive boundaries"
      (Time.compare (#inclusive selected, readiness_fixture_time 8) = EQUAL
       andalso
       Time.compare (#exclusive selected, readiness_fixture_time 1) = EQUAL
       andalso Time.> (readiness_fixture_time 1, Time.zeroTime) andalso
       Time.compare (readiness_fixture_time 3, readiness_fixture_time 4) = LESS
       andalso
       #calls (timing nested hhReadinessMetrics.MePo) = 0)
    val _ = expect "readiness nearest-rank p95 uses observation 19 of 20"
      (Time.compare (hhReadiness.nearest_rank
         {percent = 95, values = List.tabulate (20, fn n =>
            readiness_fixture_time (IntInf.fromInt (20 - n)))},
         readiness_fixture_time 19) = EQUAL andalso
       Time.compare (hhReadiness.median
         [readiness_fixture_time 4, readiness_fixture_time 10],
         readiness_fixture_time 7) = EQUAL)
    val cancelled = ref false
    val (stopped, partial) = hhReadinessMetrics.capture
      {clock = clock, cancelled = fn () => !cancelled} (fn () =>
        hhReadinessMetrics.measure hhReadinessMetrics.Extraction (fn () =>
          (hhReadinessMetrics.count "base_feature_rows" 1;
           advance 2; cancelled := true; hhReadinessMetrics.checkpoint ())))
    val _ = expect "readiness cancellation preserves partial counts and timing"
      ((case stopped of Exn.Exn hhReadinessMetrics.Cancelled => true
          | _ => false) andalso
       hhReadinessMetrics.counter partial "base_feature_rows" = 1 andalso
       #failures (timing partial hhReadinessMetrics.Extraction) = 1)
    val break_clock = ref false
    fun flaky () = if !break_clock then
        (break_clock := false; raise Fail "clock fixture") else clock ()
    val (_, cleaned) = hhReadinessMetrics.capture
      {clock = flaky, cancelled = fn () => false} (fn () =>
        (ignore (Exn.capture (fn () => hhReadinessMetrics.measure
           hhReadinessMetrics.IO (fn () => break_clock := true)) ());
         hhReadinessMetrics.measure hhReadinessMetrics.Ranking
           (fn () => advance 5)))
    val rank = timing cleaned hhReadinessMetrics.Ranking
    val _ = expect "readiness clock failure restores scoped frame ownership"
      (Time.compare (#exclusive rank, readiness_fixture_time 5) = EQUAL andalso
       Time.compare (#inclusive rank, readiness_fixture_time 5) = EQUAL)
    val (_, outer) = hhReadinessMetrics.capture
      {clock = clock, cancelled = fn () => false} (fn () =>
        (hhReadinessMetrics.count "bytes_read" 1;
         ignore (hhReadinessMetrics.capture
           {clock = clock, cancelled = fn () => false}
           (fn () => (hhReadinessMetrics.count "bytes_read" 100;
                      raise Fail "scope fixture")));
         hhReadinessMetrics.count "bytes_read" 2))
    val _ = expect
      "readiness exception restores the enclosing measurement scope"
      (hhReadinessMetrics.counter outer "bytes_read" = 3)
    val context = Context.snapshot ()
    val theory = "hhLearnBaseFixture"
    val (captured, extraction) = hhReadinessMetrics.capture
      {clock = clock, cancelled = fn () => false} (fn () =>
        hhLearnBase.capture_theory context theory)
    val artifact = Exn.release captured
    val key = hhLearnBase.integer_key artifact
    val evidence = hhLearnBase.artifact_evidence artifact
    val _ = expect "readiness counts actual canonical base feature extraction"
      (hhReadinessMetrics.counter extraction "base_feature_rows" =
         IntInf.fromInt (length evidence) andalso not (null evidence))
    val root = OS.FileSys.tmpName ()
    val _ = remove_tree root
    val _ = hhPosixFS.ensure_directory root
    val reset_root = join root "reset-only"
    val reset_writer = hhLearnStore.open_writer
      {state_dir = reset_root, store_id = "readiness-reset-only",
       reset_epoch = 0, snapshot_generation = 0}
    val reset = Exn.capture (fn () => hhLearnStore.commit reset_writer
      {epoch = 0, operations = [hhLearnStore.reset],
       cancelled = fn () => false, attempts = 1,
       backoff = Time.zeroTime}) ()
    val _ = hhLearnStore.close_writer reset_writer
    val committed_reset = Exn.release reset
    val reset_state = hhLearnAssemble.read_committed
      (hhLearnAssemble.store_handle
        {state_root = reset_root, store_id = "readiness-reset-only"})
    val rejected_reset = Exn.capture (fn () => hhReadiness.check_setup
      hhReadiness.CachedDelta
      {state_root = reset_root, store_id = "readiness-reset-only"}) ()
    val _ = expect "readiness rejects a reset-only nonempty-generation delta"
      ((case committed_reset of hhLearnStore.Durable _ => true | _ => false)
       andalso #generation reset_state > 0 andalso null (#evidence reset_state)
       andalso (case rejected_reset of Exn.Exn _ => true | _ => false))
    val path = join root "integer.bin"
    val (converted, conversion) = hhReadinessMetrics.capture
      {clock = clock, cancelled = fn () => false} (fn () =>
        hhLearnCache.convert {key = key, evidence = evidence})
    val (integer_artifact, count) = Exn.release converted
    val _ = expect "readiness counts actual canonical string conversion"
      (hhReadinessMetrics.counter conversion "conversions" =
         IntInf.fromInt count andalso count > 0)
    val _ = ignore (hhLearnCache.ensure
      {path = path, key = key, evidence = evidence,
       reader = hhLearnCache.default_reader})
    val prior_bytes = hhPosixFS.read_text path
    val calls = ref 0
    val (read_cancelled, read_metrics) = hhReadinessMetrics.capture
      {clock = clock, cancelled = fn () => !calls >= 2} (fn () =>
        hhLearnCache.probe_with_checkpoint
          (fn () => calls := !calls + 1) path)
    val _ = expect "readiness mid-read cancellation cannot become a cache miss"
      ((case read_cancelled of Exn.Exn hhReadinessMetrics.Cancelled => true
          | _ => false) andalso
       hhPosixFS.read_text path = prior_bytes andalso
       hhReadinessMetrics.counter read_metrics "bytes_written" = 0)
    val cancel_convert = ref 0
    val (conversion_cancelled, _) = hhReadinessMetrics.capture
      {clock = clock, cancelled = fn () => !cancel_convert >= 3} (fn () =>
        hhLearnCache.convert_with_checkpoint
          (fn () => (cancel_convert := !cancel_convert + 1;
                     hhReadinessMetrics.checkpoint ()))
          {key = key, evidence = evidence})
    val _ = expect "readiness mid-conversion cancellation propagates unchanged"
      ((case conversion_cancelled of
          Exn.Exn hhReadinessMetrics.Cancelled => true
          | _ => false) andalso hhPosixFS.read_text path = prior_bytes)
    val fallback = hhLearnBase.load
      {context = context, theories = [theory], base_root = root, delta = []}
    val (fallback_cancelled, fallback_metrics) = hhReadinessMetrics.capture
      {clock = clock, cancelled = fn () =>
         hhReadinessMetrics.current_counter "base_feature_rows" >= 1}
      (fn () => hhLearnBase.load
        {context = context, theories = [theory],
         base_root = join root "missing", delta = []})
    val _ = expect "readiness cancellation reaches actual fallback extraction"
      ((case fallback_cancelled of Exn.Exn hhReadinessMetrics.Cancelled => true
          | _ => false) andalso
       hhReadinessMetrics.counter fallback_metrics "base_feature_rows" = 1)
    val generated = hhLearnBase.generate
      {context = context, theories = [theory], output_root = root}
    val (loaded_result, loading_metrics) = hhReadinessMetrics.capture
      {clock = clock, cancelled = fn () => false} (fn () =>
        hhLearnBase.load
          {context = context, theories = [theory],
           base_root = root, delta = []})
    val loaded = Exn.release loaded_result
    val _ = expect "readiness valid base has zero feature re-extraction"
      (#complete generated andalso #hits loaded = 1 andalso
       hhReadinessMetrics.counter loading_metrics "base_reextractions" = 0
       andalso hhReadinessMetrics.counter loading_metrics
         "base_feature_rows" = 0
       andalso hhReadinessMetrics.counter loading_metrics "bytes_read" > 0)
    val _ = expect
      "readiness missing-base fallback preserves exact canonical data"
      (hhLearnData.encode_evidence (#evidence loaded) =
         hhLearnData.encode_evidence (#evidence fallback))
    val merged = #evidence loaded
    val allowed = map (fn ({id, name, ...} : hhLearnBase.resolver_binding) =>
      {id = id, name = name} : hhLearn.training_allowed) (#resolver loaded)
    (* Probe real canonical preparation, then cancel inside that work through
       the legacy synchronous entry, with no caller-supplied checkpoint. *)
    val preparation_checks = ref 0
    val (prepared_result, preparation_metrics) = hhReadinessMetrics.capture
      {clock = clock, cancelled = fn () =>
        (advance 1; preparation_checks := !preparation_checks + 1; false)}
      (fn () => hhLearnAssemble.prepare_sources (#sources loaded))
    val prepared = Exn.release prepared_result
    val preparation_limit = !preparation_checks div 2
    val _ = expect "readiness probes real canonical source preparation"
      (preparation_limit > 4 andalso not (null (#sources loaded)) andalso
       #calls (timing preparation_metrics hhReadinessMetrics.Conversion) = 1
       andalso Time.toMilliseconds (#inclusive
         (timing preparation_metrics hhReadinessMetrics.Conversion)) > 0)
    val preparation_cache = hhLearnAssemble.cache_handle
      {state_root = join root "preparation-cancel",
       access = hhLearnAssemble.CacheDisabled}
    fun synchronous () = hhLearnAssemble.assemble_loaded
      {cache = preparation_cache, loaded = loaded,
       delta_source = "readiness-preparation", epoch = 0, generation = 0,
       view = "readiness-preparation", allowed = allowed,
       constants = hhLearn.default_constants}
    fun stopped_without_io (result, report) =
      (case result of Exn.Exn hhReadinessMetrics.Cancelled => true
         | _ => false) andalso
      hhReadinessMetrics.counter report "bytes_read" = 0 andalso
      hhReadinessMetrics.counter report "bytes_written" = 0 andalso
      hhReadinessMetrics.counter report "conversions" = 0 andalso
      #calls (timing report hhReadinessMetrics.Sparse) = 0
    val cancellation_checks = ref 0
    val preparation_cancelled = hhReadinessMetrics.capture
      {clock = clock, cancelled = fn () =>
        (advance 1; cancellation_checks := !cancellation_checks + 1;
         !cancellation_checks >= preparation_limit)} synchronous
    val _ = expect
      "readiness synchronous preparation observes actual mid-work cancellation"
      (stopped_without_io preparation_cancelled andalso
       !cancellation_checks = preparation_limit andalso
       #failures (timing (#2 preparation_cancelled)
         hhReadinessMetrics.Conversion) = 1)
    val deadline = !tick + IntInf.fromInt preparation_limit
    val preparation_deadline_checks = ref 0
    val preparation_expired = hhReadinessMetrics.capture
      {clock = clock, cancelled = fn () =>
        (advance 1;
         preparation_deadline_checks := !preparation_deadline_checks + 1;
         Time.>= (clock (), readiness_fixture_time deadline))}
      synchronous
    val _ = expect "readiness preparation observes an actual mid-work deadline"
      (stopped_without_io preparation_expired andalso
       !preparation_deadline_checks = preparation_limit andalso
       #failures (timing (#2 preparation_expired)
         hhReadinessMetrics.Conversion) = 1 andalso
       Time.toMilliseconds (#inclusive (timing (#2 preparation_expired)
         hhReadinessMetrics.Conversion)) > 0)
    exception PreparationPayload
    fun interrupted_preparation error =
      let val calls = ref 0
      in hhReadinessMetrics.capture
        {clock = clock, cancelled = fn () => false} (fn () =>
          hhLearnAssemble.prepare_sources_with_checkpoint
            (fn () => (advance 1; calls := !calls + 1;
              if !calls = 4 then raise error else ())) (#sources loaded))
      end
    val (payload, payload_metrics) = interrupted_preparation PreparationPayload
    val (interrupted, interrupt_metrics) =
      interrupted_preparation Interrupt
    val _ = expect "readiness preparation preserves callback errors/Interrupt"
      ((case payload of Exn.Exn PreparationPayload => true | _ => false)
       andalso (case interrupted of
         Exn.Exn Interrupt => true | _ => false) andalso
       #failures (timing payload_metrics hhReadinessMetrics.Conversion) = 1
       andalso #failures (timing interrupt_metrics
         hhReadinessMetrics.Conversion) = 1)
    val core_checks = ref 0
    val core_cancelled = hhReadinessMetrics.capture
      {clock = clock, cancelled = fn () =>
        (advance 1; core_checks := !core_checks + 1; !core_checks >= 8)}
      (fn () => hhLearnAssemble.assemble_prepared
        {cache = preparation_cache, prepared = prepared,
         activation = #activation loaded, delta = #delta loaded,
         expected = #evidence loaded, delta_source = "readiness-preparation",
         epoch = 0, generation = 0, view = "readiness-preparation",
         allowed = allowed, constants = hhLearn.default_constants})
    val _ = expect "readiness prepared core retains active scope cancellation"
      (stopped_without_io core_cancelled andalso !core_checks = 8)
    val views = hhLearn.training_views_of_evidence
      {evidence = merged, allowed = allowed}
    val rows = map (fn (row : hhLearnCache.document_contribution) =>
      {document = #document row, features = #features row})
      (hhLearnCache.artifact_documents integer_artifact)
    val metadata = {source = "readiness-fixture", schema = "fixture",
                    policy = hhLearn.training_policy_schema}
    val model = hhLearn.train_nb_from_integer_views
      hhLearn.default_constants metadata views rows
    val counts = hhLearn.nb_integer_model_counts model
    val sparse_calls = ref 0
    val (sparse_cancelled, sparse_metrics) = hhReadinessMetrics.capture
      {clock = clock, cancelled = fn () => !sparse_calls >= 3} (fn () =>
        hhLearn.restore_nb_from_integer_counts_with_checkpoint
          (fn () => sparse_calls := !sparse_calls + 1)
          hhLearn.default_constants metadata views counts)
    val _ = expect "readiness cancellation reaches sparse cache restoration"
      ((case sparse_cancelled of Exn.Exn hhReadinessMetrics.Cancelled => true
          | _ => false) andalso
       #failures (timing sparse_metrics hhReadinessMetrics.Sparse) = 1)
    val _ = remove_tree root
    val script = join holyhammer_fixture_directory "readiness-driver-test.py"
    val driver = OS.Path.mkCanonical (join
      hhSelftestDirectory.repository_directory "../../tools/hammer-readiness")
    fun shell_quote text = "'" ^ String.translate
      (fn #"'" => "'\\''" | character => str character) text ^ "'"
    val command = "python3 " ^ shell_quote script ^ " " ^ shell_quote driver
    val _ = expect
      "readiness driver fixtures preserve four setups and 80 raw rows"
      (OS.Process.isSuccess (OS.Process.system command))
  in () end
