structure JointScopeFixture = struct
open Codec
structure V=V2Syntax
fun owner ctx wire=let
  fun one enabled shared custom expected=
    SymbolByteFixture.with_scope enabled shared custom ctx wire
      (fn(_,proof)=>let
        val n= #test_count proof
        val initial= #test_scope_credit proof()
        val Context{compatibility,...}=ctx
        val _= #neutral proof compatibility 0
        val promoted= #test_scope_credit proof()=initial
        val _= #close proof()
      in n>=5 andalso initial=(if expected then 7*n-32 else 0)
        andalso promoted andalso #test_scope_credit proof()=0 end)
  val denied=let
    val old= !test_joint_pressure
    val _=test_joint_pressure:=true
    val result=Exn.capture(fn()=>
      SymbolByteFixture.with_scope true true false ctx wire
        (fn(meter,proof)=>let
          val paid= !test_joint_reserved
          val _=V.release meter paid
          val _=test_joint_reserved:=0
        in paid>0 andalso #test_charge proof()=0 andalso
          #test_scope_credit proof()=0 end))()
    val _=test_joint_pressure:=old
  in Exn.release result end
in one true true false true andalso one false true false false
  andalso one true false false false andalso one true true true false
  andalso denied end
fun parameters()=let val wide=PackedDenseFixture.supported()
  val count=if wide then 100000 else 60000
  val dense=2080+(if wide then 8 else 16)*count
  val sparse=2080+96*8192
in(count,dense,sparse,96+count,7*count-32)end
fun kind(slot:closed_scope_data option ref)=case !slot of NONE=>"none"
  | SOME{storage=DenseScopes _,...}=>"dense"
  | SOME{storage=PackedDenseScopes _,...}=>"dense" | SOME _=>"sparse"
fun capacity()=BalancedScopeFixture.with_mode true true(fn()=>let
  val(count,dense,sparse,base,saving)=parameters()
  val edge=dense-sparse
  fun one credit room wrapper expected fee=let
    val meter as V.Meter{scratch,...}=V.new_meter()
    val slot=ref(NONE:closed_scope_data option)
    val initial=V.scratch_limit-room
    val _=V.reserve meter initial
    val _=if wrapper then V.allocate_closed_scopes meter count slot else
      V.allocate_closed_scopes_with_credit meter count credit slot
    val held=case !slot of NONE=>0 | SOME{charge,...}=>charge
    val good=kind slot=expected andalso held=fee andalso
      !scratch=initial+held
    val _=V.clear_closed_scopes meter slot
  in good andalso !scratch=initial end
in edge>0 andalso saving>=edge andalso
  base+dense<=64+8*count+sparse andalso
  one 0 V.scratch_limit true "sparse" sparse andalso
  one (~1) V.scratch_limit false "sparse" sparse andalso
  one (edge-1) V.scratch_limit false "sparse" sparse andalso
  one edge V.scratch_limit false "dense" dense andalso
  one saving dense false "dense" dense andalso
  one saving sparse false "sparse" sparse andalso
  one saving(sparse-1)false "none" 0 end)
fun failures()=BalancedScopeFixture.with_mode true true(fn()=>let
  val(count,dense,_,base,saving)=parameters()
  fun one mode=let
    val meter as V.Meter{scratch,evictions,...}=V.new_meter()
    val slot=ref(NONE:closed_scope_data option)
    val _=V.reserve meter base
    val prior= !V.test_scope_probe
    val _=V.test_scope_probe:=(fn event=>if event="paid" andalso mode<2
      then(if mode=0 then raise Fail "joint allocation" else raise Interrupt)
      else if event="installed" andalso mode=3 then
        Thread.interrupt(Thread.self())else())
    val completed=ref false
    val result=Exn.capture(fn()=>Thread_Attributes.with_attributes
      Thread_Attributes.no_interrupts(fn _=>let
        val _=V.allocate_closed_scopes_with_credit meter count saving slot
        val _=completed:=(kind slot="dense" andalso !scratch=base+dense)
        val _=V.clear_closed_scopes meter slot
        val _=V.release meter base
      in if mode=3 then Thread_Attributes.expose_interrupt()else()end))()
    val _=V.test_scope_probe:=prior
    val rolled=kind slot="none" andalso
      !scratch=(if mode<2 then base else 0)
    val _=if mode<2 then V.release meter base else()
    val _=V.allocate_closed_scopes_with_credit meter count saving slot
    val retry=kind slot="dense" andalso !scratch=dense
    val calls=ref 0
    val old= !evictions
    val cell=ref(SOME(fn()=>(calls:= !calls+1;
      V.clear_closed_scopes meter slot)))
    val _=evictions:=cell::old
    val amount=V.scratch_limit- !scratch+1
    val _=V.reserve meter amount val _=V.release meter amount
    val _=cell:=NONE val _=evictions:=old
    val expected=if mode=0 then "fail:joint allocation"
      else if mode=1 orelse mode=3 then "interrupt" else "ok"
  in ScopeProofFixture.result result=expected andalso rolled andalso retry
    andalso(mode<2 orelse !completed)andalso !calls=1 andalso !scratch=0 end
in List.all one[0,1,2,3]end)
end
fun test_joint_scope_owner ctx wire=JointScopeFixture.owner ctx wire
fun test_joint_scope_capacity()=JointScopeFixture.capacity()
fun test_joint_scope_failures()=JointScopeFixture.failures()
