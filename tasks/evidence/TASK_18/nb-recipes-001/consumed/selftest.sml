structure selftest = struct
open HolKernel aiLib testutils
structure N = hhNB
fun expect label truth = (tprint label;
  if truth then OK () else die ("FAILED: " ^ label))

(* Frozen ecb rank kernel: full immutable score vectors followed by the
   existing exact prefix sort. This preserves its nonfinite/error eligibility,
   which cannot be replaced by a generic total-order heap oracle. *)
(* Frozen pre-interning arithmetic over every original candidate row.
   Only the immutable negative-vector lookup follows its new class routing.
   Unlike production scoring, equal recipes are deliberately recomputed. *)
fun legacy_values shards
      (model as N.Model {rows,row_classes,weighted_negative,...}) goal =
  let
    val prepared=map (fn(f,w,idf)=>let val weighted=w*idf
      in (f,weighted,weighted* ~18.0) end) (N.prepare model goal)
    fun score i = let
      val {row={frequencies={keys,...},...},positive,prior,...}=
        Vector.sub(rows,i)
      val negatives=Vector.sub(weighted_negative,Vector.sub(row_classes,i))
      val size=Vector.length keys
      fun loop ([],j,pos,absent,neg)=
            if j=size then prior+pos+absent+0.2*neg
            else loop([],j+1,pos,absent,neg+RealVector.sub(negatives,j))
        | loop(rest as (f,weighted,missing)::tail,j,pos,absent,neg)=
            if j=size then loop(tail,j,pos,absent+missing,neg)
            else case Int.compare(f,Vector.sub(keys,j)) of
              LESS=>loop(tail,j,pos,absent+missing,neg)
            | EQUAL=>loop(tail,j+1,
                pos+weighted*RealVector.sub(positive,j),absent,neg)
            | GREATER=>loop(rest,j+1,pos,absent,
                neg+RealVector.sub(negatives,j))
    in loop(prepared,0,0.0,0.0,0.0) end
    fun range first size=RealVector.tabulate(size,fn i=>score(first+i))
  in N.score_ranges_with_shards shards (Vector.length rows) range
    (fn(a,b)=>RealVector.concat[a,b])
    (fn(a,b,c,d)=>RealVector.concat[a,b,c,d]) end

fun legacy_rank shards (model as N.Model {baseline = N.Baseline
      {candidates,admitted_pool,admitted_indices,names,...},...})
    {pool,goal_features,n} =
  if n<=0 then [] else
  let
    val values = legacy_values shards model goal_features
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
    val expected = legacy_values shards model query
    val vector = N.score_values_with_shards shards model query
    val array = N.score_array_with_shards shards model query
  in RealVector.length vector=RealVector.length expected andalso
     RealVector.foldli (fn(i,x,yes)=>
       yes andalso same_real(x,RealVector.sub(expected,i))) true vector
     andalso RealVector.length vector=RealArray.length array andalso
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

