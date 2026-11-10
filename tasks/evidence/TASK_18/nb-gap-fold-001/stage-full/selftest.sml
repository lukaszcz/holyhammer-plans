open HolKernel

fun expect label result =
  if result then print ("OK " ^ label ^ "\n")
  else raise Fail ("FAILED " ^ label)

val context_slot_b = Context.Data.new
  {name = "task12.same-except.b", empty = 0, pp = Int.toString}
val context_before_slots = Context.snapshot ()
val context_slot_a = Context.Data.new
  {name = "task12.same-except.a", empty = 0, pp = Int.toString}
val context_original = Context.snapshot ()
val context_token = Context.Data.put context_slot_a 1 context_original
val _ = expect "each Context value owns its exact snapshot key"
  (not (PolyML.pointerEq (Context.snapshot_key context_original,
                           Context.snapshot_key context_token)))
val context_token_again = Context.Data.put context_slot_a 2 context_token
val context_other = Context.Data.put context_slot_b 0 context_token
val _ = expect "context witness accepts only the selected slot"
  (Context.Data.same_except context_slot_a context_original context_token andalso
   Context.Data.same_except context_slot_a context_original context_token_again
   andalso not (Context.Data.same_except context_slot_a
     context_original context_other))
val _ = Context.restore context_token
val _ = Context.restore context_original
val _ = expect "restoring a Context retains its snapshot key"
  (PolyML.pointerEq (Context.snapshot_key context_original,
                     Context.snapshot_key (Context.snapshot ())))
val _ = expect "context restore preserves exact slot witness"
  (Context.Data.same_except context_slot_a context_original (Context.snapshot ()))
val _ = Context.restore context_before_slots
val context_foreign_a = Context.Data.new
  {name = "task12.same-except.a", empty = 0, pp = Int.toString}
val context_foreign = Context.snapshot ()
val _ = expect "context witness rejects restored foreign slot witnesses"
  (not (Context.Data.same_except context_slot_a context_original context_foreign)
   andalso not (Context.Data.same_except context_foreign_a
     context_foreign context_original))
val _ = Context.restore context_original

val _ = hhMesh.steep_weight 0
val _ = hhNBSelftest.run expect
val _ = hhMeshSelftest.run expect
(* Direct matched-data differential against the legacy scorer, including
   exact ties and queries whose weights magnify rounding differences. *)
(* Differential against the unchanged theorem predictor. The large weights
   distinguish the original right-associated sum from a left fold. *)
val heap_nan = Real.posInf - Real.posInf
val heap_cases = [[], [("one", 1.0)],
  [("a", 1.0), ("b", 1.0), ("a", 2.0), ("c", ~0.0)],
  [("near-a", 1.0E16), ("near-b", 1.0E16 + 2.0), ("zero", 0.0)],
  [("nan", heap_nan), ("normal", 1.0)]]
fun same_heap_result (Exn.Res left, Exn.Res right) = left = right
  | same_heap_result (Exn.Exn left, Exn.Exn right) =
      General.exnName left = General.exnName right
  | same_heap_result _ = false
