structure CompactScopeFixture = struct
open Codec
structure V=V2Syntax
fun sparse action=DenseScopeFixture.with_mode false action
fun dimensions(slot:closed_scope_data option ref)=case !slot of
    SOME{storage=SparseScopes(keys,counts,heights),charge,...}=>
      SOME(Array.length keys,Array.length counts,Array.length heights,charge)
  | _=>NONE
fun entry(slot:closed_scope_data option ref)id=case !slot of
    SOME{storage=SparseScopes(keys,counts,heights),...}=>let
      val at=id mod Array.length counts
      val n=Array.sub(counts,at)
    in if n=0 then NONE else
      SOME(Array.sub(keys,at),n,Array.sub(heights,at)) end
  | SOME{storage=PackedSparseScopes(keys,values),...}=>let
      val at=id mod Array.length values
      val code=Array.sub(values,at)
    in if code=0 then NONE else SOME(Array.sub(keys,at),
      code div packed_scope_radix,code mod packed_scope_radix) end
  | _=>NONE
fun capacity()=sparse(fn()=>let
  fun one count=ScopeProofFixture.with_cache count NONE true(fn(_,slot)=>let
    val old=Int.min(count,#observations limits)
    val slots=Int.min(count,4*old)
    val exact=dimensions slot=SOME(slots,slots,slots,2080+96*old)
    val empty=case !slot of
        SOME{storage=SparseScopes(keys,counts,heights),...}=>
          Array.foldl(fn(n,ok)=>ok andalso n=0)true keys andalso
          Array.foldl(fn(n,ok)=>ok andalso n=0)true counts andalso
          Array.foldl(fn(n,ok)=>ok andalso n=0)true heights
      | _=>false
  in exact andalso empty end)
  val forced=ScopeProofFixture.with_cache 40(SOME 1)true(fn(_,slot)=>
    dimensions slot=SOME(1,1,1,2080+96))
in List.all one[1,7,8191,8192,8193,32767,32768,32769,100000]
  andalso forced andalso ScopeProofFixture.allocation() end)
fun with_graph capacity enabled action=sparse(fn()=>codec_guard 1000000(fn()=>
  let val span= #observations limits
      val count=4*span+4
  in ScopeProofFixture.with_cache count capacity enabled(fn(meter,slot)=>let
    val owner=ref()
    val fuel as Work{expansion,...}=new_work 1000000
    val graph=new_recipe_graph NONE(ref(dempty codec_string_compare))
      fuel [] false false count(fn _=>())(ScopedPrecheckedLayout(owner,slot))
    fun define i fields=ignore(#verified graph
      (CheckedDefinition(owner,i,fields)))
    val _=define 0[Text "t",Text "min",Text "bool"]
    val _=define 1[Text "t",Text "min",Text "fun",Index 0,Index 0]
    val _=define 2[Text "C",Text "fixture",Text "P",Index 1]
    val roots=List.tabulate(4,fn i=>4+i*span)
    val _=List.app(fn(i,root)=>
      (define(root-1)[Text "F",Text("x"^Int.toString i),Index 0];
       define root[Text "A",Index 2,Index(root-1)]))
      (ListPair.zip(List.tabulate(4,I),roots))
    fun scope id=ScopeProofFixture.result
      (Exn.capture(fn()=> #scope graph([],Index id))())
  in action(meter,slot,scope,roots,expansion) end) end)())
fun work()=let
  fun run capacity enabled=with_graph capacity enabled
    (fn(_,slot,scope,roots,expansion)=>let
      val start= !expansion
      val results=map scope(roots@roots@roots)
      val exact=if not enabled then true else
        case capacity of SOME _=>true | NONE=>List.all(fn id=>
          entry slot id=SOME(id,3,1))roots
    in (results,!expansion-start,exact) end)
  val (literal,old_work,_)=run NONE false
  val (colliding,collision_work,_)=run(SOME(#observations limits))true
  val (actual,actual_work,exact)=run NONE true
in literal=colliding andalso actual=literal andalso exact
  andalso List.all(fn text=>text="ok")actual
  andalso actual_work<collision_work andalso collision_work<=old_work end
fun publication()=sparse(fn()=>let
  fun one phase fault=let
    val ((stopped,retry,valid,seen),_,_,_)=
      ScopeProofFixture.run_with true(SOME 1)false NONE(fn(scope,slot)=>let
        val _=scope 16
        val prior= !test_scope_publish_probe
        val initial=ref NONE
        val fired=ref false
        val _=test_scope_publish_probe:=(fn(event,id)=>if id<>21 then () else
          (if event="before" then initial:=entry slot id else ();
           if event=phase then
             (fired:=true;if fault then raise Fail "compact publish"
               else raise Interrupt) else ()))
        val stopped=scope 21
        val _=test_scope_publish_probe:=prior
        val valid=if phase="before" then entry slot 21= !initial
          else if phase="after" then entry slot 21=SOME(21,8,4)
          else entry slot 21=NONE
        val retry=scope 21
      in (stopped,retry,valid andalso entry slot 21=SOME(21,8,4),!fired) end)
  in stopped=(if fault then "fail:compact publish" else "interrupt")
    andalso retry="ok" andalso valid andalso seen end
  fun queued phase=let
    val ((done,interrupted,valid),_,_,_)=
      ScopeProofFixture.run_with true(SOME 1)false NONE(fn(scope,slot)=>let
        val _=scope 16
        val prior= !test_scope_publish_probe
        val fired=ref false
        val _=test_scope_publish_probe:=(fn(event,id)=>
          if event=phase andalso id=21 then
            (fired:=true;Thread.interrupt(Thread.self())) else ())
        val completed=ref NONE
        val result=Exn.capture(fn()=>Thread_Attributes.with_attributes
          Thread_Attributes.no_interrupts(fn _=>
            (completed:=SOME(scope 21);
             Thread_Attributes.expose_interrupt())))()
        val _=test_scope_publish_probe:=prior
        val valid= !fired andalso entry slot 21=SOME(21,8,4)
        val retry=scope 21
      in (!completed,ScopeProofFixture.result result,
          valid andalso retry="ok") end)
  in done=SOME "ok" andalso interrupted="interrupt" andalso valid end
in List.all(fn phase=>one phase false andalso one phase true)
  ["before","invalidated","key","height","after"] andalso
  List.all queued["invalidated","key","height"] andalso
  ScopeProofFixture.replacement() andalso ScopeProofFixture.publication()
end)
fun lifecycle()=with_graph NONE true(fn(meter,slot,scope,roots,_)=>let
  val first=map scope roots
  val initial=ScopeProofFixture.scratch meter
  val fee=case !slot of SOME{charge,...}=>charge | _=>0
  val _=V.clear_closed_scopes meter slot
  val released=ScopeProofFixture.scratch meter=initial-fee
  val again=map scope roots
  val _=V.clear_closed_scopes meter slot
in fee>0 andalso first=again andalso List.all(fn text=>text="ok")again
  andalso released andalso not(Option.isSome(!slot))
  andalso ScopeProofFixture.scratch meter=initial-fee end)
end
fun test_compact_scope_capacity()=CompactScopeFixture.capacity()
fun test_compact_scope_work()=CompactScopeFixture.work()
fun test_compact_scope_publication()=CompactScopeFixture.publication()
fun test_compact_scope_lifecycle()=CompactScopeFixture.lifecycle()
