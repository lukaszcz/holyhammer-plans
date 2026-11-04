val _ = Meta.loadPlan QualificationBootstrap.observe "numLib"
(* Independent develop reference; no current selector or learning service. *)
open HolKernel boolLib aiLib testutils

fun env name = case OS.Process.getEnv name of
    SOME value => value | NONE => raise Fail ("missing " ^ name)
fun fresh path =
  if OS.FileSys.access (path, []) then raise Fail ("output exists: " ^ path)
  else path
fun goal row = case Reference.fields row of
    [id, thy, name, _] => (id, dest_thm (DB.fetch thy name))
  | _ => raise Fail "invalid goal row"
val theories = Reference.lines (env "TASK07_THEORIES")
val _ = if length theories = 279 andalso
           length (mk_fast_set String.compare theories) = 279 then ()
        else raise Fail "expected 279 distinct theories"
val paths = Reference.lines (env "TASK07_PATHS")
val _ = if null paths orelse not (List.all OS.Path.isAbsolute paths)
        then raise Fail "invalid load paths" else ()
val _ = loadPath := paths @ !loadPath
(* Test-only replay of Qualification's exact provider-selection checks. *)
fun task07_provider row = case Reference.fields row of
    [thy, path, source, mode] =>
      if OS.Path.isAbsolute path andalso OS.Path.isAbsolute source andalso
         (mode = "fresh" orelse mode = "verified-heap")
      then (thy, path, source, mode) else raise Fail "invalid provider row"
  | _ => raise Fail "invalid provider row"
val task07_providers = map task07_provider
  (Reference.lines (env "TASK07_PROVIDERS"))
val _ = if map (fn (thy, _, _, _) => thy) task07_providers = theories
        then () else raise Fail "provider order differs"
val task07_bootstrap_path = env "TASK07_BOOTSTRAP"
val _ = if OS.FileSys.access (task07_bootstrap_path, []) then
    raise Fail "bootstrap output already exists" else ()
val task07_bootstrap_output = TextIO.openOut task07_bootstrap_path
val task07_bootstrap_sources = rev (!QualificationBootstrap.used)
val task07_before_theories = Meta.loaded ()
val _ = TextIO.output (task07_bootstrap_output,
  Reference.object [("initial_loaded", Reference.array Reference.quote
    QualificationBootstrap.preQualificationLoaded),
   ("sources", Reference.array Reference.quote task07_bootstrap_sources),
   ("canonical_sources", Reference.array Reference.quote
     (map Qualification.canonicalLogical task07_bootstrap_sources)),
   ("before_theories", Reference.array Reference.quote task07_before_theories)]
  ^ "\n")
val _ = TextIO.closeOut task07_bootstrap_output
val task07_seen = ref
  (map Qualification.canonicalLogical task07_bootstrap_sources)
val task07_provider_path = env "TASK07_PROVIDER_LOADS"
val _ = if OS.FileSys.access (task07_provider_path, []) then
    raise Fail "provider output already exists" else ()
val task07_provider_output = TextIO.openOut task07_provider_path
fun task07_available name directory =
  let val path = OS.Path.concat (directory, name ^ ".uo")
  in if HOLFileSys.access (path, []) then
       SOME (Qualification.canonicalLogical path) else NONE end
  handle OS.SysErr _ => NONE
fun task07_load_provider (thy, expected, source, _) =
  let
    val name = thy ^ "Theory"
    val already = List.exists (fn item => item = name) (Meta.loaded ())
    val initial = List.exists (fn item => item = name) task07_initial
    fun choices () = mk_fast_set String.compare
      (List.mapPartial (task07_available name) ("." :: !(Meta.loadPath)))
    fun matches NONE = false
      | matches (SOME actual) = Qualification.canonicalLogical actual =
          Qualification.physical expected
    val _ = if choices () = [Qualification.physical expected] andalso
                   matches (Meta.findMod name) andalso not initial then ()
            else raise Fail ("provider resolution mismatch: " ^ thy)
    val observed = TrackedLoad.load name
    val _ = if #alreadyLoaded observed = already andalso
                   choices () = [Qualification.physical expected] andalso
                   matches (#selectedUo observed) andalso
                   matches (#selectedAfter observed) then ()
            else raise Fail ("provider changed during load: " ^ thy)
    val used = map Qualification.canonicalLogical (#usedSources observed)
    val _ = task07_seen := !task07_seen @ used
    val _ = if not initial andalso (already orelse Qualification.sourceAllowed
      (initial, !task07_seen, Qualification.physical source)) then ()
      else raise Fail ("provider source not observed: " ^ thy)
    val _ = TextIO.output (task07_provider_output,
      Reference.object [("theory", Reference.quote thy),
        ("descriptor", Reference.quote (Qualification.physical expected)),
        ("source", Reference.quote (Qualification.physical source)),
        ("already", Bool.toString already),
        ("used", Reference.array Reference.quote used)] ^ "\n")
  in () end
val _ = List.app task07_load_provider task07_providers
val _ = TextIO.closeOut task07_provider_output
val _ = print "TASK07 provider loads verified\n"

val _ = new_theory "Task07Profile"
val goals = map goal (Reference.lines (env "TASK07_GOALS"))
val _ = if length goals = 8 andalso
           length (mk_fast_set String.compare (map #1 goals)) = 8 then ()
        else raise Fail "expected eight distinct goals"
(* Test-only exact structural goal identity. No pretty-printer or alpha erasure. *)
fun task07_chunk text = Int.toString (String.size text) ^ ":" ^ text
fun task07_node tag fields =
  task07_chunk tag ^ Int.toString (length fields) ^ ":" ^
  String.concat (map task07_chunk fields)
fun task07_type ty =
  if Type.is_vartype ty then task07_node "type-variable" [Type.dest_vartype ty]
  else let val {Thy, Tyop, Args} = Type.dest_thy_type ty
       in task07_node "type-operator" (Thy :: Tyop :: map task07_type Args) end
fun task07_term tm =
  if Term.is_var tm then
    let val (name, ty) = Term.dest_var tm
    in task07_node "variable" [name, task07_type ty] end
  else if Term.is_const tm then
    let val {Thy, Name, Ty} = Term.dest_thy_const tm
    in task07_node "constant" [Thy, Name, task07_type Ty] end
  else if Term.is_comb tm then
    let val (left, right) = Term.dest_comb tm
    in task07_node "combination" [task07_term left, task07_term right] end
  else
    let val (binder, body) = Term.dest_abs tm
    in task07_node "abstraction" [task07_term binder, task07_term body] end
fun task07_goal_record ((id, (assumptions, conclusion)), row) =
  case Reference.fields row of
      [rowid, thy, name, _] =>
        if id <> rowid then raise Fail "goal order/identity differs" else
        Reference.object [("id", Reference.quote id),
          ("theory", Reference.quote thy), ("name", Reference.quote name),
          ("assumptions", Reference.array Reference.quote
             (map task07_term assumptions)),
          ("conclusion", Reference.quote (task07_term conclusion))]
    | _ => raise Fail "invalid goal row for identity"
val task07_goal_path = env "TASK07_GOAL_IDENTITIES"
val _ = if OS.FileSys.access (task07_goal_path, []) then
    raise Fail "goal identity output already exists" else ()
val task07_goal_output = TextIO.openOut task07_goal_path
val _ = ListPair.appEq (fn (goal, row) =>
  TextIO.output (task07_goal_output, task07_goal_record (goal, row) ^ "\n"))
  (goals, Reference.lines (env "TASK07_GOALS"))
val _ = TextIO.closeOut task07_goal_output
val _ = print "TASK07 goal identities exported\n"

val counts = map Reference.int (Reference.lines (env "TASK07_COUNTS"))
val _ = if null counts orelse List.exists (fn n => n < 0) counts orelse
           length (mk_fast_set Int.compare counts) <> length counts
        then raise Fail "invalid requested premise counts" else ()
val checks = List.concat (map (fn (id, g) =>
  map (fn n => (id, g, n)) counts) goals)
(* Test-only manifest of the actual ordered goal/count loop before rankings. *)
val task07_matrix_path = env "TASK07_MATRIX"
val _ = if OS.FileSys.access (task07_matrix_path, []) then
    raise Fail "matrix output already exists" else ()
val task07_matrix_output = TextIO.openOut task07_matrix_path
val _ = List.app (fn (id, _, n) =>
  TextIO.output (task07_matrix_output,
    Reference.object [("goal", Reference.quote id),
                      ("limit", Reference.integer n)] ^ "\n")) checks
val _ = TextIO.closeOut task07_matrix_output
val _ = print "TASK07 goal/count matrix exported\n"

val task07_inter_time = ref 0.0
val task07_dfind_time = ref 0.0
val task07_sum_time = ref 0.0
val task07_ERR = mk_HOL_ERR "mlNearestNeighbor"
fun task07_score symweight feao feap =
  let
    val feai = total_time task07_inter_time inter_increasing feao feap
    fun wf n = dfind n symweight handle NotFound => raise task07_ERR "knn_dist" ""
    val weightl = total_time task07_dfind_time (map wf) feai
  in
    total_time task07_sum_time sum_real weightl
  end

(* ------------------------------------------------------------------------
   Sorting feature vectors according to the distance
   ------------------------------------------------------------------------ *)

val _ = mlFeature.clean_goalsubfea_cache ()
val _ = mlThmData.clean_create_thmdata_cache ()
val data = mlThmData.create_thmdata ()
(* Test-only exact metrics. task07_score is derived from the pinned original
   scorer body, with only its name and timing refs changed. These sidecars
   replay that score on retained inputs; actual rank outputs remain separate. *)
fun task07_real x = let
  val _ = if Real.isFinite x then () else raise Fail "nonfinite metric"
  val encoded = Real.fmt (StringCvt.GEN (SOME 17)) x
  val decoded = case Real.fromString encoded of SOME r => r
    | NONE => raise Fail "real roundtrip parse failed"
  val _ = if Real.== (x, decoded) andalso Real.signBit x = Real.signBit decoded
          then () else raise Fail "real roundtrip changed value"
  in encoded end
val _ = List.app (fn value => ignore (task07_real value))
  [0.0, ~0.0, 1.0, ~1.0, 0.1, ~0.1]
fun task07_metrics path (weights, rows) = let
  val _ = if OS.FileSys.access (path, []) then
    raise Fail "metric output exists" else ()
  val out = TextIO.openOut path
  fun put fields = TextIO.output (out, Reference.object fields ^ "\n")
  fun weight (feature, value) = put [("kind", Reference.quote "weight"),
    ("feature", Reference.integer feature), ("real", Reference.quote (task07_real value)),
    ("negative", Bool.toString (Real.signBit value))]
  fun scores (id, goal) = let
    val query = mlFeature.fea_of_goal true goal
    fun one ((name, features), index) =
      (put [("kind", Reference.quote "score"), ("goal", Reference.quote id),
        ("index", Reference.integer index), ("name", Reference.quote name),
        ("real", Reference.quote (task07_real (task07_score weights query features)))];
       index + 1)
    in ignore (foldl one 0 rows) end
  in
    ((List.app weight (Redblackmap.listItems weights);
      List.app scores goals; TextIO.closeOut out)
     handle error => ((TextIO.closeOut out handle _ => ()); raise error))
  end
val _ = task07_metrics (env "TASK07_REFERENCE_METRICS") data
val _ = print "TASK07 exact metric sidecars exported\n"

val _ = Reference.dump (fresh (env "TASK07_REFERENCE_AUDIT")) checks data
val output = TextIO.openOut (fresh (env "TASK07_REFERENCE_ROWS"))
val _ = List.app (fn (name, features) =>
  TextIO.output (output, name ^ "\t" ^
    String.concatWith "," (map Int.toString features) ^ "\n")) (#2 data)
val _ = TextIO.closeOut output
val _ = List.app (fn (_, g, n) =>
  let val (matched, _, _, _, _, _) = Reference.matched (#2 data) n g
      val expected = mlNearestNeighbor.thmknn_wdep data n
        (mlFeature.fea_of_goal true g)
  in if matched = expected then () else raise Fail "reference matched mismatch" end)
  checks
val _ = print ("TASK07 develop natural/matched OK; goals=" ^
  Int.toString (length goals) ^ "; counts=" ^
  String.concatWith "," (map Int.toString counts) ^ "\n")
