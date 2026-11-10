structure DenseScopeFixture = struct
open Codec
structure V=V2Syntax
fun with_mode dense action=let
  val previous=(!V.test_scope_dense,!V.test_scope_fixture_dense)
  val _=V.test_scope_dense:=dense
  val _=V.test_scope_fixture_dense:=dense
  val outcome=Exn.capture action()
  val _=V.test_scope_dense:= #1 previous
  val _=V.test_scope_fixture_dense:= #2 previous
in Exn.release outcome end
fun entry (slot:closed_scope_data option ref) i=case !slot of
    SOME{storage=DenseScopes(counts,heights),...}=>
      SOME(Array.sub(counts,i),Array.sub(heights,i))
  | SOME{storage=PackedDenseScopes values,...}=>let
      val code=Array.sub(values,i)
    in SOME(code div packed_scope_radix,code mod packed_scope_radix) end
  | _=>NONE
fun run dense enabled=with_mode dense(fn()=>
  ScopeProofFixture.run enabled NONE false NONE)
fun semantics()=let
  val (old,old_work,_,_)=run false false
  val (actual,actual_work,hits,_)=run true true
  fun shared_case dense=with_mode dense(fn()=>
    ScopeProofFixture.run_with true(SOME 1)false NONE(fn(scope,slot)=>let
      val results=map scope[16,21,22,16,21,22,32]
      val exact=if dense then
          entry slot 16=SOME(5,2) andalso entry slot 21=SOME(8,4)
          andalso entry slot 22=SOME(8,4) andalso entry slot 14=SOME(0,0)
          andalso (case entry slot 32 of SOME(0,_)=>true | _=>false)
        else true
    in (results,exact) end))
  val ((expected,_),sparse_work,_,_)=shared_case false
  val ((shared,exact),dense_work,shared_hits,_)=shared_case true
in old=ScopeProofFixture.expected andalso actual=old andalso hits>0
  andalso actual_work<old_work andalso expected=shared andalso exact
  andalso shared_hits>0 andalso dense_work<sparse_work end
fun kind (slot:closed_scope_data option ref)=case !slot of NONE=>"none"
  | SOME{storage=DenseScopes _,...}=>"dense"
  | SOME{storage=PackedDenseScopes _,...}=>"dense" | SOME _=>"sparse"
fun admission()=with_mode true(fn()=>let
  fun one count room expected=let
    val meter as V.Meter{scratch,...}=V.new_meter()
    val slot=ref(NONE:closed_scope_data option)
    val initial=V.scratch_limit-room
    val _=V.reserve meter initial
    val result=Exn.capture(fn()=>V.allocate_closed_scopes meter count slot)()
    val fee=case !slot of NONE=>0 | SOME{charge,...}=>charge
    val good=ScopeProofFixture.result result="ok" andalso kind slot=expected
      andalso !scratch=initial+fee
      andalso (case !slot of SOME{storage=DenseScopes(a,b),...}=>
        Array.length a=count andalso Array.length b=count andalso
        Array.foldl(fn(n,ok)=>ok andalso n=0)true a andalso
        Array.foldl(fn(n,ok)=>ok andalso n=0)true b
        andalso fee=2080+16*count
      | SOME{storage=PackedDenseScopes values,...}=>
          Array.length values=count andalso
          Array.foldl(fn(n,ok)=>ok andalso n=0)true values andalso
          fee=2080+8*count
      | SOME{storage=SparseScopes(keys,counts,heights),...}=>
          Array.length keys=Int.min(count,4*Int.min(count,8192))
          andalso Array.length counts=Array.length keys
          andalso Array.length heights=Array.length keys
          andalso fee=2080+96*Int.min(count,8192)
      | SOME{storage=PackedSparseScopes(keys,values),...}=>
          Array.length keys=Int.min(count,6*Int.min(count,8192)) andalso
          Array.length values=Array.length keys andalso
          Array.foldl(fn(n,ok)=>ok andalso n=0)true keys andalso
          Array.foldl(fn(n,ok)=>ok andalso n=0)true values andalso
          fee=2080+96*Int.min(count,8192)
      | NONE=>true)
    val _=V.clear_closed_scopes meter slot
  in good andalso !scratch=initial end
  val maximum=case Int.maxInt of SOME n=>n | NONE=>V.scratch_limit
  val sparse=2080+96*8192
  val width=if !V.test_scope_packed then 8 else 16
  val fallback_count=if !V.test_scope_packed then 120000 else 60000
  fun fault mode=let
    val meter as V.Meter{scratch,...}=V.new_meter()
    val slot=ref(NONE:closed_scope_data option)
    val prior= !V.test_scope_probe
    val seen=ref false
    val _=V.test_scope_probe:=(fn event=>
      if event="paid" andalso mode=0 then
        (seen:=true;raise Fail "dense allocation")
      else if event="paid" andalso mode=1 then
        (seen:=true;raise Interrupt)
      else if event="installed" andalso mode=2 then
        (seen:=true;Thread.interrupt(Thread.self())) else ())
    val result=Exn.capture(fn()=>Thread_Attributes.with_attributes
      Thread_Attributes.private_interrupts(fn _=>
        V.allocate_closed_scopes meter 40 slot))()
    val _=V.test_scope_probe:=prior
    val _=V.clear_closed_scopes meter slot
  in !seen andalso !scratch=0 andalso kind slot="none" andalso
    ScopeProofFixture.result result=
      (if mode=0 then "fail:dense allocation" else "interrupt") end
in one 40 (2080+width*40) "dense" andalso
  one 40 (2080+width*40-1) "none" andalso
  one fallback_count sparse "sparse" andalso
  one fallback_count(sparse-1)"none"
  andalso one maximum sparse "sparse" andalso one 0 0 "none"
  andalso List.all fault[0,1,2] end)
