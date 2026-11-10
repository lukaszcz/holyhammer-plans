structure PackedDenseFixture = struct
open Codec
structure V=V2Syntax
fun supported()=case Int.maxInt of NONE=>false
  | SOME maximum=>IntInf.fromInt maximum>=17184067584
fun with_mode action=let
  val old= !V.test_scope_packed
  val _=V.test_scope_packed:=supported()
  val result=Exn.capture action()
  val _=V.test_scope_packed:=old
in Exn.release result end
fun semantics()=with_mode DenseScopeFixture.semantics
fun admission()=with_mode DenseScopeFixture.admission
fun guards()=with_mode DenseScopeFixture.guards
fun publication()=with_mode DenseScopeFixture.publication
fun lifecycle()=with_mode(fn()=>DenseScopeFixture.with_mode true(fn()=>
  ScopeProofFixture.with_cache 40 NONE true(fn(meter,slot)=>let
    val V.Meter{scratch,evictions,...}=meter
    val fee=case !slot of NONE=>0 | SOME{charge,...}=>charge
    val exact=case !slot of
        SOME{storage=PackedDenseScopes values,...}=>let
          val maximum=4194304*packed_scope_radix+4096
          val _=Array.update(values,0,maximum)
          val decoded=DenseScopeFixture.entry slot 0
          val _=Array.update(values,0,0)
        in supported() andalso decoded=SOME(4194304,4096)
          andalso fee=2080+8*40 end
      | SOME{storage=DenseScopes _,...}=>not(supported())
          andalso fee=2080+16*40
      | _=>false
    val old= !evictions
    val cleared=ref 0
    val cell=ref(SOME(fn()=>(cleared:= !cleared+1;
      V.clear_closed_scopes meter slot)))
    val _=evictions:=cell::old
    val amount=V.scratch_limit- !scratch+1
    val _=V.reserve meter amount
    val _=V.release meter amount
    val retired=not(Option.isSome(!slot)) andalso !scratch=0
    val _=cell:=NONE
    val _=evictions:=old
    val _=V.clear_closed_scopes meter slot
  in exact andalso retired andalso !cleared=1 andalso !scratch=0 end)))
end
fun test_packed_dense_semantics()=PackedDenseFixture.semantics()
fun test_packed_dense_admission()=PackedDenseFixture.admission()
fun test_packed_dense_guards()=PackedDenseFixture.guards()
fun test_packed_dense_publication()=PackedDenseFixture.publication()
fun test_packed_dense_lifecycle()=PackedDenseFixture.lifecycle()
