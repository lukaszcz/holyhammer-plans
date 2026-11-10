(* Appended only to the already isolated codec fixture implementation. *)
structure ScalarGoalFixture = struct
structure V = Codec.V2Syntax
fun arena n width extra : V.arena = let
  val {descriptors,types,terms,goals,bindings,documents,rows,...}=
    LengthFixture.arena n
  val atom=String.implode(List.tabulate(width,fn i=>
    if i mod 3=0 then #"\000" else if i mod 3=1 then #"\255" else #":"))
  val terms=Vector.concat[Vector.tabulate(V.table_length terms,
      fn i=>V.table_sub(terms,i)),
    Vector.tabulate(extra,fn i=>V.Apply(5+i,0))]
  val last={hypotheses=Vector.fromList[0,0],
    conclusion=Vector.length terms-1}
  val goals=Vector.concat[goals,Vector.fromList[last,last]]
in {atoms=Vector.fromList[atom,"thy","pair","triple","x","bool","C",""],
  descriptors=descriptors,types=types,terms=V.owned_table terms,goals=goals,
  bindings=bindings,documents=documents,rows=rows} end
fun run factory data limit budget stop evict =
  LengthFixture.run_factory factory (fn _=>data)
    limit budget stop evict 2
fun old data = run V.test_ecb_materializer data
fun current data = run V.materializer data
fun pair data limit budget stop evict =
  old data limit budget stop evict=current data limit budget stop evict
fun traces () = let
  val extremes=(case Int.minInt of NONE=>[] | SOME n=>[n]) @
    (case Int.maxInt of NONE=>[] | SOME n=>[n])
  val numbers=[~1,0,1,9,10,99,100,255,256,999,1000,4096,4097] @ extremes
  val bounds=List.all(fn n=>pair(arena n 4 0) NONE NONE NONE false) numbers
  val binary=List.all(fn width=>pair(arena 4097 width 0)
    NONE NONE NONE false) [0,1,9,10,99,100,255,256,257,8193]
  val ids=List.all(fn n=>pair(arena 100 4 n)
    NONE NONE NONE false) [8,9,10,98,99,100,254,255,256,1025]
in bounds andalso binary andalso ids end
fun fields () = codec_guard 1000000 (fn()=>let
  val data=arena 4097 257 256
  val view=V.materializer (V.new_meter()) data
  val prior=V.test_ecb_materializer (V.new_meter()) data
  val _=V.test_scalar_text_calls:=0
  val _=V.test_scalar_width_calls:=0
  val _=Vector.appi(fn(i,_)=> #validate_goal view i) (#goals data)
  val no_text= !V.test_scalar_text_calls=0 andalso
    !V.test_scalar_width_calls>256
  val exact=Vector.foldli(fn(i,_,ok)=>
    ok andalso #goal view i= #goal prior i) true (#goals data)
  val rendered= !V.test_scalar_text_calls>256
  val texts= !V.test_scalar_text_calls
  val widths= !V.test_scalar_width_calls
  val _=Vector.appi(fn(i,_)=> #validate_goal view i) (#goals data)
in no_text andalso exact andalso rendered andalso
  !V.test_scalar_text_calls=texts andalso !V.test_scalar_width_calls=widths
end) ()
fun programs () = codec_guard 1000000 (fn()=>let
  val data=arena 10000 255 100
  fun recorded render = let
    val words=ref ([]:int list)
    fun begin_program _ (header:V.program_header) =
      (words := [#length header,#nodes_size header,#hyp_size header,
          #hypotheses header,#conclusion header,#node_count header] @ !words;
       SOME{word=fn n=>words:=n:: !words,complete=fn()=>(),abort=fn()=>()})
    val capture={summary=fn _=>(),begin_program=begin_program}
      :V.program_capture
    val view=V.materializer_with_capture capture (V.new_meter()) data
    val _=Vector.appi(fn(i,_)=>if render then ignore(#goal view i)
      else #validate_goal view i) (#goals data)
  in rev(!words) end
in recorded false=recorded true end) ()
fun limits () = let
  val data=arena 4097 257 100
  val output=List.all(fn n=>pair data (SOME n) NONE NONE false)
    [0,1,16,32,64,128,256,1024,4096,16384]
  val work=List.all(fn n=>pair data NONE (SOME n) NONE false)
    [0,1,4,9,24,64,128,256,1024,4096]
  val wide=List.all(fn data=>pair data NONE NONE NONE false)
    [LengthFixture.wide false,LengthFixture.wide true]
in output andalso work andalso wide andalso
  pair data NONE NONE NONE true end
fun interrupts () = let
  val data=arena 4097 257 10
  val (_,events,_,_,_,_,_)=old data NONE NONE NONE false
  val kinds=Lib.mk_set(map #1 events)
  fun positions kind = let
    val all=List.mapPartial(fn(i,(name,_))=>
      if name=kind then SOME(i+1) else NONE)
      (ListPair.zip(List.tabulate(length events,I),events))
  in [hd all,List.nth(all,length all div 2),List.last all] end
  val cuts=Lib.mk_set(List.concat(map positions kinds))
  fun one at = pair data NONE NONE (SOME at) false andalso let
    val (first,_,_,retry,_,_,unchanged)=
      current data NONE NONE (SOME at) false
  in String.isSubstring "Interrupt" first andalso unchanged andalso
    (case retry of SOME text=>String.isPrefix "ok:" text | NONE=>false) end
in length cuts>=10 andalso List.all one cuts end
(* Small fixture limits force aggregate saturation without a large arena.
   Each node still fits; an invalid later conclusion must win over output. *)
fun saturated invalid : V.arena =
  {atoms=Vector.fromList["a","x"],descriptors=Vector.fromList[],
   types=Vector.fromList[V.Var 0],
   terms=V.owned_table(Vector.tabulate(12,fn _=>V.Free(1,0))),
   goals=Vector.fromList[{hypotheses=Vector.tabulate(12,I),
     conclusion=if invalid then 12 else 11}],
   bindings=Vector.fromList[],documents=Vector.fromList[],
   rows=Vector.fromList[]}
fun saturation () = let
  val data=saturated false
  val (result,events,_,_,_,_,_)=current data (SOME 32) NONE NONE false
  val epochs=List.filter(fn(name,_)=>name="epoch") events
in pair data (SOME 32) NONE NONE false andalso
  String.isSubstring "v2 canonical output" result andalso
  length epochs=1 andalso
  List.last events=("size",33) end
fun later_error () = let
  val data=saturated true
  val (result,_,_,_,_,_,unchanged)=current data (SOME 32) NONE NONE false
  val (_,events,_,_,_,_,_)=old data (SOME 32) NONE NONE false
  val cuts=List.tabulate(length events,fn i=>i+1)
  fun one at=pair data (SOME 32) NONE (SOME at) false
in pair data (SOME 32) NONE NONE false andalso unchanged andalso
  String.isSubstring "v2 reference" result andalso List.all one cuts end
end
fun test_scalar_goal_saturation ()=ScalarGoalFixture.saturation()
fun test_scalar_goal_later_error ()=ScalarGoalFixture.later_error()
fun test_scalar_goal_traces ()=ScalarGoalFixture.traces()
fun test_scalar_goal_fields ()=ScalarGoalFixture.fields()
fun test_scalar_goal_programs ()=ScalarGoalFixture.programs()
fun test_scalar_goal_limits ()=ScalarGoalFixture.limits()
fun test_scalar_goal_interrupts ()=ScalarGoalFixture.interrupts()
