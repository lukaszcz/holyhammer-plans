structure LiveSymbolFixture = struct
structure V=Codec.V2Syntax
fun arena() : V.arena=
  {atoms=Vector.fromList["'a","thy","C","x"],
   descriptors=Vector.fromList[],
   types=Vector.fromList[V.Var 0,V.Oper(1,2,Vector.fromList[0,0])],
   terms=V.owned_table(Vector.fromList[V.Free(3,0),V.Bound(0,0),
     V.Const(1,2,1),V.Apply(2,0),V.Abs(0,3),V.Apply(4,1)]),
   goals=Vector.fromList[{hypotheses=Vector.fromList[3,0,3],conclusion=5}],
   bindings=Vector.fromList[],documents=Vector.fromList[],
   rows=Vector.fromList[]}
fun symbol(data:V.arena)i=i<Vector.length(#types data) orelse
  (case V.table_sub(#terms data,i-Vector.length(#types data))of
     V.Const _=>true|_=>false)
fun result(Exn.Res text)=text
  | result(Exn.Exn(CodecFailure(Resource message)))="resource:"^message
  | result(Exn.Exn error)=General.exnMessage error
fun run selected data stop budget room=codec_guard 1000000(fn()=>let
  val meter as V.Meter{scratch,peak,work,...}=V.new_meter()
  val view=V.materializer meter data
  val prior= !V.test_length_event
  val _=case budget of NONE=>()|SOME limit=>let
    val Codec.Work{expansion,expansion_limit,...}= !work
  in work:=Codec.Work{index=ref 0,index_limit=limit,
       expansion=expansion,expansion_limit=expansion_limit}end
  val fill=case room of NONE=>0
    | SOME amount=>V.scratch_limit- !scratch-amount
  val _=V.reserve meter fill
  val events=ref([]:(string*IntInf.int)list)
  val position=ref 0
  fun event value=(events:=value:: !events;position:= !position+1;
    if stop=SOME(!position)then raise Interrupt else())
  val _=V.test_length_event:=event
  fun consume()=let
    val(ids,paid)=if selected then V.materialized_symbols view 0 else let
      val all= V.materialized_nodes view true 0
    in(List.filter(symbol data)all,64*length all)end
    val answer=String.concatWith ","(map Int.toString ids)
  in(answer,paid)end
  fun action()=let val(answer,paid)=consume()
    val _=V.release meter paid
  in answer end
  fun metrics()=let val Codec.Work{index,expansion,...}= !work
    in(!scratch,!peak,!index,!expansion)end
  val first=Exn.capture action()
  val trace=rev(!events) val first_metrics=metrics()
  val _=events:=[]
  val _=V.test_length_event:=(fn value=>events:=value:: !events)
  val retry=case first of Exn.Exn error=>if Exn.is_interrupt error then
      SOME(result(Exn.capture action()))else NONE|_=>NONE
  val retry_trace=rev(!events) val final_metrics=metrics()
  val _=V.test_length_event:=prior
  val _= #close view() val _=V.release meter fill
in(result first,trace,first_metrics,retry,retry_trace,final_metrics,
   !scratch=0)end)()
fun pair data stop budget room=
  run false data stop budget room=run true data stop budget room
fun selection()=let
  val data=arena()
  val(answer,_,(_,_,spent,_),_,_,_,clean)=run true data NONE NONE NONE
  val full=GraphNodesFixture.run false data true NONE NONE NONE
in answer="0,1,4" andalso clean andalso spent>0 andalso
  pair data NONE NONE NONE andalso
  (case full of(text,_,_,_,_,_,_,_)=>text<>"ok:"^answer)end
fun frontiers()=let
  val data=arena()
  val(_,_,(_,_,spent,_),_,_,_,_)=run true data NONE NONE NONE
in List.all(fn room=>pair data NONE NONE(SOME room))[0,1,63,64,128,512]
  andalso List.all(fn fuel=>pair data NONE(SOME fuel)NONE)
    [0,spent-1,spent]
  andalso pair(GraphNodesFixture.deep 3 true)NONE NONE NONE
  andalso pair(GraphNodesFixture.deep 4096 false)NONE NONE NONE
  andalso pair(GraphNodesFixture.deep 4097 false)NONE NONE NONE end
fun interrupts()=let
  val data=arena()
  val(_,events,_,_,_,_,_)=run true data NONE NONE NONE
  val positions=List.mapPartial(fn(i,(name,_))=>
    if name="step" orelse name="reserve" then SOME(i+1)else NONE)
    (ListPair.zip(List.tabulate(length events,I),events))
  val cuts=Lib.mk_set[hd positions,List.nth(positions,length positions div 2),
    List.last positions]
  fun one cut=let
    val(answer,_,_,retry,_,_,clean)=run true data(SOME cut)NONE NONE
  in String.isSubstring "Interrupt" answer andalso clean andalso
    Option.isSome retry andalso pair data(SOME cut)NONE NONE end
in List.all one cuts end
fun world ctx theorem=let
  val prior= !test_live_symbol_old
  val probe= !test_v2_probe
  fun one old custom=let
    val _=test_live_symbol_old:=old
    val steps= !codec_compare_steps
    val observation=case human ctx{subject=Anonymous,theorem=theorem,
      features=["f"],dependencies=SOME["p","alias"],original_count=2,
      definition=false,provenance="live symbols"}of
        Verified value=>value|_=>raise Fail "live symbol observation"
    val source= #state(add{epoch=0,observation=observation}(empty ctx))
    val wire=encode_snapshot(SOME(hhAuthority.fixture "first"))source
    val events=ref([]:string list)
    val calls= !test_live_symbol_calls
    val _=test_v2_probe:=(fn name=>(events:=name:: !events;
      if custom andalso name="preflight" then let
        val original= !codec_compare_steps
      in codec_compare_steps:=(fn()=>original())end else()))
    val loaded=decode_snapshot{context=ctx,
      authority=SOME(hhAuthority.fixture "second")}wire
    val _=codec_compare_steps:=steps
  in(encode_retained loaded,usage(snapshot_projection loaded),
     rev(!events),!test_live_symbol_calls-calls)end
  val(a,u,events,calls)=one false false
  val(b,v,old_events,old_calls)=one true false
  val(c,w,custom_events,custom_calls)=one false true
  val _=test_live_symbol_old:=prior val _=test_v2_probe:=probe
in a=b andalso b=c andalso u=v andalso v=w andalso events=old_events
  andalso old_events=custom_events andalso calls>0 andalso old_calls=0
  andalso custom_calls=0 end
end
fun test_live_symbol_selection()=LiveSymbolFixture.selection()
fun test_live_symbol_frontiers()=LiveSymbolFixture.frontiers()
fun test_live_symbol_interrupts()=LiveSymbolFixture.interrupts()
fun test_live_symbol_world ctx theorem=LiveSymbolFixture.world ctx theorem