(* More than8192 candidate rows expand two shared scoring classes.
   Equal-score aliases still stress the original candidate-order ties. *)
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
  val N.Model {baseline,df,population,rows,classes,row_classes,
    weighted_negative} = large
  val last = Vector.sub(row_classes,Vector.length rows-1)
  (* Poison the authoritative class belonging to the unselected last row.
     All of its original aliases now expose that same malformed recipe. *)
  val poisoned_classes = Vector.mapi (fn (i,row) =>
    if i<>last then row else
      {row= #row row,positive=RealVector.fromList [],
       negative= #negative row,prior= #prior row}) classes
  val poisoned_rows=Vector.map (fn i=>Vector.sub(poisoned_classes,i))
    row_classes
  val poisoned = N.Model {baseline=baseline,df=df,population=population,
    rows=poisoned_rows,classes=poisoned_classes,row_classes=row_classes,
    weighted_negative=weighted_negative}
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

(* Distinct recipes also cross the production scoring-class shard boundary;
   candidate cardinality alone must no longer claim that coverage. *)
val distinct_documents=List.tabulate(8193,fn i=>
  doc ("doc"^Int.toString i) [i])
val distinct_candidates=List.tabulate(8193,fn i=>
  candidate ("name"^Int.toString i) ("fact"^Int.toString i)
    ("doc"^Int.toString i))
val distinct_model=N.empty(N.compile{documents=distinct_documents,
  candidates=distinct_candidates,observations=[]})
val distinct_pool=map #name distinct_candidates
val _=expect "NB distinct recipes exercise joined two/four scoring shards"
  (check_arrays distinct_model andalso
   check_rank distinct_model [distinct_pool,rev distinct_pool]
     [[],[(1,1.0),(7000,~2.0)]] [1,31])
fun class_count (N.Model {classes,...})=Vector.length classes
fun same_class (N.Model {row_classes,...}) a b =
  Vector.sub(row_classes,a)=Vector.sub(row_classes,b)
val joined=N.attach small_baseline
  {documents=[doc "proof" [1,3]],observations=
    [{document="proof",premises=["ia","ix"],effective=[],active=true}]}
val _=expect "NB exact recipes share, split and rejoin without merging facts"
  (class_count small=3 andalso same_class small 0 1 andalso
   class_count attached=4 andalso not(same_class attached 0 1) andalso
   class_count joined=3 andalso same_class joined 0 1 andalso
   length(N.names small_baseline)=4 andalso
   N.counts joined "a"=N.counts joined "alias-a" andalso
   N.counts small "a"=N.counts small "alias-a")
val _=let
  val N.Model {rows,...}=small
  val first= #row(Vector.sub(rows,0))
  val distinct={total=1001,frequencies= #frequencies first}:N.row
  val different={total= #total first,frequencies=
    {keys=Vector.fromList[1,2],counts=Vector.fromList[999,1000]}}:N.row
  val raw=Vector.fromList[first,first,distinct,different,
    #row(Vector.sub(rows,2)),#row(Vector.sub(rows,3))]
  val {indices,sources}=N.partition_recipes (fn _=>0w0)
    (Vector.fromList[]) raw
  in expect "NB recipe hash collisions retain exact totals keys and counts"
    (Vector.foldr op:: [] indices=[0,0,1,2,3,4] andalso
     Vector.length sources=5) end
val _=let
  val N.Model {rows=before_rows,weighted_negative=before_neg,
    row_classes=before_ids,...}=small
  val N.Model {rows=after_rows,weighted_negative=after_neg,
    row_classes=after_ids,...}=joined
  val old=Vector.sub(before_neg,Vector.sub(before_ids,2))
  val fresh=Vector.sub(after_neg,Vector.sub(after_ids,2))
  in expect "NB attach reuses exact logs but projects the current model DF"
    (PolyML.pointerEq(Vector.sub(before_rows,2),Vector.sub(after_rows,2))
     andalso not(same_real(RealVector.sub(old,0),RealVector.sub(fresh,0)))
     andalso check_arrays joined) end
val _=let
  val hits=ref 0
  exception SuppliedFailure
  val result=Exn.capture(fn()=>N.attach_count_rows small_baseline
    {documents=[doc "proof" [1,3]],observations=[],counts=
      [("ia",{total=1,frequencies=fn emit=>
        (hits:= !hits+1; emit(1,1); raise SuppliedFailure)}),
       ("ix",{total=1,frequencies=fn emit=>
        (hits:= !hits+1; emit(1,1))})]})()
  val rejected=case result of Exn.Exn SuppliedFailure=>true
    | Exn.Exn Interrupt=>raise Interrupt | _=>false
  val retry=N.attach small_baseline
    {documents=[doc "proof" [1,3]],observations=
      [{document="proof",premises=["ia","ix"],effective=[],active=true}]}
  in expect "NB supplied callback failure aborts before recipe publication"
    (rejected andalso !hits>0 andalso class_count small=3 andalso
     class_count retry=3 andalso check_arrays retry) end

val _ = hhNBSelftest.run expect
val _ = print "NB allocation and existing semantic fixtures complete\n"
end
