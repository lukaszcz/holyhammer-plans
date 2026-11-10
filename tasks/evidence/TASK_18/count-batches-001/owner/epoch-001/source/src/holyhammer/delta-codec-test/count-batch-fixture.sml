structure CountBatchFixture = struct
open Codec
structure V=V2Syntax
fun scratch(V.Meter{scratch,...})= !scratch
fun rows obs : checked_row list = [([],SOME
  (List.tabulate(8,fn _=>obs),
   List.tabulate(4,fn i=>(i,TextIdentity(Int.toString i))),[]))]
fun protected action=CellHintFixture.protected action
fun with_plan obs action=protected(fn()=>let
  val meter=V.new_meter()
  val _=V.reserve meter 256
  val owner=new_numeric_counter()
  val _=prepare_numeric_batches meter owner 8 (rows obs)
  val outcome=Exn.capture(fn()=>action meter owner) ()
  val _=Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn _=>(close_numeric_counter(SOME meter)owner;V.release meter 256))
  val ok=Exn.release outcome
in scratch meter=0 andalso ok end)
fun oracle fs=foldl(fn(xs,t)=>foldl(fn(f,t)=>dadd f
  (1+(case Redblackmap.peek(t,f)of NONE=>0 | SOME n=>n))t)t xs)
  (dempty Int.compare)fs
fun merge obs=with_plan obs(fn _=>fn owner=>let
  val inputs=[[~9,0,4],[],[~9,2,4],[0,4],[],[2,7]]
  val _=List.app(append_numeric_batch owner 0)inputs
  val expected=dlist(oracle inputs)
  val borrowed=case !owner of NumericBatchOwner{features,used,...}=>
      !used=4 andalso PolyML.pointerEq(Array.sub(features,0),hd inputs)
    | _=>false
in borrowed andalso ordered_numeric_batch owner 0=expected andalso
  ordered_numeric_batch owner 0=expected andalso
  ordered_numeric_batch owner 1=[] end)
fun admission ctx obs=protected(fn()=>let
  val meter=V.new_meter() val owner=new_numeric_counter()
  val fee=8192+8*9+16*40+16*8
  val fill=V.scratch_limit-fee+1
  val _=V.reserve meter fill
  val _=prepare_numeric_batches meter owner 8 (rows obs)
  val denied=numeric_batch_df owner<0 andalso scratch meter=fill
  val _=V.release meter 1
  val _=prepare_numeric_batches meter owner 8 (rows obs)
  val exact=numeric_batch_df owner=8 andalso scratch meter=V.scratch_limit
  val _=append_numeric_batch owner 0 []
  val empty=case !owner of NumericBatchOwner{used,...}=> !used=0 | _=>false
  val _=close_numeric_counter(SOME meter)owner
  val _=close_numeric_counter(SOME meter)owner
  val _=V.release meter(fill-1)
  val Context{compatibility,schema,...}=ctx
  val table=CheckedTable{rows=[([obs],NONE)],
    descriptors=Vector.fromList[(compatibility,schema,NONE)],
    source_id_count=0,rebound_id_count=0,direct_ids=true,
    rebound_intern=dempty identity_compare}
  val prior= !test_active_enabled
  val _=test_active_enabled:=true
  val stored=Exn.capture(fn()=>restore_checked_with
    (SOME{binding_count=0,rows=Vector.fromList[]}) (SOME meter)
    (fn()=>()) ctx table) ()
  val _=test_active_enabled:=prior
  val inactive=case Exn.release stored of Loaded{projection,inactive,...}=>
    inactive=1 andalso #active(usage projection)=0 andalso
    null(count_rows projection)
in denied andalso exact andalso empty andalso inactive andalso
  scratch meter=0 end)
fun faults obs=protected(fn()=>let
  fun direct ()=let
    val meter=V.new_meter() val owner=new_numeric_counter()
    val _=V.reserve meter 256
    val saved= !test_batch_make_probe
    val _=test_batch_make_probe:=(fn()=>raise Interrupt)
    val stopped=Exn.capture(fn()=>
      prepare_numeric_batches meter owner 8 (rows obs)) ()
    val _=test_batch_make_probe:=saved
    val clean=scratch meter=256 andalso numeric_batch_df owner<0
    val _=prepare_numeric_batches meter owner 8 (rows obs)
    val _=append_numeric_batch owner 0 [~2,0,3]
    val retry=ordered_numeric_batch owner 0=[(~2,1),(0,1),(3,1)]
    val _=close_numeric_counter(SOME meter)owner
    val _=V.release meter 256
  in clean andalso retry andalso scratch meter=0 andalso
    (case stopped of Exn.Exn Interrupt=>true | _=>false) end
  val retired=ref false
  val queued=Exn.capture(fn()=>Thread_Attributes.with_attributes
    Thread_Attributes.no_interrupts(fn _=>let
      val saved= !test_batch_make_probe
      val _=test_batch_make_probe:=(fn()=>Thread.interrupt(Thread.self()))
      val done=Exn.capture(fn()=>with_plan obs(fn _=>fn owner=>
        (append_numeric_batch owner 0 [1,3];
         ordered_numeric_batch owner 0=[(1,1),(3,1)]))) ()
      val _=test_batch_make_probe:=saved
      val _=retired:=Exn.release done
    in Thread_Attributes.expose_interrupt() end)) ()
in direct() andalso !retired andalso
  (case queued of Exn.Exn Interrupt=>true | _=>false) end)
end
fun test_count_batches_merge obs=CountBatchFixture.merge obs
fun test_count_batches_admission ctx obs=CountBatchFixture.admission ctx obs
fun test_count_batches_faults obs=CountBatchFixture.faults obs
fun test_count_batches_mode enabled stop action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original=>let
      val prior=(!Codec.test_disable_count_batches,!Codec.test_active_enabled,
        !Codec.test_batch_trace,!Codec.test_batch_step_probe,
        !Codec.test_active_balanced)
      val live= !Codec.test_active_numeric_live
      val ticks=ref 0 val events=ref []
      val _=Codec.test_disable_count_batches:=not enabled
      val _=Codec.test_active_enabled:=true
      val _=Codec.test_batch_trace:=SOME events
      val _=Codec.test_batch_admitted:=0
      val _=Codec.test_active_balanced:=true
      val _=Codec.test_batch_step_probe:=(fn()=>
        (ticks:= !ticks+1;if !ticks=stop then raise Interrupt else ()))
      val result=Exn.capture(fn()=>Thread_Attributes.with_attributes original
        (fn _=>action())) ()
      val admitted= !Codec.test_batch_admitted
      val clean= !Codec.test_active_numeric_live=live andalso
        !Codec.test_active_balanced
      val(disabled,active,trace,probe,balanced)=prior
      val _=Codec.test_disable_count_batches:=disabled
      val _=Codec.test_active_enabled:=active
      val _=Codec.test_batch_trace:=trace
      val _=Codec.test_batch_step_probe:=probe
      val _=Codec.test_active_balanced:=balanced
    in(result,rev(!events),admitted,clean)end)
