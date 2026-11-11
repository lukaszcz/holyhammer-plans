structure PackedReadFixture = struct
structure V = Codec.V2Syntax
fun with_mode old narrow action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val saved=(!V.test_packed_read_old,!V.test_packed_read_narrow)
      val _=V.test_packed_read_old:=old
      val _=V.test_packed_read_narrow:=narrow
      val result=Exn.capture(fn()=>Thread_Attributes.with_attributes original
        (fn _=>action()))()
      val _=V.test_packed_read_old:= #1 saved
      val _=V.test_packed_read_narrow:= #2 saved
    in Exn.release result end)
fun outcome result = case result of Exn.Res n=>"value:"^Int.toString n
  | Exn.Exn Overflow=>"overflow" | Exn.Exn Subscript=>"subscript"
  | Exn.Exn Interrupt=>"interrupt"
  | Exn.Exn(CodecFailure(Internal s))=>"internal:"^s
  | Exn.Exn(CodecFailure(Resource s))=>"resource:"^s
  | Exn.Exn e=>General.exnMessage e
fun old_vector (program,at) = let
  val offset=4*at
  fun byte n=Word8.toInt(Word8Vector.sub(program,offset+n))
in ((byte 0*256+byte 1)*256+byte 2)*256+byte 3 end
fun run_vector narrow pair=with_mode false narrow(fn()=>
  outcome(Exn.capture V.packed_word pair))
fun values () = let
  val limits=List.mapPartial I [Int.minInt,Int.maxInt]
  fun one size = let
    val bytes=Word8Vector.tabulate(size,fn i=>Word8.fromInt((i*73+19)mod256))
    val indices=[~2,~1,0,1,2,size div 4-1,size div 4,size div 4+1]@limits
  in List.all(fn at=>let val expected=outcome(Exn.capture old_vector(bytes,at))
    in run_vector false(bytes,at)=expected andalso
       run_vector true(bytes,at)=expected end) indices end
  val all=Word8Vector.tabulate(4*256,fn i=>Word8.fromInt(i div 4))
  val extremes=Word8Vector.fromList(List.concat(map (fn bytes=>
    map Word8.fromInt bytes)
    [[0,0,0,0],[0,0,0,1],[127,255,255,255],
     [128,0,0,0],[255,255,255,255],[1,2,3,4]]))
  fun every vector=List.all(fn at=>run_vector false(vector,at)=
    outcome(Exn.capture old_vector(vector,at)))
    (List.tabulate(Word8Vector.length vector div 4,fn i=>i))
in List.all one (List.tabulate(68,fn i=>i)) andalso every all andalso
   every extremes end
