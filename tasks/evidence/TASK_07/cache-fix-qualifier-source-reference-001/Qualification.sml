(* Untimed checks in a fresh process after loading the frozen theory list. *)
structure Qualification =
struct
open HolKernel boolLib aiLib

fun physical path = OS.FileSys.fullPath path
fun canonicalLogical path = let
  val expanded = holpathdb.subst_pathvars path
  val actual = case HFS_NameMunge.HOLtoFS expanded of
      SOME {fullfile, ...} => fullfile | NONE => expanded
in physical actual end

fun sameReal (a, b) = Real.compare (a, b) = EQUAL
fun sameWeights (a, b) = let
  fun same ((key1, value1), (key2, value2)) =
    key1 = key2 andalso sameReal (value1, value2)
in
  ListPair.allEq same (Redblackmap.listItems a, Redblackmap.listItems b)
end

fun populationPass (raw, candidates, groups, stale) =
  raw > 0 andalso candidates > 0 andalso groups > 0 andalso stale = 0

fun qualify (theories, goals, current, loads, supplied) = let
  val _ = if length theories = 279 andalso
             length (mk_fast_set String.compare theories) = 279
          then () else raise Fail "expected 279 distinct theories"
  val _ = if length goals = 8 andalso
             length (mk_fast_set String.compare (map #1 goals)) = 8 andalso
             List.all (fn (_, _, n) => n = 128) goals
          then () else raise Fail "expected eight distinct 128-limit goals"
  val _ = new_theory current
  val _ = if null (DB.thms current) then ()
          else raise Fail "current theory is not empty"
  fun theoremNames () = let
    val values = #allVal (PolyML.globalNameSpace) ()
  in
    List.filter (fn name => name <> "it" andalso
      smlExecute.is_thm_value values name) (map #1 values)
  end
  val namespaceBefore = theoremNames ()
  val (weights, rows) = mlThmData.create_thmdata ()
  val namespaceAfter = theoremNames ()
  val _ = Reference.emit [("event", Reference.quote "namespace-names"),
    ("before", Reference.array Reference.quote namespaceBefore),
    ("after", Reference.array Reference.quote namespaceAfter)]
  val matchedRows = case supplied of NONE => rows | SOME xs => xs
  val _ = if rows = matchedRows then ()
          else raise Fail "frozen matched rows differ from natural rows"
  val matched = (mlFeature.learn_tfidf matchedRows, matchedRows)
  val _ = if sameWeights (weights, #1 matched) then ()
          else raise Fail "natural and matched machine weights differ"
  fun checkGoal (name, goal, n) = let
    val features = mlFeature.fea_of_goal true goal
    val natural = mlNearestNeighbor.thmknn (weights, rows) n features
    val explicit = mlNearestNeighbor.thmknn matched n features
    val expanded = mlNearestNeighbor.thmknn_wdep (weights, rows) n features
    val explicitExpanded = mlNearestNeighbor.thmknn_wdep matched n features
    val (replayed, witness) = TieWitness.replay (weights, rows) n features
    val _ = if natural = explicit andalso expanded = explicitExpanded andalso
               replayed = natural then ()
            else raise Fail ("ranking mismatch: " ^ name)
    val _ = if not (null features) andalso
               List.exists (fn candidate =>
                 not (null (mlThmData.validdep_of_thmid candidate))) natural
            then () else raise Fail ("empty features or dependencies: " ^ name)
  in
    (name, features, natural, expanded, witness)
  end
  val goalResults = map checkGoal goals
  val _ = if List.exists (fn (_, _, _, _, witness) => isSome witness) goalResults
          then () else raise Fail "no actual machine-real score tie"
  val raw = List.concat (map (fn thy => map (fn (name, th) =>
      (thy ^ "Theory." ^ name, th)) (DB.thms thy))
      (ancestry current @ [current])) @
      map (fn (name, th) => (mlThmData.namespace_tag ^ "Theory." ^ name, th))
          (mlThmData.unsafe_namespace_thms ())
  fun countGroup ((name, th), groups) = let
    val goal = dest_thm th
    val existing = dfind goal groups handle NotFound => []
  in dadd goal (name :: existing) groups end
  val groups = foldl countGroup (dempty goal_compare) raw
  val repeated = List.filter (fn (_, names) =>
      length (mk_fast_set String.compare names) > 1)
      (Redblackmap.listItems groups)
  fun countDistinct ((name, th), groups) = let
    val goal = dest_thm th
    val names = dfind goal groups handle NotFound => Redblackset.empty String.compare
  in dadd goal (Redblackset.add (names, name)) groups end
  val distinctGroups = foldl countDistinct (dempty goal_compare) raw
  val independentlyRepeated = length (List.filter (fn (_, names) =>
      Redblackset.numItems names > 1) (Redblackmap.listItems distinctGroups))
  val staleNames = map #1 (List.filter (fn (_, th) => not (uptodate_thm th)) raw)
  val stale = length staleNames
  val _ = Reference.emit [("event", Reference.quote "population-counts"),
    ("raw_count", Reference.integer (length raw)),
    ("candidate_count", Reference.integer (length rows)),
    ("same_sequent_binding_groups", Reference.integer (length repeated)),
    ("independent_same_sequent_binding_groups",
       Reference.integer independentlyRepeated),
    ("stale_count", Reference.integer stale),
    ("stale_names", Reference.array Reference.quote staleNames),
    ("ancestry", Reference.array Reference.quote (ancestry current))]
  val _ = if independentlyRepeated = length repeated then ()
          else raise Fail "independent alias count differs"
  val _ = if populationPass (length raw, length rows, length repeated, stale)
          then () else raise Fail "binding, candidate, alias or freshness floor"
in
  {loads = loads, ancestry = ancestry current, data = (weights, rows),
   raw = raw, repeatedGoalGroups = repeated, goalResults = goalResults}
end

fun sourceAllowed (initial, seen, expected) =
  not initial andalso List.exists (fn path => path = expected) seen

fun run (theoryFile, providerFile, pathFile, goalFile, current, matchedFile,
         naturalAudit, matchedAudit, preQualificationLoaded, bootstrapSources) = let
  val theories = Reference.lines theoryFile
  val _ = if length theories = 279 andalso
             length (mk_fast_set String.compare theories) = 279
          then () else raise Fail "expected 279 distinct theories"
  fun provider row = case Reference.fields row of
      [thy, path, source, mode] =>
        if OS.Path.isAbsolute path andalso OS.Path.isAbsolute source andalso
           (mode = "fresh" orelse mode = "verified-heap")
        then (thy, path, source, mode) else raise Fail "invalid provider row"
    | _ => raise Fail "invalid provider row"
  val providers = map provider (Reference.lines providerFile)
  val _ = if map (fn (thy, _, _, _) => thy) providers = theories then ()
          else raise Fail "provider list differs from frozen theories"
  val loadPaths = Reference.lines pathFile
  val _ = if not (null loadPaths) andalso List.all OS.Path.isAbsolute loadPaths
          then () else raise Fail "invalid frozen load paths"
  val _ = Meta.loadPath := loadPaths
  val seenSources = ref (map canonicalLogical bootstrapSources)
  fun available name directory = let
    val path = OS.Path.concat (directory, name ^ ".uo")
  in
    if HOLFileSys.access (path, []) then SOME (canonicalLogical path) else NONE
  end handle OS.SysErr _ => NONE
  fun loadProvider (thy, expected, source, mode) = let
    val name = thy ^ "Theory"
    val already = List.exists (fn entry => entry = name) (Meta.loaded ())
    val initial = List.exists (fn entry => entry = name) preQualificationLoaded
    fun choices () = mk_fast_set String.compare
      (List.mapPartial (available name) ("." :: !(Meta.loadPath)))
    fun matches NONE = false
      | matches (SOME actual) =
          canonicalLogical actual = physical expected
    val _ = if choices () = [physical expected] andalso matches (Meta.findMod name)
            then ()
            else raise Fail ("provider resolution mismatch: " ^ thy)
    val _ = if initial then
              raise Fail ("provider loaded before qualification bootstrap: " ^ thy)
            else ()
    val observed = TrackedLoad.load name
    val _ = if #alreadyLoaded observed = already andalso
               choices () = [physical expected] andalso
               matches (#selectedUo observed) andalso
               matches (#selectedAfter observed) then ()
            else raise Fail ("provider changed during load: " ^ thy)
    val _ = seenSources := !seenSources @ map canonicalLogical (#usedSources observed)
    val _ = if sourceAllowed (initial, !seenSources, physical source)
            then () else raise Fail ("provider source not observed: " ^ thy)
  in observed end
  fun goal row = case Reference.fields row of
      [id, thy, name, n] => (id, dest_thm (DB.fetch thy name), Reference.int n)
    | _ => raise Fail "invalid goal row"
  (* Goal bindings are fetched after their theories are loaded. *)
  val goalRows = Reference.lines goalFile
  val _ = if length goalRows = 8 then () else raise Fail "expected eight goals"
  val loads = map loadProvider providers
  val _ = Reference.emit [("event", Reference.quote "loader-diagnostic"),
    ("pre_qualification_loaded", Reference.array Reference.quote preQualificationLoaded),
    ("bootstrap_sources", Reference.array Reference.quote bootstrapSources),
    ("provider_sources", Reference.array Reference.quote (!seenSources))]
  val goals = map goal goalRows
  val supplied = Option.map Reference.candidates matchedFile
  val result = qualify (theories, goals, current, loads, supplied)
  val (weights, rows) = #data result
  val _ = Reference.dump naturalAudit goals (weights, rows)
  val _ = case supplied of NONE => () | SOME matchedRows =>
    Reference.dump matchedAudit goals (mlFeature.learn_tfidf matchedRows, matchedRows)
  fun option f NONE = "null" | option f (SOME x) = f x
  fun loadRecord {name, alreadyLoaded, selectedUo, selectedAfter, usedSources} =
    Reference.object [("name", Reference.quote name),
      ("already_loaded", Bool.toString alreadyLoaded),
      ("selected_uo", option Reference.quote selectedUo),
      ("selected_after", option Reference.quote selectedAfter),
      ("used_sources", Reference.array Reference.quote usedSources)]
  fun witness (_, _, _, _, NONE) = "null"
    | witness (id, _, _, _, SOME (left, right, score)) =
      Reference.object [("goal", Reference.quote id),
        ("left", Reference.quote left), ("right", Reference.quote right),
        ("score", Reference.realnum score)]
  val _ = Reference.emit [("event", Reference.quote "qualification"),
    ("current", Reference.quote current),
    ("matched_input_used", Bool.toString (isSome supplied)),
    ("load_paths", Reference.array Reference.quote loadPaths),
    ("pre_qualification_loaded", Reference.array Reference.quote preQualificationLoaded),
    ("bootstrap_sources", Reference.array Reference.quote bootstrapSources),
    ("ancestry", Reference.array Reference.quote (#ancestry result)),
    ("loads", Reference.array loadRecord loads),
    ("raw_count", Reference.integer (length (#raw result))),
    ("candidate_count", Reference.integer (length rows)),
    ("same_sequent_binding_groups",
       Reference.integer (length (#repeatedGoalGroups result))),
    ("replayed_heap_comparison_ties", Reference.array witness (#goalResults result))]
in () end
end
