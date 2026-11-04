open HolKernel boolTheory

fun join left right = OS.Path.concat (left, right)
fun write path text =
  let val output = TextIO.openOut path
  in TextIO.output (output, text); TextIO.closeOut output end
fun readable path = OS.FileSys.access (path, [OS.FileSys.A_READ])
  handle OS.SysErr _ => false
fun wait deadline path =
  if readable path then true
  else if Time.> (Time.now (), deadline) then false
  else (OS.Process.sleep (Time.fromMilliseconds 10); wait deadline path)

fun journal_operation source =
  let
    val context = Context.snapshot ()
    val goal = ([], boolSyntax.T)
    val owner = hhLearnData.saved_fact_id_in context
      {owner = "bool", name = "journal-owner", statement = goal}
    val captured = mlFeature.sfea_of_goal_in context true goal
    val document = hhLearnData.document_of_captured
      (hhLearnData.fact_subject owner) captured
    val document_record = hhLearnData.document_record document
    val dependency = hhLearnData.dependency_evidence
      {source = hhLearnData.SuppliedPremises, raw_ids = [],
       original_count = 0, intact = true, resolved = [], unresolved = []}
    val witness = hhLearnData.source_witness
      {source = source, evidence = dependency,
       db_class = hhLearnData.TheoremClass, definition = false,
       pure_logic = false, admitted = true, eligible = true,
       provenance = hhLearnData.HammerSuccess, audit = []}
    val observation = hhLearnData.proof_observation
      {document = document, premises = [], witnesses = [witness]}
    val descriptor = hhLearnData.compatibility
      {scope = hhLearnData.fact_id_scope owner,
       extractor = hhLearnData.feature_variant_extractor
         (hhLearnData.document_variant document),
       mode = hhLearnData.feature_variant_mode
         (hhLearnData.document_variant document),
       witness = hhLearnData.feature_variant_witness
         (hhLearnData.document_variant document)}
  in
    if String.isPrefix "INIT-" source then
      hhLearnStore.insert_observation
        {compatibility = descriptor, document = document_record,
         observation = observation}
    else
      hhLearnStore.merge_provenance
        {compatibility = descriptor, document = document_record,
         observation = observation}
  end

val result =
  case (OS.Process.getEnv "HHSTORE_ROOT",
        OS.Process.getEnv "HHSTORE_CONTROL",
        OS.Process.getEnv "HHSTORE_SOURCE") of
      (SOME root, SOME control, SOME source) =>
        let
          val action = case OS.Process.getEnv "HHSTORE_ACTION" of
              SOME value => value | NONE => "commit"
          val actual_ops = hhLearnStore.default_writer_ops
          val first_write = ref true
          fun crashing_write (fd, bytes) =
            if !first_write then
              let
                val _ = first_write := false
                val count = Int.min (19, Word8VectorSlice.length bytes)
                val _ = #write_vec actual_ops
                  (fd, Word8VectorSlice.subslice (bytes, 0, SOME count))
              in Posix.Process.exit 0w99 end
            else #write_vec actual_ops (fd, bytes)
          fun holding_try_lock fd =
            if #try_lock actual_ops fd then
              let
                val _ = write (join control "locked-HOLD") "locked"
                val released = wait
                  (Time.+ (Time.now (), Time.fromSeconds 15))
                  (join control "release-HOLD")
              in
                if released then true
                else raise Fail "hold-lock release timed out"
              end
            else false
          val sync_calls = ref 0
          fun maintenance_sync fd =
            let val _ = sync_calls := !sync_calls + 1 in
              if action = "crash-before-sync" andalso !sync_calls = 1 then
                Posix.Process.exit 0w91
              else
                (#sync actual_ops fd;
                 if action = "crash-after-sync" andalso !sync_calls = 1 then
                   Posix.Process.exit 0w92
                 else ())
            end
          fun maintenance_rename paths =
            if action = "crash-before-rename" then
              Posix.Process.exit 0w93
            else
              (#rename actual_ops paths;
               if action = "crash-after-rename" then
                 Posix.Process.exit 0w94
               else ())
          val child_ops : hhLearnStore.writer_ops =
            {try_lock = if String.isPrefix "HOLD" source
               then holding_try_lock else #try_lock actual_ops,
             unlock = #unlock actual_ops,
             write_vec = if String.isPrefix "CRASH" source
               then crashing_write else #write_vec actual_ops,
             sync = if String.isPrefix "crash-" action then
               maintenance_sync else #sync actual_ops,
             truncate = #truncate actual_ops,
             rename = if String.isPrefix "crash-" action then
               maintenance_rename else #rename actual_ops,
             sync_directory = #sync_directory actual_ops}
          val writer = hhLearnStore.open_writer_with child_ops
            {state_dir = root, store_id = "child-hint-" ^ source,
             reset_epoch = 0, snapshot_generation = 0}
          val limits = hhLearnStore.maintenance_thresholds
            {max_journal_bytes = 0, size_factor = 0}
          val race_preparation = if action = "compact-race" then
            SOME (hhLearnStore.prepare_compaction writer limits) else NONE
          val old_operation = if action = "old-writer" then
            SOME (journal_operation ("INIT-" ^ source)) else NONE
          val _ = write (join control ("ready-" ^ source)) "ready"
          val released = wait (Time.+ (Time.now (), Time.fromSeconds 15))
            (join control (if action = "commit" then "go"
                           else "go-" ^ source))
          fun compact () = hhLearnStore.compact writer
            {thresholds = limits,
             cancelled = fn () => false, attempts = 20,
             backoff = Time.fromMilliseconds 5}
        in
          if not released then false
          else if action = "commit" then
            (case hhLearnStore.commit writer
               {epoch = if String.isPrefix "INIT-" source then 0 else 3,
                operations = [journal_operation source],
                cancelled = fn () => false, attempts = 200,
                backoff = Time.fromMilliseconds 5} of
                 hhLearnStore.Durable _ => true | _ => false)
          else if action = "old-writer" then
            (case hhLearnStore.commit writer
               {epoch = 0,
                operations = [valOf old_operation],
                cancelled = fn () => false, attempts = 2,
                backoff = Time.fromMilliseconds 1} of
                 hhLearnStore.NotDurable
                   {error = hhLearnStore.EpochChanged
                      {expected = 0, actual = 1}, ...} => true
               | _ => false)
          else if action = "compact-race" then
            (case valOf race_preparation of
                 hhLearnStore.MaintenancePrepared pending =>
                   let
                     val first = hhLearnStore.publish_maintenance writer
                       {pending = pending, cancelled = fn () => false,
                        attempts = 2, backoff = Time.fromMilliseconds 1}
                   in
                     case first of
                         hhLearnStore.MaintenanceNotDurable
                           {error = hhLearnStore.SourceAdvanced _, ...} =>
                             (case compact () of
                                  SOME (hhLearnStore.MaintenanceDurable _) =>
                                    true
                                | _ => false)
                       | _ => false
                   end
               | _ => false)
          else if String.isPrefix "crash-" action then
            (case compact () of
                 SOME (hhLearnStore.MaintenanceDurable _) => false
               | _ => false)
          else false
        end
    | _ => false

val _ = OS.Process.exit
  (if result then OS.Process.success else OS.Process.failure)
