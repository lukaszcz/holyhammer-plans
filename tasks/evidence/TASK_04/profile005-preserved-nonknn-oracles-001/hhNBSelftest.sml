(* Independent, bounded NB semantic oracles. No ATP, files, clocks, public
   dispatch, theory mutation or legacy learner. Like hhMePoSelftest, the
   caller supplies the usual testutils tprint/OK/die assertion callback.
   Expected counts enumerate batch membership, not sparse adjustments;
   expected scores use those counts, never hhNB.counts/score_parts/scores. *)
structure hhNBSelftest : sig
  val run : (string -> bool -> unit) -> unit
end =
struct
open HolKernel
structure N = hhNB
structure D = hhLearnDelta

type batch =
  {documents : N.document list, candidates : N.candidate list,
   observations : N.observation list}
type oracle =
  {population : int, df : (int * int) list,
   rows : (string * N.counts) list}

fun member x xs = List.exists (fn y => x = y) xs
fun distinct xs = foldr (fn (x, ys) =>
  if member x ys then ys else x :: ys) [] xs
fun ints xs = Listsort.sort Int.compare (distinct xs)
fun strings xs = Listsort.sort String.compare (distinct xs)
fun lookup key pairs = Option.map #2
  (List.find (fn (k, _) => key = k) pairs)
fun count pred xs = length (List.filter pred xs)
fun sparse keys multiplicity = List.mapPartial (fn f =>
  let val n = multiplicity f
  in if n = 0 then NONE else SOME (f, n) end) keys

(* This is deliberately a tiny list/relational batch implementation. It
   enumerates one cell per candidate/feature and counts set membership.
   COMPLETE proof keys are deduplicated before any pure-target filtering. *)
