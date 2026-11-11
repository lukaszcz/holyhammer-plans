structure OwnedStepFixture = struct
open Codec
fun sample ctx theorem=let
  val features=List.tabulate(48,fn i=>"owned-step-"^Int.toString i)
  val observation=case human ctx{subject=Anonymous,theorem=theorem,
    features=features,dependencies=SOME["p","alias"],original_count=2,
    definition=false,provenance="owned step"}of Verified value=>value
      | _=>raise Fail "owned step observation"
  val state= #state(add{epoch=0,observation=observation}(empty ctx))
in(observation,encode_snapshot(SOME(hhAuthority.fixture "first"))state)end
fun normalized(Exn.Res stored)=let val state=snapshot_projection stored
  in("ok",SOME(encode_retained stored,usage state,premise_counts state,
       document_counts state,observation_entries state))end
  | normalized(Exn.Exn Interrupt)=("interrupt",NONE)
  | normalized(Exn.Exn(CodecFailure(Resource message)))=
      ("resource:"^message,NONE)
  | normalized(Exn.Exn(CodecFailure(Malformed message)))=
      ("malformed:"^message,NONE)
  | normalized(Exn.Exn error)=(General.exnMessage error,NONE)
fun run legacy mode stop budget ctx wire=
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original=>let
      val saved=(!test_owned_step_old,!test_active_enabled,
        !test_disable_count_batches,!test_batch_trace,!test_batch_step_probe,
        !test_batch_make_probe,!restore_limit,!test_active_balanced)
      val live= !test_active_numeric_live
      val _=test_owned_step_old:=legacy val _=test_active_enabled:=true
      val _=test_disable_count_batches:=false
      val _=test_active_balanced:=true val _=restore_limit:=budget
      val trace=ref[] val hooks=ref([]:(int*int)list)
      val ticks=ref 0 val fuel=ref(NONE:int ref option)
      val _=test_batch_trace:=SOME trace
      val _=test_owned_step_df:=0 val _=test_owned_step_counts:=0
      val _=test_batch_admitted:=0
      val _=test_batch_step_probe:=if stop<0 then test_batch_step_noop else
        (fn()=>(ticks:= !ticks+1;if !ticks=stop then raise Interrupt else()))
      val _=test_batch_make_probe:=(fn()=>let
        val _=fuel:= !shared_restore
        val owned= !codec_restore_step
        fun second n=(hooks:=(2,n):: !hooks;
          if mode=2 andalso length(!hooks)=3 then raise Fail "custom step"
          else owned n)
        fun first n=(hooks:=(1,n):: !hooks;codec_restore_step:=second;owned n)
      in if mode=1 orelse mode=2 then codec_restore_step:=first
         else if mode=3 then let val fired=ref false
           in test_batch_step_probe:=(fn()=>if !fired then () else
             (fired:=true;codec_restore_step:=second))end
         else if mode=4 then Thread.interrupt(Thread.self())else()end)
      val answer=Exn.capture(fn()=>Thread_Attributes.with_attributes original
        (fn _=> #1(test_checked_identity_mode true NONE(fn()=>
          decode_snapshot{context=ctx,
            authority=SOME(hhAuthority.fixture "second")}wire))))()
      val final_fuel=case !fuel of NONE=> ~1|SOME value=> !value
      val df= !test_owned_step_df val counts= !test_owned_step_counts
      val admitted= !test_batch_admitted
      val clean= !test_active_numeric_live=live andalso !test_active_balanced
      val(old,active,disabled,oldtrace,probe,maker,limit,balanced)=saved
      val _=test_owned_step_old:=old val _=test_active_enabled:=active
      val _=test_disable_count_batches:=disabled
      val _=test_batch_trace:=oldtrace val _=test_batch_step_probe:=probe
      val _=test_batch_make_probe:=maker val _=restore_limit:=limit
      val _=test_active_balanced:=balanced
    in(normalized answer,rev(!trace),rev(!hooks),final_fuel,
       df,counts,admitted,clean)end)
fun same((value,trace,hooks,fuel,_,_,_,clean),
         (other,oldtrace,oldhooks,oldfuel,_,_,_,oldclean))=
  value=other andalso trace=oldtrace andalso hooks=oldhooks andalso
  fuel=oldfuel andalso clean andalso oldclean
