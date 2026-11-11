structure LayoutVisitFixture = struct
structure V=Codec.V2Syntax
fun vec values=Vector.fromList values
fun arena() : V.arena=
  {atoms=vec["C","c","s","thy","w","x"],
   descriptors=vec[{compatibility=1,schema=2,witness=SOME 4}],
   types=vec[V.Var 5,V.Oper(3,0,vec[0,0])],
   terms=V.owned_table(vec[V.Free(5,0),V.Bound(0,0),V.Const(3,0,1),
     V.Apply(2,0),V.Abs(0,1),V.Apply(3,4)]),
   goals=vec[{hypotheses=vec[0,1,2,3,4],conclusion=5}],
   bindings=vec[{descriptor=0,name=5,goal=0}],
   documents=vec[{descriptor=0,subject=V.Anonymous 0,
     raw=V.OwnedRefs(vec[5]),features=vec[1]}],
   rows=vec[{document=0,premises=vec[0,0],origins=vec[4],
     representative=4,bytes=24,incidences=0}]}
fun modify(data:V.arena)which : V.arena=let
  val {atoms,descriptors,types,terms,goals,bindings,documents,rows}=data
  val d={compatibility=if which=9 then 2 else 1,schema=4,witness=NONE}
in {atoms=if which=0 then Vector.concat[atoms,vec["unused"]]else atoms,
    descriptors=if which=1 then Vector.concat[descriptors,descriptors]
      else if which>=7 andalso which<=9 then
        Vector.concat[descriptors,vec[d]]else descriptors,
    types=if which=2 then Vector.concat[types,vec[V.Var 5]]else types,
    terms=if which=3 then V.owned_table(Vector.concat[
      Vector.tabulate(V.table_length terms,fn i=>V.table_sub(terms,i)),
      vec[V.Free(5,0)]])else terms,
    goals=if which=4 then Vector.concat[goals,goals]
      else if which=10 then vec[{hypotheses=vec[1,0,2,3,4],conclusion=5}]
      else goals,
    bindings=if which=5 then Vector.concat[bindings,bindings]
      else if which>=7 andalso which<=9 then vec[
        {descriptor=1,name=5,goal=0}]else bindings,
    documents=if which=6 then Vector.concat[documents,documents]
      else if which=8 then vec[{descriptor=0,subject=V.Saved 0,
        raw=V.OwnedRefs(vec[5]),features=vec[1]}]else documents,
    rows=rows}end
fun deep n : V.arena=
  {atoms=vec["c","s","t","w","x"],
   descriptors=vec[{compatibility=0,schema=1,witness=SOME 3}],
   types=vec[V.Var 2],terms=V.owned_table(Vector.tabulate(n+1,
     fn i=>if i=0 then V.Free(4,0)else V.Apply(i-1,0))),
   goals=vec[{hypotheses=vec[],conclusion=n}],bindings=vec[],
   documents=vec[{descriptor=0,subject=V.Anonymous 0,
     raw=V.OwnedRefs(vec[4]),features=vec[]}],
   rows=vec[{document=0,premises=vec[],origins=vec[3],
     representative=3,bytes=8,incidences=0}]}
val empty_arena : V.arena={atoms=vec[],descriptors=vec[],types=vec[],
  terms=V.owned_table(vec[]),goals=vec[],bindings=vec[],documents=vec[],
  rows=vec[]}
fun result(Exn.Res())="ok"
  | result(Exn.Exn(CodecFailure(Resource message)))="resource:"^message
  | result(Exn.Exn(Fail message))="fail:"^message
  | result(Exn.Exn error)=General.exnMessage error
fun run old data stop budget room custom=codec_guard 1000000(fn()=>let
  val meter as V.Meter{scratch,peak,work,...}=V.new_meter()
  val before_context=Context.snapshot_key(Context.snapshot())
  val serial=Context.mutation_serial()
  val event_hook= !V.test_length_event
  val old_bytes= !codec_compare_bytes val old_steps= !codec_compare_steps
  val _=if custom then(codec_compare_bytes:=(fn n=>old_bytes n);
    codec_compare_steps:=(fn()=>old_steps()))else()
  val _=V.test_layout_old_calls:=0 val _=V.test_layout_current_calls:=0
  val _=case budget of NONE=>()|SOME maximum=>let
    val Codec.Work{expansion,expansion_limit,...}= !work
  in work:=Codec.Work{index=ref 0,index_limit=maximum,
       expansion=expansion,expansion_limit=expansion_limit}end
  val fill=case room of NONE=>0|SOME amount=>V.scratch_limit-amount
  val _=V.reserve meter fill
  val events=ref([]:(string*IntInf.int)list) val position=ref 0
  val _=V.test_length_event:=(fn value=>
    (events:=value:: !events;position:= !position+1;
     if stop=SOME(!position)then raise Interrupt else()))
  fun action()=if old then V.test_old_check_layout meter data
    else V.test_current_check_layout meter data
  fun metrics()=let val Codec.Work{index,expansion,...}= !work
    in(!scratch,!peak,!index,!expansion)end
  val first=Exn.capture action()
  val trace=rev(!events) val first_metrics=metrics()
  val calls=if old then !V.test_layout_old_calls
    else !V.test_layout_current_calls
  val _=events:=[]
  val _=V.test_length_event:=(fn value=>events:=value:: !events)
  val retry=case first of Exn.Exn error=>if Exn.is_interrupt error then
    SOME(result(Exn.capture action()))else NONE|_=>NONE
  val retry_trace=rev(!events) val final_metrics=metrics()
  val _=V.test_length_event:=event_hook
  val _=codec_compare_bytes:=old_bytes val _=codec_compare_steps:=old_steps
  val unchanged=before_context=Context.snapshot_key(Context.snapshot())
    andalso serial=Context.mutation_serial()
in(result first,trace,first_metrics,calls,retry,retry_trace,final_metrics,
   unchanged)end)()
