val _ = Meta.loadPlan QualificationBootstrap.observe "numLib"
(* Untimed TASK03 reference comparison on a predeclared current profile. *)
open HolKernel boolLib aiLib testutils

fun env name = case OS.Process.getEnv name of
    SOME value => value | NONE => raise Fail ("missing " ^ name)
fun check label value = (tprint label; if value then OK () else die label)
fun line row = case Reference.fields row of
    [id, thy, name, _] => (id, dest_thm (DB.fetch thy name))
  | _ => raise Fail "invalid TASK07 profile goal row"
fun read path = let val stream = TextIO.openIn path
  in TextIO.inputAll stream before TextIO.closeIn stream end

val theories = Reference.lines (env "TASK07_THEORIES")
val _ = if length theories = 279 then () else raise Fail "expected 279 theories"
val _ = loadPath := Reference.lines (env "TASK07_PATHS") @ !loadPath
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
val goals = map line (Reference.lines (env "TASK07_GOALS"))
val _ = if length goals = 8 then () else raise Fail "expected eight goals"
val task07_module_path = env "TASK07_MODULE_LOADS"
val _ = if OS.FileSys.access (task07_module_path, []) then
  raise Fail "module-load output exists" else ()
val task07_module_output = TextIO.openOut task07_module_path
fun task07_load_pinned name stemkey sourcekey =
  let
    val stem = env stemkey
    val expected = Qualification.canonicalLogical (stem ^ ".uo")
    val source = Qualification.canonicalLogical (env sourcekey)
    val _ = if List.exists (fn item => item = name) (Meta.loaded ()) then
      raise Fail ("candidate module already loaded: " ^ name) else ()
    fun selected () = case Meta.findMod stem of
        NONE => raise Fail ("candidate descriptor missing: " ^ name)
      | SOME actual =>
          if Qualification.canonicalLogical actual = expected then ()
          else raise Fail ("candidate descriptor differs: " ^ name)
    val _ = selected ()
    val seen = ref ([] : string list)
    fun observed path = (seen := path :: !seen;
                         QualificationBootstrap.observe path)
    val _ = Meta.loadPlan observed stem
    val _ = selected ()
    val _ = if List.exists (fn path =>
      Qualification.canonicalLogical path = source) (!seen) then ()
      else raise Fail ("candidate source not observed: " ^ name)
    val ordered = rev (!seen)
    val _ = TextIO.output (task07_module_output,
      Reference.object [("module", Reference.quote name),
        ("sources", Reference.array Reference.quote ordered),
        ("canonical_sources", Reference.array Reference.quote
          (map Qualification.canonicalLogical ordered))] ^ "\n")
  in print ("TASK07 pinned module loaded: " ^ name ^ "\n") end
val _ = if List.all (fn name => List.exists (fn x => x = name) (Meta.loaded ()))
  ["mlFeature", "mlThmData", "mlNearestNeighbor", "Reference",
   "TrackedLoad", "TieWitness", "Qualification", "testutils", "numLib"]
  then () else raise Fail "protected module missing before dynamic loads"
val _ = task07_load_pinned "hhSlice" "TASK07_SLICE_MODULE"
  "TASK07_SLICE_SOURCE"
val _ = task07_load_pinned "hhDirectKnn" "TASK07_DIRECT_MODULE"
  "TASK07_DIRECT_SOURCE"
val _ = task07_load_pinned "DirectReference" "TASK07_ADAPTER_MODULE"
  "TASK07_ADAPTER_SOURCE"
val _ = TextIO.closeOut task07_module_output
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

val options : hhConfig.hh_options =
  {timeout = 30, max_proofs = 1, provers = ["e", "vampire", "zipperposition"],
   slices = 24, cores = 1, filter = "", max_facts = NONE,
   format = "", type_enc = "", lam_trans = "", mono_iters = 3,
   mono_instances = NONE, minimize = true, preplay_timeout = 1.0,
   minimize_timeout = 1.0, cache = false, cache_dir = "",
   cache_max_entries = 100,
   debug_dir = NONE}
val schedule = hhSlice.mk_schedule options
val counts = mk_sameorder_set Int.compare
  (map (fn (_, (slice : hhProver.slice)) => #nfacts slice)
    (List.filter (fn (_, (slice : hhProver.slice)) => #filter slice = "knn")
      schedule))
val _ = if null counts then raise Fail "schedule has no kNN slices" else ()
val requested = mk_sameorder_set Int.compare (0 :: 1 :: 2 :: counts)
val checks = List.concat (map (fn (id, goal) =>
  map (fn n => (id, goal, n)) requested) goals)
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
val reference = mlThmData.create_thmdata ()
val (direct, _, _) = hhDirectKnn.capture ()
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
val _ = task07_metrics (env "TASK07_REFERENCE_METRICS") reference
val _ = task07_metrics (env "TASK07_DIRECT_METRICS") direct
val _ = print "TASK07 exact metric sidecars exported\n"

val _ = Reference.dump (env "TASK07_NATURAL_AUDIT") checks reference
val _ = DirectReference.dump (env "TASK07_DIRECT_AUDIT") checks
val _ = check "full-profile natural and direct audits agree"
  (read (env "TASK07_NATURAL_AUDIT") = read (env "TASK07_DIRECT_AUDIT"))
fun compare (_, goal, n) =
  let
    val feature = mlFeature.fea_of_goal true goal
    val expected = mlNearestNeighbor.thmknn_wdep reference n feature
    val (matched, _, _, _, _, _) = Reference.matched (#2 direct) n goal
  in hhDirectKnn.rank direct goal n = expected andalso matched = expected end
val _ = check "actual per-slice counts match natural and matched references"
  (List.all compare checks)
val _ = DirectReference.dump_rankings (env "TASK07_DIRECT_RANKINGS") checks
fun reference_row (id, goal, n) = Reference.object
  [("goal", Reference.quote id), ("limit", Reference.integer n),
   ("expanded", Reference.array Reference.quote
     (mlNearestNeighbor.thmknn_wdep reference n
       (mlFeature.fea_of_goal true goal)))] ^ "\n"
val _ = check "direct adapter emits actual matching rankings"
  (read (env "TASK07_DIRECT_RANKINGS") =
   String.concat (map reference_row checks))
val _ = check "negative direct premise counts are rejected"
  ((hhDirectKnn.rank direct (#2 (hd goals)) ~1; false)
   handle Fail _ => true)
val _ = print ("TASK07 counts " ^
               String.concatWith "," (map Int.toString counts) ^
               "; goals " ^ Int.toString (length goals) ^ "\n")

(* Check the predeclared count order in this full current-context run. *)
val declared_counts = map Reference.int (Reference.lines (env "TASK07_COUNTS"))
val _ = if requested = declared_counts then ()
  else raise Fail "frozen counts differ from the actual candidate schedule"
val _ = print "TASK07 full current-context reference comparison complete\n"
