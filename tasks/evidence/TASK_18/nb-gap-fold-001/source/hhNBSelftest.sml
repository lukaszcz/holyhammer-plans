(* Independent, bounded NB semantic oracles. No ATP, files, clocks, public
   dispatch, theory mutation or legacy learner. Like hhMePoSelftest, the
   caller supplies the usual testutils tprint/OK/die assertion callback.
   Expected counts enumerate batch membership, not sparse adjustments;
   expected scores use those counts, never hhNB.counts/score_parts/scores. *)
structure hhNBSelftest : sig
  val run : (string -> bool -> unit) -> unit
  val run_gaps : (hhNB.model -> (int * real) list -> string ->
    hhNB.score_parts option) -> (string -> bool -> unit) -> unit
  val run_rounding : (hhNB.model -> (int * real) list -> string ->
    hhNB.score_parts option) -> (hhNB.model -> (int * real) list -> string ->
    hhNB.score_parts option) -> (string -> bool -> unit) -> unit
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

(* Exact pre-hoist arithmetic, expressed as independent relational folds.
   Each accumulator visits its ascending feature subsequence; no production
   query preparation, merge, row scorer, or ranking helper is used. *)
fun legacy_formula ({population, df, rows} : oracle) query name =
  case lookup name rows of NONE => NONE
    | SOME ({total, frequencies} : N.counts) =>
      let
        val t = Real.fromInt total
        fun idf f = Math.ln (Real.fromInt population) -
          Math.ln (Real.fromInt (valOf (lookup f df)))
        fun query_weight f =
          case List.filter (fn (g, _) => f = g) query of
              [] => NONE
            | (_, first) :: rest => SOME
                (foldl (fn ((_, w), sum) => sum + w) first rest)
        val prepared = List.mapPartial (fn (f, _) =>
          Option.map (fn w => (f, w)) (query_weight f)) df
        val positive = foldl (fn ((f, w), sum) =>
          case lookup f frequencies of NONE => sum
            | SOME count => sum + w * idf f *
                Math.ln (5.0 * Real.fromInt count / t)) 0.0 prepared
        val absent = foldl (fn ((f, w), sum) =>
          if Option.isSome (lookup f frequencies) then sum
          else sum + w * idf f * ~18.0) 0.0 prepared
        val negative = 0.2 * foldl (fn ((f, count), sum) =>
          if Option.isSome (query_weight f) then sum else
            sum + idf f * Math.ln
              (1.0 - Real.fromInt (count - 1) / t)) 0.0 frequencies
        val prior = 30.0 * Math.ln t
      in SOME {prior = prior, positive = positive, absent = absent,
           negative = negative, total = prior + positive + absent + negative}
           : N.score_parts option end

(* Frozen old merge: coefficients are independently rebuilt from batch
   counts/DF, not production models, projections, prefix or query helpers. *)
