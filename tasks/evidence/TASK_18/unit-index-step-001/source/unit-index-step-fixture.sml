structure UnitIndexStepFixture = struct
structure V=Codec.V2Syntax
fun result(Exn.Res())="ok"
  | result(Exn.Exn(CodecFailure(Resource s)))="resource:"^s
  | result(Exn.Exn Interrupt)="interrupt"
  | result(Exn.Exn e)=General.exnMessage e
fun run old alias used limit other total_limit mode stop = let
  val index=ref used
  val total=if alias then index else ref other
  fun make counter maximum=Codec.Work{index=counter,expansion=ref 0,
    index_limit=maximum,expansion_limit=0}
  val work=ref(make index limit)
  val aggregate=ref(make total total_limit)
  val meter=V.Meter{scratch=ref 0,peak=ref 0,output=ref 0,
    work=work,aggregate=aggregate,payload=ref 0,source=ref 0,
    evictions=ref[]}
  val prior_event= !V.test_length_event
  val prior_stop= !V.test_exact_index_step_remaining
  val events=ref([]:(string*IntInf.int)list)
  val calls=ref 0
  fun event value=(events:=value:: !events;calls:= !calls+1;
    if mode=1 andalso !calls=1 then
      (work:=make(ref 40)41;aggregate:=make(ref 80)81)
    else if mode=2 andalso !calls=1 then let val shared=ref 90
      in work:=make shared 92;aggregate:=make shared 0 end
    else if mode=3 andalso stop=SOME(!calls) then raise Interrupt else ())
  val _=V.test_length_event:=event
  val _=V.test_exact_index_step_remaining:=
    (if mode=3 then 0 else case stop of NONE=>0 | SOME n=>n)
  val step=if old then V.test_original_unit_step else V.step
  fun state()=let
    val Codec.Work{index,index_limit,...}= !work
    val Codec.Work{index=total,index_limit=total_limit,...}= !aggregate
  in (!index,index_limit,!total,total_limit,
    PolyML.pointerEq(index,total)) end
  fun call()=let val outcome=Exn.capture(step meter)()
    in (result outcome,state(),!V.test_exact_index_step_remaining) end
  val outcomes=List.tabulate(4,fn _=>call())
  val _=V.test_length_event:=prior_event
  val _=V.test_exact_index_step_remaining:=prior_stop
in (outcomes,rev(!events)) end
fun same alias used limit other total_limit mode stop=
  run true alias used limit other total_limit mode stop=
  run false alias used limit other total_limit mode stop
fun aliases()=List.all(fn alias=>List.all(fn owner=>
  List.all(fn total=>same alias 0 owner 0 total 0 NONE)
    [0,1,2,4]) [0,1,2,4]) [false,true]
fun boundaries()=List.all(fn n=>
  same false n n n n 0 NONE andalso
  same false n(n+1)n(n+1)0 NONE andalso
  same true n(n+1)0 0 0 NONE)
  [0,1,1073741823,2147483647,4611686018427387904]
fun partial()=let
  val (answers,_)=run false false 0 2 0 0 0 NONE
  val first=List.nth(answers,0)
  val second=List.nth(answers,1)
  val third=List.nth(answers,2)
in first=("resource:index work",(1,2,0,0,false),0) andalso
  second=("resource:index work",(2,2,0,0,false),0) andalso
  third=second andalso same false 0 2 0 0 0 NONE end
fun replacements()=let
  val (distinct,_)=run false false 0 10 0 10 1 NONE
  val (shared,_)=run false false 0 10 0 10 2 NONE
in List.nth(distinct,1)=("ok",(41,41,81,81,false),0) andalso
  List.nth(shared,1)=("ok",(91,92,91,0,true),0) andalso
  List.all(fn mode=>same false 0 10 0 10 mode NONE andalso
    same true 0 10 0 0 mode NONE) [1,2] end
fun interrupts()=List.all(fn mode=>List.all(fn cut=>let
  val (outcomes,events)=run false false 0 10 0 10 mode(SOME cut)
  val raised=List.exists(fn(answer,_,_)=>answer="interrupt")outcomes
in raised andalso not(null events) andalso
  same false 0 10 0 10 mode(SOME cut) andalso
  same true 0 10 0 0 mode(SOME cut) end) [1,2,3]) [0,3]
end
fun test_unit_index_aliases()=UnitIndexStepFixture.aliases()
fun test_unit_index_boundaries()=UnitIndexStepFixture.boundaries()
fun test_unit_index_partial()=UnitIndexStepFixture.partial()
fun test_unit_index_replacements()=UnitIndexStepFixture.replacements()
fun test_unit_index_interrupts()=UnitIndexStepFixture.interrupts()