fun batch_oracle ({documents, candidates, observations} : batch) : oracle =
  let
    val docs = distinct (map #identity documents)
    fun fs d = case List.find (fn (x : N.document) => #identity x = d)
        documents of
          SOME x => distinct (#features x)
        | NONE => raise Fail ("NB oracle: missing document " ^ d)
    val features = ints (List.concat (map fs docs))
    val ids = map #identity candidates
    val proofs = distinct (map (fn (o' : N.observation) =>
        (#document o', strings (#premises o')))
      (List.filter (fn (o' : N.observation) => #active o' andalso
        List.all (fn p => member p ids) (#premises o')) observations))
    fun row (c : N.candidate) =
      let
        val uses = if #pure c then [] else
          List.filter (fn (_, ps) => member (#identity c) ps) proofs
        val self = fs (#document c)
        fun occurrences f = (if member f self then 1000 else 0) +
          count (fn (d, _) => member f (fs d)) uses
      in (#name c, {total = 1000 + length uses,
           frequencies = sparse features occurrences} : N.counts) end
  in {population = length docs,
      df = map (fn f => (f, count (fn d => member f (fs d)) docs)) features,
      rows = map row candidates} end

fun union_batch (a : batch) (b : batch) : batch =
  {documents = #documents a @ #documents b, candidates = #candidates a,
   observations = #observations a @ #observations b}

(* Direct formula over the complete feature universe, using ln ratios and
   (T-C+1)/T rather than the compiled scorer's logs/postings/reassociation.
   Zero-weight query keys still count as PRESENT. Unknown keys do not. *)
fun formula ({population, df, rows} : oracle) query name =
  case lookup name rows of NONE => NONE
    | SOME ({total, frequencies} : N.counts) =>
      let
        val t = Real.fromInt total
        fun cell f = case lookup f frequencies of NONE => 0 | SOME n => n
        fun present f = List.exists (fn (g, _) => f = g) query
        fun weight f = foldl (fn ((g, w), s) =>
          if f = g then s + w else s) 0.0 query
        fun sum term = foldl (fn ((f, d), s) =>
          s + term (f, Math.ln (Real.fromInt population / Real.fromInt d)))
          0.0 df
        val prior = 30.0 * Math.ln t
        val positive = sum (fn (f, idf) =>
          if present f andalso cell f > 0 then
            weight f * idf * Math.ln (5.0 * Real.fromInt (cell f) / t)
          else 0.0)
        val absent = sum (fn (f, idf) =>
          if present f andalso cell f = 0 then weight f * idf * ~18.0
          else 0.0)
        val negative = 0.2 * sum (fn (f, idf) =>
          if not (present f) andalso cell f > 0 then
            idf * Math.ln (Real.fromInt (total - cell f + 1) / t)
          else 0.0)
      in SOME {prior = prior, positive = positive, absent = absent,
           negative = negative, total = prior + positive + absent + negative}
           : N.score_parts option end

fun close x y = Real.isFinite x andalso Real.isFinite y andalso
  Real.abs (x - y) <= 1.0E~10 * Real.max (1.0, Real.abs x)
fun close_parts (a : N.score_parts, b : N.score_parts) =
  close (#prior a) (#prior b) andalso
  close (#positive a) (#positive b) andalso
  close (#absent a) (#absent b) andalso
  close (#negative a) (#negative b) andalso close (#total a) (#total b)

fun takeN n xs = if n <= 0 then [] else
  case xs of [] => [] | x :: rest => x :: takeN (n - 1) rest

fun run expect =
let
  fun check name truth = expect ("NB: " ^ name) truth
  fun equal name wanted actual = check name (wanted = actual)
  fun near name wanted actual = check name (close wanted actual)
  fun doc identity features : N.document =
    {identity = identity, features = features}
  fun candidate name identity document pure : N.candidate =
    {name = name, identity = identity, document = document, pure = pure}
  fun observation document premises effective active : N.observation =
    {document = document, premises = premises, effective = effective,
     active = active}
  fun rank label model pool query n wanted =
    let val actual = N.rank model
          {pool = pool, goal_features = query, n = n}
        val _ = if actual = wanted then () else print
          ("NB literal actual: " ^ String.concatWith "," actual ^ "\n")
    in equal (label ^ " literal rank") wanted actual end
  (* Exact legacy oracle, not an approximate formula or a stable tie sort.
     Compare names after the FULL score-only natural sort, at every limit. *)
  fun rank_prefixes label model pool query capacities =
    let
      val sorted = Listsort.sort
        (fn ((_, a), (_, b)) => Real.compare (b, a))
        (N.scores model {pool = pool, goal_features = query})
    in check (label ^ " exact full-sort prefixes")
      (List.all (fn n => map #1 (takeN n sorted) =
        N.rank model {pool = pool, goal_features = query, n = n}) capacities)
    end
  fun verify label batch model queries =
    let
      val oracle = batch_oracle batch
      val names = map #1 (#rows oracle)
      val pool = "missing" :: names @ names @ ["omitted-alias"]
      val _ = equal (label ^ " population") (#population oracle)
        (N.population model)
      val _ = check (label ^ " independent document frequencies")
        (List.all (fn (f, n) => N.document_frequency model f = SOME n)
          (#df oracle) andalso N.document_frequency model (~987654321) = NONE)
      val _ = check (label ^ " independent sparse counts (including zeros)")
        (List.all (fn (name, row) => N.counts model name = SOME row)
          (#rows oracle) andalso N.counts model "missing" = NONE)
      fun query_test (i, query) =
        let
          val label = label ^ " query " ^ Int.toString i
          val wanted = List.mapPartial (fn name =>
            Option.map (fn p => (name, #total p)) (formula oracle query name))
            pool
          val actual = N.scores model {pool = pool, goal_features = query}
        in
          check (label ^ " independent formula, all five parts")
            (List.all (fn name =>
              case (formula oracle query name, N.score_parts model query name)
              of (SOME a, SOME b) => close_parts (a, b) | _ => false) names
             andalso not (Option.isSome
               (N.score_parts model query "missing")));
          check (label ^ " production scores/order/duplicate pool")
            (ListPair.allEq (fn ((a, x), (b, y)) => a = b andalso close x y)
              (wanted, actual));
          rank_prefixes label model pool query
            [~2, 0, 1, 2, 3, length pool, length pool + 1]
        end
    in List.app query_test
      (ListPair.zip (List.tabulate (length queries, fn i => i), queries)) end

  (* N=6, DF(1)=DF(2)=3, DF(3)=2, DF(4)=1. B has three
     proof uses: the pure-inclusive and pure-free X proofs are DISTINCT,
     and the empty-feature proof adds T only. Effective fields are lies. *)
  val base : batch =
    {documents = [doc "a" [2, 1, 1], doc "b" [2, 3], doc "p" [4],
       doc "e" [], doc "t" [1, 2], doc "x" [3, 1, 3], doc "a" [1, 2]],
     candidates = [candidate "A" "ia" "a" false,
       candidate "B" "ib" "b" false, candidate "P" "ip" "p" true,
       candidate "E" "ie" "e" false, candidate "T" "it" "t" false],
     observations = [observation "x" ["ib", "ip", "ib"] [] true,
       observation "x" ["ip", "ib"] ["ia"] true,
       observation "x" ["ib"] ["ip"] true,
       observation "e" ["ib"] [] true,
       observation "x" ["ia", "unresolved"] ["ia"] true,
       observation "x" ["ia"] ["ia"] false,
       observation "x" [] ["ia"] true]}
  val baseline = N.compile base
  val initial = N.empty baseline
  val names = ["A", "B", "P", "E", "T"]
  val queries = [[], [(1, 1.0)], [(3, 2.0), (1, 0.5)],
    [(1, 0.0)], [(1, 1.0), (1, ~1.0)], [(1, ~2.0), (4, 0.25)],
    [(777, 100.0)], [(3, 0.5), (1, 0.25), (3, 1.5), (1, 0.75)],
    [(5, 1.0)], [(2, 0.0), (5, 0.0)]]
  val _ = equal "admission order" names (N.names baseline)
  val _ = check "admitted pool is cached, not rebuilt on each call"
    (PolyML.pointerEq (N.names baseline, N.names baseline))
  val _ = List.app (fn query =>
    rank_prefixes "baseline cached admitted pool" initial (N.names baseline)
      query [~1, 0, 1, 2, 3, 4, 5, 6, 99]) queries
  val _ = check "immutable source-document matching is canonical and exact"
    (N.document_matches baseline (doc "a" [2,1,2]) = SOME true andalso
     N.document_matches baseline (doc "a" [1]) = SOME false andalso
     N.document_matches baseline (doc "e" []) = SOME true andalso
     N.document_matches baseline (doc "missing" []) = NONE)
  val _ = verify "baseline" base initial queries
  val shard_docs = List.tabulate (37, fn i =>
    doc (Int.toString i) [~1, i mod 7, ~1])
  val shard_batch : batch =
    {documents = shard_docs @ rev shard_docs,
     candidates = [candidate "first" "first" "0" false,
       candidate "last" "last" "36" false], observations = []}
  val _ = verify "parallel DF counts unique documents across uneven shards"
    shard_batch (N.empty (N.compile shard_batch))
    [[], [(~1,1.0)], [(0,0.5),(1,1.0),(6,0.0)]]
  val _ = equal "baseline hand-counted B" (SOME
    {total = 1003, frequencies = [(1, 2), (2, 1000), (3, 1002)]})
    (N.counts initial "B")
  val _ = equal "pure target retains self prior only" (SOME
    {total = 1000, frequencies = [(4, 1000)]}) (N.counts initial "P")
  val _ = equal "zero feature row has T=1000, no zero sparse cells" (SOME
    {total = 1000, frequencies = []}) (N.counts initial "E")
  val _ = rank "distinct-score ordering" initial
    ["P", "B", "E", "A"] [(1, 1.0)] 99 ["A", "B", "E", "P"]
  val _ = rank "distinct-score capacity truncation" initial
    ["P", "B", "E", "A"] [(1, 1.0)] 2 ["A", "B"]
  val _ = rank "zero capacity" initial names [(1, 1.0)] 0 []
  val _ = rank "negative capacity" initial names [] (~2) []
  val _ = rank "empty pool" initial [] [(1, 1.0)] 8 []
  val _ = rank "unknown-only pool" initial ["alias", "missing"] [] 8 []

  (* Explicit hand formula, independent even of the batch enumerator. *)
  val hand = valOf (N.score_parts initial [(1, 2.0), (3, 0.5)] "A")
  val _ = near "hand prior" (30.0 * Math.ln 1000.0) (#prior hand)
  val _ = near "hand positive" (2.0 * Math.ln 2.0 * Math.ln 5.0)
    (#positive hand)
  val _ = near "hand absent" (~9.0 * Math.ln 3.0) (#absent hand)
  val _ = near "hand negative" (0.2 * Math.ln 2.0 * Math.ln 0.001)
    (#negative hand)
  val without = valOf (N.score_parts initial [] "A")
  val zero = valOf (N.score_parts initial [(1, 0.0)] "A")
  val cancel = valOf (N.score_parts initial [(1, 3.0), (1, ~3.0)] "A")
  val _ = near "known zero weight removes exactly that negative term"
    (~0.2 * Math.ln 2.0 * Math.ln 0.001)
    (#total zero - #total without)
  val _ = check "cancelled duplicate weight remains a present query key"
    (close_parts (zero, cancel) andalso #total zero > #total without)
  val _ = check "unknown zero or nonzero weights do not remove negatives"
    (close_parts (without, valOf
      (N.score_parts initial [(777, 0.0), (778, 20.0)] "A")))

  val delta : batch =
    {documents = [doc "x" [1, 3], doc "a" [1, 2],
       doc "y" [5, 3, 5], doc "z" [], doc "y" [3, 5]],
     candidates = #candidates base,
     observations = [observation "x" ["ip", "ib"] ["ib"] true,
       observation "x" ["ia"] [] true,
       observation "y" ["ia", "ib", "ip"] [] true,
       observation "y" ["ib", "ia"] [] true,
       observation "y" ["ia", "ib", "ia"] ["ia"] true,
       observation "z" ["ia"] [] true,
       observation "y" ["ia", "unresolved"] ["ia"] true,
       observation "y" ["ib"] ["ib"] false,
       observation "x" ["ip"] ["ia"] true]}
  val updated = N.attach baseline
    {documents = #documents delta, observations = #observations delta}
  val combined = union_batch base delta
  val _ = check "generic attachment retains exact baseline object"
    (N.same_baseline (initial, updated))
  val _ = verify "baseline/delta exact union" combined updated queries
  val _ = equal "updated hand-counted A" (SOME
    {total = 1004, frequencies = [(1, 1001), (2, 1000), (3, 3), (5, 2)]})
    (N.counts updated "A")
  val _ = equal "updated hand-counted B" (SOME
    {total = 1005, frequencies = [(1, 2), (2, 1000), (3, 1004), (5, 2)]})
    (N.counts updated "B")
  val _ = equal "unchanged row counts survive global IDF update"
    (N.counts initial "T") (N.counts updated "T")
  val t0 = valOf (N.score_parts initial [] "T")
  val t1 = valOf (N.score_parts updated [] "T")
  val _ = near "unchanged row receives new N/DF, not old weighted negatives"
    (30.0 * Math.ln 1000.0 +
     0.4 * Math.ln (8.0 / 3.0) * Math.ln 0.001) (#total t1)
  val _ = check "IDF-only update really changes unchanged row score"
    (not (close (#total t0) (#total t1)))
  val _ = verify "old immutable model after attachment" base initial queries
  val repeat = N.attach baseline
    {documents = #documents delta @ #documents delta,
     observations = #observations delta @ #observations delta}
  val _ = check "repeated attachment retains exact baseline"
    (N.same_baseline (updated, repeat))
  val _ = verify "duplicate delta input is union, not addition"
    combined repeat queries
  val no_delta = N.attach baseline {documents = [], observations = []}
  val _ = check "empty attachment shares baseline"
    (N.same_baseline (initial, no_delta))
  val _ = verify "empty attachment" base no_delta [[], [(1, 0.0)]]

  (* Compare independent proof replay with all direct-count APIs. New
     keys straddle every baseline key boundary. Canonical lists/vectors
     and arbitrary folds must describe exactly the same math. *)
  val merge_base : batch =
    {documents = [doc "d0" [10, 30]],
     candidates = [candidate "p" "p" "d0" false], observations = []}
  val merge_baseline = N.compile merge_base
  val merge_initial = N.empty merge_baseline
  val merge_queries =
    [[], [(5, 1.0)], [(10, 1.0)], [(20, 0.5), (30, 1.0)],
     [(40, 1.0)], [(999, 1.0)], [(10, 0.5), (10, 0.5), (30, 1.0)],
     [(5, 0.25), (5, 0.75), (10, 1.0), (20, 0.5), (40, 2.0),
      (999, 0.25)],
     [(5, 0.0), (10, 0.0), (999, 0.0)],
     [(5, 1.0), (10, 0.5), (20, 1.0), (30, 0.5), (40, 1.0)]]
  fun compare_attachments label (delta : batch) (counts : N.counts)
      expected_df (expected_row : N.counts) =
    let
      val documents = #documents delta
      val observations = #observations delta
      val replay = N.attach merge_baseline
        {documents = documents, observations = observations}
      val listed = N.attach_counts merge_baseline
        {documents = documents, observations = observations,
         counts = [("p", counts)]}
      val folded = N.attach_count_rows merge_baseline
        {documents = documents, observations = observations,
         counts = [("p", {total = #total counts,
           frequencies = fn visit => List.app visit (#frequencies counts)}
           : N.counts_row)]}
      val invocations = ref 0
      val unordered = N.attach_count_rows merge_baseline
        {documents = documents, observations = observations,
         counts = [("p", {total = #total counts,
           frequencies = fn visit =>
             (invocations := !invocations + 1;
              List.app (fn (f, n) => (visit (f, 0); visit (f, n)))
                (rev (#frequencies counts)))} : N.counts_row)]}
      val packed = N.attach_packed_count_rows merge_baseline
        {documents = documents, observations = observations,
         counts = [("p", {total = #total counts,
           frequencies = N.Packed
             {keys = Vector.fromList (map #1 (#frequencies counts)),
              counts = Vector.fromList (map #2 (#frequencies counts))}}
           : N.packed_counts_row)]}
      val packed_calls = ref 0
      val packed_fold = N.attach_packed_count_rows merge_baseline
        {documents = documents, observations = observations,
         counts = [("p", {total = #total counts,
           frequencies = N.Fold (fn visit =>
             (packed_calls := !packed_calls + 1;
              List.app (fn (f, n) => (visit (f, 0); visit (f, n)))
                (rev (#frequencies counts))))} : N.packed_counts_row)]}
      val _ = equal (label ^ " unordered fold consumed once") 1 (!invocations)
      val _ = equal (label ^ " packed arbitrary Fold consumed once") 1
        (!packed_calls)
      val models = [("replay", replay), ("list counts", listed),
        ("fold rows", folded), ("unordered/duplicate fold rows", unordered),
        ("packed vectors", packed), ("packed arbitrary Fold", packed_fold)]
      val combined = union_batch merge_base delta
      val _ = List.app (fn (path, model) =>
        let val path = label ^ " " ^ path in
          check (path ^ " retains baseline")
            (N.same_baseline (merge_initial, model));
          equal (path ^ " literal population") 2 (N.population model);
          check (path ^ " all five DF keys")
            (List.all (fn (f, n) => N.document_frequency model f = n)
              expected_df);
          equal (path ^ " exact canonical row") (SOME expected_row)
            (N.counts model "p");
          verify path combined model merge_queries
        end) models
      val pools = [N.names merge_baseline, [], ["missing"],
        ["missing", "p", "p", "missing", "p"]]
      val _ = List.app (fn query => List.app (fn pool =>
        check (label ^ " exact replay/list/fold/packed production scores")
          (List.all (fn (_, model) => ListPair.allEq
            (fn ((a, x), (b, y)) => a = b andalso Real.== (x, y))
            (N.scores replay {pool = pool, goal_features = query},
             N.scores model {pool = pool, goal_features = query})) models))
        pools) merge_queries
      val _ = List.app (fn query => List.app (fn pool =>
        List.app (fn n =>
          let
            val wanted = N.rank replay
              {pool = pool, goal_features = query, n = n}
          in check (label ^ " exact replay/list/fold/packed production ranks")
            (List.all (fn (_, model) => N.rank model
              {pool = pool, goal_features = query, n = n} = wanted) models)
          end) [~1, 0, 1, 2, 3, 4, 99]) pools) merge_queries
      val _ = equal (label ^ " arbitrary fold not replayed by scoring") 1
        (!invocations)
      val _ = equal (label ^ " packed Fold not replayed by scoring") 1
        (!packed_calls)
    in () end
  val inserting_delta : batch =
    {documents = [doc "d1" [5, 20, 40]],
     candidates = #candidates merge_base,
     observations = [observation "d1" ["p"] ["p"] true]}
  val _ = compare_attachments "before/between/after key insertion"
    inserting_delta {total = 1, frequencies = [(5, 1), (20, 1), (40, 1)]}
    [(5, SOME 1), (10, SOME 1), (20, SOME 1), (30, SOME 1), (40, SOME 1)]
    {total = 1001,
     frequencies = [(5, 1), (10, 1000), (20, 1), (30, 1000), (40, 1)]}
  (* Existing keys still require a changed row: canonical list and fold
     rows take linear merges; unordered folds seed the sparse fallback. *)
  val existing_delta : batch =
    {documents = [doc "d2" [10, 30]],
     candidates = #candidates merge_base,
     observations = [observation "d2" ["p"] ["p"] true]}
  val _ = compare_attachments "existing key addition" existing_delta
    {total = 1, frequencies = [(10, 1), (30, 1)]}
    [(5, NONE), (10, SOME 2), (20, NONE), (30, SOME 2), (40, NONE)]
    {total = 1001, frequencies = [(10, 1001), (30, 1001)]}
  val empty_row_delta : batch =
    {documents = [doc "empty-row" []], candidates = #candidates merge_base,
     observations = [observation "empty-row" ["p"] ["p"] true]}
  val _ = compare_attachments "empty packed vectors" empty_row_delta
    {total = 1, frequencies = []}
    [(5, NONE), (10, SOME 1), (20, NONE), (30, SOME 1), (40, NONE)]
    {total = 1001, frequencies = [(10, 1000), (30, 1000)]}

  (* Use a changed row (positive total) so malformed input cannot be skipped.
     Negative cells are below zero AFTER merging, not legal subtractions
     from an existing positive cell. Only the documented HOL error passes. *)
  fun bad_packed label total keys cells =
    check ("malformed packed " ^ label)
      ((N.attach_packed_count_rows merge_baseline
          {documents = #documents inserting_delta,
           observations = #observations inserting_delta,
           counts = [("p", {total = total, frequencies = N.Packed
             {keys = Vector.fromList keys, counts = Vector.fromList cells}}
             : N.packed_counts_row)]}; false)
       handle HOL_ERR _ => true)
  val _ = bad_packed "descending keys" 1 [20, 5] [1, 1]
  val _ = bad_packed "duplicate keys" 1 [5, 5] [1, 1]
  val _ = bad_packed "missing count" 1 [5, 20] [1]
  val _ = bad_packed "extra count" 1 [5] [1, 1]
  val _ = bad_packed "negative new cell" 1 [5] [~1]
  val _ = bad_packed "negative merged cell" 1 [10] [~1001]
  val _ = bad_packed "negative total" (~1) [5] [1]
  val _ = bad_packed "negative after positive prefix" 1
    [5, 10, 20, 30] [1, 1, 1, ~1001]
  (* Packed fusion must skip cancelled cells, including a fully empty row,
     before compiling exactly the same logs and priors as the list route. *)
  val _ = List.app (fn frequencies =>
    let
      val fields = {total = 1, frequencies = frequencies}
      val listed = N.attach_counts merge_baseline
        {documents = [], observations = [], counts = [("p", fields)]}
      val packed = N.attach_packed_count_rows merge_baseline
        {documents = [], observations = [],
         counts = [("p", {total = 1, frequencies = N.Packed
           {keys = Vector.fromList (map #1 frequencies),
            counts = Vector.fromList (map #2 frequencies)}})]}
      val _ = equal "packed zero cancellation exact row"
        (N.counts listed "p") (N.counts packed "p")
    in List.app (fn query =>
      check "packed zero cancellation exact scores"
        (ListPair.allEq (fn ((a,x),(b,y)) => a = b andalso Real.== (x,y))
          (N.scores listed {pool = ["p"], goal_features = query},
           N.scores packed {pool = ["p"], goal_features = query})))
        [[], [(10,1.0)], [(30,1.0)]] end)
    [[(10,~1000)], [(10,~1000),(30,~1000)],
     [(10,0),(30,~1000)]]
  val wide_keys = List.tabulate (96, fn i => i + 1)
  val wide_delta =
    {documents = [doc "wide" wide_keys],
     observations = [observation "wide" ["p"] ["p"] true]}
  val wide_calls = ref 0
  val wide_fold = N.attach_count_rows merge_baseline
    {documents = #documents wide_delta, observations = #observations wide_delta,
     counts = [("p", {total = 1, frequencies = fn visit =>
       (wide_calls := !wide_calls + 1;
        List.app (fn f => visit (f, 1)) wide_keys)} : N.counts_row)]}
  val wide_replay = N.attach merge_baseline wide_delta
  val _ = equal "growing numeric fold buffers consumed once" 1 (!wide_calls)
  val _ = equal "growing numeric fold exact independent counts"
    (SOME {total = 1001, frequencies = map (fn f =>
       (f, if f = 10 orelse f = 30 then 1001 else 1)) wide_keys})
    (N.counts wide_fold "p")
  val _ = check "growing numeric fold exact replay scores"
    (List.all (fn query => ListPair.allEq
       (fn ((n, s), (m, t)) => n = m andalso Real.== (s, t))
       (N.scores wide_fold {pool = ["p", "p"], goal_features = query},
        N.scores wide_replay {pool = ["p", "p"], goal_features = query}))
      merge_queries)
  val _ = verify "direct attachment baseline remains immutable" merge_base
    merge_initial merge_queries

  (* A ubiquitous feature has exactly zero IDF, even with nonzero counts.
     A document-only attachment changes its IDF without changing any row. *)
  val ubiquitous : batch =
    {documents = [doc "u" [9, 9]],
     candidates = [candidate "U" "iu" "u" false], observations = []}
  val ub = N.compile ubiquitous
  val u0 = N.empty ub
  val ud : batch = {documents = [doc "empty-new" []],
    candidates = #candidates ubiquitous, observations = []}
  val u1 = N.attach ub {documents = #documents ud, observations = []}
  val _ = verify "zero IDF" ubiquitous u0
    [[], [(9, 1.0)], [(9, 0.0)], [(9, ~2.0)]]
  val _ = near "ubiquitous feature contributes no likelihood terms"
    (30.0 * Math.ln 1000.0)
    (#total (valOf (N.score_parts u0 [(9, 7.0)] "U")))
  val _ = verify "document-only dynamic IDF" (union_batch ubiquitous ud) u1
    [[], [(9, 1.0)], [(9, 0.0)]]
  val _ = check "document-only attachment retains row and baseline"
    (N.counts u0 "U" = N.counts u1 "U" andalso
     N.same_baseline (u0, u1))

  (* A literal rank flip with a large margin: before learning feature 7 is
     unknown; afterwards B's one use beats A's absent-feature penalty.
     Count-one negative log is exactly ln 1 = 0. *)
  val flip : batch =
    {documents = [doc "fa" [], doc "fb" []],
     candidates = [candidate "fa" "ifa" "fa" false,
       candidate "fb" "ifb" "fb" false], observations = []}
  val fb = N.compile flip
  val f0 = N.empty fb
  val fd : batch = {documents = [doc "learned" [7, 7]],
    candidates = #candidates flip,
    observations = [observation "learned" ["ifb"] [] true]}
  val f1 = N.attach fb
    {documents = #documents fd, observations = #observations fd}
  val _ = rank "before new-feature evidence" f0 ["fa", "fb"] [(7, 1.0)]
    2 ["fa", "fb"]
  val _ = rank "after new-feature evidence" f1 ["fa", "fb"] [(7, 1.0)]
    2 ["fb", "fa"]
  val _ = verify "single-use incremental flip" (union_batch flip fd) f1
    [[], [(7, 1.0)], [(7, 0.0)], [(7, ~1.0)]]
  val _ = near "count-one negative contributes zero" 0.0
    (#negative (valOf (N.score_parts f1 [] "fb")))
  val _ = check "rank flip retained baseline" (N.same_baseline (f0, f1))

  val nothing : batch = {documents = [], candidates = [], observations = []}
  val nothing_base = N.compile nothing
  val nothing_model = N.empty nothing_base
  val _ = verify "empty population/candidate/count tables" nothing
    nothing_model [[], [(1, 0.0)], [(1, 1.0)]]
  val _ = rank "empty candidate universe" nothing_model ["missing"] [] 4 []
  val document_only = N.attach nothing_base
    {documents = [doc "no-target" []],
     observations = [observation "no-target" [] [] true]}
  val _ = equal "empty learned document counts in population" 1
    (N.population document_only)
  val _ = check "document-only update shares empty baseline"
    (N.same_baseline (nothing_model, document_only))

  (* Actual adapter + abstract verified delta boundary, not a mock.
     Only source has ordinary metadata; other admitted rows are definitions
     for this controlled capture. CONJ transfers the saved a/b dependency
     IDs, so the source's ordinary proof can overlap verified human evidence.
     No theorem is saved and no ambient theory is changed. *)
  val a = arithmeticTheory.ADD_CLAUSES
  val b = arithmeticTheory.MULT_CLAUSES
  val source = CONJ a b
  val an = "arithmeticTheory.ADD_CLAUSES"
  val bn = "arithmeticTheory.MULT_CLAUSES"
  val pn = "NBFixture.pure"
  val sn = "NBFixture.source"
  val alias = "NBFixture.alias"
  val outside = "NBFixture.not-admitted"
  val facts = [(an, a), (alias, a), (bn, b), (pn, boolTheory.TRUTH),
    (sn, source), (outside, arithmeticTheory.ADD_ASSOC)]
  val admitted = [(an, a), (bn, b), (pn, boolTheory.TRUTH), (sn, source)]
  fun features th = mlFeature.sfea_of_goal true (dest_thm th)
  fun hashed fs = ints (map aiLib.hash_string fs)
  val rows = map (fn (n, th) => (n, hashed (features th))) admitted
  fun context key schema fs = D.context
    {environment = Context.snapshot (), compatibility = key,
     schema = schema, facts = fs}
  val ctx = context "NB-selftest-exact-A" "true-features-v1" facts
  fun library c = hhNBData.make
    {context = c, rows = rows, facts = facts, definitions = [an, bn, pn]}
  val library_a = library ctx
  val model0 = hhNBData.empty library_a
  val state0 = D.empty ctx
  fun identity n = valOf (D.fact_identity ctx n)
  fun document th fs = D.document_identity ctx
    {goal = dest_thm th, features = fs}
  val aid = identity an and bid = identity bn and pid = identity pn
  val sid = identity sn and oid = identity outside
  val source_doc = document source (features source)
  val captured : batch =
    {documents = map (fn (_, th) =>
       doc (document th (features th)) (hashed (features th))) admitted,
     candidates = [candidate an aid (document a (features a)) false,
       candidate bn bid (document b (features b)) false,
       candidate pn pid
         (document boolTheory.TRUTH (features boolTheory.TRUTH)) true,
       candidate sn sid source_doc false],
     observations = [observation source_doc [aid, bid] [] true]}
  val source_deps = mlThmData.intactdep_of_thm source
  val _ = check "controlled ordinary source has complete a/b metadata"
    (#1 source_deps andalso strings (#2 source_deps) = strings [an, bn])
  val _ = equal "adapter admits no alias/extra fact" (map #1 admitted)
    (N.names (hhNBData.baseline library_a))
  val _ = equal "alias is structural identity, not another candidate" aid
    (identity alias)
  val adapter_queries = [[], [(aiLib.hash_string "nb-x", 1.0)],
    [(aiLib.hash_string "a", 0.0), (aiLib.hash_string "nb-x", 0.5),
     (aiLib.hash_string "nb-x", 0.5)]]
  val _ = verify "actual adapter baseline" captured model0 adapter_queries

  fun verified (D.Verified o') = o'
    | verified (D.Unverified _) =
        raise Fail "NB selftest: unexpectedly unverified fixture"
  fun human c th fs deps provenance = verified (D.human c
    {theorem = th, features = fs, dependencies = SOME deps,
     original_count = length deps, definition = false,
     provenance = provenance})
  fun add s o' = D.add {epoch = D.epoch s, observation = o'} s
  (* Each event carries independent expected metadata, not an exported delta
     view. Duplicate witnesses and alias names intentionally share keys. *)
  fun event th fs deps ps provenance =
    (human ctx th fs deps provenance,
     doc (document th fs) (hashed fs),
     observation (document th fs) ps [] true)
  val learned = CONJ source a
  val events =
    [event source (features source) [alias, bn] [aid, bid] "overlap",
     event source (rev (features source)) [bn, an, an] [bid, aid, aid]
       "another witness",
     event source (features source) [an, bn, pn] [aid, bid, pid]
       "different complete proof",
     event learned ["nb-x", "nb-y", "nb-y"] [alias] [aid] "alias use",
     event learned ["nb-y", "nb-x"] [an, pn] [aid, pid] "pure difference",
     event learned [] [bn] [bid] "empty features",
     event a (features a) [alias] [aid] "candidate document overlap",
     event learned ["nb-ineligible"] [an, outside] [aid, oid]
       "complete set not all candidates",
     event boolTheory.TRUTH ["nb-empty"] [] [] "empty proof",
     event learned ["a"] [an] [aid] "first hash spelling",
     event learned ["\000a"] [alias] [aid] "second hash spelling"]
  fun extend (batch : batch) d o' : batch =
    {documents = #documents batch @ [d], candidates = #candidates batch,
     observations = #observations batch @ [o']}

  (* Delta-only count oracle includes the captured-but-unadmitted fact.
     It checks the abstract state's aggregate view BEFORE the NB adapter
     subtracts baseline overlap and unresolved-candidate incidences. *)
  fun verify_delta label (batch : batch) state =
    let
      val docs = distinct (map #identity (#documents batch))
      fun fs d = #features (valOf (List.find
        (fn (x : N.document) => #identity x = d) (#documents batch)))
      val keys = ints (List.concat (map fs docs))
      val proofs = distinct (map (fn (o' : N.observation) =>
        (#document o', strings (#premises o'))) (#observations batch))
      fun row p =
        let val uses = List.filter (fn (_, ps) => member p ps) proofs
        in if null uses then NONE else SOME (p,
          {total = length uses, frequencies = sparse keys
            (fn f => count (fn (d, _) => member f (fs d)) uses)}) end
      val counts = List.mapPartial row (strings [aid, bid, sid, oid])
      val df = sparse keys (fn f => count (fn d => member f (fs d)) docs)
    in
      equal (label ^ " delta independent premise counts") counts
        (D.premise_counts state);
      equal (label ^ " delta independent DF/population")
        {total = length docs, frequencies = df} (D.document_counts state)
    end
  val delta0 : batch =
    {documents = [], candidates = #candidates captured, observations = []}
  fun step ((o', d, metadata), (i, state, batch, previous)) =
    let
      val transition = add state o'
      val next = #state transition
      val batch' = extend batch d metadata
      val model = hhNBData.attach library_a next
      val label = "actual adapter prefix " ^ Int.toString i
      val _ = check (label ^ " expected acceptance/duplicate")
        (#outcome transition = (if i = 2 then D.Duplicate else D.Accepted))
      val _ = check (label ^ " same baseline retained on update")
        (N.same_baseline (model0, model) andalso
         N.same_baseline (previous, model))
      val _ = verify_delta label batch' next
      val _ = verify label (union_batch captured batch') model adapter_queries
      val _ = if i = 1 then check "ordinary/delta identical proof counts once"
        (List.all (fn n => N.counts model n = N.counts model0 n)
          (map #1 admitted) andalso N.population model = N.population model0)
        else ()
    in (i + 1, next, batch', model) end
  val (_, state_final, delta_final, model_final) =
    foldl step (1, state0, delta0, model0) events
  val _ = verify "actual adapter old baseline immutable" captured model0
    adapter_queries
  val _ = check "two exact hash-collision documents stay distinct"
    (aiLib.hash_string "a" = aiLib.hash_string "\000a" andalso
     document learned ["a"] <> document learned ["\000a"])
  val _ = rank "non-admitted alias pool is not silently substituted"
    model_final [alias, outside, an, alias, an] [] 8 [an, an]
  val _ = equal "pure candidate is not trained by pure-inclusive proofs"
    (N.counts model0 pn) (N.counts model_final pn)
  val usage_before = D.usage state_final
  val model_again = hhNBData.attach library_a state_final
  val _ = verify "repeat publication, no double learning"
    (union_batch captured delta_final) model_again adapter_queries
  val _ = check "repeated attachment shares baseline and leaves state alone"
    (N.same_baseline (model_final, model_again) andalso
     D.usage state_final = usage_before)

  val reset = D.reset state_final
  val reset_model = hhNBData.attach library_a (#state reset)
  val _ = verify "reset removes all learned counts/DF, not self priors"
    captured reset_model adapter_queries
  val _ = check "reset retains the exact baseline object"
    (#outcome reset = D.Reset andalso
     N.same_baseline (model_final, reset_model) andalso
     null (D.premise_counts (#state reset)))
  val (old_observation, _, _) = hd events
  val stale = D.add {epoch = D.epoch state_final,
    observation = old_observation} (#state reset)
  val _ = check "pre-reset token cannot retrain reset model"
    (#outcome stale = D.Rejected D.StaleEpoch andalso
     null (D.premise_counts (#state stale)))

  val ctx_b = context "NB-selftest-exact-B" "true-features-v1" facts
  val library_b = library ctx_b
  val model_b0 = hhNBData.empty library_b
  val foreign = hhNBData.attach library_b state_final
  (* Build B's expected documents from B's exact descriptor, not A's IDs. *)
  fun bdoc th = D.document_identity ctx_b
    {goal = dest_thm th, features = features th}
  val captured_b : batch =
    {documents = map (fn (_, th) => doc (bdoc th) (hashed (features th)))
       admitted,
     candidates = map (fn (n, th) => candidate n (identity n) (bdoc th)
       (n = pn)) admitted,
     observations = [observation (bdoc source) [aid, bid] [] true]}
  val _ = verify "active foreign state cannot leak through adapter"
    captured_b foreign adapter_queries
  val _ = check "incompatible attachment keeps B baseline, not A baseline"
    (N.same_baseline (model_b0, foreign) andalso
     not (N.same_baseline (model0, foreign)))
  val inactive = #state (D.recontext ctx_b state_final)
  val _ = check "incompatible recontext zeroes all active count/DF cells"
    (#active (D.usage inactive) = 0 andalso
     null (D.premise_counts inactive) andalso
     D.document_counts inactive = {total = 0, frequencies = []})
  val reactivated = hhNBData.attach library_a inactive
  val _ = verify "adapter reactivates compatible retained evidence"
    (union_batch captured delta_final) reactivated adapter_queries
  val _ = check "reactivation retains A baseline and does not mutate owner"
    (N.same_baseline (model_final, reactivated) andalso
     #active (D.usage inactive) = 0 andalso
     D.usage state_final = usage_before)
  val incompatible_add = add (D.empty ctx_b) old_observation
  val _ = check "foreign observation is retained inactive"
    ((case #outcome incompatible_add of D.Incompatible _ => true | _ => false)
     andalso #observations (D.usage (#state incompatible_add)) = 1
     andalso #active (D.usage (#state incompatible_add)) = 0)
  val _ = verify "inactive incompatible addition is baseline-only"
    captured_b (hhNBData.attach library_b (#state incompatible_add))
    adapter_queries
  val _ = verify "final old learned branch survives reset/recontext"
    (union_batch captured delta_final) model_final adapter_queries

  (* Exact score-only Listsort run/merge ties, as in legacy NB. These
     literals deliberately distinguish this policy from a stable sort. *)
  val ties : batch =
    {documents = [doc "empty" []],
     candidates = map (fn n => candidate n ("id-" ^ n) "empty" false)
       ["t0", "t1", "t2", "t3", "high"],
     observations = [observation "empty" ["id-high"] [] true]}
  val tie_baseline = N.compile ties
  val tie_model = N.empty tie_baseline
  val tie_pool = ["t3", "high", "t1", "t2", "high", "t0", "t3",
    "omitted-alias", "missing"]
  val _ = rank "cross-run heap ties and duplicate names" tie_model tie_pool
    [] 99 ["high", "high", "t0", "t3", "t1", "t2", "t3"]
  val _ = rank "run/merge ties at boundary" tie_model tie_pool [] 4
    ["high", "high", "t0", "t3"]
  val _ = rank "reverse caller tie order" tie_model
    ["t2", "t0", "t3", "t1"] [] 4 ["t2", "t0", "t3", "t1"]
  val _ = rank "distinct scores and identical A/T rows" initial
    ["P", "T", "B", "E", "A"] [(1, 1.0)] 99 ["A", "T", "B", "E", "P"]
  val _ = rank "tied capacity truncation" initial names [(1, 1.0)] 2 ["T", "A"]
  val _ = rank_prefixes "cached small tie pool" tie_model
    (N.names tie_baseline) [] [~1, 0, 1, 2, 3, 4, 5, 6]

  (* Many equal-score groups, alternating runs, long runs, and enough runs
     to exercise both directions of the binary merge counter around powers
     of two. Distinct empty proof documents set eight exact prior levels.
     Feature 91 occurs ONLY in a non-candidate document: a large absent
     penalty rounds distinct priors to equal TOTAL scores. Dropping common
     from rank's comparator would therefore fail this oracle. *)
  val levels = Vector.fromList [0, 3, 1, 7, 2, 0, 6, 1, 4, 5]
  fun level i = Vector.sub (levels, i mod Vector.length levels)
  fun rname i = "run-" ^ Int.toString i
  fun proofdoc j = "run-proof-" ^ Int.toString j
  val run_indices = List.tabulate (65, fn i => i)
  val run_batch : batch =
    {documents = doc "run-self" [] :: doc "run-absent" [91] ::
       List.tabulate (7, fn j => doc (proofdoc j) []),
     candidates = map (fn i =>
       candidate (rname i) ("id-" ^ rname i) "run-self" false) run_indices,
     observations = List.concat (map (fn i =>
       List.tabulate (level i, fn j =>
         observation (proofdoc j) ["id-" ^ rname i] [] true)) run_indices)}
  val run_baseline = N.compile run_batch
  val run_model = N.empty run_baseline
  val run_pool = N.names run_baseline
  val ascending = map rname (Listsort.sort
    (fn (i, j) => Int.compare (level i, level j)) run_indices)
  val interleaved = map rname
    (List.filter (fn i => i mod 2 = 0) run_indices @
     List.filter (fn i => i mod 2 = 1) run_indices)
  val run_pools = [run_pool, map (fn name => name) run_pool,
    rev run_pool, ascending, rev ascending, interleaved,
    run_pool @ rev run_pool,
    List.concat (map (fn name => [name, "unknown-alias", name]) run_pool),
    [], ["unknown-alias"], ["unknown-alias", "not-admitted"]]
  val run_queries = [[], [(91, 0.0)], [(91, 1.0)],
    [(91, 1.0E16)], [(91, ~1.0E16)],
    [(91, 1.0), (91, ~1.0), (999, 7.0)]]
  val capacities = [~3, 0, 1, 2, 3, 4, 7, 8, 9, 15, 16, 17,
    31, 32, 33, 63, 64, 65, 66, 129, 130, 131, 196]
  val lengths = [0, 1, 2, 3, 4, 7, 8, 9, 15, 16, 17,
    31, 32, 33, 63, 64, 65]
  val rounded = N.scores run_model
    {pool = run_pool, goal_features = [(91, 1.0E16)]}
  val _ = check "large common term really collapses distinct priors"
    (case rounded of
         (_, first) :: rest => List.all
           (fn (_, score) => Real.compare (first, score) = EQUAL) rest
       | [] => false)
  val _ = check "prior-only fixture really has distinct score levels"
    (case N.scores run_model {pool = run_pool, goal_features = []} of
         (_, first) :: rest => List.exists
           (fn (_, score) => Real.compare (first, score) <> EQUAL) rest
       | [] => false)
  val _ = List.app (fn query =>
    List.app (fn pool =>
      (rank_prefixes "adversarial complete pool" run_model pool query
         capacities;
       List.app (fn size =>
         rank_prefixes ("adversarial pool length " ^ Int.toString size)
           run_model (takeN size pool) query capacities) lengths)) run_pools)
    run_queries

  (* Each [high, low] block is ONE natural run. Every high (and every
     low) must emerge in reverse block order, even across the final stack
     collapse. This literal oracle does not compute run IDs or use a heap.
     Counts straddle binary carries and non-power-of-two final stacks. *)
  val _ = List.app (fn count =>
    let
      val blocks = List.tabulate (count, fn i =>
        (rname (10 * (i mod 7) + 2), rname (10 * (i mod 7))))
      val pool = List.concat (map (fn (high, low) => [high, low]) blocks)
      val wanted = map #1 (rev blocks) @ map #2 (rev blocks)
      val label = "literal reverse-run order " ^ Int.toString count
    in
      rank label run_model pool [] (length pool + 1) wanted;
      rank_prefixes label run_model pool []
        (count :: (count + 1) :: (length pool + 1) :: capacities)
    end) [1, 2, 3, 7, 8, 9, 15, 16, 17, 31, 32, 33, 63, 64, 65,
      127, 128, 129]

  (* Exhaust every short word over three score levels, including TWO
     distinct names at the bottom level. Unknown names inserted BETWEEN
     admitted positions must not introduce a run boundary. Every capacity
     from negative through beyond the admitted size is checked against the
     independent full Listsort oracle, not prefix_sort or the refined keys. *)
  fun exhaustive depth pool =
    let
      val size = length pool
      val filtered = "unknown-alias" :: List.concat
        (map (fn name => [name, "not-admitted"]) pool)
      val limits = ~1 :: List.tabulate (size + 2, fn i => i)
      val _ = List.app (fn query =>
        (rank_prefixes "exhaustive short pool" run_model pool query limits;
         rank_prefixes "exhaustive filtered short pool" run_model filtered
           query limits)) [[], [(91, 1.0E16)]]
    in if depth = 0 then () else List.app
      (fn name => exhaustive (depth - 1) (name :: pool))
      ["run-0", "run-5", "run-2", "run-1"] end
  val _ = exhaustive 5 []

  (* Fixed-seed, outcome-independent arbitrary pools: repetitions, several
     tie groups, missing/alias names, many run shapes and random cutoffs.
     No random source, timing, or expected result derived from rank itself. *)
  val random_state = ref 0w314159
  fun random bound =
    (random_state := Word.+ (Word.* (!random_state, 0w1664525),
       0w1013904223);
     Word.toInt (Word.mod (!random_state, Word.fromInt bound)))
  val _ = List.app (fn trial =>
    let
      val size = if trial < 4 then trial else random 260
      val pool = List.tabulate (size, fn _ =>
        let val i = random 75 in
          if i < 65 then rname i
          else if i mod 2 = 0 then "unknown-alias" else "missing"
        end)
      val limits = [~1, 0, 1, 2, 3, 7, 8, 9, 15, 16, 17, 31, 32, 33,
        size div 2, random (size + 1), size, size + 1, size + 100]
    in List.app (fn query =>
      rank_prefixes ("random repeated/filtered pool " ^ Int.toString trial)
        run_model pool query limits) run_queries end)
    (List.tabulate (192, fn i => i))
in
  ()
end
end
