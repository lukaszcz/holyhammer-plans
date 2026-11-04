structure hhPhase4Preflight :> hhPhase4Preflight =
struct

fun path root name = OS.Path.concat (root, name)
fun require message condition = if condition then () else raise Fail message
(* Coarse preparation diagnostics stay outside sealed data and measurements. *)
fun stage name work =
  let
    fun report message =
      (TextIO.output (TextIO.stdErr, "phase4 capture: " ^ name ^ " " ^
         message ^ "\n"); TextIO.flushOut TextIO.stdErr)
    val _ = report "started"
    val started = Time.now ()
    val result = Exn.capture work ()
    val _ = report ((case result of Exn.Res _ => "completed" | _ => "failed") ^
      " in " ^ Time.toString (Time.- (Time.now (), started)) ^ "s")
  in Exn.release result end
fun write file contents =
  hhPosixFS.atomic_publish
    {target = file, temporary = hhPosixFS.write_validated_temp
       {target = file, contents = contents, validate = fn _ => ()}}
val text = JSON.STRING
fun strings values = JSON.ARRAY (map text values)
fun number value = JSON.INT (IntInf.fromInt value)
fun json value = JSONPrinter.valueToString value
fun field name (JSON.OBJECT fields) =
      (case List.find (fn (key, _) => key = name) fields of
          SOME (_, value) => value
        | NONE => raise Fail ("missing preflight field: " ^ name))
  | field _ _ = raise Fail "preflight object expected"
fun string (JSON.STRING value) = value
  | string _ = raise Fail "preflight string expected"
fun read file = JSONParser.parse
  (JSONParser.openString (hhPosixFS.read_text file))
