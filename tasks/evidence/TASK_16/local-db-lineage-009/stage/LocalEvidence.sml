(* Restricted local-proof fixture, not a public persistence API. *)
open HolKernel
structure LocalEvidence :>
sig
  exception Unavailable
  val save : LocalWitness.witness -> hhLearnDelta.context -> hhLearnDelta.state ->
             string -> string -> unit
  val restore : LocalWitness.witness -> hhLearnDelta.context -> string -> string ->
                hhLearnDelta.state
end =
struct
  structure D=hhLearnDelta
  exception Unavailable
  fun guard x = if x then () else raise Unavailable
  fun frame s = Int.toString (size s) ^ ":" ^ s
  fun fields s = let
    fun go i count acc = if i=size s then rev acc else let
      val _=guard (count<8)
      fun colon j = if j>=size s then raise Unavailable
        else if String.sub(s,j) = #":" then j else colon (j+1)
      val j=colon i
      val digits=String.substring(s,i,j-i)
      val n=case Int.fromString digits of SOME x => x | NONE => ~1
      val _=guard (n>=0 andalso Int.toString n=digits andalso n<=size s-j-1)
      val start=j+1
    in go (start+n) (count+1) (String.substring(s,start,n)::acc) end
  in go 0 0 [] end
  fun file path = let val f=BinIO.openIn path
    val r=Exn.capture (fn () => BinIO.inputN(f,4194305)) ()
    val _=BinIO.closeIn f
    val v=Exn.release r
    val _=guard (Word8Vector.length v<=4194304)
  in Byte.bytesToString v end
  fun write path text = let val f=BinIO.openOut path
    val r=Exn.capture (fn () => BinIO.output(f,Byte.stringToBytes text)) ()
    val _=BinIO.closeOut f
  in Exn.release r end
  fun sha text = let
    val lib=Foreign.loadLibrary "libcrypto.so.3"
    val call=Foreign.buildCall3 (Foreign.getSymbol lib "SHA256",
      (Foreign.cString,Foreign.cLong,Foreign.cPointer),Foreign.cPointer)
    val out=Foreign.Memory.malloc 0w32
    fun work () = let val p=call(text,size text,out)
      val _=guard (p<>Foreign.Memory.null)
      fun hex i = let val n=Word8.toInt (Foreign.Memory.get8(out,Word.fromInt i))
                      val cs="0123456789abcdef"
                  in String.implode [String.sub(cs,n div 16),
                                     String.sub(cs,n mod 16)] end
    in String.concat(List.tabulate(32,hex)) end
    val r=Exn.capture work () val _=Foreign.Memory.free out
  in Exn.release r end
  val source_compat="TASK16/local/source-v1"
  val subject_name="LocalLineageTheory.local_saved"
  val premise_name="boolTheory.TRUTH"
  fun fact identity = case fields identity of
      ["saved-premise",_,name,_] => name | _ => raise Unavailable
  fun validate w ctx state = let
    val env=Context.snapshot ()
    val serial=Context.mutation_serial ()
    val _=guard (LocalWitness.fresh w)
    val _=ignore (D.rebase_context ctx
      {environment=env,equivalent=fn a => fn b => PolyML.pointerEq(a,b)})
    val (subject,premise) = case D.prototype_fixture_entries state of
      [(_,_,_,_,SOME sub,_,[pre],_,_,_,_,NONE,_)] => (sub,pre)
      | _ => raise Unavailable
    val _=guard (fact subject=subject_name andalso fact premise=premise_name)
    val _=guard (D.fact_identity ctx subject_name=SOME subject andalso
                 D.fact_identity ctx premise_name=SOME premise)
    val named=case LocalWitness.named w "local_saved" of
        SOME th => th | NONE => raise Unavailable
    val captured=valOf (D.captured_theorem ctx subject_name)
    val premise_th=valOf (D.captured_theorem ctx premise_name)
    val _=guard (PolyML.pointerEq(named,captured) andalso
      PolyML.pointerEq(premise_th,DB.fetch_in env "bool" "TRUTH"))
    val _=guard (#active (D.usage state)=1 andalso LocalWitness.fresh w andalso
      PolyML.pointerEq(env,Context.snapshot ()) andalso
      serial=Context.mutation_serial ())
  in () end
  fun save w ctx state snapshot receipt = let
    val _=validate w ctx state
    val lineage=valOf (LocalWitness.lineage w)
    val _=D.prototype_save snapshot state
    val digest=sha (file snapshot)
    val _=validate w ctx state
    val _=guard (LocalWitness.lineage w=SOME lineage)
    val text=String.concat(map frame ["local-evidence-v1",lineage,digest,
                                      source_compat])
  in write receipt text end
  fun restore w ctx snapshot receipt = let
    val _=guard (LocalWitness.fresh w)
    val (lineage,digest,source)=case fields (file receipt) of
        ["local-evidence-v1",a,b,c] => (a,b,c) | _ => raise Unavailable
    val _=guard (source=source_compat andalso LocalWitness.lineage w=SOME lineage)
    val _=guard (sha (file snapshot)=digest)
    val state=D.prototype_load_rebind source ctx snapshot
    val _=validate w ctx state
    val _=guard (sha (file snapshot)=digest andalso
                 LocalWitness.lineage w=SOME lineage)
  in state end
end