fun pair mode stop budget ctx wire=
  same(run false mode stop budget ctx wire,
       run true mode stop budget ctx wire)
fun default ctx theorem=let
  val(obs,wire)=sample ctx theorem
  val(actual,trace,_,fuel,df,counts,admitted,clean)=
    run false 0 ~1 1000000000 ctx wire
  val(_,_,_,_,old_df,old_counts,_,_)=run true 0 ~1 1000000000 ctx wire
in #1 actual="ok" andalso not(null trace)andalso fuel>0 andalso
  df=48 andalso counts=96 andalso admitted>0 andalso clean
  andalso old_df=0 andalso old_counts=0
  andalso pair 0 ~1 1000000000 ctx wire
  andalso CountBatchFixture.merge obs end
fun custom ctx theorem=let
  val(_,wire)=sample ctx theorem
  val(value,_,hooks,_,df,counts,admitted,clean)=
    run false 1 ~1 1000000000 ctx wire
  val failure=run false 2 ~1 1000000000 ctx wire
in #1 value="ok" andalso length hooks>3 andalso hd hooks=(1,50)
  andalso List.all(fn(tag,_)=>tag=2)(tl hooks)
  andalso df=0 andalso counts=0 andalso admitted>0 andalso clean
  andalso pair 1 ~1 1000000000 ctx wire
  andalso #1(#1 failure)="malformed:custom step"
  andalso pair 2 ~1 1000000000 ctx wire end
fun limits ctx theorem=let
  val(_,wire)=sample ctx theorem
  val(_,trace,_,fuel,_,_,_,_)=run false 0 ~1 1000000000 ctx wire
  fun one budget=pair 0 ~1 budget ctx wire
  val exact=run false 0 ~1 fuel ctx wire
  val short=run false 0 ~1(fuel-1)ctx wire
in fuel=foldl op+ 0 trace andalso #1(#1 exact)="ok"
  andalso #1(#1 short)="resource:restore work"
  andalso List.all one[0,49,50,fuel-1,fuel] end
fun interrupts ctx theorem=let
  val(obs,wire)=sample ctx theorem
  val(_,trace,_,_,_,_,_,_)=run false 0 ~1 1000000000 ctx wire
  val cuts=Lib.mk_set[1,length trace div 2,length trace]
  fun one at=let
    val(value,_,_,_,df,counts,_,clean)=run false 0 at 1000000000 ctx wire
  in #1 value="interrupt" andalso clean andalso df=0 andalso counts=0
    andalso pair 0 at 1000000000 ctx wire end
  fun queued legacy=let
    val completed=ref false
    val answer=Exn.capture(fn()=>Thread_Attributes.with_attributes
      Thread_Attributes.no_interrupts(fn _=>let
        val(value,_,_,_,df,counts,_,clean)=
          run legacy 4 ~1 1000000000 ctx wire
        val _=completed:=(#1 value="ok" andalso clean andalso
          (legacy orelse(df=48 andalso counts=96)))
      in Thread_Attributes.expose_interrupt()end))()
  in !completed andalso(case answer of Exn.Exn Interrupt=>true|_=>false)end
in List.all one cuts andalso queued false andalso queued true
  andalso CountBatchFixture.faults obs end
fun probe ctx theorem=let
  val(_,wire)=sample ctx theorem
  val(value,_,hooks,_,df,counts,admitted,clean)=
    run false 3 ~1 1000000000 ctx wire
in #1 value="ok" andalso not(null hooks)andalso
  df=0 andalso counts=0 andalso admitted>0 andalso clean
  andalso pair 3 ~1 1000000000 ctx wire end
end
fun test_owned_step_default ctx theorem=OwnedStepFixture.default ctx theorem
fun test_owned_step_custom ctx theorem=OwnedStepFixture.custom ctx theorem
fun test_owned_step_limits ctx theorem=OwnedStepFixture.limits ctx theorem
fun test_owned_step_interrupts ctx theorem=
  OwnedStepFixture.interrupts ctx theorem
fun test_owned_step_probe ctx theorem=OwnedStepFixture.probe ctx theorem