val _ = List.app (fn rows => List.app (fn n =>
  expect "array heap matches legacy order and exceptions"
    (same_heap_result
      (Exn.capture (fn () => aiLib.best_n_rmaxu String.compare n rows) (),
       Exn.capture (fn () => aiLib.best_n_rmaxu_arrays String.compare n
         (Array.fromList (map #1 rows), RealArray.fromList (map #2 rows))) ()))) [~1, 0, 1, 3, 9]) heap_cases
val _ = expect "array heap rejects mismatched storage lengths"
  (case Exn.capture (fn () => aiLib.best_n_rmaxu_arrays String.compare 1
    (Array.fromList ["a"], RealArray.fromList [])) () of
      Exn.Exn (HOL_ERR _) => true | _ => false)
val knn_weights = aiLib.dnew Int.compare
  [(1, 1.0E16), (2, ~1.0E16), (3, 1.0), (4, 0.5)]
val knn_rows = [("A", [1,2,3]), ("B", []), ("C", [1,2]),
                ("D", [1,2,3]), ("A", [4]), ("E", [2,3,4])]
val knn_queries = [[], [1], [1,2,3], [1,1,2,3], [4,3,2,1],
                   [1,2,3,4], [4,1,4,2,3], [9,1,9,2]]
val _ = List.app (fn query => List.app (fn n =>
  expect "buffered kNN matches legacy order, ties and duplicates"
    (mlNearestNeighbor.thmknn (knn_weights, knn_rows) n query =
     mlNearestNeighbor.thmknn_buffered (knn_weights, knn_rows) n query))
  [0, 1, 3, 9]) knn_queries
val zero_weights = aiLib.dnew Int.compare [(1, ~0.0), (2, 0.0)]
val zero_rows = [("Z", [1]), ("P", [2]), ("empty", [])]
val _ = expect "buffered kNN preserves signed-zero tie order"
  (mlNearestNeighbor.thmknn (zero_weights, zero_rows) 3 [1,2] =
   mlNearestNeighbor.thmknn_buffered (zero_weights, zero_rows) 3 [1,2])
val counters_before = (!mlNearestNeighbor.inter_time,
  !mlNearestNeighbor.dfind_time, !mlNearestNeighbor.sum_time)
val _ = mlNearestNeighbor.thmknn_buffered (knn_weights, knn_rows) 3 [1,2,3]
val counters_after = (!mlNearestNeighbor.inter_time,
  !mlNearestNeighbor.dfind_time, !mlNearestNeighbor.sum_time)
val _ = expect "buffered kNN keeps original phase counters nondecreasing"
  (#1 counters_after >= #1 counters_before andalso
   #2 counters_after >= #2 counters_before andalso
   #3 counters_after >= #3 counters_before)
val missing_weights = aiLib.dnew Int.compare [(1, 1.0)]
val missing_rows = [("missing", [2])]
fun missing_call predictor = Exn.capture
  (fn () => predictor (missing_weights, missing_rows) 1 [2]) ()
val _ = expect "buffered kNN preserves missing-weight errors"
  (case (missing_call mlNearestNeighbor.thmknn,
         missing_call mlNearestNeighbor.thmknn_buffered) of
      (Exn.Exn (left as HOL_ERR _), Exn.Exn (right as HOL_ERR _)) =>
        General.exnMessage left = General.exnMessage right
    | _ => false)
val nonmatching_rows = [("first", [1]), ("second", [])]
val _ = expect "unmatched missing query weight does not fail"
  (mlNearestNeighbor.thmknn (missing_weights, nonmatching_rows) 2 [2] =
   mlNearestNeighbor.thmknn_buffered (missing_weights, nonmatching_rows) 2 [2])
val failed_before = (!mlNearestNeighbor.dfind_time, !mlNearestNeighbor.sum_time)
val failed_first_row = missing_call mlNearestNeighbor.thmknn_buffered
val failed_after = (!mlNearestNeighbor.dfind_time, !mlNearestNeighbor.sum_time)
val _ = expect "missing buffered weight leaves later phase counters unchanged"
  (case failed_first_row of Exn.Exn (HOL_ERR _) =>
     Real.== (#1 failed_before, #1 failed_after) andalso
     Real.== (#2 failed_before, #2 failed_after)
   | _ => false)

val numeric_rows = [("A", [1,2,3]), ("B", [1,2,3]), ("C", [1,4]),
                    ("D", [2,3,4]), ("E", [3]), ("F", [])]
val numeric_legacy = hhLearn.train_nb hhLearn.default_constants
  (hhLearn.create_idf_table numeric_rows) (hhLearn.dep_table_of [])
  (map (fn (name, fs) => {thmid = name, features = fs, def = false,
                           concl = NONE}) numeric_rows)
val numeric_baseline = hhNB.compile
  {documents = map (fn (name, fs) => {identity = name, features = fs})
     numeric_rows,
   candidates = map (fn (name, _) =>
     {name = name, identity = name, document = name, pure = false})
     numeric_rows, observations = []}
val numeric_new = hhNB.empty numeric_baseline

(* The full captured baseline has one exact saved-document key per name,
   including aliases that share theorem features. Its DF is therefore the
   same multiset as the rows used by MaSh's kNN component. *)
fun exact_weight (a,b) = Real.== (a,b) andalso
  (not (Real.== (a,0.0)) orelse Real.signBit a = Real.signBit b)
fun check_baseline_weights label rows = let
  val docs = map (fn (name, fs) => {identity=name,features=fs}) rows
  val candidates = map (fn (name, _) =>
    {name=name,identity=name,document=name,pure=false}) rows
  val baseline = hhNB.compile
    {documents=docs,candidates=candidates,observations=[]}
  val {population,frequencies} = hhNB.baseline_statistics baseline
  val old = mlFeature.learn_tfidf rows
  val reused = mlFeature.learn_tfidf_symfreq_nofilter population frequencies
  val old_rows = aiLib.dlist old and new_rows = aiLib.dlist reused
  fun same ((f,x),(g,y)) = f=g andalso exact_weight (x,y)
  val query = [~7,1,2,3]
  in expect label (population=length rows andalso
       ListPair.allEq same (old_rows,new_rows) andalso
       mlNearestNeighbor.thmknn (old,rows) 10 query =
       mlNearestNeighbor.thmknn (reused,rows) 10 query) end
val _ = check_baseline_weights "baseline DF reuse preserves weights and rank"
  numeric_rows
val _ = check_baseline_weights "empty baseline DF reuse is exact" []
(* Two source features colliding to one hash remain a single feature in each
   canonical row, while distinct aliases contribute separate documents. *)
val _ = check_baseline_weights "baseline DF reuse preserves aliases/collisions"
  [("alias-a",[~7,1]),("alias-b",[~7,1]),("collision",[~7,2])]
(* Exercise the actual full-capture producer with two names for the same
   theorem; the document keys must remain distinct despite identical facts. *)
val full_facts = [("full-a",boolTheory.TRUTH),("full-b",boolTheory.TRUTH),
                  ("full-c",Thm.REFL boolSyntax.T)]
val full_context = hhLearnDelta.context {environment=Context.snapshot (),
  compatibility="full-df-test",schema="mlFeature.sfea_of_goal/true",
  facts=full_facts}
val (full_df_library, full_df_rows) = hhNBData.make_full
  {context=full_context,facts=full_facts,definitions=map #1 full_facts}
val {population=full_population,frequencies=full_frequencies} =
  hhNB.baseline_statistics (hhNBData.baseline full_df_library)
val full_old_weights = mlFeature.learn_tfidf full_df_rows
val full_new_weights =
  mlFeature.learn_tfidf_symfreq_nofilter full_population full_frequencies
val _ = expect "full captured aliases reuse exact baseline DF"
  (full_population=length full_df_rows andalso
   ListPair.allEq (fn ((a,x),(b,y)) => a=b andalso exact_weight (x,y))
     (aiLib.dlist full_old_weights, aiLib.dlist full_new_weights))
(* The captured fast path must agree with explicit rows, in caller order,
   while preserving distinct full fact IDs for aliases. *)
val ordered_full_facts = rev full_facts
val (ordered_full_library, ordered_full_rows) = hhNBData.make_full
  {context=full_context,facts=ordered_full_facts,
   definitions=map #1 ordered_full_facts}
val supplied_full_library = hhNBData.make
  {context=full_context,rows=ordered_full_rows,facts=ordered_full_facts,
   definitions=map #1 ordered_full_facts}
val ordered_full_baseline = hhNBData.baseline ordered_full_library
val supplied_full_baseline = hhNBData.baseline supplied_full_library
val ordered_full_stats = hhNB.baseline_statistics ordered_full_baseline
val supplied_full_stats = hhNB.baseline_statistics supplied_full_baseline
val _ = expect "checked captured bindings preserve order, aliases and DF"
  (map #1 ordered_full_rows = map #1 ordered_full_facts andalso
   hhNB.names ordered_full_baseline = hhNB.names supplied_full_baseline andalso
   #population ordered_full_stats = #population supplied_full_stats andalso
   aiLib.dlist (#frequencies ordered_full_stats) =
     aiLib.dlist (#frequencies supplied_full_stats))
val _ = List.app (fn (_,features) =>
  let val query = {pool=map #1 ordered_full_facts,
        goal_features=map (fn f => (f,1.0)) features,n=3}
  in expect "checked captured bindings preserve supplied ranking"
    (hhNB.rank (hhNBData.empty ordered_full_library) query =
     hhNB.rank (hhNBData.empty supplied_full_library) query) end)
  ordered_full_rows
fun captured_input_error thunk =
  ((thunk (); NONE)
   handle HOL_ERR error => SOME (Feedback.message_of error))
val duplicate_full_facts =
  full_facts @ [("full-a",Thm.REFL boolSyntax.T)]
val _ = expect "duplicate captures validate the first named theorem"
  (captured_input_error (fn () => ignore (hhNBData.make_full
    {context=full_context,facts=duplicate_full_facts,
     definitions=map #1 duplicate_full_facts})) =
   SOME "duplicate candidate name or statement identity")
val _ = expect "first-winning captured mismatch precedes entries"
  (captured_input_error (fn () => ignore (hhNBData.make_full
    {context=full_context,facts=("full-a",Thm.REFL boolSyntax.T)::full_facts,
     definitions=map #1 full_facts})) =
   SOME "captured statement differs: full-a")
val _ = expect "supplied feature mismatch precedes uncaptured candidate"
  (captured_input_error (fn () => ignore (hhNBData.make
    {context=full_context,rows=[("uncaptured",[])],
     facts=[("uncaptured",boolTheory.TRUTH)],definitions=["uncaptured"]})) =
   SOME "feature schema/input mismatch: uncaptured")
val _ = expect "uncaptured full input retains missing binding fallback"
  (captured_input_error (fn () => ignore (hhNBData.make_full
    {context=full_context,facts=[("uncaptured",boolTheory.TRUTH)],
     definitions=["uncaptured"]})) = SOME "uncaptured candidate: uncaptured")
val _ = expect "missing supplied theorem precedes feature validation"
  (captured_input_error (fn () => ignore (hhNBData.make
    {context=full_context,rows=[("missing",[])],facts=[],definitions=[]})) =
   SOME "missing captured theorem: missing")
(* A saved delta context may predate the current mutation serial after an
   exact Context restore. Only mutations during this preparation invalidate
   its checked bindings. Unused uncaptured theorems remain undemanded. *)
val _ = let
  val captured_entry_environment = Context.snapshot ()
  val _ = Theory.new_theory "Task18UnusedCaptured"
  val _ = Theory.new_constant ("task18_unused_captured",Type.bool)
  val unused_captured_theorem = ASSUME
    (Term.prim_mk_const {Thy=current_theory (),Name="task18_unused_captured"})
  val _ = Context.restore captured_entry_environment
  val _ = expect "unused captured fixture is stale"
    (not (uptodate_thm unused_captured_theorem))
  val (restored_full_library,restored_full_rows) = hhNBData.make_full
    {context=full_context,facts=ordered_full_facts,
     definitions=map #1 ordered_full_facts}
  val _ = expect "checked bindings accept a stable restored delta context"
    (restored_full_rows=ordered_full_rows andalso
     hhNB.names (hhNBData.baseline restored_full_library) =
       hhNB.names ordered_full_baseline)
  val unused_full_library = hhNBData.make
    {context=full_context,rows=[],
     facts=[("unused",unused_captured_theorem)],definitions=[]}
  val _ = expect "empty supplied rows do not demand unused stale theorems"
    (null (hhNB.names (hhNBData.baseline unused_full_library)))
  val _ = Context.Data.write context_slot_a 3
  val unused_old_context_library = hhNBData.make
    {context=full_context,rows=[],
     facts=[("unused",unused_captured_theorem)],definitions=[]}
  val _ = Context.restore captured_entry_environment
  val _ = expect
    "empty supplied rows do not demand an unused old delta context"
    (null (hhNB.names (hhNBData.baseline unused_old_context_library)))
  val _ = expect "demanded supplied stale theorem precedes feature mismatch"
    (captured_input_error (fn () => ignore (hhNBData.make
      {context=full_context,rows=[("unused",[])],
       facts=[("unused",unused_captured_theorem)],definitions=[]})) =
     SOME "stale captured theorem: unused")
  val _ = expect "uncaptured full input retains stale theorem fallback"
    (captured_input_error (fn () => ignore (hhNBData.make_full
      {context=full_context,facts=[("unused",unused_captured_theorem)],
       definitions=[]})) = SOME "stale captured theorem: unused")
in () end
(* Full preparation keeps HOL work in this thread. The new acquisition API
   overlaps only indexed numeric compilation and returns no partial library. *)
val full_acquire_args = {context=full_context,facts=ordered_full_facts,
                        definitions=map #1 ordered_full_facts}
val full_acquire_thread = Thread.self ()
val full_acquire_calls = ref 0
val full_acquire_owned = ref true
val ((acquired_full_library,acquired_full_rows),acquired_full_value) =
  hhNBData.make_full_acquiring full_acquire_args (fn ctx =>
    (full_acquire_calls := !full_acquire_calls+1;
     full_acquire_owned := (Thread.equal (Thread.self (),full_acquire_thread)
       andalso PolyML.pointerEq (ctx,full_context));
     "caller result"))
val _ = expect "full numeric acquisition runs once in its calling thread"
  (!full_acquire_calls=1 andalso !full_acquire_owned andalso
   acquired_full_value="caller result" andalso
   acquired_full_rows=ordered_full_rows)
val acquired_full_model = hhNBData.empty acquired_full_library
val original_full_model = hhNBData.empty ordered_full_library
val acquired_full_stats = hhNB.baseline_statistics
  (hhNBData.baseline acquired_full_library)
val _ = expect "full overlapping numeric compilation preserves exact baseline"
  (hhNB.population acquired_full_model=hhNB.population original_full_model
   andalso #population acquired_full_stats= #population ordered_full_stats
   andalso aiLib.dlist (#frequencies acquired_full_stats)=
     aiLib.dlist (#frequencies ordered_full_stats)
   andalso List.all (fn name =>
     hhNB.counts acquired_full_model name=hhNB.counts original_full_model name)
     (map #1 ordered_full_rows) andalso
   List.all (fn (_,features) => let
     val query = {pool=map #1 ordered_full_rows @ ["missing","full-a"],
       goal_features=map (fn f => (f,1.0)) features,n=5}
   in hhNB.rank acquired_full_model query=hhNB.rank original_full_model query
   end) ordered_full_rows)
val full_prepare_called = ref false
val full_prepare_failure = captured_input_error (fn () => ignore
  (hhNBData.make_full_acquiring
    {context=full_context,facts=("full-a",Thm.REFL boolSyntax.T)::full_facts,
     definitions=map #1 full_facts}
    (fn _ => full_prepare_called := true)))
val _ = expect "full preparation failure does not demand acquisition"
  (not (!full_prepare_called) andalso
   full_prepare_failure=SOME "captured statement differs: full-a")
val full_bad_numeric_args = {context=full_context,facts=duplicate_full_facts,
                            definitions=map #1 duplicate_full_facts}
val full_numeric_called = ref false
val full_numeric_failure = captured_input_error (fn () => ignore
  (hhNBData.make_full_acquiring full_bad_numeric_args
    (fn _ => full_numeric_called := true)))
val _ = expect "full numeric failure still finishes caller acquisition"
  (!full_numeric_called andalso full_numeric_failure=
   SOME "duplicate candidate name or statement identity")
val full_both_called = ref false
val full_both_failure = captured_input_error (fn () => ignore
  (hhNBData.make_full_acquiring full_bad_numeric_args
    (fn _ => (full_both_called := true; raise Fail "full caller"))))
val _ = expect "full worker error precedes the completed caller error"
  (!full_both_called andalso full_both_failure=
   SOME "duplicate candidate name or statement identity")
val full_capture_count = hhNBData.capture_count ()
val full_callback_failure =
  ((hhNBData.make_full_acquiring full_acquire_args
      (fn _ => raise Fail "full acquire"); false)
   handle Fail "full acquire" => true)
val full_callback_interrupt =
  ((hhNBData.make_full_acquiring full_acquire_args
      (fn _ => raise Interrupt); false) handle Interrupt => true)
val _ = expect "full acquisition errors return without publishing a capture"
  (full_callback_failure andalso full_callback_interrupt andalso
   hhNBData.capture_count ()=full_capture_count)
fun full_stale_acquire mutation = let
  val snapshot = Context.snapshot ()
  val outcome = captured_input_error (fn () => ignore
    (hhNBData.make_full_acquiring full_acquire_args
      (fn _ => mutation snapshot)))
  val _ = Context.restore snapshot
in outcome=SOME "capture environment changed" end
val _ = expect "full acquisition checks freshness after joining numeric work"
  (full_stale_acquire (fn _ => Context.Data.write context_slot_a 19) andalso
   full_stale_acquire Context.restore andalso
   hhNBData.capture_count ()=full_capture_count)
val empty_full_calls = ref 0
val ((empty_acquired,empty_acquired_rows),empty_acquired_value) =
  hhNBData.make_full_acquiring
    {context=full_context,facts=[],definitions=[]}
    (fn _ => (empty_full_calls := !empty_full_calls+1; 37))
val _ = expect "empty full preparation retains generic caller acquisition"
  (!empty_full_calls=1 andalso empty_acquired_value=37 andalso
   null empty_acquired_rows andalso
   null (hhNB.names (hhNBData.baseline empty_acquired)))
(* General callers may supply repeated document keys. Such data is not the
   one-document-per-name full capture and must use the original row path. *)
val duplicate_docs = [{identity="shared",features=[1]},
  {identity="shared",features=[1]}, {identity="other",features=[2]}]
val duplicate_candidates =
  [{name="a",identity="a",document="shared",pure=false},
   {name="b",identity="b",document="shared",pure=false},
   {name="c",identity="c",document="other",pure=false}]
val duplicate_baseline = hhNB.compile {documents=duplicate_docs,
  candidates=duplicate_candidates,observations=[]}
val duplicate_rows = [("a",[1]),("b",[1]),("c",[2])]
val {population=duplicate_population,frequencies=duplicate_df} =
  hhNB.baseline_statistics duplicate_baseline
val original_duplicate = mlFeature.learn_tfidf duplicate_rows
val shortcut_duplicate =
  mlFeature.learn_tfidf_symfreq_nofilter duplicate_population duplicate_df
val _ = expect "duplicate documents require general TF-IDF path"
  (duplicate_population <> length duplicate_rows andalso
   not (exact_weight (aiLib.dfind 1 original_duplicate,
                      aiLib.dfind 1 shortcut_duplicate)))
val numeric_pool = map #1 numeric_rows
val numeric_queries = [[], [(1,1.0)], [(1,0.0),(2,0.0)],
  [(1,1.0E16),(2,~1.0E16),(3,1.0)],
  [(1,0.1),(2,0.2),(3,0.3),(4,0.4)],
  [(4,1.0E~12),(3,1.0),(2,1.0E12)],
  [(1,~0.0),(2,0.0),(1,~0.0)], [(1,3.0),(1,~3.0)]]
val _ = List.app (fn query =>
  let val old = hhLearn.nb_rank numeric_legacy
        {pool = numeric_pool, goal_features = query, n = 6}
      val fresh = hhNB.rank numeric_new
        {pool = numeric_pool, goal_features = query, n = 6}
      fun same_real (x, y) = Real.== (x, y) andalso
        (not (Real.== (x, 0.0)) orelse Real.signBit x = Real.signBit y)
      fun same_parts name =
        let val a = valOf (hhLearn.nb_score_parts numeric_legacy query name)
            val b = valOf (hhNB.score_parts numeric_new query name)
        in ListPair.allEq same_real
          ([#prior a, #positive a, #absent a, #negative a, #total a],
           [#prior b, #positive b, #absent b, #negative b, #total b]) end
  in expect "matched legacy numeric ranking, components and ties"
       (old = fresh andalso List.all same_parts numeric_pool) end)
  numeric_queries
val numeric_pools = [numeric_pool, rev numeric_pool,
  ["missing", "B", "A", "B", "E"], ["A", "C"]]
val _ = List.app (fn pool => List.app (fn query =>
  expect "matched legacy reordered, duplicate and partial pools"
    (hhLearn.nb_rank numeric_legacy {pool = pool, goal_features = query, n = 6} =
     hhNB.rank numeric_new {pool = pool, goal_features = query, n = 6}))
  numeric_queries) numeric_pools
val concurrent_queries = List.concat (List.tabulate (4, fn _ => numeric_queries))
val concurrent_expected = map (fn query =>
  hhNB.rank numeric_new {pool = numeric_pool, goal_features = query, n = 6})
  concurrent_queries
val concurrent_actual = List.concat (smlParallel.parmap_exact 4
  (fn queries => map (fn query =>
    hhNB.rank numeric_new {pool = numeric_pool, goal_features = query, n = 6})
    queries) (List.tabulate (4, fn _ => numeric_queries)))
val _ = expect "independent concurrent numeric queries do not share scratch"
  (concurrent_actual = concurrent_expected)

(* Large matched rows cross the numeric sharding threshold. Compare each
   parallel total and the final stable order with the scalar component path. *)
val shard_processors = case Thread.numPhysicalProcessors () of
    SOME n => n | NONE => Thread.numProcessors ()
val _ = print ("PARALLEL_FIXTURE_PROCESSORS=" ^
  Int.toString shard_processors ^ "\n")
val shard_documents = [{identity = "d0", features = [1, 2]},
  {identity = "d1", features = [2, 3]},
  {identity = "d2", features = [1, 3]}]
fun shard_document i = "d" ^ Int.toString (i mod 3)
val shard_candidates = List.tabulate (8193, fn i =>
  let val name = "candidate-" ^ Int.toString i in
    {name = name, identity = name, document = shard_document i, pure = false}
  end)
val shard_model = hhNB.empty (hhNB.compile
  {documents = shard_documents, candidates = shard_candidates,
   observations = []})
val shard_pool = map #name shard_candidates
val shard_query = [(1, ~0.0), (2, 1.0E16), (3, ~1.0E16), (2, 0.25)]
val shard_scalar = map (fn name => (name,
  #total (valOf (hhNB.score_parts shard_model shard_query name)))) shard_pool
val shard_parallel = hhNB.scores shard_model
  {pool = shard_pool, goal_features = shard_query}
val _ = expect "parallel numeric totals equal scalar bit-for-bit"
  (ListPair.allEq (fn ((a, x), (b, y)) => a = b andalso Real.== (x, y)
    andalso (not (Real.== (x, 0.0)) orelse Real.signBit x = Real.signBit y))
    (shard_scalar, shard_parallel))
fun shard_compare ((_, left), (_, right)) = Real.compare (right, left)
val shard_order = map #1 (List.take (Listsort.sort shard_compare shard_scalar, 128))
val _ = expect "parallel numeric ranking preserves scalar tie order"
  (hhNB.rank shard_model {pool = shard_pool, goal_features = shard_query,
                         n = 128} = shard_order andalso
   hhNB.rank_two_shards shard_model
     {pool = shard_pool, goal_features = shard_query, n = 128} = shard_order)
val shard_mixed = List.take (rev shard_pool, 120) @
  ["missing", hd shard_pool, hd shard_pool]
val shard_mixed_scalar = List.mapPartial (fn name =>
  Option.map (fn parts => (name, #total parts))
    (hhNB.score_parts shard_model shard_query name)) shard_mixed
val mixed_order = map #1 (Listsort.sort shard_compare shard_mixed_scalar)
val _ = expect "parallel numeric mixed pool preserves duplicates and ties"
  (hhNB.rank shard_model {pool = shard_mixed, goal_features = shard_query,
                         n = length shard_mixed} = mixed_order andalso
   hhNB.rank_two_shards shard_model
     {pool = shard_mixed, goal_features = shard_query,
      n = length shard_mixed} = mixed_order)
val joined_left = ref false
val joined_right = ref false
val nested_failed = ((smlParallel.fork_join
  (fn () => smlParallel.fork_join (fn () => raise Fail "shard")
             (fn () => joined_left := true))
  (fn () => smlParallel.fork_join (fn () => joined_right := true)
             (fn () => ())); false) handle Fail "shard" => true)
val _ = expect "nested shard failure joins every started branch"
  (nested_failed andalso !joined_left andalso !joined_right)

val _ = expect "public NB rejects negative count before capture"
  ((holyHammer.nb ~1 ([], boolSyntax.T); false) handle HOL_ERR _ => true)

(* Exercise the public selection boundary, including induction exclusion. *)
val _ = listTheory.list_INDUCT
val _ = new_theory "Task12PublicNB"
val _ = save_thm ("truth_alias", boolTheory.TRUTH)
(* Exercise actual MaSh overlap on a large synthetic pool and compare it to
   the same two public legs and merge run serially. *)
val shard_rows = ListPair.zip (shard_pool,
  map (fn i => case i mod 3 of 0 => [1, 2] | 1 => [2, 3] | _ => [1, 3])
    (List.tabulate (length shard_pool, fn i => i)))
val shard_data = (mlFeature.learn_tfidf shard_rows, shard_rows)
val shard_statures = hhStature.create_statures ()
val shard_context = hhMash.make
  {data = shard_data, facts = [], known = shard_pool,
   statures = shard_statures, dependencies = fn _ => SOME []}
val overlap_goal = ([], boolSyntax.T)
val before_times = (!mlNearestNeighbor.inter_time, !mlNearestNeighbor.dfind_time,
                    !mlNearestNeighbor.sum_time)
val overlap_result = hhMash.rank shard_context shard_model
  {goal = overlap_goal, n = 32}
val after_times = (!mlNearestNeighbor.inter_time, !mlNearestNeighbor.dfind_time,
                   !mlNearestNeighbor.sum_time)
val _ = expect "overlapped kNN keeps profiler counters nondecreasing"
  (#1 after_times >= #1 before_times andalso #2 after_times >= #2 before_times
   andalso #3 after_times >= #3 before_times)
val overlap_features = mlFeature.fea_of_goal true overlap_goal
val overlap_generous = hhMesh.over_request 32
val overlap_depth = 2 * overlap_generous + 25
val shard_queries = [[], [(1, ~0.0), (2, 0.0)],
  [(1, 1.0E16), (2, ~1.0E16), (3, 1.0)],
  [(1, 0.1), (2, 0.2), (3, 0.3)]]
val shard_test_pool = List.take (shard_pool, 32) @
  [hd shard_pool, "missing", hd shard_pool]
val _ = List.app (fn query =>
  let val args = {pool = shard_test_pool, goal_features = query, n = 32}
  in expect "two and four shard rankings preserve ties and duplicates"
    (hhNB.rank_two_shards shard_model args = hhNB.rank shard_model args) end)
  shard_queries
val serial_nb = hhNB.rank shard_model
  {pool = shard_pool, n = overlap_depth,
   goal_features = map (fn f => (f, 1.0)) overlap_features}
val serial_knn = mlNearestNeighbor.thmknn shard_data overlap_depth overlap_features
val serial_learner = hhMesh.mesh_facts_by (op =) overlap_depth
  [(0.5, (hhMesh.weight_facts_steeply serial_nb, [])),
   (0.5, (hhMesh.weight_facts_steeply serial_knn, []))]
val (serial_merged, _) = hhMesh.merge_mash_channels_by (op =)
  {max_facts = overlap_depth, suggestions = serial_learner,
   facts = [], chained = [], unknown = []}
val serial_overlap = hhMesh.finish
  (fn name => #induction (hhStature.stature_of shard_statures name)) 32
  (hhMesh.add_thmdep (fn _ => SOME []) shard_pool overlap_generous serial_merged)
val _ = expect "overlapped MaSh equals serial legs and merge"
  (overlap_result = serial_overlap)
val nb_leg_joined = ref false
val knn_leg_joined = ref false
val nb_leg_failed = ((smlParallel.fork_join
  (fn () => raise Fail "nb-leg") (fn () => knn_leg_joined := true); false)
  handle Fail "nb-leg" => true)
val knn_leg_failed = ((smlParallel.fork_join
  (fn () => nb_leg_joined := true) (fn () => raise Fail "knn-leg"); false)
  handle Fail "knn-leg" => true)
val _ = expect "both overlapped leg failures join the other leg"
  (nb_leg_failed andalso knn_leg_failed andalso !nb_leg_joined andalso
   !knn_leg_joined)

val captures_before_knn = hhNBData.capture_count ()
val knn = holyHammer.select_knn ([], boolSyntax.T) [("knn", 1)]
val _ = holyHammer.selection_rankings knn
val _ = expect "kNN does not initialize NB"
  (hhNBData.capture_count () = captures_before_knn)
val mepo = holyHammer.select_mepo ([], boolSyntax.T) [("mepo", 4), ("none", 0)]
val mepo_rows = holyHammer.selection_rankings mepo
val _ = expect "MePo does not initialize NB"
  (hhNBData.capture_count () = captures_before_knn)
val slot = Context.Data.new {name = "task12-init-stale", empty = 0,
                             pp = Int.toString}

(* A failed MaSh acquisition must not publish a descriptor or state. *)
val mash_before = hhNBData.capture_count ()
val mash_failure = ((holyHammer.mash_initialize (fn _ => raise Fail "mash");
                     false) handle Fail "mash" => true)
val _ = expect "failed MaSh acquisition publishes no context"
  (mash_failure andalso hhNBData.capture_count () = mash_before)
val mash_interrupted = ((holyHammer.mash_initialize (fn _ => raise Interrupt);
                         false) handle Interrupt => true)
val _ = expect "interrupted MaSh acquisition publishes no context"
  (mash_interrupted andalso hhNBData.capture_count () = mash_before)
val initial_mash_state = ref (NONE : hhLearnDelta.state option)
val _ = holyHammer.mash_initialize (fn ctx =>
  let val obs = case hhLearnDelta.human ctx
        {subject = hhLearnDelta.Anonymous, theorem = boolTheory.TRUTH,
         features = mlFeature.sfea_of_goal true (dest_thm boolTheory.TRUTH),
         dependencies = SOME ["boolTheory.TRUTH"], original_count = 1,
         definition = false, provenance = "method switch"} of
           hhLearnDelta.Verified value => value
         | hhLearnDelta.Unverified _ => raise Fail "method proof rejected"
      val empty = hhLearnDelta.empty ctx
      val state = #state (hhLearnDelta.add
        {epoch = hhLearnDelta.epoch empty, observation = obs} empty)
      val _ = initial_mash_state := SOME state
  in state end)
val _ = expect "MaSh-only initialization publishes one descriptor"
  (hhNBData.capture_count () = mash_before + 1)
val mash_first = holyHammer.mash 8 ([], boolSyntax.T)
val mash_failed_reuse = ((holyHammer.mash_initialize
  (fn _ => raise Fail "mash-reuse"); false)
  handle Fail "mash-reuse" => true)
val _ = expect "failed MaSh reuse preserves published model"
  (mash_failed_reuse andalso holyHammer.mash 8 ([], boolSyntax.T) = mash_first)

val fail_count = hhNBData.capture_count ()
val failed = ((holyHammer.nb_initialize (fn _ => raise Fail "acquire"); false)
  handle Fail "acquire" => true)
val _ = expect "failed acquisition publishes no library"
  (failed andalso hhNBData.capture_count () = fail_count)
val saved_context = Context.snapshot ()
val stale = ((holyHammer.nb_initialize (fn ctx =>
  (Context.Data.write slot 1; hhLearnDelta.empty ctx)); false)
  handle HOL_ERR _ => true)
val _ = Context.restore saved_context
val _ = expect "stale context publishes no library"
  (stale andalso hhNBData.capture_count () = fail_count)
val caller_finished = ref false
val duplicate_candidate : hhNB.candidate =
  {name = "duplicate", identity = "duplicate", document = "missing",
   pure = false}
val numeric_failed = ((smlParallel.fork_join
  (fn () => hhNB.compile_with_aliases_bounded 6
    {documents = [], candidates = [duplicate_candidate, duplicate_candidate],
     observations = [], aliases = []})
  (fn () => (caller_finished := true)); false) handle HOL_ERR _ => true)
val _ = expect "numeric worker failure joins the caller branch"
  (numeric_failed andalso !caller_finished)
val worker_finished = ref false
val callback_failed = ((smlParallel.fork_join
  (fn () => (OS.Process.sleep (Time.fromMilliseconds 20);
             worker_finished := true))
  (fn () => raise Fail "callback"); false) handle Fail "callback" => true)
val _ = expect "callback failure joins the numeric worker"
  (callback_failed andalso !worker_finished)
val interrupt_finished = ref false
val interrupted = ((smlParallel.fork_join
  (fn () => (OS.Process.sleep (Time.fromMilliseconds 20);
             interrupt_finished := true))
  (fn () => raise Interrupt); false) handle Interrupt => true)
val _ = expect "interrupted callback joins the numeric worker"
  (interrupted andalso !interrupt_finished)
val (masked_worker, _) = smlParallel.fork_join
  (fn () => (Thread.interrupt (Thread.self ()); true)) (fn () => ())
val _ = expect "numeric worker completes with a deferred interrupt"
  masked_worker
val acquired = ref (NONE : hhLearnDelta.state option)
val _ = holyHammer.nb_initialize (fn ctx =>
  let
    val proof = CONJ boolTheory.TRUTH listTheory.list_INDUCT
    val observation = case hhLearnDelta.human ctx
      {subject = hhLearnDelta.Anonymous, theorem = proof,
       features = mlFeature.sfea_of_goal true (dest_thm proof),
       dependencies = SOME ["boolTheory.TRUTH", "listTheory.list_INDUCT"],
       original_count = 2, definition = false, provenance = "init fixture"} of
        hhLearnDelta.Verified observation => observation
      | hhLearnDelta.Unverified _ => raise Fail "init observation rejected"
    val empty = hhLearnDelta.empty ctx
    val transition = hhLearnDelta.add
      {epoch = hhLearnDelta.epoch empty, observation = observation} empty
    val _ = if #outcome transition = hhLearnDelta.Accepted then ()
      else raise Fail "init observation not accepted"
    val state = #state transition
    val _ = acquired := SOME state
  in state end)
val library = holyHammer.nb_library ()
val model = holyHammer.nb_model ()
val switched = hhLearnDelta.recontext (hhNBData.context library)
  (valOf (!initial_mash_state))
val _ = expect "MaSh to NB switch preserves compatible learned evidence"
  (#active (hhLearnDelta.usage (#state switched)) = 1)

val pool = hhNB.names (hhNBData.baseline library)
val sequential = hhNBData.attach library (valOf (!acquired))
val _ = expect "overlapped initialization equals sequential attachment"
  (hhNB.population model = hhNB.population sequential andalso
   List.all (fn name => hhNB.counts model name = hhNB.counts sequential name)
     pool)
val inverse_active = ref 0
val _ = holyHammer.mash_initialize (fn ctx =>
  let val state = valOf (!acquired)
      val switched = hhLearnDelta.recontext ctx state
      val _ = inverse_active := #active (hhLearnDelta.usage (#state switched))
  in state end)
val _ = expect "NB to MaSh switch preserves compatible learned evidence"
  (!inverse_active = 1)
val failed_reuse = ((holyHammer.nb_initialize (fn _ => raise Fail "reuse");
                     false) handle Fail "reuse" => true)
val _ = expect "failed cached acquisition retains published model"
  (failed_reuse andalso hhNB.same_baseline (model, holyHammer.nb_model ()))
val completion_count = hhNBData.capture_count ()
val failed_completion = ((hhNBData.initialize
  {compatibility = "task12-failed-completion", schema = "test"}
  hhLearnDelta.empty (fn _ => fn _ => raise Fail "complete"); false)
  handle Fail "complete" => true)
val _ = expect "failed completion publishes no replacement library"
  (failed_completion andalso hhNBData.capture_count () = completion_count andalso
   hhNB.same_baseline (model, holyHammer.nb_model ()))
val statures = hhStature.create_statures ()
fun induction name = #induction (hhStature.stature_of statures name)
val induction_name = valOf (List.find induction pool)
val induction_goal = dest_thm (#2 (hd (mlThmData.thml_of_namel [induction_name])))
val raw = hhNB.rank model
  {pool = pool, n = hhLearn.over_request (length pool),
   goal_features = map (fn f => (f, 1.0))
     (mlFeature.fea_of_goal true induction_goal)}
val public = holyHammer.nb (length pool) induction_goal
val _ = expect "public NB over-requests and excludes induction facts"
  (List.exists induction raw andalso not (List.exists induction public) andalso
   public = hhLearn.exclude_and_take induction (length pool) raw)

val _ = expect "public MaSh handles empty and negative limits"
  (null (holyHammer.mash 0 induction_goal) andalso
   ((holyHammer.mash ~1 induction_goal; false) handle HOL_ERR _ => true))

val direct_none = #3 (hd (holyHammer.selection_rankings
  (holyHammer.select_knn ([], boolSyntax.T) [("none", 0)])))
val fresh_mepo_rows = holyHammer.selection_rankings
  (holyHammer.select_mepo ([], boolSyntax.T) [("mepo", 4), ("none", 0)])
val fresh_knn_rows = holyHammer.selection_rankings
  (holyHammer.select_knn ([], boolSyntax.T) [("knn", 1)])
val full_none = #3 (List.nth (fresh_mepo_rows, 1))
val aliases = ["boolTheory.TRUTH", "Task12PublicNBTheory.truth_alias"]
val _ = expect "full mixed pool retains aliases omitted by kNN admission"
  (List.all (fn name => List.exists (fn item => item = name) full_none) aliases
   andalso not (List.all (fn name => List.exists (fn item => item = name)
     direct_none) aliases))
val mixed = holyHammer.select_mash ([], boolSyntax.T)
  [("mash", 16), ("mepo", 4), ("knn", 1), ("none", 0)]
val mixed_rows = holyHammer.selection_rankings mixed
val _ = expect "mixed direct filters preserve standalone rankings and pool"
  (#3 (List.nth (mixed_rows, 0)) = holyHammer.mash 16 ([], boolSyntax.T) andalso
   #3 (List.nth (mixed_rows, 1)) = #3 (hd fresh_mepo_rows) andalso
   #3 (List.nth (mixed_rows, 2)) = #3 (hd fresh_knn_rows)
   andalso #3 (List.nth (mixed_rows, 3)) = full_none)
val mash_none = holyHammer.selection_rankings
  (holyHammer.select_mash ([], boolSyntax.T) [("mash", 1), ("none", 0)])
val _ = expect "MaSh/none retains full binding pool without MePo"
  (#3 (List.nth (mash_none, 1)) = full_none)
val _ = expect "mixed resolver handles both aliases"
  (map #1 (holyHammer.selection_resolve mixed aliases) = aliases)

(* A baseline source proof cannot rewrite a distinct saved premise merely
   because its sequent equals an admitted fact. Learning-only evidence can
   use the contract's separate structural alias projection. *)
val _ = new_theory "Task12AliasProjection"
val saved_a = save_thm ("candidate_a", listTheory.APPEND_NIL)
val saved_b = save_thm ("candidate_b", listTheory.APPEND_NIL)
val used_b = DB.fetch "Task12AliasProjection" "candidate_b"
val learned_proof = CONJ used_b used_b
val source = save_thm ("source", learned_proof)
val name_a = "Task12AliasProjectionTheory.candidate_a"
val name_b = "Task12AliasProjectionTheory.candidate_b"
val name_source = "Task12AliasProjectionTheory.source"
val _ = expect "fixture actually depends on distinct saved alias"
  (List.exists (fn (thy, number) => thy = "Task12AliasProjection" andalso
    number = mlThmData.depnumber_of_thm used_b)
    (Dep.depidl_of (Tag.dep_of (tag source))))
fun row name theorem = (name, mlFeature.fea_of_goal true (dest_thm theorem))
val alias_library = hhNBData.make_current
  [row name_a saved_a, row name_source source]
val alias_context = hhNBData.context alias_library
val alias_features = mlFeature.sfea_of_goal true (dest_thm saved_a)
val fast_document = hhLearnDelta.captured_saved_document alias_context
  {name = name_a, theorem = saved_a, features = alias_features}
val slow_document = hhLearnDelta.document_identity alias_context
  {subject = hhLearnDelta.Saved name_a, goal = dest_thm saved_a,
   features = alias_features}
val _ = expect "captured document shortcut preserves exact identity"
  (fast_document = SOME slow_document andalso
   hhLearnDelta.captured_saved_document alias_context
     {name = name_a, theorem = listTheory.list_INDUCT,
      features = alias_features} = NONE)
val feature_orders = [[], ["a", "b", "c"], ["c", "b", "a"],
                      ["b", "a", "a", "c", "b"]]
val canonical_document = fn fs => hhLearnDelta.document_identity alias_context
  {subject = hhLearnDelta.Saved name_a, goal = dest_thm saved_a, features = fs}
val _ = expect "captured documents canonicalize all feature orders"
  (List.all (fn fs => hhLearnDelta.captured_saved_document alias_context
      {name = name_a, theorem = saved_a, features = fs} =
      SOME (canonical_document fs)) feature_orders andalso
   canonical_document ["a", "b", "c"] =
     canonical_document ["c", "b", "a", "a"])
val _ = expect "supplied feature rows remain validated"
  ((hhNBData.make_current [(name_a, [~987654321])]; false)
   handle HOL_ERR _ => true)
val _ = expect "ineligible baseline proof keeps full public dependencies"
  (hhNBData.dependencies alias_library name_source =
     SOME (mlThmData.validdep_of_thmid name_source))
val before_alias = valOf (hhNB.counts (hhNBData.empty alias_library) name_a)
val _ = expect "distinct saved baseline premise remains ineligible"
  (#total before_alias = 1000)
val alias_observation = case hhLearnDelta.human alias_context
  {subject = hhLearnDelta.Anonymous, theorem = learned_proof,
   features = mlFeature.sfea_of_goal true (dest_thm learned_proof),
   dependencies = SOME [name_b], original_count = 1,
   definition = false, provenance = "learning-only structural alias"} of
     hhLearnDelta.Verified obs => obs
   | hhLearnDelta.Unverified _ => raise Fail "learned alias not verified"
val alias_empty = hhLearnDelta.empty alias_context
val alias_added = hhLearnDelta.add
  {epoch = hhLearnDelta.epoch alias_empty, observation = alias_observation}
  alias_empty
val after_alias = valOf (hhNB.counts
  (hhNBData.attach alias_library (#state alias_added)) name_a)
val _ = expect "learning-only structural alias contributes once"
  (#outcome alias_added = hhLearnDelta.Accepted andalso #total after_alias = 1001)

(* Extending a captured context retains compatible evidence and refuses a
   changed previously captured name. *)
val narrow_context = hhLearnDelta.context
  {environment = Context.snapshot (), compatibility = "extend-test",
   schema = "test", facts = [(name_a, saved_a)]}
val narrow_observation = case hhLearnDelta.human narrow_context
  {subject = hhLearnDelta.Anonymous, theorem = saved_a,
   features = mlFeature.sfea_of_goal true (dest_thm saved_a),
   dependencies = SOME [name_a], original_count = 1,
   definition = false, provenance = "extension test"} of
     hhLearnDelta.Verified obs => obs
   | hhLearnDelta.Unverified _ => raise Fail "extension proof rejected"
val narrow_empty = hhLearnDelta.empty narrow_context
val narrow_state = #state (hhLearnDelta.add
  {epoch = hhLearnDelta.epoch narrow_empty, observation = narrow_observation}
  narrow_empty)
val extended_context = hhLearnDelta.extend_context narrow_context [(name_b, saved_b)]
val extended_state = #state (hhLearnDelta.recontext extended_context narrow_state)
val _ = expect "context extension preserves compatible evidence"
  (#active (hhLearnDelta.usage extended_state) = 1)
val _ = expect "context extension rejects changed binding"
  ((hhLearnDelta.extend_context narrow_context [(name_a, listTheory.list_INDUCT)];
    false) handle HOL_ERR _ => true)

(* Same alpha-equivalence class, different feature inputs: both namespace
   bindings must be captured as separate public rows with their own features. *)
val alpha_x = Term.mk_var ("capture_x", Type.alpha)
val alpha_y = Term.mk_var ("capture_y", Type.alpha)
val alpha_free = Term.mk_var ("capture_x", Type.bool)
val alpha_pred = Term.mk_var ("capture_predicate",
  Type.mk_type ("fun", [Type.alpha, Type.bool]))
fun alpha_abstraction v = Term.mk_abs (v,
  boolSyntax.mk_conj (Term.mk_comb (alpha_pred, v), alpha_free))
val alpha_goal_x = dest_thm (REFL (alpha_abstraction alpha_x))
val alpha_goal_y = dest_thm (REFL (alpha_abstraction alpha_y))
fun direct_features goal = aiLib.mk_fast_set Int.compare
  (map aiLib.hash_string (mlFeature.sfea_of_goal true goal))
fun same_context_features goal =
  direct_features goal = #1 (mlFeature.fea_of_goal_cached_in
    (Context.snapshot ()) true goal)
val alpha_before = Context.snapshot ()
val _ = expect "one-shot and captured feature extraction agree"
  (same_context_features alpha_goal_x andalso same_context_features alpha_goal_y)
val _ = Context.Data.write slot 7
val _ = expect "feature extraction agrees after context change"
  (same_context_features alpha_goal_x andalso same_context_features alpha_goal_y)
val _ = Context.restore alpha_before
val _ = expect "feature extraction agrees after context restore"
  (same_context_features alpha_goal_x andalso same_context_features alpha_goal_y)
val _ = expect "alpha public fixture has distinct feature inputs"
  (aiLib.goal_compare (alpha_goal_x, alpha_goal_y) = EQUAL andalso
   mlFeature.fea_of_goal true alpha_goal_x <>
     mlFeature.fea_of_goal true alpha_goal_y)
fun install_alpha v name = smlExecute.quse_string
  ("val " ^ name ^ " = Thm.REFL (Term.mk_abs (Term.mk_var (\"" ^ v ^
   "\", Type.alpha), boolSyntax.mk_conj (Term.mk_comb (Term.mk_var (" ^
   "\"capture_predicate\", Type.mk_type (\"fun\", [Type.alpha, " ^
   "Type.bool])), Term.mk_var (\"" ^ v ^ "\", Type.alpha)), " ^
   "Term.mk_var (\"capture_x\", Type.bool))));")
val _ = expect "install alpha public namespace bindings"
  (install_alpha "capture_x" "task12_alpha_x" andalso
   install_alpha "capture_y" "task12_alpha_y")

val service = hhLearnSession.public_service ()
val legacy = hhLearnSession.capture_hammer_context service
val mesh_expected = #3 (hd (holyHammer.selection_rankings
  (holyHammer.select_current ([], boolSyntax.T) [("mesh", 8)])))
val mash_expected_mixed = holyHammer.mash 8 ([], boolSyntax.T)
val mesh_mash = holyHammer.select_mash ([], boolSyntax.T)
  [("mesh", 8), ("mash", 8)]
val mesh_mash_rows = holyHammer.selection_rankings mesh_mash
val _ = expect "MeSh mix keeps direct MeSh and the direct MaSh leg"
  (#3 (hd mesh_mash_rows) = mesh_expected andalso
   #3 (List.nth (mesh_mash_rows, 1)) = mash_expected_mixed)

(* Compare the real public service after clearing learned-only evidence. *)
val _ = holyHammer.nb_set_delta (hhLearnDelta.empty (hhNBData.context (holyHammer.nb_library ())))
val legacy_mash = hhLearnSession.hammer_context_rank legacy
  {filter = "mash", goal = ([], boolSyntax.T), n = 128}
val current_mash = holyHammer.mash 128 ([], boolSyntax.T)
val _ = if legacy_mash = current_mash then () else
  print ("LEGACY_MASH=" ^ String.concatWith "," legacy_mash ^ "\n" ^
         "CURRENT_MASH=" ^ String.concatWith "," current_mash ^ "\n")
val public_names = hhLearnSession.hammer_context_pool legacy
val public_rows = map (fn name =>
  let val (_, theorem) = valOf (mlThmData.thm_of_name name)
  in (name, mlFeature.fea_of_goal true (dest_thm theorem)) end) public_names
val public_data = (mlFeature.learn_tfidf public_rows, public_rows)
val legacy_context = hhLearn.create_context public_data
val legacy_detail = hhLearn.mash_details legacy_context
  {pool = SOME public_names, goal = ([], boolSyntax.T),
   max_facts = hhMesh.over_request 128}
val raw_knn = mlNearestNeighbor.thmknn public_data
  (#max_suggestions legacy_detail) (mlFeature.fea_of_goal true ([], boolSyntax.T))
val compact_nb = hhNB.rank (holyHammer.nb_model ())
  {pool = public_names, n = #max_suggestions legacy_detail,
   goal_features = map (fn f => (f, 1.0))
     (mlFeature.fea_of_goal true ([], boolSyntax.T))}
val _ = print ("TRACE rows=" ^ Int.toString (length public_rows) ^
  " compact=" ^ Int.toString (length pool) ^
  " legacy_unknown=" ^ Int.toString (length (#unknown legacy_detail)) ^
  " learner=" ^ String.concatWith "," (List.take (#learner legacy_detail, 8)) ^
  "\nTRACE compact_nb=" ^ String.concatWith "," (List.take (compact_nb, 8)) ^
  "\nTRACE knn=" ^ String.concatWith "," (List.take (raw_knn, 8)) ^ "\n")
val strict_context = hhLearn.make_context
  {thmdata = public_data, model_thmdata = public_data,
   dependencies = hhLearn.create_dep_table public_data}
val strict_mash = hhLearn.rank strict_context
  {filter = "mash", pool = SOME public_names,
   goal = ([], boolSyntax.T), n = 128}
val _ = if strict_mash = current_mash then () else
  print ("STRICT_MASH=" ^ String.concatWith "," strict_mash ^ "\n")
val _ = expect "public MaSh matches legacy with strict proof metadata"
  (strict_mash = current_mash)
(* In the full live pool, conclusion deduplication may legitimately choose
   another truth binding first. Restrict a separate comparison to a fixed
   pair so the saved alias is the only candidate with its conclusion. *)
val alias_name = "Task12PublicNBTheory.truth_alias"
val other_name = "boolTheory.EXCLUDED_MIDDLE"
val alias_rows = List.filter (fn (name,_) =>
  name = alias_name orelse name = other_name) public_rows
val _ = expect "deterministic alias pool has both exact bindings"
  (length alias_rows = 2 andalso
   List.exists (fn (name,_) => name = alias_name) alias_rows andalso
   List.exists (fn (name,_) => name = other_name) alias_rows)
val alias_data = (mlFeature.learn_tfidf alias_rows, alias_rows)
val alias_legacy_context = hhLearn.make_context
  {thmdata=alias_data, model_thmdata=alias_data,
   dependencies=hhLearn.create_dep_table alias_data}
val alias_legacy = hhLearn.rank alias_legacy_context
  {filter="mash",pool=NONE,goal=([],boolSyntax.T),n=2}
val alias_current = #3 (hd (holyHammer.select alias_data [("mash",2)]
  ([],boolSyntax.T)))
val _ = expect "restricted MaSh selects the exact saved alias"
  (alias_legacy = alias_current andalso
   List.exists (fn name => name = alias_name) alias_legacy)


val strict_alpha = hhLearn.rank strict_context
  {filter = "mash", pool = SOME public_names, goal = alpha_goal_y, n = 128}
val current_alpha = holyHammer.mash 128 alpha_goal_y
val _ = expect "public alpha-equivalent rows keep distinct features"
  (List.exists (fn (name, fs) =>
    name = "namespace_tagTheory.task12_alpha_x" andalso
    fs = mlFeature.fea_of_goal true alpha_goal_x) public_rows andalso
   List.exists (fn (name, fs) =>
    name = "namespace_tagTheory.task12_alpha_y" andalso
    fs = mlFeature.fea_of_goal true alpha_goal_y) public_rows andalso
   strict_alpha = current_alpha)

val learned_context = hhNBData.context (holyHammer.nb_library ())
val learned_empty = hhLearnDelta.empty learned_context
fun add_learning 0 _ state = state
  | add_learning n proof state =
      let
        val next_proof = CONJ boolTheory.TRUTH proof
        val observation = case hhLearnDelta.human learned_context
          {subject = hhLearnDelta.Anonymous, theorem = next_proof,
           features = mlFeature.sfea_of_goal true (dest_thm next_proof),
           dependencies = SOME [name_b, "boolTheory.TRUTH"],
           original_count = 2, definition = false,
           provenance = "public learned ranking"} of
             hhLearnDelta.Verified obs => obs
           | hhLearnDelta.Unverified _ => raise Fail "public proof rejected"
        val added = hhLearnDelta.add
          {epoch = hhLearnDelta.epoch state, observation = observation} state
        val _ = if #outcome added = hhLearnDelta.Accepted then ()
          else raise Fail "public proof not accepted"
      in add_learning (n - 1) next_proof (#state added) end
val learned_state = add_learning 32 learned_proof learned_empty
val public_facts = map (fn name =>
  (name, #2 (valOf (mlThmData.thm_of_name name)))) public_names
val full_context = hhLearnDelta.extend_context learned_context public_facts
val full_statures = hhStature.create_statures ()
val full_definitions = List.filter (fn name =>
  #def (hhStature.stature_of full_statures name)) public_names
val full_library = hhNBData.make
  {context = full_context, rows = public_rows, facts = public_facts,
   definitions = full_definitions}
val dependency_names = ["boolTheory.TRUTH", "listTheory.APPEND",
  "listTheory.APPEND_NIL",
  "Task12PublicNBTheory.truth_alias", name_a, name_b, name_source,
  "namespace_tagTheory.task12_alpha_x"]
val _ = expect "captured dependency index matches public first-binding resolver"
  (List.all (fn name => hhNBData.dependencies full_library name =
    Option.map (fn _ => mlThmData.validdep_of_thmid name)
      (mlThmData.thm_of_name name)) dependency_names andalso
   hhNBData.dependencies full_library "MissingTheory.missing" = NONE)
val stale_selection = holyHammer.select_mash ([], boolSyntax.T) [("mash", 4)]
val before_stale = Context.snapshot ()
val _ = Context.Data.write slot 8
val stale_rejected = ((holyHammer.selection_check stale_selection; false)
  handle HOL_ERR _ => true | Fail _ => true)
val _ = Context.restore before_stale
val _ = expect "captured dependency view rejects stale context" stale_rejected
val full_empty = hhNBData.empty full_library
val full_learned = hhNBData.attach full_library learned_state
val truth_name = "Task12PublicNBTheory.truth_alias"
val _ = expect "learned state retains full baseline and unrelated alias prior"
  (hhNB.same_baseline (full_empty, full_learned) andalso
   hhNB.counts full_empty truth_name = hhNB.counts full_learned truth_name)
val learned_goal = dest_thm learned_proof
val before_learning = holyHammer.mash 128 learned_goal
val before_score = hhNB.score_parts full_empty
  (map (fn f => (f, 1.0)) (mlFeature.fea_of_goal true learned_goal)) name_b
val after_score = hhNB.score_parts full_learned
  (map (fn f => (f, 1.0)) (mlFeature.fea_of_goal true learned_goal)) name_b
val _ = expect "verified learning changes the target score"
  (case (before_score, after_score) of
      (SOME a, SOME b) => not (Real.== (#total a, #total b)) | _ => false)
val _ = holyHammer.nb_set_delta learned_state
val after_learning = holyHammer.mash 128 learned_goal
val _ = expect "verified learning changes the public MaSh ranking"
  (before_learning <> after_learning)
val learned_alias_context = hhMash.make
  {data=alias_data,facts=public_facts,
   known=hhNB.names (hhNBData.baseline full_library),
   statures=full_statures,dependencies=hhNBData.dependencies full_library}
val learned_alias = hhMash.rank learned_alias_context full_learned
  {goal=([],boolSyntax.T),n=2}
val learned_public_rows = holyHammer.selection_rankings
  (holyHammer.select_mash ([],boolSyntax.T) [("mash",2),("none",0)])
val _ = expect "learned MaSh retains exact alias in pool and restricted rank"
  (List.exists (fn name => name = truth_name) learned_alias andalso
   List.exists (fn name => name = truth_name)
     (#3 (List.nth (learned_public_rows,1))))

(* Exact Context restoration recovers the original descriptor. The caller
   retains both the snapshot and any independently restored namespace facts. *)
val restore_context = Context.snapshot ()
val outstanding_capture = hhNBData.context (holyHammer.nb_library ())
val _ = Context.Data.write slot 41
val changed_library = holyHammer.nb_library ()
val changed_state = #state (hhLearnDelta.recontext
  (hhNBData.context changed_library) learned_state)
val _ = expect "unrelated context change makes old evidence inactive"
  (#active (hhLearnDelta.usage changed_state) = 0)
val _ = holyHammer.nb_set_delta changed_state
val _ = PolyML.fullGC ()
val _ = Context.restore restore_context
val restored_library = holyHammer.nb_library ()
val restored_state = #state (hhLearnDelta.recontext
  (hhNBData.context restored_library) changed_state)
val _ = expect "exact context restore reactivates published evidence"
  (#active (hhLearnDelta.usage restored_state) = 32)
val _ = expect "outstanding capture survives exact restore"
  (#active (hhLearnDelta.usage (#state
    (hhLearnDelta.recontext outstanding_capture changed_state))) = 32)
val _ = holyHammer.nb_set_delta restored_state

(* Reset fences stale branches of this lineage without comparing unrelated
   state epochs. All public publication routes share the same fence. *)
val reset_state = #state (hhLearnDelta.reset restored_state)
val _ = holyHammer.nb_set_delta reset_state
val reset_counts = hhNB.counts (holyHammer.nb_model ()) name_b
fun rejected thunk = (thunk (); false) handle HOL_ERR _ => true | Fail _ => true
val stale_set = rejected (fn () => holyHammer.nb_set_delta restored_state)
val stale_nb = rejected (fn () =>
  holyHammer.nb_initialize (fn _ => restored_state))
val stale_mash = rejected (fn () =>
  holyHammer.mash_initialize (fn _ => restored_state))
val _ = expect "reset fences each stale public publication route"
  (stale_set andalso stale_nb andalso stale_mash andalso
   hhNB.counts (holyHammer.nb_model ()) name_b = reset_counts)
val independent_state = hhLearnDelta.empty (hhNBData.context restored_library)
val independent_weak = hhLearnDelta.weak_lineage
  (hhLearnDelta.lineage independent_state)
fun discarded_lineage () =
  let val state = hhLearnDelta.empty (hhNBData.context restored_library)
      val owner = hhLearnDelta.lineage state
      val weak = hhLearnDelta.weak_lineage owner
      val _ = hhLearnDelta.touch_lineage owner
  in weak end
val dead_lineage = discarded_lineage ()
val _ = PolyML.fullGC ()
val _ = expect "weak lineage follows state ownership"
  (isSome (hhLearnDelta.get_lineage independent_weak) andalso
   not (isSome (hhLearnDelta.get_lineage dead_lineage)) andalso
   hhLearnDelta.epoch independent_state = 0)
val independent_ok = not (rejected (fn () =>
  holyHammer.nb_set_delta independent_state))
val _ = expect "independent lineage is not compared with another epoch"
  independent_ok

(* Same-generation reservations have independent commit tokens: the second
   stale commit cannot overwrite the first committed extension. *)
val (_, seed_commit) = hhNBData.reserve_context
  {compatibility = "reservation-test", schema = "test", facts = []}
val _ = seed_commit ()
val (_, commit_a) = hhNBData.reserve_context
  {compatibility = "reservation-test", schema = "test", facts = [(name_a, saved_a)]}
val (_, commit_b) = hhNBData.reserve_context
  {compatibility = "reservation-test", schema = "test", facts = [(name_b, saved_b)]}
val _ = commit_a ()
val stale_commit = ((commit_b (); false) handle HOL_ERR _ => true)
val (committed_context, _) = hhNBData.reserve_context
  {compatibility = "reservation-test", schema = "test", facts = []}
val _ = expect "stale same-generation reservation preserves first extension"
  (stale_commit andalso isSome (hhLearnDelta.fact_identity committed_context name_a)
   andalso not (isSome (hhLearnDelta.fact_identity committed_context name_b)))
val prior_context = Context.snapshot ()
val _ = Context.Data.write context_slot_b 0
val changed_context = Context.snapshot ()
val rejected_rebase = not (hhNBData.rebase_reserved
  {before = prior_context, after = changed_context,
   equivalent = Context.Data.same_except context_slot_a})
val _ = Context.restore prior_context
val _ = expect "reservation rejects replacement of unrelated slot"
  rejected_rebase

(* An already-established destination must not inherit another descriptor,
   even when the two snapshots differ only in the supplied token slot. *)
val collision_s = Context.snapshot ()
val collision_compat = "restore-collision-test"
fun collision_capture () =
  let val (ctx, commit) = hhNBData.reserve_context
        {compatibility = collision_compat, schema = "test", facts = []}
      val _ = commit ()
  in ctx end
fun collision_state ctx =
  let val state = hhLearnDelta.empty ctx
      val observation = case hhLearnDelta.human ctx
        {subject = hhLearnDelta.Anonymous, theorem = boolTheory.TRUTH,
         features = ["restore-collision"], dependencies = SOME [],
         original_count = 0, definition = false, provenance = "test"} of
          hhLearnDelta.Verified value => value
        | hhLearnDelta.Unverified _ => raise Fail "collision proof rejected"
      val added = hhLearnDelta.add
        {epoch = hhLearnDelta.epoch state, observation = observation} state
      val _ = if #outcome added = hhLearnDelta.Accepted then ()
        else raise Fail "collision proof not accepted"
  in #state added end
val collision_s_ctx = collision_capture ()
val collision_s_state = collision_state collision_s_ctx
val collision_u = Context.Data.put context_slot_a 71 collision_s
val _ = Context.restore collision_u
val _ = collision_capture ()
val collision_t = Context.Data.put context_slot_a 72 collision_u
val _ = Context.restore collision_t
val _ = expect "token-only transition preserves established source revision"
  (hhNBData.rebase_reserved
    {before = collision_u, after = collision_t,
     equivalent = Context.Data.same_except context_slot_a})
val collision_t_ctx = collision_capture ()
val collision_t_state = collision_state collision_t_ctx
val _ = Context.restore collision_s
val _ = expect "restore does not overwrite established source revision"
  (not (hhNBData.rebase_current (Context.Data.same_except context_slot_a)))
val collision_s_again = collision_capture ()
val _ = expect "first revision survives destination collision"
  (#active (hhLearnDelta.usage (#state
    (hhLearnDelta.recontext collision_s_again collision_s_state))) = 1)
val _ = Context.restore collision_t
val _ = expect "restore does not overwrite established target revision"
  (not (hhNBData.rebase_current (Context.Data.same_except context_slot_a)))
val collision_t_again = collision_capture ()
val _ = expect "second revision survives destination collision"
  (#active (hhLearnDelta.usage (#state
    (hhLearnDelta.recontext collision_t_again collision_t_state))) = 1 andalso
   #active (hhLearnDelta.usage (#state
    (hhLearnDelta.recontext collision_t_again collision_s_state))) = 0)
val _ = Context.restore collision_s
val (_, reservation_recommit) = hhNBData.reserve_context
  {compatibility = "reservation-test", schema = "test",
   facts = [(name_a, saved_a)]}
val _ = reservation_recommit ()

val revision_limits = hhNBData.revision_limits
val _ = expect "revision capacity checks every exact boundary"
  (hhNBData.revision_capacity revision_limits andalso
   not (hhNBData.revision_capacity
     {views = #views revision_limits + 1, bindings = 0, name_bytes = 0}) andalso
   not (hhNBData.revision_capacity
     {views = 0, bindings = #bindings revision_limits + 1, name_bytes = 0})
   andalso not (hhNBData.revision_capacity
     {views = 0, bindings = 0,
      name_bytes = #name_bytes revision_limits + 1}))
val limit_rejected = let
  val before_count = hhNBData.capture_count ()
  val n = #name_bytes revision_limits + 1
  val chunk = CharVector.tabulate (1048576, fn _ => #"x")
  val oversized = String.concat
    (List.tabulate (n div size chunk, fn _ => chunk) @
     [String.substring (chunk,0,n mod size chunk)])
  val _ = if size oversized = n then () else
    raise Fail "revision limit fixture size"
  val (_, commit) = hhNBData.reserve_context
    {compatibility = oversized, schema = "test", facts = []}
  val failed = (commit (); false) handle HOL_ERR _ => true
  val (after, _) = hhNBData.reserve_context
    {compatibility = "reservation-test", schema = "test", facts = []}
in failed andalso before_count = hhNBData.capture_count () andalso
   isSome (hhLearnDelta.fact_identity after name_a) end
val _ = expect "revision limit rejection preserves committed reservation"
  limit_rejected

(* A discarded snapshot's owned key must not be kept alive by history. *)
fun disposable_revision () =
  let
    val original = Context.snapshot ()
    val _ = Context.Data.write slot 4321
    val snapshot = Context.snapshot ()
    val key = Context.snapshot_key snapshot
    val weak = Weak.weak (SOME key)
    val (_, commit) = hhNBData.reserve_context
      {compatibility = "gc-revision-test", schema = "test", facts = []}
    val _ = commit ()
    val _ = Context.restore original
    val (_, resume) = hhNBData.reserve_context
      {compatibility = "gc-revision-test", schema = "test", facts = []}
    val _ = resume ()
    val _ = Weak.touch key
  in weak end
val discarded_key = disposable_revision ()
val _ = PolyML.fullGC ()
val _ = hhNBData.revision_usage ()
val _ = expect "revision history does not retain discarded snapshots"
  (not (isSome (!discarded_key)))

(* Exercise the private restore mode through its actual public file boundary.
   Keep these publication-changing cases after the existing model fixtures. *)
val _ = let
  val path = OS.FileSys.tmpName ()
  val original = Context.snapshot ()
  fun write bytes = let val output = BinIO.openOut path in
    BinIO.output (output,Byte.stringToBytes bytes); BinIO.closeOut output end
  fun load methods = holyHammer.hh_learning_load
    {path=path,recorder=NONE,methods=methods}
  fun loaded_empty result = case result of
      holyHammer.LearningLoaded {observations=0,active=0,inactive=0} => true
    | _ => false
  fun load_failed result = case result of
      holyHammer.LearningLoadError _ => true | _ => false
  val outcome = Exn.capture (fn () => let
    val captures = hhNBData.capture_count ()
    val skipped = holyHammer.hh_learning_load
      {path=path ^ ".missing",recorder=NONE,methods=["knn","mepo"]}
    val missing = holyHammer.hh_learning_load
      {path=path ^ ".missing",recorder=NONE,methods=["mesh"]}
    val _ = expect "learning load controls skip setup before file acquisition"
      ((case skipped of holyHammer.LearningSkipped => true | _ => false)
       andalso (case missing of holyHammer.LearningMissing => true | _ => false)
       andalso hhNBData.capture_count ()=captures)
    val _ = Context.Data.write context_slot_a 1001
    val caller = Thread.self ()
    val calls = ref 0
    val owned = ref true
    val _ = holyHammer.mash_initialize (fn ctx =>
      (calls := !calls+1; owned := Thread.equal (Thread.self (),caller);
       hhLearnDelta.empty ctx))
    val reference = holyHammer.mash 8 ([],boolSyntax.T)
    val _ = expect "public full initialization retains caller callback demand"
      (!calls=1 andalso !owned)
    val before_failure = Context.snapshot ()
    val captures = hhNBData.capture_count ()
    val dirty = holyHammer.hh_learning_dirty ()
    val _ = write "invalid learned snapshot"
    val _ = Context.Data.write context_slot_a 1002
    val failed = load ["mesh"]
    val _ = Context.restore before_failure
    val _ = expect "failed fresh file restore preserves completed publication"
      (load_failed failed andalso hhNBData.capture_count ()=captures andalso
       holyHammer.hh_learning_dirty ()=dirty andalso
       holyHammer.mash 8 ([],boolSyntax.T)=reference)
    val bytes = hhLearnDelta.encode_snapshot NONE
      (hhLearnDelta.empty full_context)
    val _ = write bytes
    val _ = Context.Data.write context_slot_a 1003
    val captures = hhNBData.capture_count ()
    val restored = load ["mesh"]
    val _ = expect "fresh file restore matches sequential full ranking"
      (loaded_empty restored andalso hhNBData.capture_count ()=captures+1
       andalso holyHammer.mash 8 ([],boolSyntax.T)=reference andalso
       not (holyHammer.hh_learning_dirty ()))
    val captures = hhNBData.capture_count ()
    val reused = load ["mash"]
    val _ = expect "warm file restore reuses the completed full baseline"
      (loaded_empty reused andalso hhNBData.capture_count ()=captures andalso
       holyHammer.mash 8 ([],boolSyntax.T)=reference)
    val _ = write "invalid learned snapshot"
    val rejected = load ["mash"]
    val _ = expect "failed warm file restore preserves loaded publication"
      (load_failed rejected andalso hhNBData.capture_count ()=captures andalso
       holyHammer.mash 8 ([],boolSyntax.T)=reference andalso
       not (holyHammer.hh_learning_dirty ()))
  in () end) ()
  val _ = Context.restore original
  val _ = OS.FileSys.remove path
in Exn.release outcome end

val _ = hhNBSelftest.run_rounding hhNB.test_original_parts
  hhNB.test_unguarded_parts expect
val _ = hhNBSelftest.run_gaps hhNB.test_original_parts expect
