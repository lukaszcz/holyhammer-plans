structure hhReadinessCommand :> hhReadinessCommand =
struct

val ERR = Feedback.mk_HOL_ERR "hhReadinessCommand"
fun env name = case OS.Process.getEnv name of
    SOME value => value
  | NONE => raise ERR "main" ("missing " ^ name)
fun absolute name =
  let val value = env name in
    if OS.Path.isAbsolute value then value else
      raise ERR "main" (name ^ " must be absolute")
  end
fun quoted text =
  let
    fun escape #"\"" = "\\\""
      | escape #"\\" = "\\\\"
      | escape #"\n" = "\\n"
      | escape #"\r" = "\\r"
      | escape #"\t" = "\\t"
      | escape c = if Char.ord c < 32 then
          let val hex = Int.fmt StringCvt.HEX (Char.ord c) in
            "\\u00" ^ (if size hex = 1 then "0" else "") ^ hex
          end else str c
  in "\"" ^ String.concat (map escape (String.explode text)) ^ "\"" end
fun array values = "[" ^ String.concatWith "," values ^ "]"
fun object values = "{" ^ String.concatWith ","
  (map (fn (key, value) => quoted key ^ ":" ^ value) values) ^ "}"
fun integer value = IntInf.toString value
fun decimal time = integer (Time.toNanoseconds time)
fun int value = Int.toString value
fun boolean value = if value then "true" else "false"
fun optional encode NONE = "null"
  | optional encode (SOME value) = encode value
fun emit fields =
  (TextIO.output (TextIO.stdOut, object fields ^ "\n");
   TextIO.flushOut TextIO.stdOut)
