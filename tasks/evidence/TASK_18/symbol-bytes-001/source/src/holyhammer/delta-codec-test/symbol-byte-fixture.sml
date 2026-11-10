structure SymbolByteFixture = struct
structure V=Codec.V2Syntax
fun scratch(V.Meter{scratch,...})= !scratch
fun costs(V.Meter{work,...})=let val Codec.Work{index,expansion,...}= !work
  in(!index,!expansion)end
fun with_scope enabled shared custom ctx wire action=codec_guard Codec.limit
  (fn()=>let
    val disabled= !test_symbol_byte_disabled
    val steps= !codec_compare_steps
    val _=test_symbol_byte_disabled:=not enabled
    val _=if custom then codec_compare_steps:=(fn()=>steps())else()
    val meter=V.new_meter()
    val arena=V.parse meter{owner=wire,start=0,len=size wire}
    val prepared=V.prepare meter arena
    fun current()=if current_context ctx then()else
      raise CodecFailure(Unauthorized "byte fixture changed")
    val Context{environment,generation,...}=ctx
    val source=if shared then Codec.SharedWorld(valOf(V2World.capture
      {context=ctx,environment=environment,generation=generation,
       namespace=hhAuthority.capture_namespace_fence(),live=false}))
      else Codec.Standalone{context=ctx,current=current}
    val proof=Codec.new_v2_certificates_source source prepared
    val result=Exn.capture(fn()=>action(meter,proof))()
    val _= #close proof()
    val _=test_symbol_byte_disabled:=disabled
    val _=codec_compare_steps:=steps
  in Exn.release result end)()
