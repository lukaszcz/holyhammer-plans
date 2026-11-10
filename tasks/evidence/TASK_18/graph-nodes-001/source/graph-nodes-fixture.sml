structure GraphNodesFixture = struct
structure V=Codec.V2Syntax
fun outcome(Exn.Res ids)="ok:"^String.concatWith ","(map Int.toString ids)
  | outcome(Exn.Exn e)=General.exnMessage e
fun run old data all stop budget room=codec_guard 1000000(fn()=>let
  val before_context=Context.snapshot()
  val before_serial=Context.mutation_serial()
  val meter as V.Meter{scratch,peak,work,...}=V.new_meter()
  val view=V.materializer meter data
  val prior_old= !V.test_graph_nodes_old
  val prior_event= !V.test_length_event
  val _=V.test_graph_nodes_old:=old
  val _=case budget of NONE=>() | SOME maximum=>let
    val Codec.Work{expansion,expansion_limit,...}= !work
  in work:=Codec.Work{index=ref 0,expansion=expansion,
    index_limit=maximum,expansion_limit=expansion_limit} end
  val fill=case room of NONE=>0
    | SOME amount=>V.scratch_limit- !scratch-amount
  val _=V.reserve meter fill
  val events=ref([]:(string*IntInf.int)list)
  val position=ref 0
  fun event value=(events:=value:: !events;position:= !position+1;
    if stop=SOME(!position) then raise Interrupt else ())
  val _=V.test_length_event:=event
  fun action()=let
    val ids= #nodes view all 0
    val _= #release_nodes view ids
  in ids end
  fun metrics()=let val Codec.Work{index,expansion,...}= !work
    in (!scratch,!peak,!index,!expansion) end
  val first=Exn.capture action()
  val trace=rev(!events)
  val first_metrics=metrics()
  val _=events:=[]
  val _=V.test_length_event:=(fn value=>events:=value:: !events)
  val retry=case first of Exn.Exn e=>if Exn.is_interrupt e then
      SOME(outcome(Exn.capture action())) else NONE | _=>NONE
  val retry_trace=rev(!events)
  val final_metrics=metrics()
  val _=V.test_length_event:=prior_event
  val _=V.test_graph_nodes_old:=prior_old
  val _= #close view()
  val _=V.release meter fill
  val clean= !scratch=0
  val unchanged=Context.snapshot_key before_context=
      Context.snapshot_key(Context.snapshot()) andalso
    before_serial=Context.mutation_serial()
in (outcome first,trace,first_metrics,retry,retry_trace,final_metrics,
    clean,unchanged) end)()
fun pair data all stop budget room=
  run true data all stop budget room=run false data all stop budget room
fun deep n bad : V.arena=
  {atoms=Vector.fromList["'a","x"],descriptors=Vector.fromList[],
   types=Vector.fromList[V.Var 0],
   terms=V.owned_table(Vector.tabulate(n+1,fn i=>
     if i=0 then V.Free(1,0) else V.Apply(0,i-1))),
   goals=Vector.fromList[{hypotheses=Vector.fromList[0,0],
     conclusion=if bad then n+1 else n}],
   bindings=Vector.fromList[],documents=Vector.fromList[],
   rows=Vector.fromList[]}
fun semantics()=let
  val data=ScalarGoalFixture.arena 0 4 300
  fun one all=let
    val (answer,events,_,_,_,_,clean,unchanged)=
      run false data all NONE NONE NONE
    val steps=List.filter(fn(name,_)=>name="step")events
  in String.isPrefix "ok:" answer andalso not(null steps) andalso
    clean andalso unchanged andalso
    pair data all NONE NONE NONE end
in List.all one [false,true] andalso
  List.all(fn n=>pair(deep n false)true NONE NONE NONE) [0,1,10,1000]
end
fun failures()=let
  val data=ScalarGoalFixture.arena 0 4 100
  val (ok,_,(_,_,spent,_),_,_,_,_,_)=run true data true NONE NONE NONE
  fun short budget=pair data true NONE (SOME budget) NONE
  fun tight room=pair data true NONE NONE (SOME room)
  val (edge,_,_,_,_,_,_,_)=run false(deep 4096 false)true NONE NONE NONE
  val (over,_,_,_,_,_,_,_)=run false(deep 4097 false)true NONE NONE NONE
in String.isPrefix "ok:" ok andalso short spent andalso short(spent-1)
  andalso short 0 andalso List.all tight [0,1,32,64,128,256]
  andalso pair(deep 3 true)true NONE NONE NONE
  andalso String.isPrefix "ok:" edge
  andalso String.isSubstring "recipe depth" over
  andalso pair(deep 4096 false)true NONE NONE NONE
  andalso pair(deep 4097 false)true NONE NONE NONE end
fun interrupts()=let
  val data=ScalarGoalFixture.arena 0 4 20
  val (_,events,_,_,_,_,_,_)=run true data true NONE NONE NONE
  val positions=List.mapPartial(fn(i,(name,_))=>
    if name="step" orelse name="reserve" then SOME(i+1) else NONE)
    (ListPair.zip(List.tabulate(length events,I),events))
  val cuts=Lib.mk_set[hd positions,List.nth(positions,length positions div 2),
    List.last positions]
  fun one at=let
    val (answer,_,_,retry,_,_,clean,unchanged)=
      run false data true (SOME at) NONE NONE
  in String.isSubstring "Interrupt" answer andalso clean andalso unchanged
    andalso (case retry of SOME text=>String.isPrefix "ok:" text|_=>false)
    andalso pair data true (SOME at) NONE NONE end
in List.all one cuts andalso pair data false NONE NONE NONE end
end
fun test_graph_nodes_semantics()=GraphNodesFixture.semantics()
fun test_graph_nodes_failures()=GraphNodesFixture.failures()
fun test_graph_nodes_interrupts()=GraphNodesFixture.interrupts()
