(* Bounded trusted-replay fixture. Receipts require trusted storage; SHA-256
   does not authenticate a receipt. Callers serialize all HOL mutations. *)
open HolKernel
structure AllBindingAuthority :>
sig
  type root
  exception Unavailable of string
  val establish : TheoryReader.bootstrap_receipt -> root
  val save : root -> hhLearnDelta.context -> hhLearnDelta.state ->
             string -> string -> unit
  val restore : root -> hhLearnDelta.context -> string -> string ->
                hhLearnDelta.state
  (* Instrumented fixture counters, elapsed microseconds. *)
  val witness_stats : unit -> {receipt_us:IntInf.int, snapshot_us:IntInf.int,
    decode_us:IntInf.int, certification_us:IntInf.int, whole_us:IntInf.int,
    unique:int}
end =
struct
  structure D = hhLearnDelta
  exception Unavailable of string
  val measure_receipt = ref (0:IntInf.int)
  val measure_snapshot = ref (0:IntInf.int)
  val measure_decode = ref (0:IntInf.int)
  val measure_certification = ref (0:IntInf.int)
  val measure_whole = ref (0:IntInf.int)
  val measure_unique = ref 0
  fun measured total work = let
    val timer=Timer.startRealTimer ()
    val result=Exn.capture work ()
    val elapsed=Time.toMicroseconds (Timer.checkRealTimer timer)
    val _ = total:= !total+elapsed
  in Exn.release result end
  fun witness_stats () = {receipt_us= !measure_receipt,
    snapshot_us= !measure_snapshot,decode_us= !measure_decode,
    certification_us= !measure_certification,whole_us= !measure_whole,
    unique= !measure_unique}
  datatype root = Root of {boot:TheoryReader.bootstrap_receipt,
                           digest:string, imports:string list}
  val max_obs = 8192
  val max_refs = 1056768
  val max_distinct = 65536
  val max_wire = 134217728
  val max_receipt = 134217728
  fun fail s = raise Unavailable s
  fun guard p s = if p then () else fail s
  fun frame s = Int.toString (size s) ^ ":" ^ s
  fun fields s = let
    val n = size s
    fun parse i count acc = if i=n then rev acc else let
      val _ = guard (count < max_distinct+5) "field count bound"
      fun colon j = if j>=n then fail "truncated field"
        else if String.sub(s,j) = #":" then j else colon (j+1)
      val j = colon i
      val num = String.substring(s,i,j-i)
      val length = case Int.fromString num of SOME x => x | NONE => ~1
      val _ = guard (length >= 0 andalso Int.toString length = num andalso
                     length <= n-j-1) "invalid field length"
      val start = j+1
    in parse (start+length) (count+1)
         (String.substring(s,start,length)::acc) end
  in parse 0 0 [] end
  fun sha text = let
    val lib = Foreign.loadLibrary "libcrypto.so.3"
    val call = Foreign.buildCall3 (Foreign.getSymbol lib "SHA256",
      (Foreign.cString,Foreign.cLong,Foreign.cPointer),Foreign.cPointer)
    val out = Foreign.Memory.malloc 0w32
    fun calculate () = let
      val ptr = call (text,size text,out)
      val _ = guard (ptr<>Foreign.Memory.null) "sha256"
      fun hex i = let val n=Word8.toInt (Foreign.Memory.get8(out,Word.fromInt i))
                      val chars="0123456789abcdef"
                  in String.implode [String.sub(chars,n div 16),
                                     String.sub(chars,n mod 16)] end
    in String.concat (List.tabulate(32,hex)) end
    val result = Exn.capture calculate ()
    val _ = Foreign.Memory.free out
  in Exn.release result end
  fun read limit path = let
    val f = BinIO.openIn path
    val result = Exn.capture (fn () => let
      val bytes = BinIO.inputN (f,limit+1)
      val _ = guard (Word8Vector.length bytes <= limit) "file bound"
    in Byte.bytesToString bytes end) ()
    val _ = BinIO.closeIn f
  in Exn.release result end
  fun write path text = let
    val f = BinIO.openOut path
    val result = Exn.capture (fn () =>
      BinIO.output (f,Byte.stringToBytes text)) ()
    val _ = BinIO.closeOut f
  in Exn.release result end
  fun establish boot = let
    val _ = guard (TheoryReader.bootstrap_fresh boot) "bootstrap unavailable"
    val digest = TheoryReader.bootstrap_digest boot
    val imports = TheoryReader.bootstrap_names ()
    val _ = guard (TheoryReader.bootstrap_fresh boot) "bootstrap changed"
  in Root {boot=boot,digest=digest,imports=imports} end
  fun stable (Root {boot,digest,...}) context serial =
    PolyML.pointerEq (context,Context.snapshot ()) andalso
    serial=Context.mutation_serial () andalso
    TheoryReader.bootstrap_current boot andalso
    GlobalObserver.root_matches digest andalso
    PolyML.pointerEq (context,Context.snapshot ()) andalso
    serial=Context.mutation_serial ()
  fun fact identity = case fields identity of
      ["saved-premise",compat,name,statement] => (compat,name,statement)
    | _ => fail "invalid fact identity"
  fun references state = let
    val entries = D.prototype_fixture_entries state
    val _ = guard (length entries <= max_obs) "observation bound"
    val seen = ref (Redblackmap.mkDict String.compare)
    val count = ref 0
    val compatibility = ref (NONE:string option)
    fun add identity = let
      val (c,name,_) = fact identity
      val _ = guard (name<>"" andalso size name<=4096 andalso
                     size identity<=16777216) "fact size bound"
      val _ = case !compatibility of NONE => compatibility:=SOME c
        | SOME old => guard (c=old) "mixed compatibility"
      val _ = count:= !count+1
      val _ = guard (!count <= max_refs) "reference bound"
    in case Redblackmap.peek (!seen,name) of
        NONE => (guard (Redblackmap.numItems (!seen)<max_distinct)
                       "distinct binding bound";
                 seen:=Redblackmap.insert(!seen,name,identity))
      | SOME old => guard (old=identity) "conflicting fact identity"
    end
    fun item (_,_,compat,_,subject,_,premises,_,_,_,_,_,_) =
      (case !compatibility of NONE => compatibility:=SOME compat
        | SOME old => guard (compat=old) "mixed documents";
       Option.app add subject; app add premises)
    val _ = app item entries
    val old = case !compatibility of SOME x => x | NONE => fail "empty state"
  in (old,Redblackmap.listItems (!seen)) end
  fun split name = let
    val marker = "Theory."
    fun loop i = if i+size marker>size name then fail "unqualified name"
      else if String.substring(name,i,size marker)=marker then
        let val thy=String.substring(name,0,i)
            val n=String.extract(name,i+size marker,NONE)
        in guard (thy<>"" andalso n<>"") "empty name"; (thy,n) end
      else loop (i+1)
  in loop 0 end
  (* Each closure must be checked after all receipt records have been built. *)
  fun binding (Root {imports,digest,...}) ctx context (name,identity) = let
    val (thy,short) = split name
    val th = case D.captured_theorem ctx name of
        SOME t => t | NONE => fail "missing captured binding"
    val _ = guard (D.fact_identity ctx name = SOME identity) "fact mismatch"
    val (lineage,still) =
      if thy="namespace_tag" then
        (case GlobalObserver.capture short of NONE => fail "global unobserved"
         | SOME t => let
             val _ = guard (case GlobalObserver.resolve t of SOME x =>
                       PolyML.pointerEq(x,th) | NONE => false) "global changed"
             val id = valOf (GlobalObserver.lineage t)
           in ("global:" ^ id,fn () => GlobalObserver.observed_fresh t) end)
      else if thy="namespace_scoped_v1" then
        (guard (NamespaceWitness.root_matches digest) "scope root mismatch";
         case NamespaceWitness.capture short of NONE => fail "scope unobserved"
         | SOME t => let
             val _ = guard (case NamespaceWitness.resolve short of SOME x =>
                       PolyML.pointerEq(x,th) | NONE => false) "scope changed"
             val id = valOf (NamespaceWitness.lineage t)
           in ("scoped:" ^ id,fn () => NamespaceWitness.fresh t) end)
      else let
        val _ = guard (List.exists (fn x => x=thy) imports) "unsealed theory"
        val now = DB.fetch_in context thy short
        val _ = guard (PolyML.pointerEq(now,th)) "import binding changed"
      in ("import",fn () => PolyML.pointerEq(DB.fetch_in context thy short,th))
      end
    val _ = guard (Theory.uptodate_thm_in context th) "stale theorem"
    val semantic = GlobalObserver.theorem_identity th
  in ((name,lineage,semantic),still) end
  fun records root ctx state context serial = let
    val _ = ignore (D.rebase_context ctx
      {environment=context,equivalent=fn a => fn b => PolyML.pointerEq(a,b)})
    val (compat,refs) = references state
    val remaining = ref max_receipt
    fun checked (item,acc) = let
      val result as ((name,lineage,semantic),_) = binding root ctx context item
      val bytes = size name + size lineage + size semantic
      val _ = guard (bytes <= !remaining - 128) "receipt size bound"
      val _ = remaining := !remaining - bytes - 128
    in result::acc end
    val checks = rev (foldl checked [] refs)
    val _ = guard (stable root context serial) "context changed"
    val _ = app (fn (_,check) => guard (check ()) "binding changed") checks
    val _ = guard (stable root context serial) "context changed"
  in (compat,map #1 checks) end
  fun encode_records xs = String.concat (map (fn (name,lineage,semantic) =>
    frame (frame name ^ frame lineage ^ frame semantic)) xs)
  fun decode_records s = map (fn item => case fields item of
      [name,lineage,semantic] => (name,lineage,semantic)
    | _ => fail "bad binding record") (fields s)
  fun save root ctx state snapshot receipt = let
    val context=Context.snapshot ()
    val serial=Context.mutation_serial ()
    val _ = guard (stable root context serial) "untrusted closure"
    val (old,recs)=records root ctx state context serial
    val _ = D.prototype_save snapshot state
    val digest=sha (read max_wire snapshot)
    val _ = guard (stable root context serial) "context changed during save"
    val (_,again)=records root ctx state context serial
    val _ = guard (recs=again) "bindings changed during save"
    val Root {digest=boot,...}=root
    val commands = valOf (GlobalObserver.context_lineage ())
    val text=String.concat (map frame
      ["all-binding-receipt-v2",boot,commands,digest,old,encode_records recs])
    val _ = guard (size text<=max_receipt) "receipt bound"
  in write receipt text end
  fun restore root ctx snapshot receipt = measured measure_whole (fn () => let
    val context=Context.snapshot ()
    val serial=Context.mutation_serial ()
    val _ = guard (stable root context serial) "untrusted closure"
    val (boot,commands,expected,old,recs) = measured measure_receipt (fn () =>
      case fields (read max_receipt receipt) of
        ["all-binding-receipt-v2",a,b,c,d,e] => (a,b,c,d,decode_records e)
      | _ => fail "invalid receipt")
    val Root {digest=current,...}=root
    val _ = guard (boot=current) "bootstrap mismatch"
    val _ = guard (GlobalObserver.context_lineage () = SOME commands)
                  "command lineage mismatch"
    val _ = guard (measured measure_snapshot (fn () =>
      sha (read max_wire snapshot))=expected) "snapshot mismatch"
    val state=measured measure_decode (fn () =>
      D.prototype_load_rebind old ctx snapshot)
    val (_,now)=measured measure_certification (fn () =>
      records root ctx state context serial)
    val _ = measure_unique:=length now
    val _ = guard (recs=now) "binding manifest mismatch"
    val _ = guard (measured measure_snapshot (fn () =>
      sha (read max_wire snapshot))=expected) "snapshot changed"
    val _ = guard (stable root context serial) "context changed during restore"
  in state end)
end
