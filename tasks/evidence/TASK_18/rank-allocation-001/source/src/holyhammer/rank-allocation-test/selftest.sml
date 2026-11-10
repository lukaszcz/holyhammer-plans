structure selftest = struct
open HolKernel aiLib testutils
structure N = hhNB
fun expect label truth = (tprint label;
  if truth then OK () else die ("FAILED: " ^ label))

(* Frozen ecb rank kernel: full immutable score vectors followed by the
   existing exact prefix sort. This preserves its nonfinite/error eligibility,
   which cannot be replaced by a generic total-order heap oracle. *)
fun legacy_rank shards (model as N.Model {baseline = N.Baseline
      {candidates,admitted_pool,admitted_indices,names,...},...})
    {pool,goal_features,n} =
  if n<=0 then [] else
  let
    val values = N.score_values_with_shards shards model goal_features
    val indices = if PolyML.pointerEq (pool,admitted_pool) then admitted_indices
      else List.mapPartial (fn name => Redblackmap.peek (names,name)) pool
    fun compare (a,b) = Real.compare
      (RealVector.sub (values,b),RealVector.sub (values,a))
  in map (fn i => #name (Vector.sub (candidates,i)))
       (N.prefix_sort n compare indices) end

fun same_real (a,b) =
  (Real.== (a,b) andalso Real.signBit a=Real.signBit b) orelse
  (Real.isNan a andalso Real.isNan b)
fun same_outcome left right =
  case (Exn.capture left (),Exn.capture right ()) of
      (Exn.Res a,Exn.Res b) => a=b
    | (Exn.Exn Interrupt,_) => raise Interrupt
    | (_,Exn.Exn Interrupt) => raise Interrupt
    | (Exn.Exn a,Exn.Exn b) => General.exnName a=General.exnName b
    | _ => false
fun doc identity features : N.document =
  {identity=identity,features=features}
fun candidate name identity document : N.candidate =
  {name=name,identity=identity,document=document,pure=false}
val documents = [doc "hot" [1,2],doc "cold" [2,3],doc "empty" []]
val small_baseline = N.compile
  {documents=documents,candidates=
     [candidate "a" "ia" "hot",candidate "alias-a" "ix" "hot",
      candidate "b" "ib" "cold",candidate "empty" "ie" "empty"],
   observations=[]}
val small = N.empty small_baseline
val attached = N.attach small_baseline
  {documents=[doc "proof" [1,3]],observations=
    [{document="proof",premises=["ia","ib"],effective=[],active=true}]}
val queries = [[],[(1,1.0)],[(3,~2.0),(1,0.5)],[(2,0.0)],
  [(1,1.0),(1,~1.0)],[(777,Real.posInf)],[(1,Real.posInf)],
  [(2,Real.posInf)],[(1,Real.posInf),(1,Real.negInf)]]
fun check_arrays model = List.all (fn shards => List.all (fn query =>
  let
    val vector = N.score_values_with_shards shards model query
    val array = N.score_array_with_shards shards model query
  in RealVector.length vector=RealArray.length array andalso
     RealVector.foldli (fn (i,x,yes) =>
       yes andalso same_real (x,RealArray.sub (array,i))) true vector end)
  queries) [2,4]
fun check_rank model pools queries counts = List.all (fn shards =>
  List.all (fn pool => List.all (fn query => List.all (fn n =>
    let val args = {pool=pool,goal_features=query,n=n}
    in same_outcome (fn () => legacy_rank shards model args)
         (fn () => N.rank_with_shards shards model args) end) counts) queries)
    pools) [2,4]
val _ = expect "NB array scores exactly match immutable diagnostics"
  (check_arrays small andalso check_arrays attached)
val _ = expect "NB rank keeps vector-kernel aliases/ties/errors/nonfinite rules"
  (List.all (fn model => check_rank model
    [N.names small_baseline,["missing","b","a","alias-a","a","empty"]]
    queries [~1,0,1,2,9]) [small,attached])

(* More than 8192 rows enters the production numeric shard branches when
   this runtime has four physical processors. Equal-score rows stress ties. *)
val large_candidates = List.tabulate (8193,fn i =>
  candidate ("row" ^ Int.toString i) ("identity" ^ Int.toString i)
    (if i mod 2=0 then "hot" else "cold"))
val large_baseline = N.compile
  {documents=documents,candidates=large_candidates,observations=[]}
val large = N.empty large_baseline
val large_names = N.names large_baseline
val _ = expect "NB disjoint shard writes retain every original score cell"
  (check_arrays large)
val _ = expect "NB two/four shard ranking preserves original bounded-sort order"
  (check_rank large
    [large_names,rev large_names,["missing","row1","row0","row1","row8"]]
    [[],[(1,1.0)]] [0,1,3,31,8200])
val _ = let
  val N.Model {baseline,df,population,rows,weighted_negative} = large
  val last = Vector.length rows-1
  val poisoned_rows = Vector.mapi (fn (i,row) =>
    if i<>last then row else
      {row= #row row,positive=RealVector.fromList [],
       negative= #negative row,prior= #prior row}) rows
  val poisoned = N.Model {baseline=baseline,df=df,population=population,
    rows=poisoned_rows,weighted_negative=weighted_negative}
  val args = {pool=["row1"],goal_features=[(1,1.0)],n=1}
  fun rejected f = case Exn.capture f () of
      Exn.Exn Subscript => true | Exn.Exn Interrupt => raise Interrupt
    | _ => false
  in expect "NB still scores malformed rows outside the selected pool"
    (List.all (fn shards =>
      rejected (fn () => legacy_rank shards poisoned args) andalso
      rejected (fn () => N.rank_with_shards shards poisoned args)) [2,4])
  end
val _ = let
  val query_a = [(1,1.0)]
  val query_b = [(3,~2.0)]
  fun args query = {pool=large_names,goal_features=query,n=31}
  val (left,right) = smlParallel.fork_join
    (fn () => N.rank_two_shards large (args query_a))
    (fn () => N.rank_two_shards large (args query_b))
  in expect "concurrent NB ranks own independent request arrays"
    (left=legacy_rank 2 large (args query_a) andalso
     right=legacy_rank 2 large (args query_b)) end
val _ = let
  val processors = case Thread.numPhysicalProcessors () of
      SOME n => n | NONE => Thread.numProcessors ()
  val completed = Array.array (4,false)
  exception FirstShard
  fun range first size = if first=0 then raise FirstShard
    else Array.update (completed,first div 2048,true)
  val rejected = case Exn.capture (fn () => N.score_ranges_with_shards
      4 8192 range (fn _ => ()) (fn _ => ())) () of
        Exn.Exn FirstShard => true
      | Exn.Exn Interrupt => raise Interrupt | _ => false
  val joined = processors<4 orelse
    List.all (fn i => Array.sub (completed,i)) [1,2,3]
  val _ = print ("NB numeric shard coverage: processors=" ^
    Int.toString processors ^ "\n")
  in expect "NB range runner joins started siblings before a score failure"
    (rejected andalso joined) end

val _ = hhNBSelftest.run expect
val _ = print "NB allocation and existing semantic fixtures complete\n"
end
