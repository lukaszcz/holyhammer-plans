structure NoHintFixture = struct
open Codec
structure V=V2Syntax
fun run old mode stop kind = CellHintFixture.protected(fn()=>let
  val meter=V.new_meter()
  val _=V.reserve meter 256
  val pool:count_hint_pool={enabled=ref(mode<>0 andalso mode<>3),live=ref 0}
  val table=foldl(fn(f,t)=>dadd f (ref 1) t)
    (dempty Int.compare) [0,1,2]
  val counter=ref(if mode=5 then NumericTree table else NumericFixed table)
  fun visit f=f counter
  val reclaim=reclaim_numeric_hints pool (SOME meter) visit
  val fill=if mode=5 then V.scratch_limit-256-8000 else 0
  val _=V.reserve meter fill
  val _=if mode=5 then ensure_numeric_hints reclaim pool meter counter 128
    else ()
  val events=ref []
  val changed=ref false
  val _=test_nohint_remembers:=0
  val _=codec_restore_step:=(fn n=>let
    val _=events:=n:: !events
    val _=if !changed then () else (changed:=true;
      if mode=2 then reclaim()
      else if mode=3 then (#enabled pool:=true;
        ensure_numeric_hints reclaim pool meter counter 6)
      else if mode=4 then close_numeric_counter(SOME meter)counter else ())
  in if length(!events)=stop then
      if kind=0 then raise CodecFailure(Resource "restore work")
      else if kind=1 then raise Interrupt
      else Thread.interrupt(Thread.self())
    else () end)
  val increment=if old then original_increment_cached_features
    else increment_cached_features
  val outcome=Exn.capture(fn()=>increment reclaim pool meter 0 counter
    [0,1,2,3,4,0]) ()
  val got=case numeric_core counter of NumericClosed=>[]
    | _=>CellHintFixture.values counter
  val calls= !test_nohint_remembers
  val hits=case !counter of NumericCellHints _=>true | _=>false
  val _=finish_numeric_hints pool (SOME meter) visit
  val _=close_numeric_counter(SOME meter)counter
  val _=V.release meter(fill+256)
  val clean= !(#live pool)=0 andalso CellHintFixture.scratch meter=0
  val result=case outcome of Exn.Res()=>"ok"
    | Exn.Exn(CodecFailure(Resource s))=>s
    | Exn.Exn(CodecFailure(Internal s))=>s
    | Exn.Exn Interrupt=>"interrupt"
    | Exn.Exn error=>General.exnMessage error
in ((got,rev(!events),result,clean,hits),calls) end)
fun equal mode stop kind = #1(run true mode stop kind)=
  #1(run false mode stop kind)
fun ordinary () = let
  val (prior,a)=run true 0 ~1 0
  val (actual,b)=run false 0 ~1 0
in prior=actual andalso a=6 andalso b=0 andalso
  #1 actual=[(0,3),(1,2),(2,2),(3,1),(4,1)] andalso
  #3 actual="ok" andalso #4 actual end
fun callbacks () = let
  val (_,cleared)=run false 2 ~1 0
  val (_,installed)=run false 3 ~1 0
in List.all(fn mode=>equal mode ~1 0) [1,2,3,4,5] andalso
  cleared=0 andalso installed=6 andalso
  #3(#1(run false 4 ~1 0))="closed counter" end
fun faults () = List.all(fn mode=>List.all(fn stop=>
  List.all(fn kind=>equal mode stop kind) [0,1])
  [1,2,3,4,5,6]) [0,1,2,3,5] andalso ordinary()
fun queued () = let
  fun one old mode = let
    val saved=ref NONE
    val outcome=Exn.capture(fn()=>Thread_Attributes.with_attributes
      Thread_Attributes.no_interrupts(fn _=>
        (saved:=SOME(run old mode 2 2);
         (* Poll explicitly: ambient synch/defer restoration need not. *)
         Thread_Attributes.expose_interrupt()))) ()
    val interrupted=case outcome of Exn.Exn Interrupt=>true | _=>false
  in (Option.map #1 (!saved),interrupted) end
in List.all(fn mode=>let val prior=one true mode
      val actual=one false mode
    in prior=actual andalso #2 actual andalso
      (case #1 actual of SOME(_,_,"ok",true,_)=>true | _=>false) end)
  [0,1,2,3,5] end
end
fun test_nohint_ordinary ()=NoHintFixture.ordinary()
fun test_nohint_callbacks ()=NoHintFixture.callbacks()
fun test_nohint_faults ()=NoHintFixture.faults()
fun test_nohint_queued ()=NoHintFixture.queued()