fun stream old kind = with_mode old false(fn()=>let
  val meter as V.Meter {scratch,...}=V.new_meter()
  val builder=V.new_program_builder meter 1
  val header={length=123,nodes_size=33,hyp_size=5,hypotheses=0,
              conclusion=0,node_count=1,metadata=320}:V.program_header
  val _= #remember(#stream builder) 0 header
  val _= #summary(#capture builder)
    {metadata=320,node_count=1,hypotheses=0}
  val _= #enable builder ()
  val maximum=if V.packed_native_word_read then
      IntInf.toInt 4294967295 else 65535
  val suffix=[0,255,65535,maximum]
  val expected=[123,33,5,0,0,1]@suffix
  val checks=ref true
  val saved=ref(NONE:(int->int)option)
  val result=Exn.capture(fn()=>Thread_Attributes.with_attributes
    Thread_Attributes.private_interrupts (fn _=>
      #run(#stream builder) 0 (fn(_,writer)=>let
        val early=Exn.capture (#filled writer) header
        val _=checks:= !checks andalso
          (case early of Exn.Exn(CodecFailure(Internal
            "stream program header"))=>true | _=>false)
        val _=List.app (#word writer) suffix
        val read= #filled writer header
        val _=saved:=SOME read
        val _=checks:= !checks andalso List.all(fn at=>
          read at=List.nth(expected,at)) (List.tabulate(10,fn i=>i))
        val _=checks:= !checks andalso List.all(fn at=>
          outcome(Exn.capture read at)="internal:stream read bounds")
          [~1,10,11]
        val wrong={length=124,nodes_size=33,hyp_size=5,hypotheses=0,
              conclusion=0,node_count=1,metadata=320}:V.program_header
        val _=checks:= !checks andalso
          (case Exn.capture (#filled writer) wrong of
             Exn.Exn(CodecFailure(Internal "stream program header"))=>true
           | _=>false)
        val _=if kind=1 then raise Interrupt else if kind=2 then
          Thread.interrupt(Thread.self()) else ()
        val _= #complete writer ()
        val _=checks:= !checks andalso
          outcome(Exn.capture read 0)="internal:closed stream program"
      in () end)))()
  val stopped=case result of Exn.Res _=>kind=0
    | Exn.Exn Interrupt=>kind<>0 | _=>false
  val _=if kind=0 then ignore(#freeze builder()) else ()
  val _= #close builder ()
  val closed=case !saved of NONE=>false | SOME read=>
    outcome(Exn.capture read ~1)="internal:closed stream program"
in (!checks andalso stopped andalso closed andalso !scratch=0,
    !V.test_packed_array_reads) end)
fun fences ()=List.all(fn kind=> #1(stream true kind) andalso
  #1(stream false kind)) [0,1,2] andalso
  (not V.packed_native_word_read orelse #2(stream false 0)>0)
fun ledgers ()=let
  val data=ScalarGoalFixture.arena 99 9 3
  fun run old budget stop=with_mode old false(fn()=>
    StreamGoalFixture.recorded true false data budget stop)
  val (_,_,trace,_,_)=run false NONE NONE
  val events=length trace
  val steps=length(List.filter(fn(name,_)=>name="step")trace)
  fun one budget stop=run true budget stop=run false budget stop
  val limits=[0,1,7,100,IntInf.fromInt(steps div 2),
    IntInf.fromInt(Int.max(0,steps-1))]
  val cuts=[1,2,9,31,events div 2,Int.max(1,events-1),events]
in one NONE NONE andalso List.all(fn n=>one(SOME n)NONE)limits andalso
   List.all(fn n=>one NONE(SOME n))cuts end
fun fixture ()=let
  val theorem=arithmeticTheory.ADD1
  val facts=map(fn name=>(name,theorem))["p","alias","other"]
  val ctx=context{environment=Context.snapshot(),compatibility="packed read",
    schema="packed read features",facts=facts}
  fun observation origin=case human ctx{subject=Saved "p",theorem=theorem,
    features=["","a\000","ordinary"],dependencies=SOME["p","alias","other"],
    original_count=3,definition=false,provenance=origin} of
      Verified value=>value | _=>raise Fail "packed read input"
  val state=foldl(fn(origin,s)=> #state(add{epoch=0,
    observation=observation origin}s)) (empty ctx) ["z","a"]
in (ctx,state) end
fun public old=with_mode old false(fn()=>let
  val(ctx,state)=fixture()
  val wire=encode_snapshot(SOME(hhAuthority.fixture "first"))state
  val (stored,_)=test_checked_identity_mode true NONE(fn()=>
    decode_snapshot{context=ctx,authority=SOME(hhAuthority.fixture "second")}
      wire)
  val actual=snapshot_projection stored
in (wire,encode_retained stored,usage actual,premise_counts actual,
    document_counts actual,observation_entries actual) end)
fun public_cases ()=public true=public false
fun malformed_cases ()=with_mode true false(fn()=>
  FeatureHashSetFixture.malformed false)=with_mode false false(fn()=>
  FeatureHashSetFixture.malformed false)
fun micro ()=if not V.packed_native_word_read then
  print "PACKED_READ_MICRO portable fallback; native width unavailable\n"
else let
  val input=Word8Vector.tabulate(1048576,fn i=>Word8.fromInt((i*73+19)mod256))
  val count=2097152
  fun run read=let
    val clock=Timer.startRealTimer()
    fun loop i sum=if i=count then sum else
      loop(i+1)(sum+read(input,i mod 262144))
    val sum=loop 0 (0:IntInf.int)
  in (sum,Time.toReal(Timer.checkRealTimer clock)) end
  val (old,old_seconds)=run(fn pair=>IntInf.fromInt(old_vector pair))
  val (now,new_seconds)=run(fn pair=>
    IntInf.fromInt(V.test_packed_vector_product pair))
  val _=if old=now then () else raise Fail "packed reader micro parity"
in print("PACKED_READ_MICRO reads="^Int.toString count^
  " old_seconds="^Real.toString old_seconds^
  " native_seconds="^Real.toString new_seconds^"\n") end
end
fun test_packed_read_values()=PackedReadFixture.values()
fun test_packed_read_fences()=PackedReadFixture.fences()
fun test_packed_read_ledgers()=PackedReadFixture.ledgers()
fun test_packed_read_public()=PackedReadFixture.public_cases()
fun test_packed_read_malformed()=PackedReadFixture.malformed_cases()
fun test_packed_read_micro()=PackedReadFixture.micro()
