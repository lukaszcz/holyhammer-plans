structure StreamFusionFixture = struct
structure V=Codec.V2Syntax
fun outcome result=case result of Exn.Res value=>("ok",SOME value)
  | Exn.Exn(CodecFailure(Resource name))=>("resource:"^name,NONE)
  | Exn.Exn Interrupt=>("interrupt",NONE)
  | Exn.Exn error=>(General.exnMessage error,NONE)
fun pure_hooks action=let
  val saved=(!V.test_length_event,!test_identity_probe,!test_decimal_probe)
  val _=V.test_length_event:=V.test_fusion_length_noop
  val _=test_identity_probe:=V.test_fusion_identity_noop
  val _=test_decimal_probe:=V.test_fusion_decimal_noop
  val result=Exn.capture action ()
  val _=V.test_length_event:= #1 saved
  val _=test_identity_probe:= #2 saved
  val _=test_decimal_probe:= #3 saved
in Exn.release result end
fun run_body old mode fault remaining budget = codec_guard 1000000 (fn()=>
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original=>let
      val saved=(!V.test_fusion_old,!V.test_fusion_fault)
      val _=V.test_fusion_old:=old
      val _=V.test_fusion_fault:=fault
      val saved_steps= !codec_compare_steps
      val _=if mode=7 then codec_compare_steps:=(fn()=>()) else ()
      val data=ScalarGoalFixture.arena 99 9 30
      val meter as V.Meter{scratch,output,work,...}=V.new_meter()
      val builder=V.new_program_builder meter (Vector.length(#goals data))
      val base= #stream builder
      val wrapped=ref 0
      val authenticated=ref true
      val borrowed=ref(NONE :
        (int * V.program_header * V.program_stream) option)
      fun hit action value=(wrapped:= !wrapped+1;action value)
      fun alter (writer:V.program_stream):V.program_stream=
        {word=if mode=1 then hit(#word writer) else #word writer,
         hypothesis=if mode=2 then
           (fn at=>hit(#hypothesis writer at)) else #hypothesis writer,
         begin_nodes=if mode=3 then hit(#begin_nodes writer)
           else #begin_nodes writer,
         filled=if mode=4 then hit(#filled writer) else #filled writer,
         complete=if mode=5 then hit(#complete writer) else #complete writer,
         owner=if mode=6 then NONE else #owner writer}
      val stream={remember= #remember base,
        run=fn i=>fn action=> #run base i (fn(header,writer)=>let
          val wrong={length= #length header,nodes_size= #nodes_size header,
            hyp_size= #hyp_size header,hypotheses= #hypotheses header,
            conclusion= #conclusion header,node_count= #node_count header,
            metadata= #metadata header,scalar_bytes= #scalar_bytes header+1}
          val _=authenticated:=(!authenticated andalso
            V.owned_stream writer i header andalso
            not(V.owned_stream writer (i+1) header) andalso
            not(V.owned_stream writer i wrong))
          val _=borrowed:=SOME(i,header,writer)
        in action(header,if mode=0 then writer else alter writer) end)}
        :V.stream_capture
      val view=V.materializer_with_stream (#capture builder) stream meter data
      val before_hits= !V.test_fusion_hits
      val before_literal= !V.test_fusion_literal
      val result=Exn.capture(fn()=>Thread_Attributes.with_attributes original
        (fn _=>Thread_Attributes.with_attributes
          Thread_Attributes.private_interrupts (fn _=>let
          val _=Vector.appi(fn(i,_)=>ignore(#goal_size view i)) (#goals data)
          val _= #enable builder()
          val _=case remaining of NONE=>() | SOME n=>
            output:=2147483647-n
          val _=case budget of NONE=>() | SOME n=>let
            val Codec.Work{expansion,expansion_limit,...}= !work
          in work:=Codec.Work{index=ref 0,index_limit=n,expansion=expansion,
              expansion_limit=expansion_limit} end
          val _=Vector.appi(fn(i,_)=> #validate_goal view i) (#goals data)
          val words=Vector.foldr(fn(program,rest)=>
            Word8Vector.foldr(op ::) [] program::rest) [] (#freeze builder())
        in words end)))()
      val hits= !V.test_fusion_hits-before_hits
      val literal= !V.test_fusion_literal-before_literal
      val Codec.Work{index,...}= !work
      val used= !index
      val bytes= !output
      val _= #close builder()
      val _= #close view()
      val _=if !authenticated andalso
        (case !borrowed of NONE=>true | SOME(i,header,writer)=>
          not(V.owned_stream writer i header)) then ()
        else raise Fail "owned receipt index/header/closed guard"
      val _=case Exn.capture (#lookup builder) 0 of
          Exn.Exn(CodecFailure(Internal "closed packed directory"))=>()
        | _=>raise Fail "closed owned directory"
      val _=case Exn.capture (#goal_size view) 0 of
          Exn.Exn(CodecFailure(Internal "closed v2 materializer"))=>()
        | _=>raise Fail "closed materializer arrays"
      val _=V.test_fusion_old:= #1 saved
      val _=V.test_fusion_fault:= #2 saved
      val _=codec_compare_steps:=saved_steps
    in(outcome result,bytes,used,hits,literal,!scratch,!wrapped)end))()
fun run old mode fault remaining budget=pure_hooks(fn()=>
  run_body old mode fault remaining budget)
fun pure ()=let
  val(now,bytes,work,hits,literal,held,_)=run false 0 0 NONE NONE
  val(old,old_bytes,old_work,old_hits,_,old_held,_)=run true 0 0 NONE NONE
in #1 now="ok" andalso now=old andalso bytes=old_bytes andalso
  work<old_work andalso hits>0 andalso literal=0 andalso old_hits=0 andalso
  held=0 andalso old_held=0 end
fun foreign ()=let
  val(expected,bytes,_,_,_,_,_)=run true 0 0 NONE NONE
  fun one mode=let
    val(actual,total,_,hits,literal,held,_)=run false mode 0 NONE NONE
  in actual=expected andalso total=bytes andalso hits=0 andalso literal>0
    andalso held=0 end
in List.all one [1,2,3,4,5,6,7] end
fun probed ()=let
  val baseline= !V.test_fusion_hits
  val parity=StreamGoalFixture.parity() andalso StreamGoalFixture.limits()
    andalso StreamGoalFixture.fallback()
in parity andalso !V.test_fusion_hits=baseline end
fun limits ()=let
  val(initial,bytes,work,_,_,_,_)=run false 0 0 NONE (SOME 1000000)
  val((old_name,_),_,_,_,_,old_held,_)=run true 0 0 NONE(SOME work)
  val((now_name,_),_,_,_,_,held,_)=run false 0 0 NONE(SOME work)
  fun output n=let
    val((a,_),_,_,_,_,x,_)=run false 0 0(SOME n)NONE
    val((b,_),_,_,_,_,y,_)=run true 0 0(SOME n)NONE
    val _=print("FUSION_QUOTA output="^Int.toString n^" new="^a^
      " old="^b^" held="^Int.toString x^","^Int.toString y^"\n")
  in a=b andalso x=y andalso (a<>"ok" orelse x=0) end
  val outputs=List.all output [0,1,7,100,bytes-1,bytes,bytes+1]
  val saturation=ScalarGoalFixture.saturation()
  val later=ScalarGoalFixture.later_error()
  val _=print("FUSION_QUOTA initial="^ #1 initial^
    " work="^IntInf.toString work^" new="^now_name^" old="^old_name^
    " held="^Int.toString held^","^Int.toString old_held^
    " outputs="^Bool.toString outputs^
    " saturation="^Bool.toString saturation^
    " later="^Bool.toString later^"\n")
in #1 initial="ok" andalso old_name="resource:index work" andalso
  now_name="ok" andalso
  held=0 andalso old_held>=0 andalso
  outputs andalso saturation andalso later end
fun interrupts ()=let
  fun one kind=let
    val((name,_),_,_,hits,_,held,_)=run false 0 kind NONE NONE
    val((old_name,_),_,_,_,literal,old_held,_)=
      run true 0 kind NONE NONE
    val((retry,_),_,_,again,_,clean,_)=run false 0 0 NONE NONE
    val _=print("FUSION_IRQ kind="^Int.toString kind^
      " new="^name^" old="^old_name^" held="^Int.toString held^
      ","^Int.toString old_held^"\n")
  in name="interrupt" andalso old_name=name andalso
    hits=1 andalso literal=1 andalso held=old_held andalso
    retry="ok" andalso again>0 andalso clean=0 end
in List.all one [1,2] end
fun public ()=let
  val theorem=arithmeticTheory.ADD1
  val ctx=context{environment=Context.snapshot(),compatibility="fusion",
    schema="fusion",facts=[("p",theorem),("alias",theorem)]}
  val observation=case human ctx{subject=Saved "p",theorem=theorem,
    features=["","a\000","ordinary"],dependencies=SOME["p","alias"],
    original_count=2,definition=false,provenance="fusion"} of
      Verified value=>value | _=>raise Fail "fusion observation"
  val state= #state(add{epoch=0,observation=observation}(empty ctx))
  fun one old=pure_hooks(fn()=>let
    val previous= !V.test_fusion_old
    val _=V.test_fusion_old:=old
    val baseline= !V.test_fusion_hits
    val wire=encode_snapshot(SOME(hhAuthority.fixture "first"))state
    val(stored,_)=test_checked_identity_mode true NONE(fn()=>
      decode_snapshot{context=ctx,authority=SOME(hhAuthority.fixture "second")}
        wire)
    val actual=snapshot_projection stored
    val hits= !V.test_fusion_hits-baseline
    val result=(wire,encode_retained stored,usage actual,premise_counts actual,
      document_counts actual,observation_entries actual)
    val _=V.test_fusion_old:=previous
  in(result,hits)end)
  val(old,none)=one true
  val(now,hits)=one false
  val previous= !V.test_fusion_old
  val _=V.test_fusion_old:=true
  val malformed_old=FeatureHashSetFixture.malformed false
  val _=V.test_fusion_old:=false
  val malformed_now=FeatureHashSetFixture.malformed false
  val _=V.test_fusion_old:=previous
  val _=print("FUSION_PUBLIC parity="^Bool.toString(old=now)^
    " old_hits="^Int.toString none^" new_hits="^Int.toString hits^
    " malformed="^Bool.toString(malformed_old=malformed_now)^"\n")
  (* Tiny public fixtures may correctly retain the bounded fallback. Pure
     owned-path uptake is independently required by pure() above. *)
in old=now andalso none=0 andalso malformed_old=malformed_now end
end
fun test_stream_fusion_pure()=StreamFusionFixture.pure()
fun test_stream_fusion_foreign()=StreamFusionFixture.foreign()
fun test_stream_fusion_probed()=StreamFusionFixture.probed()
fun test_stream_fusion_limits()=StreamFusionFixture.limits()
fun test_stream_fusion_interrupts()=StreamFusionFixture.interrupts()
fun test_stream_fusion_public()=StreamFusionFixture.public()
