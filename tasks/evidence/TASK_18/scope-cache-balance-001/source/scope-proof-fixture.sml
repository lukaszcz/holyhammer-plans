structure ScopeProofFixture = struct
open Codec
structure V=V2Syntax
fun result value=TypedRefsFixture.outcome value
fun scratch (V.Meter{scratch,...})= !scratch
fun with_cache count capacity enabled action=let
  val meter=V.new_meter()
  val slot=ref(NONE:closed_scope_data option)
  val previous=(!V.test_scope_capacity,!V.test_scope_enabled,
    !V.test_scope_dense)
  val _=V.test_scope_dense:= !V.test_scope_fixture_dense
  val _=V.test_scope_capacity:=capacity
  val _=V.test_scope_enabled:=enabled
  val outcome=Exn.capture(fn()=>
    (V.allocate_closed_scopes meter count slot;action(meter,slot)))()
  val _=V.clear_closed_scopes meter slot
  val _=V.test_scope_capacity:= #1 previous
  val _=V.test_scope_enabled:= #2 previous
  val _=V.test_scope_dense:= #3 previous
  val _=if scratch meter=0 then () else raise Fail "scope fee leak"
in Exn.release outcome end
fun run_with enabled capacity custom stop action=codec_guard 1000000 (fn()=>
  with_cache 40 capacity enabled (fn (_,slot)=>let
    val owner=ref()
    val Work{index,expansion,...}=new_work 1000000
    val fuel=Work{index=index,expansion=expansion,
      index_limit=8000000,expansion_limit=4000000}
    val graph=new_recipe_graph NONE (ref(dempty codec_string_compare))
      fuel [] false false 40 (fn _=>())
      (ScopedPrecheckedLayout(owner,slot))
    fun define i parts=ignore(#verified graph
      (CheckedDefinition(owner,i,parts)))
    fun ty i a b=define i
      [Text "t",Text "min",Text "fun",Index a,Index b]
    val _=define 0 [Text "t",Text "min",Text "bool"]
    val _=define 1 [Text "v",Text "'a"]
    val _=define 2 [Text "v",Text "'b"]
    val _=List.app(fn(i,a,b)=>ty i a b)
      [(3,0,0),(4,0,3),(5,1,0),(6,2,0),(7,5,0),(8,6,0),
       (9,1,1),(10,9,0),(11,2,1),(12,11,0)]
    fun constant i t=define i [Text "C",Text "fixture",Text "P",Index t]
    fun apply i f x=define i [Text "A",Index f,Index x]
    fun abs i t b=define i [Text "L",Index t,Index b]
    val _=constant 13 4
    val _=define 14 [Text "F",Text "p",Index 0]
    val _=apply 15 13 14
    val _=apply 16 15 14
    val _=abs 17 1 16
    val _=abs 18 2 16
    val _=constant 19 7
    val _=constant 20 8
    val _=apply 21 19 17
    val _=apply 22 20 18
    val _=define 23 [Text "B",Index 0,Index 1]
    val _=abs 24 1 23
    val _=constant 25 10
    val _=apply 26 25 24
    val _=abs 27 2 23
    val _=constant 28 12
    val _=apply 29 28 27
    val _=define 32 [Text "B",Index 0,Index 0]
    val old_bytes= !codec_compare_bytes
    val old_steps= !codec_compare_steps
    val old_event= !test_refs_event
    val trace=ref ([]:int list)
    val calls=ref 0
    val _=if not custom then () else
      (codec_compare_steps:=(fn()=>
         (trace:=0:: !trace;old_steps()));
       codec_compare_bytes:=(fn n=>(trace:=n:: !trace;old_bytes n)))
    val _=test_refs_event:=(fn event=>(old_event event;
      if #1 event<>"expansion" then () else
        (calls:= !calls+1;if stop=SOME(!calls) then raise Interrupt else ())))
    val _=test_scope_hits:=0
    val before= !expansion
    fun scope id=result(Exn.capture(fn()=> #scope graph([],Index id))())
    val outcomes=action(scope,slot)
    val spent= !expansion-before
    val hits= !test_scope_hits
    val _=test_refs_event:=old_event
    val _=codec_compare_bytes:=old_bytes
    val _=codec_compare_steps:=old_steps
  in (outcomes,spent,hits,rev(!trace)) end))()
fun run enabled capacity custom stop=run_with enabled capacity custom stop
  (fn(scope,_)=>map scope [21,22,26,29,32,21])
val expected=["ok","ok","ok","fail:unbound or mistyped",
  "fail:unbound or mistyped","ok"]
fun semantics ()=let
  val (old,_,_,_)=run false NONE false NONE
  val (actual,_,hits,_)=run true NONE false NONE
in old=expected andalso actual=old andalso hits>0 end
fun collision ()=let
  val (old,_,_,_)=run false NONE false NONE
  val (actual,_,_,_)=run true (SOME 1) false NONE
  val (denied,_,_,_)=run true (SOME 0) false NONE
in actual=old andalso denied=old end
fun work ()=let
  val (old,a,_,_)=run false NONE false NONE
  val (actual,b,hits,_)=run true NONE false NONE
in old=actual andalso hits>0 andalso b<a end
fun hooks ()=let
  val old=run false NONE true NONE
  val actual=run true NONE true NONE
  val (a,_,hits,events)=actual
  val interrupted=run true NONE true (SOME 3)
  val baseline=run false NONE true (SOME 3)
in old=actual andalso a=expected andalso hits=0 andalso not(null events)
  andalso interrupted=baseline andalso semantics() end
fun limits ()=let
  fun one depth shared=with_cache (5+3*depth) NONE true (fn (_,slot)=>let
    val previous= !V.test_scope_override
    val _=V.test_scope_override:=SOME slot
    val outcome=Exn.capture(fn()=>TypeIdFixture.scope_test false depth shared)()
    val _=V.test_scope_override:=previous
  in Exn.release outcome end)
in one 22 true="resource:scope depth/work" andalso
  one 4096 false="ok" andalso
  one 4097 false="resource:scope depth/work" end
fun allocation ()=let
  val previous_dense= !V.test_scope_dense
  val _=V.test_scope_dense:=false
  fun one room kind=let
    val meter=V.new_meter()
    val slot=ref(NONE:closed_scope_data option)
    val amount=2080+96*4
    val initial=V.scratch_limit-room
    val _=V.reserve meter initial
    val saved= !V.test_scope_probe
    val _=V.test_scope_probe:=(fn event=>
      if event="paid" andalso (kind=1 orelse kind=4) then
        raise Fail "scope allocation"
      else if event="paid" andalso kind=2 then raise Interrupt
      else if event="installed" andalso kind=3 then
        Thread.interrupt(Thread.self())
      else if event="refunded" andalso kind=4 then
        Thread.interrupt(Thread.self()) else ())
    val outcome=Exn.capture(fn()=>Thread_Attributes.with_attributes
      Thread_Attributes.private_interrupts(fn _=>
        V.allocate_closed_scopes meter 4 slot))()
    val _=V.test_scope_probe:=saved
    val expected=if room<amount then
        result outcome="ok" andalso not(Option.isSome(!slot)) andalso
        scratch meter=initial
      else if kind=0 then result outcome="ok" andalso
        Option.isSome(!slot) andalso scratch meter=initial+amount
      else (result outcome=(if kind=1 orelse kind=4 then
          "fail:scope allocation" else "interrupt")) andalso
        not(Option.isSome(!slot)) andalso scratch meter=initial
    val _=V.clear_closed_scopes meter slot
  in expected andalso scratch meter=initial end
  val outcome=Exn.capture(fn()=>one (2080+96*4-1) 0 andalso
    List.all(fn k=>one (2080+96*4) k) [0,1,2,3,4])()
  val _=V.test_scope_dense:=previous_dense
in Exn.release outcome end
fun owner ctx wire=SymbolAdmissionFixture.with_scope ctx wire
  (fn(meter,proof)=>let
    val scope_fee= #test_scope_fee proof()
    val total= #test_total_charge proof()
    val initial=scratch meter
    val amount=V.scratch_limit-initial+1
    val _=V.reserve meter amount
    val _=V.release meter amount
    val evicted= #test_scope_fee proof()=0 andalso
      #test_generation proof()=1 andalso scratch meter=initial-total
    val Context{compatibility,...}=ctx
    val p= #neutral proof compatibility 0
    val _= #use_neutral proof compatibility 0 p
  in scope_fee>0 andalso evicted andalso #test_scope_fee proof()=0 end)

fun saved (slot:closed_scope_data option ref)=case !slot of NONE=>NONE
  | SOME{storage=SparseScopes(keys,counts,heights),...}=>let
      val n=Array.sub(counts,0)
    in if n=0 then NONE else
      SOME(Array.sub(keys,0),n,Array.sub(heights,0)) end
  | SOME{storage=PackedSparseScopes(keys,values),...}=>let
      val code=Array.sub(values,0)
    in if code=0 then NONE else SOME(Array.sub(keys,0),
      code div packed_scope_radix,code mod packed_scope_radix) end
  | SOME _=>raise Fail "expected sparse proof fixture"
fun replacement ()=let
  val (old,a,_,_)=run_with false NONE false NONE
    (fn(scope,_)=>map scope [16,21,21,16,22,21])
  val ((actual,states),b,hits,_)=run_with true (SOME 1) false NONE
    (fn(scope,slot)=>let
      val small=scope 16
      val first=saved slot=SOME(16,5,2)
      val large=scope 21
      val larger=saved slot=SOME(21,8,4)
      val repeated=scope 21
      val small_again=scope 16
      val retained=saved slot=SOME(21,8,4)
      val tied=scope 22
      val equal_retained=saved slot=SOME(21,8,4)
      val final=scope 21
    in ([small,large,repeated,small_again,tied,final],
      first andalso larger andalso retained andalso equal_retained)end)
in actual=old andalso List.all(fn x=>x="ok")actual andalso states
  andalso hits>=3 andalso b<a end
fun publication ()=let
  fun one phase=let
    val ((interrupted,retry,atomic),_,_,_)=
      run_with true (SOME 1) false NONE (fn(scope,slot)=>let
        val _=scope 16
        val prior= !test_scope_publish_probe
        val entry_before=ref NONE
        val seen=ref false
        val _=test_scope_publish_probe:=(fn(event,id)=>
          if event=phase andalso id=21 then
            (seen:=true;entry_before:=saved slot;raise Interrupt) else ())
        val interrupted=scope 21
        val _=test_scope_publish_probe:=prior
        val intact= !seen andalso saved slot= !entry_before
        val retry=scope 21
      in (interrupted,retry,intact andalso saved slot=SOME(21,8,4))end)
  in interrupted="interrupt" andalso retry="ok" andalso atomic end
in one "before" andalso one "after" end
end
fun test_scope_proofs_semantics ()=ScopeProofFixture.semantics()
fun test_scope_proofs_collision ()=ScopeProofFixture.collision()
fun test_scope_proofs_work ()=ScopeProofFixture.work()
fun test_scope_proofs_hooks ()=ScopeProofFixture.hooks()
fun test_scope_proofs_limits ()=ScopeProofFixture.limits()
fun test_scope_proofs_allocation ()=ScopeProofFixture.allocation()
fun test_scope_proofs_owner ctx wire=ScopeProofFixture.owner ctx wire
fun test_scope_proofs_replacement ()=ScopeProofFixture.replacement()
fun test_scope_proofs_publication ()=ScopeProofFixture.publication()