fun pair data stop budget room custom=
  run true data stop budget room custom=run false data stop budget room custom
fun cross_schema compatibility : V.arena=let
  val {atoms,types,terms,goals,bindings,...}=arena()
  fun document d={descriptor=d,subject=V.Saved 0,
    raw=V.OwnedRefs(vec[5]),features=vec[1]}
  fun row d={document=d,premises=vec[0],origins=vec[4],
    representative=4,bytes=16,incidences=0}
in {atoms=atoms,types=types,terms=terms,goals=goals,bindings=bindings,
    descriptors=vec[{compatibility=1,schema=2,witness=SOME 4},
      {compatibility=compatibility,schema=4,witness=NONE}],
    documents=vec[document 0,document 1],rows=vec[row 0,row 1]}end
fun shared()=let
  val data=arena()
  val(answer,_,(scratch,_,_,_),calls,_,_,_,unchanged)=
    run false data NONE NONE NONE false
(* Six closed exact indexes leave their charged96-byte registration cells
   in the meter's eviction list; payloads, height arrays and flags refund. *)
in answer="ok" andalso scratch=6*96 andalso unchanged andalso calls>13
  andalso pair data NONE NONE NONE false
  andalso pair data NONE NONE NONE true andalso
  pair(cross_schema 1)NONE NONE NONE false andalso
  (case run false(cross_schema 1)NONE NONE NONE false of
    (answer,_,_,_,_,_,_,_)=>answer="ok")end
fun malformed()=let
  val data=arena()
  val reasons=["fail:v2 unused table value","fail:v2 duplicate table value",
    "fail:v2 duplicate table value","fail:v2 duplicate table value",
    "fail:v2 duplicate table value","fail:v2 duplicate table value",
    "fail:v2 duplicate document","fail:v2 binding descriptor",
    "fail:v2 binding descriptor","fail:v2 binding context",
    "fail:v2 table order"]
  fun one(i,wanted)=let
    val bad=modify data i
    val(answer,_,_,_,_,_,_,unchanged)=run false bad NONE NONE NONE false
  in answer=wanted andalso unchanged andalso pair bad NONE NONE NONE false end
  val changed=cross_schema 2
  val(answer,_,_,_,_,_,_,_)=run false changed NONE NONE NONE false
in List.all one(ListPair.zip(List.tabulate(length reasons,I),reasons))
  andalso answer="fail:v2 binding context"
  andalso pair changed NONE NONE NONE false end
fun bounds()=let
  val data=arena()
  val(_,_,(_,_,spent,_),_,_,_,_,_)=run false data NONE NONE NONE false
  fun edge n wanted=let
    val data=deep n
    val(answer,_,_,_,_,_,_,_)=run false data NONE NONE NONE false
  in answer=wanted andalso pair data NONE NONE NONE false end
in pair empty_arena NONE NONE NONE false andalso
  List.all(fn remaining=>pair data NONE(SOME remaining)NONE false)
    [0,spent-1,spent]
  andalso List.all(fn room=>pair data NONE NONE(SOME room)false)
    [0,31,32,64,128,1024]
  andalso edge 4095 "ok" andalso edge 4096 "resource:recipe depth" end
fun interrupts()=let
  val data=arena()
  val(_,events,_,_,_,_,_,_)=run false data NONE NONE NONE false
  val positions=List.mapPartial(fn(i,(name,_))=>
    if name="step" orelse name="reserve" then SOME(i+1)else NONE)
    (ListPair.zip(List.tabulate(length events,I),events))
  val cuts=Lib.mk_set[hd positions,List.nth(positions,length positions div 2),
    List.last positions]
  fun one cut=let
    val(answer,_,_,_,retry,_,_,unchanged)=
      run false data(SOME cut)NONE NONE false
  in String.isSubstring "Interrupt" answer andalso unchanged andalso
    retry=SOME "ok" andalso pair data(SOME cut)NONE NONE false end
in List.all one cuts end
fun public ctx theorem=let
  val observation=case human ctx{subject=Anonymous,theorem=theorem,
    features=["f"],dependencies=SOME["p","alias"],original_count=2,
    definition=false,provenance="layout visits"}of
      Verified value=>value|_=>raise Fail "layout observation"
  val source= #state(add{epoch=0,observation=observation}(empty ctx))
  val wire=encode_snapshot(SOME(hhAuthority.fixture "first"))source
  val old= !V.test_layout_use_old
  val probe= !test_v2_probe
  fun one original=let
    val _=V.test_layout_use_old:=original
    val events=ref([]:string list)
    val _=test_v2_probe:=(fn name=>events:=name:: !events)
    val loaded=decode_snapshot{context=ctx,
      authority=SOME(hhAuthority.fixture "second")}wire
  in(encode_retained loaded,usage(snapshot_projection loaded),rev(!events))end
  val actual=one false val expected=one true
  val _=V.test_layout_use_old:=old val _=test_v2_probe:=probe
in actual=expected end
end
fun test_layout_visits_shared()=LayoutVisitFixture.shared()
fun test_layout_visits_malformed()=LayoutVisitFixture.malformed()
fun test_layout_visits_bounds()=LayoutVisitFixture.bounds()
fun test_layout_visits_interrupts()=LayoutVisitFixture.interrupts()
fun test_layout_visits_public ctx theorem=LayoutVisitFixture.public ctx theorem