fun take n values = List.take (values, Int.min (n, length values))
fun resolver_index rows = List.foldl (fn (row, table) =>
  Redblackmap.insert (table, hhLearnData.fact_id_canonical (#id row), row))
  (Redblackmap.mkDict String.compare)
  (rows : hhLearnBase.resolver_binding list)
fun resolve table id = case Redblackmap.peek
    (table, hhLearnData.fact_id_canonical id) of
    SOME row => row | NONE => raise Fail "sealed theorem binding missing"

fun goal_json goal = JSON.OBJECT
  [("identity", text (hhEvalChronology.goal_identity goal)),
   ("name", text (hhEvalChronology.goal_qualified_name goal)),
   ("dep_number", number (hhEvalChronology.goal_dep_number goal)),
   ("eligible", JSON.BOOL (hhEvalChronology.goal_eligible goal))]

fun restart_offsets suite =
  let
    fun add (episode, (offset, rows)) =
      let
        val theory = hhEvalChronology.episode_theory episode
        val count = length (hhEvalChronology.theory_goals theory)
      in
        (offset + count,
         (hhEvalChronology.theory_name theory, offset, count) :: rows)
      end
  in rev (#2 (List.foldl add (0, [])
    (hhEvalChronology.suite_episodes suite))) end

fun restart_boundary suite interval =
  let
    val _ = require "negative restart interval" (interval >= 0)
    val offsets = restart_offsets suite
  in fn {episode, ordinal} =>
    case List.find (fn (name, _, _) => name = episode) offsets of
        NONE => raise Fail "restart checkpoint has an unknown episode"
      | SOME (_, offset, count) =>
          (require "restart checkpoint ordinal outside source stream"
             (ordinal >= 0 andalso ordinal < count);
           interval > 0 andalso (offset + ordinal + 1) mod interval = 0)
  end

fun restart_checkpoints suite interval =
  let
    val boundary = restart_boundary suite interval
    fun episode (name, offset, count) = List.mapPartial (fn ordinal =>
      if boundary {episode = name, ordinal = ordinal} then
        SOME {episode = name, ordinal = ordinal,
              source_units = offset + ordinal + 1}
      else NONE) (List.tabulate (count, fn index => index))
  in List.concat (map episode (restart_offsets suite)) end

fun suite_json manifest suite =
  let
    val _ = require "preflight manifest/suite mismatch"
      (hhEvalChronology.manifest_digest manifest =
       hhEvalChronology.suite_manifest_digest suite)
    val report = hhEvalChronology.suite_report suite
    fun episode item =
      let val theory = hhEvalChronology.episode_theory item in
        JSON.OBJECT
          [("theory", text (hhEvalChronology.theory_name theory)),
           ("revision", text (hhEvalChronology.theory_identity theory)),
           ("ancestors", strings (hhEvalChronology.episode_ancestors item)),
           ("source_order", strings
             (hhEvalChronology.episode_source_order item)),
           ("stream_digest", text
             (hhEvalChronology.episode_stream_digest item)),
           ("measured_digest", text
             (hhEvalChronology.episode_measured_digest item)),
           ("updates", JSON.ARRAY
             (map goal_json (hhEvalChronology.theory_goals theory))),
           ("measured", JSON.ARRAY
             (map goal_json (hhEvalChronology.episode_measured_goals item)))]
      end
    fun profile value = JSON.OBJECT
      [("id", text (hhEvalChronology.profile_id value)),
       ("condition", text (hhEval.encode_condition
         (hhEvalChronology.profile_condition value))),
       ("sample", JSON.ARRAY (List.concat (map (fn item =>
          map goal_json (List.filter
            (hhEvalChronology.profile_applies value)
            (hhEvalChronology.episode_measured_goals item)))
          (hhEvalChronology.suite_episodes suite))))]
  in
    JSON.OBJECT
      [("schema", text "hh-phase4-preflight-v1"),
       ("kernel", text Thm.kernelid),
       ("model_policy", text hhLearn.training_policy_schema),
       ("constants", text (hhLearn.constants_identity
         hhLearn.default_constants)),
       ("manifest", text (hhEvalChronology.manifest_digest manifest)),
       ("selection", text (hhEvalChronology.suite_selection_digest suite)),
       ("order", strings (hhEvalChronology.manifest_order manifest)),
       ("qualifying", number (#qualifying_theories report)),
       ("selected", number (#selected_theories report)),
       ("reduced", JSON.BOOL (#reduced report)),
       ("timeout_seconds", number 30),
       ("restart_every_source_units", number 32),
       ("restart_checkpoints", JSON.ARRAY (map
         (fn {episode, ordinal, source_units} => JSON.OBJECT
           [("episode", text episode), ("ordinal", number ordinal),
            ("source_units", number source_units)])
         (restart_checkpoints suite 32))),
       ("episodes", JSON.ARRAY
         (map episode (hhEvalChronology.suite_episodes suite))),
       ("profiles", JSON.ARRAY
         (map profile hhEvalChronology.standard_profiles))]
  end

val describe_suite = suite_json

(* This reads only the explicitly supplied, certified corpus and generated
   base. It neither discovers a corpus nor consults an ambient journal. *)
fun capture_with_workers workers inventory_file base =
  let
    val inventory = stage "read inventory" (fn () =>
      hhTheoryInventory.read_manifest inventory_file)
    val names = hhTheoryInventory.certified_names inventory
    val _ = require "preflight requires full certified coverage"
      (not (#partial (#coverage inventory)) andalso
       length names = length (#entries inventory) andalso not (null names))
    val _ = stage "load certified theories" (fn () =>
      List.app (hhTheoryInventory.load_selected inventory) names)
    val context = Context.snapshot ()
    fun progress message =
      (TextIO.output (TextIO.stdErr, "phase4 base: " ^ message ^ "\n");
       TextIO.flushOut TextIO.stdErr)
    val loaded = stage "normal base validation and merge" (fn () =>
      hhLearnBase.load_with_preparation {workers = workers, progress = progress}
        {context = context, theories = names, base_root = base, delta = []})
    val _ = (TextIO.output (TextIO.stdErr, "phase4 capture: base sources=" ^
      Int.toString (length (#sources loaded)) ^ " misses=" ^
      Int.toString (length (#misses loaded)) ^ " reextractions=" ^
      Int.toString (#reextractions loaded) ^ "\n");
      TextIO.flushOut TextIO.stdErr)
    val _ = require "preflight base is missing, stale or incompatible"
      (null (#misses loaded) andalso #reextractions loaded = 0 andalso
       length (#sources loaded) = length names)
    val resolver = resolver_index (#resolver loaded)
    fun source value =
      let
        val evidence = hhLearnData.merged_active
          (hhLearnData.merge_evidence (#activation loaded)
            {base = hhLearnBase.loaded_source_evidence value, delta = []})
        val ids = map hhLearnData.fact_record_id
          (hhLearnData.evidence_facts evidence)
        val rows = map (resolve resolver) ids
      in
        (hhLearnBase.loaded_source_theory value,
         {evidence = evidence, resolver = rows})
      end
    val sources = stage "project canonical sources" (fn () =>
      map source (#sources loaded))
    val manifest = stage "seal chronology" (fn () =>
      hhEvalChronology.seal_inventory
        {inventory = inventory, sources = sources})
    val suite = stage "select suite" (fn () =>
      hhEvalChronology.select_suite manifest)
    val compatibility = hhLearnData.evidence_compatibility (#evidence loaded)
    val facts = map (fn fact =>
      let val row = resolve resolver (hhLearnData.fact_record_id fact) in
        {thmid = #name row, conclusion = Thm.concl (#theorem row),
         definition = hhLearnData.fact_record_definition fact} :
          hhStature.captured_fact
      end) (hhLearnData.evidence_facts (#evidence loaded))
    val statures = stage "selection metadata" (fn () =>
      hhStature.create_statures_from_inventory context
        {current_theory = NONE, theories = names, facts = facts})
    fun stature row =
      let val value = hhStature.stature_of statures (#name row) in
        (#name row, String.concat (map Bool.toString
          [#simp value, #local_ value, #def value, #induction value]))
      end
    val environment = stage "seal environment" (fn () =>
      hhEvalView.environment
      {revisions = hhLearnData.compatibility_scope compatibility,
       extractor = hhLearnData.compatibility_extractor compatibility,
       mode = hhLearnData.compatibility_mode compatibility,
       witness = hhLearnData.compatibility_witness compatibility,
       selection_metadata = Listsort.sort
         (fn ((left, _), (right, _)) => String.compare (left, right))
         (map stature (#resolver loaded))})
  in
    {inventory = inventory, context = context, loaded = loaded,
     manifest = manifest, suite = suite, compatibility = compatibility,
     environment = environment}
  end

fun capture inventory base = capture_with_workers 1 inventory base

fun descriptor root =
  let val value = read (path root "inputs.json") in
    (string (field "inventory" value), string (field "base" value))
  end

fun sealed_capture root =
  let
    val (inventory, base) = descriptor root
    val captured = capture inventory base
    val expected = json (suite_json (#manifest captured) (#suite captured))
    val _ = require "preflight suite changed"
      (hhPosixFS.read_text (path root "suite.json") = expected)
    val _ = require "preflight extraction/selection environment changed"
      (hhPosixFS.read_text (path root "environment.digest") =
       hhEvalView.environment_digest (#environment captured) ^ "\n")
  in captured end

fun production_layout suite base root name =
  let
    val runroot = path (path root "evaluation") name
    val episodes = hhEvalChronology.suite_episodes suite
    fun episode_name item = hhEvalChronology.theory_name
      (hhEvalChronology.episode_theory item)
    fun isolation episode condition = hhEvalView.isolation
      {store_root = path (path (path runroot episode) condition) "state",
       store_id = "phase4/" ^ name ^ "/" ^ episode ^ "/" ^ condition,
       store_access = if condition = "static" then hhEvalView.ReadOnly
         else hhEvalView.ReadWrite,
       cache_root = path (path (path runroot episode) condition) "cache",
       cache_access = hhEvalView.ReadWrite}
    val isolations = map (fn item =>
      let val episode = episode_name item in
        (episode, {static = isolation episode "static",
                   incremental = isolation episode "incremental"})
      end) episodes
    val storage = map (fn item =>
      {episode = episode_name item, base_root = base,
       base_theories = hhEvalChronology.episode_ancestors item,
       checkpoint_root = path (path runroot (episode_name item))
         "checkpoints"} : hhEvalChronology.restart_storage) episodes
    val layout : hhEvalChronology.production_layout =
      {expdir = path runroot "problems", isolations = isolations,
       journals = map (fn item =>
         let val episode = episode_name item in
           (episode, path (path runroot episode) "paired.jsonl")
         end) episodes, reset_epoch = 0}
  in (layout, storage, runroot) end

fun production captured root name =
  let
    val {suite, manifest, inventory, context, compatibility, loaded,
         environment} = captured
    val (_, base) = descriptor root
    val (layout, storage, runroot) = production_layout suite base root name
    val episodes = hhEvalChronology.suite_episodes suite
    fun episode_name item = hhEvalChronology.theory_name
      (hhEvalChronology.episode_theory item)
    val names = List.concat (map (fn item => episode_name item ::
      hhEvalChronology.episode_ancestors item) episodes)
    val goals = List.concat (map hhEvalChronology.theory_goals
      (List.filter (fn theory => List.exists
         (fn name => name = hhEvalChronology.theory_name theory) names)
        (hhEvalChronology.manifest_theories manifest)))
    val resolver = resolver_index (#resolver loaded)
    fun binding goal =
      let val row = resolve resolver (hhLearnData.fact_record_id
          (hhEvalChronology.goal_fact goal)) in
        (hhEvalChronology.goal_identity goal, #theorem row)
      end
    val input : hhEvalChronology.production_input =
      {suite = suite, inventory = inventory,
       evidence = [#evidence loaded], environment = environment,
       context = context, compatibility = compatibility,
       theorems = map binding goals, expdir = #expdir layout,
       isolations = #isolations layout, journals = #journals layout,
       reset_epoch = #reset_epoch layout}
  in (input, storage, runroot) end

fun prepare_with_resources {root, inventory, base,
                            artifact_workers, setup_workers} =
  let
    val _ = require "artifact workers must be in 1..12"
      (artifact_workers >= 1 andalso artifact_workers <= 12)
    val _ = require "setup workers must be in 1..2"
      (setup_workers >= 1 andalso setup_workers <= 2)
    val _ = require "preflight paths must be absolute"
      (List.all OS.Path.isAbsolute [root, inventory, base])
    val _ = require "preflight inputs already exist"
      (not (OS.FileSys.access (path root "inputs.json", [])))
    val captured = capture_with_workers artifact_workers inventory base
    val {suite, manifest, context, compatibility, loaded, ...} = captured
    val episodes = hhEvalChronology.suite_episodes suite
    val _ = require "full corpus has no eligible held-out episode"
      (not (null episodes))
    val _ = hhPosixFS.ensure_directory root
    val _ = stage "write manifests" (fn () =>
      let
        val _ = write (path root "suite.json")
          (json (suite_json manifest suite))
        val _ = write (path root "environment.digest")
          (hhEvalView.environment_digest (#environment captured) ^ "\n")
        val _ = write (path root "theories")
          (String.concat (map (fn name => name ^ "\n")
            (hhEvalChronology.manifest_order manifest)))
        fun query item =
          let
            val goal = hd (hhEvalChronology.episode_measured_goals item)
            val owner = hhEvalChronology.goal_theory goal
            val name = String.extract
              (hhEvalChronology.goal_qualified_name goal,
              size owner + size "Theory.", NONE)
          in String.concat (map (fn filter => String.concatWith "\t"
            [owner ^ "/" ^ name ^ "/" ^ filter, owner, name, filter, "128"] ^
            "\n") ["mepo", "knn", "mash", "mesh"]) end
        val _ = write (path root "readiness-goals.tsv")
          (String.concat (map query episodes))
      in () end)
    (* A distinct anonymous human document proved by its exact kernel-checked
       theorem reference supplies nonempty user evidence, with no ATP run. *)
    val _ = stage "readiness proof and store commit" (fn () =>
      let
        val proof_fact = case List.find (fn fact =>
            not (hhLearnData.fact_record_pure_logic fact) andalso
            not (hhLearnData.fact_record_definition fact) andalso
            hhLearnData.fact_record_db_class fact = hhLearnData.TheoremClass)
            (hhLearnData.evidence_facts (#evidence loaded)) of
            SOME value => value
          | NONE => raise Fail "no non-logic theorem for readiness delta"
        val row = resolve (resolver_index (#resolver loaded))
          (hhLearnData.fact_record_id proof_fact)
        val goal = Thm.dest_thm (#theorem row)
        val document = hhLearnData.document_of_captured
          (hhLearnData.goal_subject (hhLearnData.goal_id_in context goal))
          (mlFeature.sfea_of_goal_in context true goal)
        val dependencies = hhLearnData.dependency_evidence
          {source = hhLearnData.SuppliedPremises, raw_ids = [],
           original_count = 1,
           intact = true, resolved = [#id row], unresolved = []}
        val witness = hhLearnData.source_witness
          {source = "phase4-readiness-kernel-reference/" ^ #name row,
           evidence = dependencies, db_class = hhLearnData.TheoremClass,
           definition = false, pure_logic = false, admitted = true,
           eligible = true, provenance = hhLearnData.HumanProof,
           audit = ["exact kernel theorem reference: " ^ #name row]}
        val observation = hhLearnData.proof_observation
          {document = document, premises = [#id row], witnesses = [witness]}
        val writer = hhLearnStore.open_writer
          {state_dir = path root "readiness-delta",
           store_id = "phase4-readiness-v1", reset_epoch = 0,
           snapshot_generation = 0}
        val result = Exn.capture (fn () => hhLearnStore.commit writer
          {epoch = 0, operations = [hhLearnStore.insert_observation
             {compatibility = compatibility,
              document = hhLearnData.document_record document,
              observation = observation}], cancelled = fn () => false,
           attempts = 3, backoff = Time.fromMilliseconds 10}) ()
        val closed = Exn.capture hhLearnStore.close_writer writer
        val receipt = Exn.release result
        val _ = Exn.release closed
        val _ = case receipt of hhLearnStore.Durable _ => ()
          | _ => raise Fail "readiness delta was not committed"
      in () end)
    val _ = write (path root "inputs.json") (json (JSON.OBJECT
      [("inventory", text inventory), ("base", text base),
       ("readiness_store_id", text "phase4-readiness-v1")]))
    fun timing label ({episode, ordinal, phase, elapsed_us} :
        hhEvalChronology.replay_timing) =
      (TextIO.output (TextIO.stdErr, "phase4 setup: " ^ label ^ " " ^ phase ^
         " episode=" ^ episode ^ " ordinal=" ^ Int.toString ordinal ^
         " elapsed_us=" ^ IntInf.toString elapsed_us ^ "\n");
       TextIO.flushOut TextIO.stdErr)
    val (input, paired_storage, _) = stage "production input construction"
      (fn () => production captured root "paired")
    val prepared = stage "common production validation and ancestors"
      (fn () => hhEvalChronology.prepare_restarted_common
        {input = input, profiles = hhEvalChronology.standard_profiles,
         base_roots = map (fn item => (#episode item, #base_root item))
           paired_storage, artifact_workers = artifact_workers,
         timing = timing "common"})
    fun check name = stage (name ^ " independent setup") (fn () =>
      let
        val (layout, storage, _) = production_layout suite base root name
        val summaries = hhEvalChronology.validate_prepared_setup
          {prepared = prepared, layout = layout, storage = storage,
           timing = timing name}
      in require "preflight setup has nonempty outcome state"
        (List.all (fn value => #next_ordinal value = 0 andalso
          #completed_units value = 0 andalso #committed_generation value = 0)
          summaries)
      end)
    val _ = hhPreparation.map setup_workers check ["paired", "restarted"]
  in () end

fun prepare {root, inventory, base} = prepare_with_resources
  {root = root, inventory = inventory, base = base,
   artifact_workers = 1, setup_workers = 1}

fun validate root = ignore (sealed_capture root)

fun dry_run root =
  let
    (* The parent verifies the sealed suite bytes. Initial store recovery
       requires only its episode names, not another full corpus assembly. *)
    val episodes = case field "episodes" (read (path root "suite.json")) of
        JSON.ARRAY values => map (string o field "theory") values
      | _ => raise Fail "preflight episodes expected"
    fun episode name owner =
      let
        val directory = path (path (path root "evaluation") name) owner
        val checkpoint = path directory "checkpoints"
        val journal = path directory "paired.jsonl"
        fun condition branch =
          let
            val state = path (path directory branch) "state"
            val cache = path (path directory branch) "cache"
            val identity = "phase4/" ^ name ^ "/" ^ owner ^ "/" ^ branch
            val _ = List.app hhPosixFS.ensure_directory [state, cache]
            val isolated = hhEvalView.isolation
              {store_root = state, store_id = identity,
               store_access = if branch = "static" then hhEvalView.ReadOnly
                 else hhEvalView.ReadWrite,
               cache_root = cache, cache_access = hhEvalView.ReadWrite}
            val committed = hhLearnAssemble.read_committed
              (hhLearnAssemble.store_handle
                {state_root = state, store_id = identity})
            val _ = require "dry-run store has measured state"
              (#generation committed = 0 andalso #epoch committed = 0
               andalso null (#evidence committed))
            val fields = hhEvalView.isolation_provenance isolated
          in JSON.OBJECT
            [("condition", text branch), ("store_id", text identity),
             ("state", text (#store_root fields)),
             ("cache", text (#cache_root fields)),
             ("generation", number 0)]
          end
        val conditions = map condition ["static", "incremental"]
        val _ = hhPosixFS.ensure_directory checkpoint
        val _ = case hhEvalCheckpoint.recover
            {root = checkpoint, journal = journal} of
            hhEvalCheckpoint.Empty => ()
          | _ => raise Fail "dry-run checkpoint has measured outcomes"
      in JSON.OBJECT
        [("run", text name), ("episode", text owner),
         ("journal", text journal), ("checkpoint", text checkpoint),
         ("conditions", JSON.ARRAY conditions),
         ("resume", text "Empty")]
      end
    val setups = List.concat (map (fn name => map (episode name) episodes)
      ["paired", "restarted"])
  in write (path root "setup.json") (json (JSON.ARRAY setups)) end

fun run {root, name, profiles, restart_interval} =
  let
    val _ = require "invalid preflight run name"
      (name <> "" andalso List.all
        (fn character => Char.isAlphaNum character orelse character = #"-")
        (String.explode name) andalso restart_interval >= 0)
    val captured = sealed_capture root
    val {suite, manifest, inventory, context, compatibility, loaded,
         environment} = captured
    fun selected id = case List.find
      (fn profile => hhEvalChronology.profile_id profile = id)
      hhEvalChronology.standard_profiles of
        SOME value => value | NONE => raise Fail ("unknown profile: " ^ id)
    val selected_profiles = map selected profiles
    val (input, storage, runroot) = production captured root name
    val boundary = restart_boundary suite restart_interval
    fun timing ({episode, ordinal, phase, ...} :
        hhEvalChronology.replay_timing) =
      if phase = "checkpoint" andalso
         boundary {episode = episode, ordinal = ordinal} then
        Posix.Process.exit 0w28
      else ()
    val result = hhEvalChronology.run_restarted_profiles_with_timing
      {input = input, profiles = selected_profiles, storage = storage,
       failpoint = fn _ => (), timing = timing}
    fun summary value = JSON.OBJECT
      [("episode", text (#episode value)),
       ("completed_units", number (#completed_units value)),
       ("recovered_ordinal", number (#recovered_ordinal value)),
       ("next_ordinal", number (#next_ordinal value)),
       ("checkpoint_digest", text (#checkpoint_digest value))]
    val _ = write (path runroot "resume.json")
      (json (JSON.ARRAY (map summary result)))
  in () end

fun main ["prepare", root, inventory, base] =
      prepare {root = root, inventory = inventory, base = base}
  | main ["prepare", root, inventory, base, artifacts, setups] =
      let
        fun count text = case Int.fromString text of
            SOME value =>
              if Int.toString value = text then value else
                raise Fail "preparation workers must be decimal integers"
          | NONE => raise Fail "preparation workers must be decimal integers"
      in prepare_with_resources
        {root = root, inventory = inventory, base = base,
         artifact_workers = count artifacts, setup_workers = count setups}
      end
  | main ["validate", root] = validate root
  | main ["dry-run", root] = dry_run root
  | main ("run" :: root :: name :: interval :: profiles) =
      (case Int.fromString interval of
          SOME count => run {root = root, name = name, restart_interval = count,
                            profiles = profiles}
        | NONE => raise Fail "restart interval must be a nonnegative integer")
  | main _ = raise Fail
      "usage: phase4-process prepare ROOT INVENTORY BASE | validate ROOT | \
      \dry-run ROOT | \
      \run ROOT NAME INTERVAL PROFILE..."

end
