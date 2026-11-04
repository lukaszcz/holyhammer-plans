structure hhEvalRestartFixture :> hhEvalRestartFixture =
struct

val schema = "hh-eval-restart-fixture-v1"
val text = JSON.STRING
fun array encode values = JSON.ARRAY (map encode values)
fun integer value = text (Int.toString value)
fun sequence value = text (IntInf.toString value)
fun pair (left, right) = array text [left, right]

fun boundary_name boundary = case boundary of
    hhEvalCheckpoint.AfterFirstOutcome => "first"
  | hhEvalCheckpoint.AfterSecondOutcome => "second"
  | hhEvalCheckpoint.AfterStoreCommit => "store"
  | hhEvalCheckpoint.AfterCheckpointSync => "checkpoint"
  | hhEvalCheckpoint.AfterJournalSync => "journal"
  | hhEvalCheckpoint.AfterCompletionPublish => "complete"

fun isolation_json isolated =
  let val fields = hhEvalView.isolation_provenance isolated in
    JSON.OBJECT
      [("store_root", text (#store_root fields)),
       ("store_id", text (hhEvalView.isolation_store_id isolated)),
       ("store_access", text (case
          hhEvalView.isolation_store_access isolated of
            hhEvalView.NoAccess => "none" | hhEvalView.ReadOnly => "read"
          | hhEvalView.ReadWrite => "write")),
       ("cache_root", text (#cache_root fields)),
       ("cache_access", text (case
          hhEvalView.isolation_cache_access isolated of
            hhEvalView.NoAccess => "none" | hhEvalView.ReadOnly => "read"
          | hhEvalView.ReadWrite => "write"))]
  end

fun goal_json compatibility goal =
  JSON.OBJECT
    [("theory", text (hhEvalChronology.goal_theory goal)),
     ("journal_id", text (hhEvalChronology.goal_journal_id goal)),
     ("dep_number", integer (hhEvalChronology.goal_dep_number goal)),
     ("qualified_name", text (hhEvalChronology.goal_qualified_name goal)),
     ("evidence", text (hhLearnData.encode_evidence
       (hhLearnData.evidence_set
         {compatibility = compatibility,
          facts = [hhEvalChronology.goal_fact goal],
          documents = [hhLearnData.document_record
            (hhEvalChronology.goal_document goal)], source_proofs = [],
          observations = hhEvalChronology.goal_observations goal})))]

fun theory_json compatibility theory = JSON.OBJECT
  [("name", text (hhEvalChronology.theory_name theory)),
   ("identity", text (hhEvalChronology.theory_identity theory)),
   ("parents", array text (hhEvalChronology.theory_parents theory)),
   ("goals", array (goal_json compatibility)
      (hhEvalChronology.theory_goals theory))]

fun episode_json episode = JSON.OBJECT
  [("name", text (hhEvalChronology.theory_name
      (hhEvalChronology.episode_theory episode))),
   ("stream", text (hhEvalChronology.episode_stream_digest episode)),
   ("measured", text (hhEvalChronology.episode_measured_digest episode)),
   ("order", array text (hhEvalChronology.episode_source_order episode))]

fun storage_json (fields : hhEvalChronology.restart_storage) = JSON.OBJECT
  [("episode", text (#episode fields)),
   ("base_root", text (#base_root fields)),
   ("base_theories", array text (#base_theories fields)),
   ("checkpoint_root", text (#checkpoint_root fields))]

fun saved_name goal =
  let
    val owner = hhEvalChronology.goal_theory goal
    val prefix = owner ^ "Theory."
    val qualified = hhEvalChronology.goal_qualified_name goal
    val _ = if String.isPrefix prefix qualified then () else raise Fail
      "restart fixture binding owner mismatch"
  in (owner, String.extract (qualified, String.size prefix, NONE)) end

fun check_binding context goal theorem =
  let
    val (owner, name) = saved_name goal
    val actual = hhLearnData.saved_fact_id_in context
      {owner = owner, name = name, statement = Thm.dest_thm theorem}
    val expected = hhLearnData.fact_record_id
      (hhEvalChronology.goal_fact goal)
  in
    if hhLearnData.fact_id_equal (expected, actual) andalso
      hhLearnData.fact_id_consistent (expected, actual) andalso
      Theory.uptodate_thm_in context theorem then () else raise Fail
        ("restart fixture captured theorem mismatch: " ^
         hhEvalChronology.goal_qualified_name goal)
  end

fun captured_goals suite theories =
  let
    val episodes = hhEvalChronology.suite_episodes suite
    val names = map
      (hhEvalChronology.theory_name o hhEvalChronology.episode_theory)
      episodes @
      List.concat (map hhEvalChronology.episode_ancestors episodes)
    val captured = List.filter (fn theory => List.exists
      (fn name => name = hhEvalChronology.theory_name theory) names) theories
  in List.concat (map hhEvalChronology.theory_goals captured) end

fun write_request {path, input : hhEvalChronology.production_input,
    theories, storage, boundary, occurrence, guard} =
  let
    val compatibility = #compatibility input
    val sealed = hhEvalChronology.seal_manifest theories
    val _ = if hhEvalChronology.manifest_digest sealed =
      hhEvalChronology.suite_manifest_digest (#suite input) then ()
      else raise Fail "restart fixture theories disagree with input suite"
    val goals = captured_goals (#suite input) theories
    val expected_bindings = Listsort.sort String.compare
      (map hhEvalChronology.goal_identity goals)
    val actual_bindings = Listsort.sort String.compare
      (map #1 (#theorems input))
    val _ = if expected_bindings = actual_bindings then () else raise Fail
      "restart fixture supplied binding set mismatch"
    val _ = List.app (fn goal =>
      case List.find (fn (identity, _) =>
          identity = hhEvalChronology.goal_identity goal) (#theorems input) of
          SOME (_, theorem) => check_binding (#context input) goal theorem
        | NONE => raise Fail "restart fixture supplied binding missing") goals
    val descriptor = hhLearnData.evidence_set
      {compatibility = compatibility, facts = [], documents = [],
       source_proofs = [], observations = []}
    val environment_fields = hhEvalView.environment_fields
      (#environment input)
    val environment_descriptor = hhLearnData.evidence_set
      {compatibility = hhLearnData.compatibility
         {scope = #revisions environment_fields,
          extractor = #extractor environment_fields,
          mode = #mode environment_fields,
          witness = #witness environment_fields},
       facts = [], documents = [], source_proofs = [], observations = []}
    val _ = if hhEvalView.environment_digest
      (hhEvalView.environment environment_fields) =
      hhEvalView.environment_digest (#environment input) then ()
      else raise Fail "restart fixture environment roundtrip mismatch"
    val value = JSON.OBJECT
      [("schema", text schema),
       ("theories", array (theory_json compatibility) theories),
       ("suite", text (hhEvalChronology.suite_manifest_digest (#suite input))),
       ("episodes", array episode_json
          (hhEvalChronology.suite_episodes (#suite input))),
       ("inventory", text (hhTheoryInventory.encode_manifest
          (#inventory input))),
       ("evidence", array (text o hhLearnData.encode_evidence)
          (#evidence input)),
       ("compatibility", text (hhLearnData.encode_evidence descriptor)),
       ("environment", text (hhEvalView.environment_digest
          (#environment input))),
       ("environment_descriptor", text
          (hhLearnData.encode_evidence environment_descriptor)),
       ("metadata", array pair (#selection_metadata environment_fields)),
       ("expdir", text (#expdir input)),
       ("isolations", array (fn (name, fields) => JSON.OBJECT
          [("episode", text name),
           ("static", isolation_json (#static fields)),
           ("incremental", isolation_json (#incremental fields))])
          (#isolations input)),
       ("journals", array pair (#journals input)),
       ("epoch", sequence (#reset_epoch input)),
       ("storage", array storage_json storage),
       ("boundary", case boundary of NONE => JSON.NULL
          | SOME value => text (boundary_name value)),
       ("occurrence", integer occurrence),
       ("guard", case guard of NONE => JSON.NULL
          | SOME (episode, generation) => JSON.OBJECT
              [("episode", text episode),
               ("generation", sequence generation)])]
    val encoded = JSONPrinter.valueToString value
    val output = TextIO.openOut path
    val written = Exn.capture (fn () => TextIO.output (output, encoded)) ()
    val closed = Exn.capture TextIO.closeOut output
    val _ = Exn.release written
    val _ = Exn.release closed
  in hhEvalCheckpoint.digest_text encoded end

fun field name (JSON.OBJECT fields) =
      (case List.filter (fn (key, _) => key = name) fields of
          [(_, value)] => value
        | _ => raise Fail ("invalid restart fixture field: " ^ name))
  | field _ _ = raise Fail "restart fixture object expected"
fun string (JSON.STRING value) = value
  | string _ = raise Fail "restart fixture string expected"
fun items decode (JSON.ARRAY values) = map decode values
  | items _ _ = raise Fail "restart fixture array expected"
fun strings value = items string value
fun decoded_pair (JSON.ARRAY [left, right]) = (string left, string right)
  | decoded_pair _ = raise Fail "restart fixture pair expected"
fun number value = case Int.fromString (string value) of
    SOME result => if Int.toString result = string value then result
      else raise Fail "restart fixture integer is not canonical"
  | NONE => raise Fail "restart fixture integer expected"
fun generation value = case IntInf.fromString (string value) of
    SOME result => if IntInf.toString result = string value then result
      else raise Fail "restart fixture generation is not canonical"
  | NONE => raise Fail "restart fixture generation expected"
fun access value = case string value of
    "none" => hhEvalView.NoAccess | "read" => hhEvalView.ReadOnly
  | "write" => hhEvalView.ReadWrite
  | _ => raise Fail "restart fixture access expected"
fun isolation value = hhEvalView.isolation
  {store_root = string (field "store_root" value),
   store_id = string (field "store_id" value),
   store_access = access (field "store_access" value),
   cache_root = string (field "cache_root" value),
   cache_access = access (field "cache_access" value)}

fun goal value =
  let
    val evidence = hhLearnData.decode_evidence
      (string (field "evidence" value))
    val (fact, document) = case (hhLearnData.evidence_facts evidence,
        hhLearnData.evidence_documents evidence,
        hhLearnData.evidence_source_proofs evidence) of
        ([fact], [document], []) => (fact, document)
      | _ => raise Fail "restart fixture goal evidence shape mismatch"
  in
    hhEvalChronology.goal
      {theory = string (field "theory" value),
       journal_id = string (field "journal_id" value),
       dep_number = number (field "dep_number" value),
       qualified_name = string (field "qualified_name" value),
       fact = fact, document = hhLearnData.document_record_id document,
       observations = hhLearnData.evidence_observations evidence}
  end

fun theory value = hhEvalChronology.theory
  {name = string (field "name" value),
   identity = string (field "identity" value),
   parents = strings (field "parents" value),
   goals = items goal (field "goals" value)}

fun binding context goal =
  let
    val (owner, name) = saved_name goal
    val theorem = case DB.lookup_in context {Thy = owner, Name = name} of
        SOME (theorem, _) => theorem
      | NONE => raise Fail "restart fixture captured binding is missing"
    val _ = check_binding context goal theorem
  in (hhEvalChronology.goal_identity goal, theorem) end

fun read_request {path, digest} =
  let
    val encoded = hhPosixFS.read_text path
    val _ = if hhEvalCheckpoint.digest_text encoded = digest then ()
      else raise Fail "restart fixture transport digest mismatch"
    val value = JSONParser.parse (JSONParser.openString encoded)
    val _ = if string (field "schema" value) = schema andalso
      JSONPrinter.valueToString value = encoded then () else raise Fail
        "restart fixture transport schema or canonical encoding mismatch"
    val theories = items theory (field "theories" value)
    (* Inventory fixture paths are synthetic.  Resolve the declared names
       through the installed HOL module loader, then bind their real
       revisions and theorem values to the transported seals. *)
    val _ = List.app (fn theory =>
      load (hhEvalChronology.theory_name theory ^ "Theory")) theories
    val context = Context.snapshot ()
    val _ = List.app (fn theory =>
      if Theory.hash_in context (hhEvalChronology.theory_name theory) =
        hhEvalChronology.theory_identity theory then () else raise Fail
          "restart fixture captured theory revision mismatch") theories
    (* The sealed episode rows choose only existing selected episodes.
       Their full ancestors stay in the manifest and episode initial data. *)
    val selected_names = items (fn episode => string (field "name" episode))
      (field "episodes" value)
    val default_suite = hhEvalChronology.select_suite
      (hhEvalChronology.seal_manifest theories)
    val default_names = map
      (hhEvalChronology.theory_name o hhEvalChronology.episode_theory)
      (hhEvalChronology.suite_episodes default_suite)
    val suite = if selected_names = default_names then default_suite else
      hhEvalChronology.restrict_suite default_suite selected_names
    val _ = if hhEvalChronology.suite_manifest_digest suite =
      string (field "suite" value) andalso
      JSONPrinter.valueToString
        (array episode_json (hhEvalChronology.suite_episodes suite)) =
      JSONPrinter.valueToString (field "episodes" value) then ()
      else raise Fail "restart fixture suite or episode seal mismatch"
    val compatibility = hhLearnData.evidence_compatibility
      (hhLearnData.decode_evidence (string (field "compatibility" value)))
    val environment_descriptor = hhLearnData.evidence_compatibility
      (hhLearnData.decode_evidence
        (string (field "environment_descriptor" value)))
    val environment = hhEvalView.environment
      {revisions = hhLearnData.compatibility_scope environment_descriptor,
       extractor = hhLearnData.compatibility_extractor environment_descriptor,
       mode = hhLearnData.compatibility_mode environment_descriptor,
       witness = hhLearnData.compatibility_witness environment_descriptor,
       selection_metadata = items decoded_pair (field "metadata" value)}
    val _ = if hhEvalView.environment_digest environment =
      string (field "environment" value) andalso
      hhEvalView.environment_valid_in context environment then ()
      else raise Fail "restart fixture captured environment mismatch"
    val isolations = items (fn fields =>
      (string (field "episode" fields),
       {static = isolation (field "static" fields),
        incremental = isolation (field "incremental" fields)}))
      (field "isolations" value)
    val input : hhEvalChronology.production_input =
      {suite = suite,
       inventory = hhTheoryInventory.decode_manifest
         (string (field "inventory" value)),
       evidence = items (hhLearnData.decode_evidence o string)
         (field "evidence" value), environment = environment,
       context = context, compatibility = compatibility,
       theorems = map (binding context) (captured_goals suite theories),
       expdir = string (field "expdir" value), isolations = isolations,
       journals = items decoded_pair (field "journals" value),
       reset_epoch = generation (field "epoch" value)}
    val storage = items (fn fields =>
      {episode = string (field "episode" fields),
       base_root = string (field "base_root" fields),
       base_theories = strings (field "base_theories" fields),
       checkpoint_root = string (field "checkpoint_root" fields)} :
         hhEvalChronology.restart_storage) (field "storage" value)
    val boundary = case field "boundary" value of
        JSON.NULL => NONE | other => SOME (string other)
    val _ = case boundary of NONE => () | SOME name =>
      if List.exists (fn valid => valid = name)
        ["first", "second", "store", "checkpoint", "journal", "complete"]
      then () else raise Fail "restart fixture boundary is unknown"
    val occurrence = number (field "occurrence" value)
    val _ = if occurrence > 0 then () else raise Fail
      "restart fixture boundary occurrence must be positive"
    val guard = case field "guard" value of
        JSON.NULL => NONE
      | fields => SOME
          (string (field "episode" fields),
           generation (field "generation" fields))
    val checked_guard = case guard of NONE => NONE
      | SOME (episode, wanted) =>
          let
            val _ = if wanted >= 0 then () else raise Fail
              "restart fixture guard generation must be nonnegative"
            val selected = case List.find (fn item =>
                hhEvalChronology.theory_name
                  (hhEvalChronology.episode_theory item) = episode)
                (hhEvalChronology.suite_episodes suite) of
                SOME item => item
              | NONE => raise Fail "restart fixture guard episode missing"
            val _ = if wanted <= IntInf.fromInt (length
              (hhEvalChronology.theory_goals
                (hhEvalChronology.episode_theory selected))) then ()
              else raise Fail
                "restart fixture guard generation exceeds episode"
            val pair = case List.filter (fn (name, _) => name = episode)
                isolations of
                [(_, pair)] => pair
              | _ => raise Fail "restart fixture guard isolation missing"
            val readable = case hhEvalView.store_read_handle
                (#incremental pair) of
                SOME handle' => handle'
              | NONE => raise Fail "restart fixture guard store is unreadable"
          in SOME (hhEvalView.assemble_store_handle readable, wanted) end
    fun guard_matches () = case checked_guard of NONE => true
      | SOME (store, wanted) =>
          #generation (hhLearnAssemble.read_committed store) = wanted
    val seen = ref 0
    fun failpoint actual = case boundary of NONE => ()
      | SOME wanted => if boundary_name actual = wanted andalso
          guard_matches () then
          (seen := !seen + 1;
           if !seen = occurrence then Posix.Process.exit 0w28 else ())
        else ()
    val profile = case List.find (fn profile =>
        hhEvalChronology.profile_id profile = "knn-control-128")
        hhEvalChronology.standard_profiles of
        SOME profile => profile
      | NONE => raise Fail "restart fixture kNN profile missing"
  in (input, storage, boundary, failpoint, profile) end

fun validate_request request = ignore (read_request request)

fun worker_phase path started message =
  (TextIO.output (TextIO.stdErr, "TASK28 worker " ^ path ^ " " ^ message ^
     " elapsed_ms=" ^ IntInf.toString
       (Time.toMilliseconds (Time.- (Time.now (), started))) ^ "\n");
   TextIO.flushOut TextIO.stdErr)
  handle error =>
    if Exn.is_interrupt error then Exn.reraise error else ()

fun run_request (request as {path, ...}) =
  let
    val started = Time.now ()
    val _ = worker_phase path started "startup"
    val (input, storage, boundary, failpoint, profile) = read_request request
    val episodes = hhEvalChronology.suite_episodes (#suite input)
    val names = map
      (hhEvalChronology.theory_name o hhEvalChronology.episode_theory) episodes
    val stream_goals = foldl (fn (episode, count) => count + length
      (hhEvalChronology.theory_goals
        (hhEvalChronology.episode_theory episode))) 0 episodes
    val mode = case boundary of NONE => "resume"
      | SOME name => "crash/" ^ name
    val _ = worker_phase path started
      ("validated mode=" ^ mode ^ " episodes=" ^ String.concatWith "," names ^
       " stream_goals=" ^ Int.toString stream_goals ^
       " bindings=" ^ Int.toString (length (#theorems input)))
    (* Keep phase diagnostics bounded even if a fixture later selects
       a large suite. They are emitted only after transport validation. *)
    val timings = ref 0
    fun timing ({episode, ordinal, phase, elapsed_us} :
        hhEvalChronology.replay_timing) =
      if !timings >= 256 then () else
        (timings := !timings + 1;
         worker_phase path started
           ("phase=" ^ phase ^ " episode=" ^ episode ^
            " ordinal=" ^ Int.toString ordinal ^
            " phase_us=" ^ IntInf.toString elapsed_us))
    val _ = ignore (hhEvalChronology.run_restarted_profiles_with_timing
      {input = input, profiles = [profile], storage = storage,
       failpoint = failpoint, timing = timing})
    val _ = worker_phase path started "completed"
  in
    case boundary of NONE => Posix.Process.exit 0w0
      | SOME _ => Posix.Process.exit 0w99
  end

end