fun lines path = List.filter (fn line => line <> "")
  (String.tokens (fn c => c = #"\n" orelse c = #"\r")
    (hhPosixFS.read_text path))

fun goal_rows path =
  let
    fun row line = case String.fields (fn c => c = #"\t") line of
        [identity, theory, name, filter, count] =>
          (case (if count <> "" andalso
              List.all Char.isDigit (String.explode count)
            then Int.fromString count else NONE) of
              SOME n => if n > 0 andalso hhConfig.valid_filter filter
                  andalso identity <> "" andalso theory <> ""
                  andalso name <> ""
                then (identity, theory, name, filter, n)
                else raise ERR "goal_rows" "invalid query row"
            | NONE => raise ERR "goal_rows" "invalid ranking size")
      | _ => raise ERR "goal_rows"
          "expected identity, theory, theorem, filter, n TSV fields"
    val rows = map row (lines path)
    val ids = map #1 rows
    val _ = if null rows orelse
        length (Binaryset.listItems (Binaryset.addList
          (Binaryset.empty String.compare, ids))) <> length ids then
      raise ERR "goal_rows" "goal identities must be nonempty and unique"
      else ()
  in rows end

fun query (identity, theory, name, filter, n) : hhReadiness.query =
  {identity = identity, filter = filter,
   goal = Thm.dest_thm (DB.fetch theory name), n = n}
fun timing (value : hhReadinessMetrics.timing) = object
  [("component", quoted (hhReadinessMetrics.phase_name (#phase value))),
   ("calls", int (#calls value)), ("failures", int (#failures value)),
   ("inclusive_ns", decimal (#inclusive value)),
   ("exclusive_ns", decimal (#exclusive value))]
fun delta_fields (value : hhReadiness.delta_identity) = object
  [("epoch", integer (#epoch value)),
   ("generation", integer (#generation value)),
   ("digest", quoted (#digest value)),
   ("evidence_sets", int (#evidence_sets value)),
   ("facts", int (#facts value)), ("documents", int (#documents value)),
   ("observations", int (#observations value)),
   ("source_proofs", int (#source_proofs value))]

fun sample_fields (value : hhReadiness.sample) =
  [("status", quoted (case #outcome value of
        hhReadiness.Ready => "ready"
      | hhReadiness.Cancelled => "cancelled"
      | hhReadiness.Failed _ => "failed")),
   ("error", case #outcome value of
        hhReadiness.Failed reason => quoted reason | _ => "null"),
   ("post_load_ns", if #post_load_valid value then
      decimal (#post_load value) else "null"),
   ("delta", optional delta_fields (#delta value)),
   ("ready_wall_ns", optional decimal (#ready_wall value)),
   ("components", array (map timing (#timings (#metrics value)))),
   ("measurements_valid", boolean
      (hhReadinessMetrics.valid_report (#metrics value))),
   ("invalid_measurement_phases", array (map
      (quoted o hhReadinessMetrics.phase_name)
      (case #validity (#metrics value) of hhReadinessMetrics.Valid => []
         | hhReadinessMetrics.Invalid phases => phases))),
   ("counters", object (map (fn (key, value) => (key, integer value))
      (#counters (#metrics value)))),
   ("cache", quoted (#cache value)),
   ("epoch", optional integer (#epoch value)),
   ("generation", optional integer (#generation value)),
   ("canonical", optional quoted (#canonical value)),
   ("model", optional quoted (#model value)),
   ("pool", array (map quoted (#pool value))),
   ("rankings", array (map (fn (identity, names) => object
      [("identity", quoted identity), ("names", array (map quoted names))])
      (#rankings value))),
   ("candidates", int (#candidates value)),
   ("documents", int (#documents value)),
   ("observations", int (#observations value)),
   ("source_cache_hits", int (#source_cache_hits value)),
   ("assembled_bytes_read", integer (#assembled_bytes_read value)),
   ("assembled_bytes_written", integer (#assembled_bytes_written value)),
   ("shutdown", quoted (#shutdown value)),
   ("instrumentation", quoted "calling-thread-exclusive-and-inclusive")]

(* Linux reports both logical read/write characters and physical I/O.
   This is a process snapshot before result emission, not a claim of disk
   coldness. Scoped counters separately report learner/cache bytes. *)
fun process_io () =
  let
    val path = "/proc/self/io"
    fun row text = case String.tokens Char.isSpace text of
        [name, value] =>
          (case IntInf.fromString value of
              SOME amount => SOME
                (String.substring (name, 0, size name - 1), integer amount)
            | NONE => NONE)
      | _ => NONE
  in if OS.FileSys.access (path, [OS.FileSys.A_READ]) then
      object (List.mapPartial row (lines path)) else "null"
  end handle OS.SysErr _ => "null"

fun execute () =
  let
    val entry_timer = Timer.startRealTimer ()
    val action = env "HHREADY_ACTION"
    val manifest_path = absolute "HHREADY_MANIFEST"
    val theories_path = absolute "HHREADY_THEORIES"
    val goals_path = absolute "HHREADY_GOALS"
    val state_root = absolute "HHREADY_STATE"
    val base_root = absolute "HHREADY_BASE"
    val cancel_path = absolute "HHREADY_CANCEL"
    val store_id = env "HHREADY_STORE_ID"
    val seal = env "HHREADY_SEAL"
    val condition = hhReadiness.parse_condition (env "HHREADY_CONDITION")
    val goals = goal_rows goals_path
    val theories = lines theories_path
    val _ = if null theories then
      raise ERR "main" "nonempty selected theory set required" else ()
    val inventory = hhTheoryInventory.read_manifest manifest_path
    val cancel_rows = case OS.Process.getEnv "READINESS_CANCEL_BASE_ROWS" of
        NONE => NONE
      | SOME value => (case IntInf.fromString value of
            SOME n => if n > 0 andalso condition = hhReadiness.BaseFallback
              then SOME n else
                raise ERR "main" "base-row cancellation requires fallback"
          | NONE => raise ERR "main" "invalid base-row cancellation count")
    fun cancelled () = OS.FileSys.access (cancel_path, []) orelse
      (case cancel_rows of NONE => false | SOME n =>
        hhReadinessMetrics.current_counter "base_feature_rows" >= n)
    val load_timer = Timer.startRealTimer ()
    val _ = List.app (hhTheoryInventory.load_selected inventory) theories
    val load_ended = Timer.checkRealTimer load_timer
    val theory_load = load_ended
    fun post_load_clock () = Time.-
      (Timer.checkRealTimer load_timer, load_ended)
    val _ = if action = "fixture" then
        let val names = hhReadiness.prepare_fixture
          {base_root = base_root, state_root = state_root, store_id = store_id}
        in emit [("event", quoted "fixture"), ("protocol", int 1),
                 ("seal", quoted seal),
                 ("base_theories", array (map quoted names))] end
      else if action = "prepare" then
        (hhReadiness.prepare_cache
           {base_root = base_root, state_root = state_root,
            store_id = store_id};
         emit [("event", quoted "prepared"), ("protocol", int 1),
               ("seal", quoted seal), ("kernel", quoted Thm.kernelid),
               ("delta", delta_fields (hhReadiness.check_setup
                  hhReadiness.CachedDelta
                  {state_root = state_root, store_id = store_id}))])
      else if action = "measure" then
        let
          fun ready {post_load, ready_wall} = emit
            [("event", quoted "ready"), ("protocol", int 1),
             ("seal", quoted seal), ("certified", "true"),
             ("post_load_ns", decimal post_load),
             ("ready_wall_ns", decimal ready_wall)]
          val value = hhReadiness.measure
            {condition = condition, base_root = base_root,
             state_root = state_root, store_id = store_id,
             queries = fn () => map query goals, cancelled = cancelled,
             post_load_clock = post_load_clock,
             on_ready = ready}
          val runtime = hhTheoryInventory.capture_runtime
            (Context.snapshot ()) theories
          fun revision {name, revision} = object
            [("theory", quoted name), ("revision", case revision of
                hhTheoryInventory.Sealed {hash, ...} => quoted hash
              | hhTheoryInventory.Open _ => "null")]
          val _ = emit
            ([("event", quoted "result"), ("protocol", int 1),
              ("seal", quoted seal),
              ("condition", quoted (hhReadiness.condition_name condition)),
              ("theory_load_ns", decimal theory_load),
              ("entry_to_result_ns",
               decimal (Timer.checkRealTimer entry_timer)),
              ("kernel", quoted Thm.kernelid),
              ("raw_schema", quoted mlFeature.raw_format_schema),
              ("hash_modulus", int aiLib.hash_modulo),
              ("loaded_theories", array (map revision (#entries runtime))),
              ("process_io_before_result", process_io ()),
              ("io_scope",
               quoted "learner/cache chunks; process snapshot separate"),
              ("tactictoe_pre_hook_ns", "null"),
              ("tactictoe_exercised", "false")] @ sample_fields value)
        in case #outcome value of hhReadiness.Ready => ()
          | _ => OS.Process.exit OS.Process.failure end
      else raise ERR "main" "action must be fixture, prepare or measure"
  in () end

fun main args =
  if not (null args) then
    (TextIO.output (TextIO.stdErr, "readiness worker takes no arguments\n");
     OS.Process.exit OS.Process.failure)
  else execute () handle error =>
    (emit [("event", quoted "fatal"), ("protocol", int 1),
           ("error", quoted (General.exnMessage error))];
     OS.Process.exit OS.Process.failure)

end
