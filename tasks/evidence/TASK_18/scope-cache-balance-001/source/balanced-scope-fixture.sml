structure BalancedScopeFixture = struct
open Codec
structure V=V2Syntax
fun with_mode packed dense action=let
  val old=(!V.test_scope_packed,!V.test_scope_dense,
    !V.test_scope_fixture_dense)
  val _=V.test_scope_packed:=(packed andalso PackedDenseFixture.supported())
  val _=V.test_scope_dense:=dense
  val _=V.test_scope_fixture_dense:=dense
  val result=Exn.capture action()
  val _=V.test_scope_packed:= #1 old
  val _=V.test_scope_dense:= #2 old
  val _=V.test_scope_fixture_dense:= #3 old
in Exn.release result end
fun capacity()=let
  fun one packed dense count room=with_mode packed dense(fn()=>let
    val meter as V.Meter{scratch,...}=V.new_meter()
    val slot=ref(NONE:closed_scope_data option)
    val initial=V.scratch_limit-room
    val _=V.reserve meter initial
    val _=V.allocate_closed_scopes meter count slot
    val wide=packed andalso PackedDenseFixture.supported()
    val width=if wide then 8 else 16
    val cap=Int.min(count,8192)
    val fee=2080+96*cap
    val dense_fee=2080+width*count
    val want_dense=dense andalso dense_fee<=fee andalso dense_fee<=room
    val want_some=want_dense orelse fee<=room
    val exact=case !slot of NONE=>not want_some
      | SOME{storage,charge,...}=>want_some andalso charge<=fee andalso
        (case storage of
          PackedDenseScopes values=>wide andalso want_dense andalso
            Array.length values=count andalso charge=dense_fee
        | DenseScopes(a,b)=>not wide andalso want_dense andalso
            Array.length a=count andalso Array.length b=count andalso
            charge=dense_fee
        | PackedSparseScopes(keys,values)=>wide andalso not want_dense
            andalso charge=fee andalso
            Array.length keys=Int.min(count,6*cap) andalso
            Array.length values=Array.length keys andalso
            Array.foldl(fn(n,ok)=>ok andalso n=0)true keys andalso
            Array.foldl(fn(n,ok)=>ok andalso n=0)true values
        | SparseScopes(keys,counts,heights)=>not wide andalso
            not want_dense andalso charge=fee andalso
            Array.length keys=Int.min(count,4*cap) andalso
            Array.length counts=Array.length keys andalso
            Array.length heights=Array.length keys)
    val held=case !slot of NONE=>0 | SOME{charge,...}=>charge
    val charged= !scratch=initial+held
    val _=V.clear_closed_scopes meter slot
  in exact andalso charged andalso !scratch=initial end)
  val fee=2080+96*8192
  val cases=[(false,true,49152,fee),(false,true,49153,fee),
    (true,true,98304,fee),(true,true,98305,fee),
    (true,true,120000,V.scratch_limit),
    (true,false,120000,fee),(true,false,120000,fee-1),
    (false,false,120000,fee),(true,false,7,2080+96*7)]
in List.all(fn(p,d,n,room)=>one p d n room)cases end
fun semantics()=let
  fun run packed=with_mode packed false(fn()=>
    ScopeProofFixture.run true(SOME 1)false NONE)
  val old=run false
  val actual=run true
in old=actual andalso with_mode true false(fn()=>
  ScopeProofFixture.semantics() andalso ScopeProofFixture.collision()
  andalso ScopeProofFixture.work() andalso ScopeProofFixture.replacement())
end
fun guards()=with_mode true false(fn()=>ScopeProofFixture.hooks()
  andalso ScopeProofFixture.limits() andalso ScopeProofFixture.allocation())
fun publication()=with_mode true false CompactScopeFixture.publication
fun lifecycle()=with_mode true false(fn()=>
  CompactScopeFixture.with_graph NONE true
    (fn(meter,slot,scope,roots,_)=>let
      val first=map scope roots
      val initial=ScopeProofFixture.scratch meter
      val fee=case !slot of NONE=>0 | SOME{charge,...}=>charge
      val V.Meter{evictions,...}=meter
      val old= !evictions
      val calls=ref 0
      val cell=ref(SOME(fn()=>(calls:= !calls+1;
        V.clear_closed_scopes meter slot)))
      val _=evictions:=cell::old
      val amount=V.scratch_limit-initial+1
      val _=V.reserve meter amount
      val _=V.release meter amount
      val _=cell:=NONE
      val _=evictions:=old
      val again=map scope roots
      val _=V.clear_closed_scopes meter slot
    in fee>0 andalso first=again andalso List.all(fn x=>x="ok")again
      andalso !calls=1 andalso not(Option.isSome(!slot))
      andalso ScopeProofFixture.scratch meter=initial-fee end))
end
fun test_balanced_scope_capacity()=BalancedScopeFixture.capacity()
fun test_balanced_scope_semantics()=BalancedScopeFixture.semantics()
fun test_balanced_scope_guards()=BalancedScopeFixture.guards()
fun test_balanced_scope_publication()=BalancedScopeFixture.publication()
fun test_balanced_scope_lifecycle()=BalancedScopeFixture.lifecycle()