fun parity ctx wire=let
  fun one enabled=with_scope enabled true false ctx wire(fn(meter,proof)=>let
    val initial= #test_charge proof()
    val _= #test_activate proof 0
    val _= #test_activate proof 0
    val warm= #test_cached proof 0 andalso not(#test_cached proof 1)
    val filled= #test_charge proof()
    val neutral= #neutral proof "v2-compat-source" 0
    val live= #live proof neutral
    val _= #use_live proof 0 live
    val _= #use_live proof 0 live
    val shared= #test_cached proof 0 andalso #test_cached proof 1
    val fee= #test_charge proof()
  in(initial,filled,fee,warm,shared,costs meter,
     #test_byte_live proof(),#test_mark_count proof())end)
  val(a,b,c,warm,shared,work,bytes,marks)=one true
  val(x,y,z,old_warm,old_shared,old_work,old_bytes,_)=one false
in a=98 andalso b=a andalso c=a+160 andalso warm andalso shared
  andalso bytes andalso marks=2 andalso x=80 andalso y=x+64
  andalso z=x+160+128 andalso old_warm andalso old_shared
  andalso not old_bytes andalso work=old_work end
fun fallback ctx wire=let
  fun one shared custom=with_scope true shared custom ctx wire
    (fn(_,proof)=>let val initial= #test_charge proof()
      val _= #test_activate proof 0 val _= #test_activate proof 0
    in not(#test_byte_live proof()) andalso initial=80 andalso
      #test_charge proof()=initial+64 andalso #test_cached proof 0 end)
in one false false andalso one true true andalso
  SymbolAdmissionFixture.capacity ctx wire end
fun lifecycle ctx wire=with_scope true true false ctx wire
  (fn(meter,proof)=>let
    val _= #test_activate proof 0
    val initial=scratch meter val fee= #test_total_charge proof()
    val amount=V.scratch_limit-initial+1
    val _=V.reserve meter amount val _=V.release meter amount
    val clean= #test_generation proof()=1 andalso
      #test_total_charge proof()=0 andalso scratch meter=initial-fee
    val _= #test_activate proof 0
  in clean andalso not(#test_cached proof 0) andalso
    not(#test_byte_live proof()) andalso #test_charge proof()=0 end)
fun interrupts ctx wire=let
  fun one phase=with_scope true true false ctx wire(fn(_,proof)=>let
    val fee= #test_charge proof() val old= !test_symbol_byte_probe
    val fired=ref false
    val _=test_symbol_byte_probe:=(fn(event,_)=>if event=phase then
      (fired:=true;raise Interrupt)else())
    val stopped=Exn.capture(#test_activate proof)0
    val _=test_symbol_byte_probe:=old
    val valid= #test_cached proof 0=(phase="after")
    val _= #test_activate proof 0
  in !fired andalso valid andalso #test_cached proof 0 andalso
    #test_charge proof()=fee andalso
    (case stopped of Exn.Exn Interrupt=>true|_=>false)end)
  fun stale()=with_scope true true false ctx wire(fn(_,proof)=>let
    val fee= #test_charge proof() val old= !test_symbol_byte_probe
    val _=test_symbol_byte_probe:=(fn(event,_)=>if event="before" then
      hhAuthority.fixture_dirty true else())
    val stopped=Exn.capture(#test_activate proof)0
    val _=test_symbol_byte_probe:=old
    val _=hhAuthority.fixture_dirty false
    val clear=not(#test_cached proof 0)andalso #test_charge proof()=fee
    val _= #test_activate proof 0
  in clear andalso #test_cached proof 0 andalso
    (case stopped of Exn.Exn(CodecFailure(Unauthorized _))=>true|_=>false)end)
  fun stale_hit()=with_scope true true false ctx wire(fn(_,proof)=>let
    val _= #test_activate proof 0 val fee= #test_charge proof()
    val _=hhAuthority.fixture_dirty true
    val result=Exn.capture(#test_activate proof)0
    val _=hhAuthority.fixture_dirty false
    val _= #test_activate proof 0
  in #test_cached proof 0 andalso #test_charge proof()=fee andalso
    (case result of Exn.Exn(CodecFailure(Unauthorized _))=>true|_=>false)end)
  fun cleared()=with_scope true true false ctx wire(fn(_,proof)=>let
    val old= !test_symbol_byte_probe
    val _=test_symbol_byte_probe:=(fn(event,_)=>if event="before" then
      #close proof()else())
    val _= #test_activate proof 0
    val _=test_symbol_byte_probe:=old
  in #test_generation proof()=1 andalso #test_charge proof()=0 andalso
    not(#test_cached proof 0)end)
  fun queued()=let
    val completed=ref false val old= !test_symbol_byte_probe
    val outcome=Exn.capture(fn()=>Thread_Attributes.with_attributes
      Thread_Attributes.no_interrupts(fn _=>let
        val _=test_symbol_byte_probe:=(fn(event,_)=>if event="before" then
          Thread.interrupt(Thread.self())else())
        val _=with_scope true true false ctx wire(fn(_,proof)=>
          (#test_activate proof 0;completed:= #test_cached proof 0))
        val _=test_symbol_byte_probe:=old
      in Thread_Attributes.expose_interrupt()end))()
    val _=test_symbol_byte_probe:=old
  in !completed andalso(case outcome of Exn.Exn Interrupt=>true|_=>false)end
in one "before" andalso one "after" andalso stale() andalso
  stale_hit() andalso cleared() andalso queued() end
end
fun test_symbol_bytes_parity ctx wire=SymbolByteFixture.parity ctx wire
fun test_symbol_bytes_fallback ctx wire=SymbolByteFixture.fallback ctx wire
fun test_symbol_bytes_lifecycle ctx wire=SymbolByteFixture.lifecycle ctx wire
fun test_symbol_bytes_interrupts ctx wire=SymbolByteFixture.interrupts ctx wire
fun test_symbol_byte_mode enabled action=let
  val old= !test_symbol_byte_disabled
  val prior_count= !test_symbol_byte_admitted
  val _=test_symbol_byte_disabled:=not enabled
  val result=Exn.capture action()
  val _=test_symbol_byte_disabled:=old
in(Exn.release result,!test_symbol_byte_admitted-prior_count)end