fun merge_formula ({population,df,rows} : oracle) query name =
  case lookup name rows of NONE => NONE
    | SOME ({total,frequencies} : N.counts) => let
        val cells=Vector.fromList frequencies
        val t=Real.fromInt total
        fun idf f=Math.ln(Real.fromInt population)-
          Math.ln(Real.fromInt(valOf(lookup f df)))
        fun query_weight f=case List.filter(fn(g,_)=>f=g) query of
            []=>NONE
          | (_,first)::rest=>SOME
              (foldl(fn((_,w),sum)=>sum+w) first rest)
        val prepared=List.mapPartial(fn(f,_)=>
          Option.map(fn w=>let val weighted=w*idf f
            in (f,weighted,weighted* ~18.0) end) (query_weight f)) df
        fun positive j=let val (_,n)=Vector.sub(cells,j)
          in Math.ln(5.0*Real.fromInt n/t) end
        fun negative j=let val (f,n)=Vector.sub(cells,j)
          in idf f*Math.ln(1.0-Real.fromInt(n-1)/t) end
        val size=Vector.length cells
        val prior=30.0*Math.ln t
        fun finish pos absent neg = let val negative=0.2*neg
          in {prior=prior,positive=pos,absent=absent,negative=negative,
              total=prior+pos+absent+negative}:N.score_parts end
        fun loop ([],j,pos,absent,neg)=
              if j=size then finish pos absent neg else
                loop([],j+1,pos,absent,neg+negative j)
          | loop(rest as (f,weighted,missing)::tail,j,pos,absent,neg)=
              if j=size then loop(tail,j,pos,absent+missing,neg) else
                case Int.compare(f,#1(Vector.sub(cells,j))) of
                    LESS=>loop(tail,j,pos,absent+missing,neg)
                  | EQUAL=>loop(tail,j+1,pos+weighted*positive j,absent,neg)
                  | GREATER=>loop(rest,j+1,pos,absent,neg+negative j)
      in SOME(loop(prepared,0,0.0,0.0,0.0)) end

fun bit_parts (a:N.score_parts,b:N.score_parts) =
  ListPair.allEq(fn(x,y)=>PackRealBig.toBytes x=PackRealBig.toBytes y)
    ([#prior a,#positive a,#absent a,#negative a,#total a],
     [#prior b,#positive b,#absent b,#negative b,#total b])

fun exact_real (x, y) = Real.== (x, y) orelse
  (Real.isNan x andalso Real.isNan y)
fun exact_parts (a : N.score_parts, b : N.score_parts) =
  ListPair.allEq exact_real
    ([#prior a, #positive a, #absent a, #negative a, #total a],
     [#prior b, #positive b, #absent b, #negative b, #total b])

fun close x y = Real.isFinite x andalso Real.isFinite y andalso
  Real.abs (x - y) <= 1.0E~10 * Real.max (1.0, Real.abs x)
fun close_parts (a : N.score_parts, b : N.score_parts) =
  close (#prior a) (#prior b) andalso
  close (#positive a) (#positive b) andalso
  close (#absent a) (#absent b) andalso
  close (#negative a) (#negative b) andalso close (#total a) (#total b)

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
          check (label ^ " exact pre-hoist accumulator oracle")
            (List.all (fn name =>
              case (legacy_formula oracle query name,
                    N.score_parts model query name) of
                  (SOME a, SOME b) => exact_parts (a, b) | _ => false) names);
          check (label ^ " production scores/order/duplicate pool")
            (ListPair.allEq (fn ((a, x), (b, y)) => a = b andalso close x y)
              (wanted, actual))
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
  val generated_queries = List.tabulate (70, fn seed =>
    List.tabulate (seed mod 13, fn i =>
      ((seed + i * 3) mod 7,
       Real.fromInt ((seed * 5 + i * 7) mod 19 - 9) / 4.0)))
  val queries = queries @ generated_queries
  val _ = check "nonfinite products retain prior branch behavior"
    (List.all (fn query => List.all (fn name =>
      case (legacy_formula (batch_oracle base) query name,
            N.score_parts initial query name) of
          (SOME a, SOME b) => exact_parts (a, b) | _ => false) names)
      [[(1, Real.posInf)], [(1, Real.negInf), (4, 0.0)],
       [(1, Real.posInf), (1, Real.negInf)],
       [(777, Real.posInf)], [(1, Real.maxFinite), (4, Real.maxFinite)]])
  (* Long exact-negative prefixes, disjoint known query keys, the first
     match at each boundary, multiple matches and missing query tails. *)
  val prefix_features=List.tabulate(129,fn i=>2*i-130)
  val prefix_batch : batch =
    {documents=[doc "long" prefix_features,
       doc "support" (~10000::10000::List.tabulate(130,fn i=>2*i-131)),
       doc "empty" [],doc "ends" [~130,126]],
     candidates=[candidate "long" "long" "long" false,
       candidate "alias" "alias" "long" false,
       candidate "empty" "empty" "empty" false,
       candidate "ends" "ends" "ends" false],observations=[]}
  val prefix_baseline=N.compile prefix_batch
  val prefix_model=N.empty prefix_baseline
  val prefix_oracle=batch_oracle prefix_batch
  val prefix_names=N.names prefix_baseline
  val prefix_queries=[[],[(~131,1.0),(125,~0.5)],[(~130,0.0)],
    [(0,1.0)],[(126,1.0)],[(~10000,1.0),(126,2.0),(10000,~1.0)],
    [(~10000,0.5),(~128,1.0),(126,~2.0),(10000,0.25)],
    [(126,~0.0),(126,0.0),(10000,~0.0)],
    [(~10000,Real.maxFinite),(126,1.0),(10000,~Real.maxFinite)],
    [(~131,Real.posInf)],[(126,Real.posInf)],
    [(126,Real.posInf),(126,Real.negInf)],
    [(987654321,Real.posInf)],[(~10000,Real.negInf),(126,0.0)]]
  val prefix_queries=prefix_queries @ List.tabulate(40,fn seed=>
    List.tabulate(seed mod 11,fn j=>
      (seed*7+j*13-150,Real.fromInt((seed+j*5) mod 17-8)/8.0)))
  val _=List.app(fn(i,query)=>
    check ("exact old merge prefix/no-match bits "^Int.toString i)
      (List.all(fn name=>case
          (merge_formula prefix_oracle query name,
           N.score_parts prefix_model query name) of
          (SOME old,SOME actual)=>bit_parts(old,actual) | _=>false)
        prefix_names))
    (ListPair.zip(List.tabulate(length prefix_queries,fn i=>i),
      prefix_queries))
  val _=check "prefix matches retain all-row scores, aliases and tie order"
    (List.all(fn query=>let
      val pool=["missing","alias","empty","long","alias","ends"]
      val expected=List.mapPartial(fn name=>Option.map
        (fn p=>(name,#total p)) (merge_formula prefix_oracle query name)) pool
      val actual=N.scores prefix_model {pool=pool,goal_features=query}
    in ListPair.allEq(fn((n,x),(m,y))=>n=m andalso
      PackRealBig.toBytes x=PackRealBig.toBytes y) (expected,actual) end)
      prefix_queries)
  val _ = equal "admission order" names (N.names baseline)
  val _ = verify "baseline" base initial queries
  (* Compare the canonical baseline pool to a distinct but equal list.  The
     latter exercises generic name lookup, including tie and prefix order. *)
  val canonical = N.names baseline
  val equal_copy = map (fn name => name) canonical
  val _ = check "canonical pool equals independent generic pool"
    (not (PolyML.pointerEq (canonical, equal_copy)) andalso
     List.all (fn query => List.all (fn n =>
       N.rank initial {pool = canonical, goal_features = query, n = n} =
       N.rank initial {pool = equal_copy, goal_features = query, n = n})
       [1, 2, 5, 9]) queries)
  val ties = N.empty (N.compile
    {documents = [doc "d" []],
     candidates = [candidate "E" "ie" "d" false,
                   candidate "T" "it" "d" false], observations = []})
  val _ = rank "generic reordered tie keeps source order" ties
    ["E", "T"] [] 2 ["E", "T"]
  val _ = rank "generic duplicate tie retains repeats" ties
    ["T", "E", "T"] [] 3 ["T", "E", "T"]
  val _ = rank "generic subset and unknown filtering" ties
    ["missing", "T", "E"] [] 3 ["T", "E"]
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

  (* Exercise the real saved/anonymous delta boundary. *)
  val a = arithmeticTheory.ADD_CLAUSES
  val b = arithmeticTheory.MULT_CLAUSES
  val an = "arithmeticTheory.ADD_CLAUSES"
  val bn = "arithmeticTheory.MULT_CLAUSES"
  val alias = "fixtureTheory.alias"
  val outside = "arithmeticTheory.ADD_ASSOC"
  val facts = [(an, a), (bn, b), (alias, a),
               (outside, arithmeticTheory.ADD_ASSOC)]
  fun ctx key = D.context {environment = Context.snapshot (),
    compatibility = key, schema = "test-features", facts = facts}
  val context = ctx "NB-capture-A"
  fun fs th = mlFeature.sfea_of_goal true (dest_thm th)
  fun row (name, th) = (name, ints (map aiLib.hash_string (fs th)))
  val rows = map row [(an, a), (bn, b)]
  fun library c = hhNBData.make {context = c, rows = rows, facts = facts,
                                 definitions = [an, bn, alias]}
  val lib = library context
  val baseline_model = hhNBData.empty lib
  fun observe subject dependencies = case D.human context
    {subject = subject, theorem = a, features = fs a,
     dependencies = SOME dependencies, original_count = length dependencies,
     definition = false, provenance = "fixture"} of
        D.Verified result => result
      | D.Unverified _ => raise Fail "NB fixture rejected"
  fun add state observation = #state (D.add
    {epoch = D.epoch state, observation = observation} state)
  val anonymous = observe D.Anonymous [alias, an]
  val saved = observe (D.Saved an) [an]
  val saved_alias = observe (D.Saved alias) [alias]
  val unknown = observe D.Anonymous [an, outside]
  val s0 = D.empty context
  val s1 = add s0 anonymous
  val s2 = add (add (add s1 saved) saved_alias) unknown
  val after = hhNBData.attach lib s2
  fun compare_attach label library state =
    let
      val view = #state (D.recontext (hhNBData.context library) state)
      val fast = hhNBData.attach library state
      val slow = N.attach (hhNBData.baseline library)
        {documents = D.document_entries view,
         observations = D.observation_entries view}
      val features = ints (List.concat (map #2 rows) @
        map #1 (#frequencies (D.document_counts view)))
      val names = N.names (hhNBData.baseline library)
      val query = map (fn f => (f, 1.0)) (List.take (features,
        Int.min (8, length features)))
    in check label
      (N.population fast = N.population slow andalso
       List.all (fn f => N.document_frequency fast f =
         N.document_frequency slow f) features andalso
       List.all (fn name => N.counts fast name = N.counts slow name) names
       andalso N.rank fast {pool = names, goal_features = query, n = 10} =
         N.rank slow {pool = names, goal_features = query, n = 10}) end
  val same_view = D.recontext context s2
  val _ = check "same context reuses immutable delta"
    (PolyML.pointerEq (#state same_view, s2) andalso
     #work same_view = {observations = 0, premises = 0, cells = 0,
                        features = 0, library = 0})
  val _ = compare_attach "aggregated counts match replay with alias/unknown"
    lib s2
  val _ = check "distinct saved binding identities"
    (D.fact_identity context an <> D.fact_identity context alias)
  val _ = equal "anonymous and saved aliases are separate documents" 4
    (N.population after)
  val _ = equal "alias premises target admitted candidate once" 1003
    (#total (valOf (N.counts after an)))
  val _ = check "attachment keeps baseline"
    (N.same_baseline (baseline_model, after))
  val duplicate = D.add {epoch = D.epoch s2, observation = anonymous} s2
  val _ = check "duplicate evidence is not retrained"
    (#outcome duplicate = D.Duplicate andalso
     N.counts (hhNBData.attach lib (#state duplicate)) an = N.counts after an)
  val reset = #state (D.reset s2)
  val _ = equal "reset restores baseline counts" (N.counts baseline_model an)
    (N.counts (hhNBData.attach lib reset) an)
  val other = library (ctx "NB-capture-B")
  val _ = equal "incompatible evidence stays inactive"
    (N.population (hhNBData.empty other))
    (N.population (hhNBData.attach other s2))
  val _ = compare_attach "recontexted counts match replay" other s2
  val mismatch = [(an, b), (bn, b), (alias, a)]
  val _ = check "mismatched captured theorem is rejected"
    ((hhNBData.make {context = context, rows = rows, facts = mismatch,
                     definitions = []}; false) handle HOL_ERR _ => true)
  (* The same saved proof already present in baseline counts once, while
     an anonymous proof of that goal is a different observation. *)
  val source = CONJ a b
  val sn = "fixtureTheory.source"
  val facts2 = facts @ [(sn, source)]
  val context2 = D.context {environment = Context.snapshot (),
    compatibility = "NB-overlap", schema = "test-features", facts = facts2}
  val lib2 = hhNBData.make {context = context2,
    rows = rows @ [row (sn, source)], facts = facts2,
    definitions = [an, bn, alias]}
  val baseline2 = hhNBData.empty lib2
  fun source_observation subject = case D.human context2
    {subject = subject, theorem = source, features = fs source,
     dependencies = SOME [an, bn], original_count = 2,
     definition = false, provenance = "overlap"} of
        D.Verified result => result
      | D.Unverified _ => raise Fail "NB overlap fixture rejected"
  val saved_state = add (D.empty context2) (source_observation (D.Saved sn))
  val saved_model = hhNBData.attach lib2 saved_state
  val _ = compare_attach "baseline duplicate counts match replay"
    lib2 saved_state
  val _ = equal "saved baseline proof is not counted twice"
    (N.counts baseline2 an) (N.counts saved_model an)
  val anonymous_state = add saved_state (source_observation D.Anonymous)
  val anonymous_model = hhNBData.attach lib2 anonymous_state
  val _ = equal "anonymous proof of saved statement adds a use"
    (1 + #total (valOf (N.counts baseline2 an)))
    (#total (valOf (N.counts anonymous_model an)))

  (* Exact score-only Listsort run/merge ties, as in legacy NB. These
     literals deliberately distinguish this policy from a stable sort. *)
  val ties : batch =
    {documents = [doc "empty" []],
     candidates = map (fn n => candidate n ("id-" ^ n) "empty" false)
       ["t0", "t1", "t2", "t3", "high"],
     observations = [observation "empty" ["id-high"] [] true]}
  val tie_model = N.empty (N.compile ties)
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
in
  ()
end

(* The isolated harness supplies the frozen pre-prefix query over the very
   same built cells. Worker coefficient/projection modes are not assumed. *)
fun run_rounding original unguarded expect = let
  val witness=ref false
  fun bytes x=String.concat(map(fn w=>StringCvt.padLeft #"0" 2
    (Int.fmt StringCvt.HEX(Word8.toInt w)))
      (Word8Vector.foldr (op ::) [] (PackRealBig.toBytes x)))
  fun record name (old:N.score_parts) (bad:N.score_parts) =
    if !witness orelse not(List.all Real.isFinite
        [#prior old,#positive old,#absent old,#negative old,#total old])
      orelse bit_parts(old,bad) then () else
      (witness:=true;print("NB_ROUNDING_WITNESS finite=true name="^name^
        " old_negative="^bytes(#negative old)^
        " unguarded_negative="^bytes(#negative bad)^"\n"))
  fun check label value=expect ("NB rounding: "^label) value
  fun with_mode mode action =
    Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
      (fn attributes=>let
        val prior=IEEEReal.getRoundingMode()
        val _=IEEEReal.setRoundingMode mode
        val result=Exn.capture(fn()=>Thread_Attributes.with_attributes
          attributes (fn _=>action()))()
        val _=IEEEReal.setRoundingMode prior
      in Exn.release result end)
  val modes=[IEEEReal.TO_NEAREST,IEEEReal.TO_NEGINF,
    IEEEReal.TO_POSINF,IEEEReal.TO_ZERO]
  val documents=[{identity="a",features=[1,2,3,4]},
    {identity="b",features=[2,4]}, {identity="e",features=[]}]
  val candidates=map(fn(name,document)=>{name=name,identity=name,
    document=document,pure=false})[("a","a"),("alias","a"),
      ("b","b"),("e","e")]
  fun build ()=N.compile {documents=documents,candidates=candidates,
    observations=[]}
  val names=map #name candidates
  val queries=[[],[(4,1.0)],[(1,0.0),(4,~1.0)],
    [(1,1.0E16),(2,~1.0E16),(3,1.0)],
    [(1,Real.posInf),(4,0.0)],[(1,Real.posInf),(1,Real.negInf)]]
  fun same model=List.all(fn query=>
    List.all(fn name=>case(original model query name,
      N.score_parts model query name)of
        (SOME old,SOME actual)=>
          (case unguarded model query name of SOME bad=>record name old bad
             |NONE=>raise Fail "missing unguarded row";
           bit_parts(old,actual))|_=>false)names andalso
    let val expected=map(fn name=>(name,
          #total(valOf(original model query name))))names
        val actual=N.scores model {pool=names,goal_features=query}
    in ListPair.allEq(fn((n,x),(m,y))=>n=m andalso
      PackRealBig.toBytes x=PackRealBig.toBytes y)(expected,actual)end)queries
  val _=check "nearest build, all four query modes use old built cells"
    (with_mode IEEEReal.TO_NEAREST(fn()=>let val model=N.empty(build())
      in List.all(fn mode=>with_mode mode(fn()=>same model))modes end))
  val _=check "all build modes retain nearest-query old fold"
    (List.all(fn mode=>with_mode mode(fn()=>let val model=N.empty(build())
      in with_mode IEEEReal.TO_NEAREST(fn()=>same model)end))modes)
  val _=check "attachment projection and query modes preserve old fold"
    (with_mode IEEEReal.TO_NEAREST(fn()=>let val baseline=build()
      in List.all(fn mode=>with_mode mode(fn()=>let
        val model=N.attach baseline
          {documents=[{identity="new",features=[]}],observations=[]}
      in List.all(fn query=>with_mode query(fn()=>same model))modes end))
        modes end))
  val _=check "prior unguarded prefix diverges on a finite cross-mode case"
    (!witness)
  val _=check "test failure restores original rounding mode"
    (let val prior=IEEEReal.getRoundingMode()
         val result=Exn.capture(fn()=>with_mode IEEEReal.TO_POSINF
           (fn()=>raise Fail "rounding restore probe"))()
     in IEEEReal.getRoundingMode()=prior andalso
       (case result of Exn.Exn(Fail "rounding restore probe")=>true
         |_=>false)end)
in () end

(* Match locations may be sought, but every accumulator still follows the
   frozen merge's exact operations over the same already projected cells. *)
fun run_gaps original expect = let
  fun check label value=expect ("NB gaps: "^label) value
  fun with_mode mode action =
    Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
      (fn attributes=>let
        val prior=IEEEReal.getRoundingMode()
        val _=IEEEReal.setRoundingMode mode
        val result=Exn.capture(fn()=>Thread_Attributes.with_attributes
          attributes (fn _=>action()))()
        val _=IEEEReal.setRoundingMode prior
      in Exn.release result end)
  val modes=[IEEEReal.TO_NEAREST,IEEEReal.TO_NEGINF,
    IEEEReal.TO_POSINF,IEEEReal.TO_ZERO]
  val evens=List.tabulate(129,fn i=>2*i)
  val documents=[{identity="long",features=evens},
    {identity="support",features= ~1::259::List.tabulate(129,fn i=>2*i+1)},
    {identity="uses-a",features=List.tabulate(65,fn i=>4*i)},
    {identity="uses-b",features=evens},
    {identity="ends",features=[0,256]},{identity="empty",features=[]}]
  val candidates=map(fn(name,identity,document)=>
    {name=name,identity=identity,document=document,pure=false})
    [("long","long","long"),("alias","alias","long"),
     ("ends","ends","ends"),("empty","empty","empty")]
  val observations=map(fn document=>
    {document=document,premises=["long","alias"],
     effective=["long","alias"],active=true})["uses-a","uses-b"]
  val pool=["missing","alias","empty","long","alias","ends"]
  val queries=[[],[(0,1.0)],[(256,1.0)],[(~1,1.0),(259,~0.5)],
    [(0,1.0),(1,~0.5),(64,2.0),(65,0.25),(256,~1.0),(259,0.5)],
    [(0,~0.0),(0,0.0),(128,1.0),(256,~1.0)],
    [(0,1.0E16),(64,~1.0E16),(256,1.0)],
    [(0,Real.maxFinite),(256,Real.maxFinite)],
    [(0,Real.posInf),(128,0.0),(256,Real.negInf)],
    [(0,Real.posInf),(0,Real.negInf)],
    List.tabulate(260,fn i=>(i-1,Real.fromInt(i mod 5-2)/4.0))] @
    List.tabulate(24,fn seed=>List.tabulate(seed mod 17+1,fn j=>
      ((seed*7+j*29) mod 262-1,
       Real.fromInt((seed+j*5) mod 19-9)/8.0)))
  fun expected model query=List.mapPartial(fn name=>Option.map
    (fn p=>(name,#total p)) (original model query name)) pool
  fun same_result (Exn.Res a,Exn.Res b)=a=b
    | same_result (Exn.Exn a,Exn.Exn b)=General.exnName a=General.exnName b
    | same_result _=false
  fun test_mode mode=with_mode mode(fn()=>let
    val baseline=N.compile {documents=documents,candidates=candidates,
      observations=observations}
    val model=N.empty baseline
    val names=N.names baseline
    val _=check "interleaved gaps preserve all five old bit patterns"
      (List.all(fn query=>List.all(fn name=>
        bit_parts(valOf(original model query name),
          valOf(N.score_parts model query name)))names)queries)
    val _=check "public scores preserve aliases, duplicates and all bits"
      (List.all(fn query=>ListPair.allEq(fn((n,x),(m,y))=>n=m andalso
        PackRealBig.toBytes x=PackRealBig.toBytes y)
        (expected model query,N.scores model
          {pool=pool,goal_features=query}))queries)
    val _=check "old sort ties, nonfinite errors and both rankers agree"
      (List.all(fn query=>List.all(fn n=>let
        val wanted=Exn.capture(fn()=>map #1
          (List.take(Listsort.sort(fn((_,a),(_,b))=>Real.compare(b,a))
            (expected model query),Int.min(n,length(expected model query)))))()
        fun actual rank=Exn.capture(fn()=>rank model
          {pool=pool,goal_features=query,n=n})()
      in same_result(wanted,actual N.rank) andalso
        same_result(wanted,actual N.rank_two_shards)end)[1,3,9])queries)
    val negative= #negative(valOf(original model [(0,1.0)] "long"))
  in check "real negative gaps retain nonzero contribution"
    (Real.isFinite negative andalso not(Real.==(negative,0.0))) end)
  val _=List.app test_mode modes
in () end
end