fun guards()=with_mode true(fn()=>let
  val (old,a,_,trace)=ScopeProofFixture.run false NONE true NONE
  val (actual,b,hits,seen)=ScopeProofFixture.run true NONE true NONE
  val interrupted=ScopeProofFixture.run true NONE true(SOME 3)
  val expected=ScopeProofFixture.run false NONE true(SOME 3)
in old=actual andalso a=b andalso hits=0 andalso trace=seen
  andalso interrupted=expected andalso ScopeProofFixture.limits() end)
fun publication()=with_mode true(fn()=>let
  fun one phase fault=let
    val ((stopped,retry,valid,seen),_,_,_)=
      ScopeProofFixture.run_with true NONE false NONE(fn(scope,slot)=>let
        val prior= !test_scope_publish_probe
        val fired=ref false
        val _=test_scope_publish_probe:=(fn(event,id)=>
          if event=phase andalso id=21 then
            (fired:=true;if fault then raise Fail "dense publish"
              else raise Interrupt) else ())
        val stopped=scope 21
        val _=test_scope_publish_probe:=prior
        val valid=case entry slot 21 of
            SOME(n,h)=>if phase="dense-after" then n=8 andalso h=4
              else n=0 | _=>false
        val retry=scope 21
      in (stopped,retry,valid andalso entry slot 21=SOME(8,4),!fired) end)
  in stopped=(if fault then "fail:dense publish" else "interrupt")
    andalso retry="ok" andalso valid andalso seen end
  fun queued()=let
    val ((done,interrupted,valid),_,_,_)=
      ScopeProofFixture.run_with true NONE false NONE(fn(scope,slot)=>let
        val prior= !test_scope_publish_probe
        val fired=ref false
        val _=test_scope_publish_probe:=(fn(event,id)=>
          if event="dense-height" andalso id=21 then
            (fired:=true;Thread.interrupt(Thread.self())) else ())
        val completed=ref NONE
        val result=Exn.capture(fn()=>Thread_Attributes.with_attributes
          Thread_Attributes.no_interrupts(fn _=>
            (completed:=SOME(scope 21);
             Thread_Attributes.expose_interrupt())))()
        val _=test_scope_publish_probe:=prior
        val valid= !fired andalso entry slot 21=SOME(8,4)
        val retry=scope 21
      in (!completed,ScopeProofFixture.result result,
          valid andalso retry="ok") end)
  in done=SOME "ok" andalso interrupted="interrupt" andalso valid end
in List.all(fn phase=>one phase false andalso one phase true)
  ["dense-before","dense-height","dense-after"] andalso queued() end)
fun owner ctx wire=with_mode true(fn()=>
  SymbolAdmissionFixture.with_scope ctx wire(fn(meter,proof)=>let
    val dense= #test_scope_dense_mode proof()
    val held= #test_total_charge proof()
    val initial=ScopeProofFixture.scratch meter
    val amount=V.scratch_limit-initial+1
    val _=V.reserve meter amount
    val _=V.release meter amount
    val cleared= #test_scope_fee proof()=0 andalso
      not(#test_scope_dense_mode proof()) andalso
      ScopeProofFixture.scratch meter=initial-held
    val Context{compatibility,...}=ctx
    val neutral= #neutral proof compatibility 0
    val _= #use_neutral proof compatibility 0 neutral
  in dense andalso cleared andalso #test_scope_fee proof()=0 end))
end
fun test_dense_scope_semantics()=DenseScopeFixture.semantics()
fun test_dense_scope_admission()=DenseScopeFixture.admission()
fun test_dense_scope_guards()=DenseScopeFixture.guards()
fun test_dense_scope_publication()=DenseScopeFixture.publication()
fun test_dense_scope_owner ctx wire=DenseScopeFixture.owner ctx wire
