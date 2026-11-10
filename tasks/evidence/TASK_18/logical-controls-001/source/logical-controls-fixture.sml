structure LogicalControlsFixture = struct
structure V=Codec.V2Syntax
fun result(Exn.Res n)="ok:"^Int.toString n
  | result(Exn.Exn(CodecFailure(Resource s)))="resource:"^s
  | result(Exn.Exn e)=General.exnMessage e
fun arena texts controls count : V.arena =
  {atoms=Vector.fromList texts,
   descriptors=Vector.fromList(map(fn i=>
     {compatibility=i,schema=i,witness=SOME i})controls),
   types=Vector.fromList[],terms=V.owned_table(Vector.fromList[]),
   goals=Vector.fromList[],
   bindings=Vector.tabulate(count,fn _=>{descriptor=0,name=0,goal=0}),
   documents=Vector.fromList[],rows=Vector.fromList[]}
fun run old data keys mode stop room budget large=codec_guard Codec.limit
  (fn()=>let
    val meter as V.Meter{scratch,peak,work,...}=V.new_meter()
    val prior_bytes= !codec_compare_bytes
    val prior_steps= !codec_compare_steps
    val prior_event= !V.test_length_event
    val trace=ref([]:int list)
    val calls=ref 0
    val validations=ref 0
    fun event n=(trace:=n:: !trace;calls:= !calls+1;
      if stop=SOME(!calls) then raise Interrupt else ())
    fun custom()=(codec_compare_steps:=(fn()=>(event 0;prior_steps()));
      codec_compare_bytes:=(fn n=>(event n;prior_bytes n)))
    val _=if mode=1 then custom() else ()
    val _=case budget of NONE=>() | SOME maximum=>let
      val Codec.Work{expansion,expansion_limit,...}= !work
    in work:=Codec.Work{index=ref 0,expansion=expansion,
      index_limit=maximum,expansion_limit=expansion_limit} end
    val fill=case room of NONE=>0 | SOME n=>V.scratch_limit-n
    val _=V.reserve meter fill
    val _=V.test_length_event:=(fn(name,n)=>
      if mode=1 then event(if name="step" then ~1 else IntInf.toInt n)
      else ())
    fun text(false,i)=Vector.sub(keys,i)
      | text(true,_) = raise Fail "unexpected document"
    fun validate _=(validations:= !validations+1;
      if mode=2 andalso !validations=2 then custom() else
      if mode=2 andalso !validations=3 then
        (codec_compare_steps:=prior_steps;codec_compare_bytes:=prior_bytes)
      else ();if mode=3 then raise Fail "validation first" else ())
    fun length key=if large then Codec.limit else size(text key)
    fun compare(key,atom)=codec_string_compare(text key,atom)
    val action=if old then V.test_original_logical_size_by
      else V.logical_size_by_mode true
    val answer=Exn.capture(fn()=>action meter data length compare validate)()
    val Codec.Work{index,...}= !work
    val metrics=(!scratch-fill,!peak-fill,!index)
    val _=codec_compare_bytes:=prior_bytes
    val _=codec_compare_steps:=prior_steps
    val _=V.test_length_event:=prior_event
  in (result answer,rev(!trace),metrics,!validations) end)()
fun same data keys mode stop room budget large=
  run true data keys mode stop room budget large=
  run false data keys mode stop room budget large
val texts=["", "0:", "document", "middle", "saved-premise", "z"]
val keys=Vector.fromList["", "absent", "document", "saved-premise", "z"]
fun cases()=let
  fun one controls=let
    val data=arena texts controls (Vector.length keys)
    val (old,_,(_,old_peak,old_work),old_n)=
      run true data keys 0 NONE NONE NONE false
    val (current,_,(_,peak,spent),n)=
      run false data keys 0 NONE NONE NONE false
  in old=current andalso String.isPrefix "ok:" current andalso
    old_peak=peak andalso spent<=old_work andalso old_n=n end
in List.all one [[],[0],[2],[0,2,4,5],[0,0,2,2]] andalso
  same(arena [] [] 0)(Vector.fromList[])0 NONE NONE NONE false end
fun observers()=let
  val data=arena texts [0,2,4] (Vector.length keys)
  val (answer,events,_,_)=run false data keys 1 NONE NONE NONE false
  val old_flip=run true data keys 2 NONE NONE NONE false
  val new_flip=run false data keys 2 NONE NONE NONE false
  fun observed(a,b,_,d)=(a,b,d)
in String.isPrefix "ok:" answer andalso not(null events) andalso
  same data keys 1 NONE NONE NONE false andalso
  observed old_flip=observed new_flip andalso
  same data keys 3 NONE NONE NONE false end
fun limits()=let
  val data=arena texts [0,2,4] (Vector.length keys)
  val bytes=32+8*length texts
  fun denied room=same data keys 1 NONE(SOME room)NONE false
  val (wire,_,_,_)=run false data keys 1 NONE NONE NONE true
in denied(bytes-1) andalso denied bytes andalso
  same data keys 1 NONE NONE(SOME 0)false andalso
  same data keys 1 NONE NONE NONE true andalso
  String.isSubstring "wire" wire end
fun interrupts()=let
  val data=arena texts [0,2,4] (Vector.length keys)
  val (_,events,_,_)=run false data keys 1 NONE NONE NONE false
  val cuts=Lib.mk_set[1,length events div 2+1,length events]
  fun one cut=let
    val (answer,_,_,_)=run false data keys 1(SOME cut)NONE NONE false
    val (retry,_,_,_)=run false data keys 1 NONE NONE NONE false
  in String.isSubstring "Interrupt" answer andalso
    String.isPrefix "ok:" retry andalso
    same data keys 1(SOME cut)NONE NONE false end
in List.all one cuts end
end
fun test_logical_controls_cases()=LogicalControlsFixture.cases()
fun test_logical_controls_observers()=LogicalControlsFixture.observers()
fun test_logical_controls_limits()=LogicalControlsFixture.limits()
fun test_logical_controls_interrupts()=LogicalControlsFixture.interrupts()
fun test_logical_controls_mode old action=let
  val prior= !Codec.V2Syntax.test_logical_controls_old
  val _=Codec.V2Syntax.test_logical_controls_old:=old
  val answer=Exn.capture action()
  val _=Codec.V2Syntax.test_logical_controls_old:=prior
in Exn.release answer end
