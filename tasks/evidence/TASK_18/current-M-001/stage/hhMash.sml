structure hhMash :> hhMash =
struct
open HolKernel aiLib

type context =
  {data : mlThmData.thmdata, pool : string list, unknown : string list,
   admitted : (string, unit) Redblackmap.dict,
   keys : (string, term) Redblackmap.dict,
   statures : hhStature.statures, dependencies : string -> string list option,
   parallel : bool}

fun make {data, facts, statures, known, dependencies} : context =
  let
    val source_pool = map #1 (#2 data)
    (* Reuse the baseline admission list only when every name and its order
       match. In that case every pool name is known. *)
    val exact_pool = source_pool = known
    val pool = if exact_pool then known else source_pool
    val unknown = if exact_pool then [] else
      let val known_set =
        dnew String.compare (map (fn name => (name, ())) known)
      in List.filter (fn name => not (dmem name known_set)) pool end
  in {data = data, pool = pool,
      admitted = dnew String.compare (map (fn name => (name, ())) pool),
      unknown = unknown,
      keys = dnew String.compare
        (map (fn (name, th) => (name, concl th)) facts),
      statures = statures, dependencies = dependencies,
      parallel = length pool >= 8192} end

fun admitted ({admitted, ...} : context) name = dmem name admitted

type partial = {n : int, nb : string list, knn : string list}

(* Only immutable numeric inputs enter these workers. kNN's elapsed-time
   profiling counters are nontransactional if the enclosing request fails. *)
fun coarse_numeric_with ranker ({data, pool, parallel, ...} : context) model
    {features, n} =
  let
    val depth = 2 * hhMesh.over_request n + 25
    fun naive_bayes () = hhRestoreCoarse.leg "nb" (fn () => ranker model
      {pool = pool, n = depth, goal_features = map (fn f => (f, 1.0)) features})
    fun nearest () = hhRestoreCoarse.leg "knn"
      (fn () => mlNearestNeighbor.thmknn_buffered data depth features)
    val processors = case Thread.numPhysicalProcessors () of
        SOME n => n | NONE => Thread.numProcessors ()
    val (nb, knn) = if parallel andalso processors >= 4 then
        smlParallel.fork_join naive_bayes nearest
      else (naive_bayes (), nearest ())
  in {n = n, nb = nb, knn = knn} end

fun numeric_with ranker context model args =
  hhRestoreCoarse.leg "numeric"
    (fn () => coarse_numeric_with ranker context model args)

fun numeric context model args = numeric_with hhNB.rank context model args
fun numeric_paired context model args =
  numeric_with hhNB.rank_two_shards context model args

(* Conclusion lookups, dependency resolution and the completed MaSh leg
   stay on the caller. *)
fun coarse_finish_with weight
    ({pool, unknown, admitted, keys, statures, dependencies, ...} : context)
    ({n, nb, knn} : partial) =
  let
    val generous = hhMesh.over_request n
    val depth = 2 * generous + 25
    val learner = hhMesh.mesh_facts depth
      [(0.5, (hhMesh.weight_facts weight nb, [])),
       (0.5, (hhMesh.weight_facts weight knn, []))]
    fun key name = case Redblackmap.peek (keys, name) of
        SOME conclusion => hhMesh.Conclusion conclusion
      | NONE => hhMesh.Name name
    val (merged, remaining) =
      hhMesh.merge_mash_channels_keyed_pure_with weight key
      {max_facts = depth, suggestions = learner,
       facts = if null unknown then [] else pool, chained = [],
       unknown = unknown}
    val expanded = hhMesh.add_thmdep_if (fn name => dmem name admitted)
      dependencies generous merged
  in {ranking = hhMesh.finish
       (fn name => #induction (hhStature.stature_of statures name)) n expanded,
      unknown = remaining}
  end

fun finish_with weight context partial = hhRestoreCoarse.leg "finish"
  (fn () => coarse_finish_with weight context partial)

fun finish context partial = finish_with hhMesh.steep_weight context partial

fun details_with weight context model {features, n} =
  if n <= 0 then {ranking = [], unknown = []} else
    finish_with weight context
      (numeric context model {features = features, n = n})
fun details context model args =
  details_with hhMesh.steep_weight context model args

fun rank context model {goal, n} = if n <= 0 then [] else #ranking
  (details context model {features = mlFeature.fea_of_goal true goal, n = n})

fun coarse_mesh_with weight ({keys, ...} : context) {n, mepo, mash, unknown} =
  let
    fun key name = case Redblackmap.peek (keys, name) of
        SOME conclusion => hhMesh.Conclusion conclusion
      | NONE => hhMesh.Name name
  in
    hhMesh.mesh_facts_keyed_pure key n
      [(0.5, (hhMesh.weight_facts weight mepo, [])),
       (0.5, (hhMesh.weight_facts weight mash, unknown))]
  end

fun mesh_with weight context args = hhRestoreCoarse.leg "pure-mesh"
  (fn () => coarse_mesh_with weight context args)

fun mesh context args = mesh_with hhMesh.steep_weight context args
end
