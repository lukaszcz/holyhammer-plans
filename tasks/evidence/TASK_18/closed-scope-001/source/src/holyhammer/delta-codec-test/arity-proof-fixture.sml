structure ArityProofFixture = struct
open Codec
structure V=V2Syntax
fun rejected action = ((action();false)
  handle Fail "foreign arity"=>true | _=>false)
fun run enabled action=codec_guard Codec.limit (fn()=>let
  val meter=V.new_meter()
  val arity_proofs=ref(NONE:arity_proof_owner option)
  val misses=ref 0
  val atoms=Vector.fromList ["D","E","op","thy"]
  val types=Vector.fromList
    [V.Oper(3,2,Vector.fromList []),
     V.Oper(3,2,Vector.fromList [0]),V.Var 0]
  val offset=Vector.length types
  val now="D"
  val now_id=0
  fun atom i=Vector.sub(atoms,i)
  fun atom_id text=let
    fun find a b=if a=b then NONE else let
      val _=V.step meter()
      val middle=a+(b-a) div 2
    in case codec_string_compare(text,atom middle) of
        EQUAL=>SOME middle | LESS=>find a middle
      | GREATER=>find(middle+1)b end
  in find 0 (Vector.length atoms) end
  val registered=ref(dempty(list_compare Int.compare))
  fun close()=retire_arity_proofs meter arity_proofs
  fun install()=Thread_Attributes.with_attributes
    Thread_Attributes.no_interrupts
    (fn _=>arity_proofs:=allocate_arity_proofs meter offset)
  (* Model the existing proof owner's shared callback; production adds no
     registry cell. This host fixture controls that owner explicitly. *)
  val V.Meter{evictions,...}=meter
  val _=evictions:=[ref(SOME close)]
  val _=if enabled then install() else ()
  (* REGISTER_ARITIES *)
  val outcome=Exn.capture action
    {call=register_arities,meter=meter,slot=arity_proofs,misses=misses,
     install=install,close=close}
  val cleanup=Exn.capture close()
in case outcome of Exn.Exn error=>Exn.reraise error
  | Exn.Res result=>(Exn.release cleanup;result) end)()
fun reuse()=run true (fn {call,meter,slot,misses,...}=>let
  val _=call "D" [0,0,2,3]
  val first= !misses
  val _=call "D" [0]
  val hit= !misses=first andalso cached_arity_proof slot 0=0
  val _=call "E" [0,0]
  val other= !misses=first+1 andalso cached_arity_proof slot 0=1
  val _=call "D" [0]
  val changed= !misses=first+2 andalso cached_arity_proof slot 0=0
  val V.Meter{work,...}=meter
  val Work{index,index_limit,...}= !work
  val prior= !index
  val _=index:=index_limit
  val limited=((call "D" [0];false)
    handle CodecFailure(Resource "index work")=>true | _=>false)
  val _=index:=prior
in first=1 andalso hit andalso other andalso changed andalso limited end)
fun foreign()=List.all(fn enabled=>run enabled
  (fn {call,slot,...}=>let
    val _=call "D" [0]
    val mismatch=rejected(fn()=>call "D" [1])
    val _=call "E" [1]
    val other=rejected(fn()=>call "E" [0])
    val _=call "D" [0]
  in mismatch andalso other andalso
    (not enabled orelse cached_arity_proof slot 0=0) end)) [false,true]
fun lifecycle()=run true (fn {call,meter,slot,misses,install,close}=>let
  val V.Meter{scratch,...}=meter
  val fee=1056+8*3
  val initial= !scratch
  val _=call "D" [0]
  (* Leave223 bytes so the actual old224-byte miss reservation evicts
     the helper between its scalar peek and reacquired remember. *)
  val amount=V.scratch_limit- !scratch-223
  val _=V.reserve meter amount
  val _=call "E" [0]
  val evicted=not(Option.isSome(!slot))
  val _=V.release meter amount
  val old= !misses
  val _=call "E" [0]
  val fallback= !misses=old+1 andalso !scratch=448
  val _=install()
  val _=call "D" [0]
  val retry=cached_arity_proof slot 0=0
  val _=close()
  val _=close()
  val refunded= !scratch=448
  val fill=V.scratch_limit- !scratch
  val _=V.reserve meter fill
  val _=install()
  val denied=not(Option.isSome(!slot)) andalso !scratch=V.scratch_limit
  val _=V.release meter fill
  val _=call "D" [0]
in initial=fee andalso evicted andalso fallback andalso retry andalso
  refunded andalso denied andalso !scratch=448 end)
fun hooks()=run true (fn {call,slot,misses,...}=>let
  val _=call "D" [0]
  val old_bytes= !codec_compare_bytes
  val old_steps= !codec_compare_steps
  val events=ref([]:int list)
  val interrupt=ref false
  fun compared()=(events:=0:: !events;
    if !interrupt then raise Interrupt else old_steps())
  val _=codec_compare_steps:=compared
  val _=codec_compare_bytes:=
    (fn n=>(events:=n:: !events;old_bytes n))
  val outcome=Exn.capture(fn()=>let
    val prior= !misses
    val _=call "D" [0]
    val first=rev(!events)
    val _=events:=[]
    val _=call "D" [0]
    val exact=first=rev(!events) andalso not(null first) andalso
      !misses=prior+2
    val _=interrupt:=true
    val irq=((call "D" [0];false) handle Interrupt=>true | _=>false)
    val _=interrupt:=false
    val _=call "D" [0]
  in exact andalso irq end)()
  val _=codec_compare_bytes:=old_bytes
  val _=codec_compare_steps:=old_steps
  val _=call "D" [0]
in Exn.release outcome andalso cached_arity_proof slot 0=0 end)
end
fun test_arity_proof_reuse()=ArityProofFixture.reuse()
fun test_arity_proof_foreign()=ArityProofFixture.foreign()
fun test_arity_proof_lifecycle()=ArityProofFixture.lifecycle()
fun test_arity_proof_hooks()=ArityProofFixture.hooks()
