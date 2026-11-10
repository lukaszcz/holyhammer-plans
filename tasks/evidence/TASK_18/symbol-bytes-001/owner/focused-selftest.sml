structure selftest = struct
open HolKernel boolLib aiLib testutils
structure PublicD = hhLearnDelta
(* Legacy wire/error oracles retain their explicit V1 writer. New default
   workflow checks call PublicD directly, without this fixture override. *)
structure D = struct
  open PublicD
  val encode_snapshot = PublicD.test_encode_snapshot_v1
end
val _ = new_theory "task17_codec_fixture"
fun check label value = (tprint label; if value then OK () else die label)

fun old_sequence tag fields = let
  fun frame s = Int.toString (size s) ^ ":" ^ s
in String.concat (map frame (tag::fields)) end

fun checksum bytes = let
  val table = Vector.tabulate (256, fn n => let
    fun step 0 w = w
      | step k w = step (k-1) (Word32.xorb (Word32.>> (w,0w1),
          if Word32.andb (w,0w1)=0w0 then 0w0 else 0wxedb88320))
  in step 8 (Word32.fromInt n) end)
  fun loop i w = if i = size bytes then Word32.notb w else let
    val k = Word32.toInt (Word32.andb (Word32.xorb (w,
      Word32.fromInt (Char.ord (String.sub (bytes,i)))),0wxff))
  in loop (i+1) (Word32.xorb (Word32.>> (w,0w8),Vector.sub (table,k))) end
in StringCvt.padLeft #"0" 8
  (String.map Char.toLower (Word32.toString (loop 0 0wxffffffff))) end

val theorem_a = arithmeticTheory.ADD_CLAUSES
val theorem_b = arithmeticTheory.MULT_CLAUSES
val v2c_truth = DB.fetch "bool" "TRUTH"
val v2c_add_thm = DB.fetch "arithmetic" "ADD_CLAUSES"
val v2c_mult_thm = DB.fetch "arithmetic" "MULT_CLAUSES"
val v2c_schema = "v2-compat-schema"
val v2c_facts = [("a",v2c_add_thm),("alias",v2c_add_thm),
  ("b",v2c_mult_thm),("pure",v2c_truth)]
fun v2c_context label = D.context {environment=Context.snapshot (),
  compatibility=label,schema=v2c_schema,facts=v2c_facts}

fun v2c_same_state left right = D.usage left=D.usage right andalso
  D.premise_counts left=D.premise_counts right andalso
  D.document_counts left=D.document_counts right andalso
  D.document_entries left=D.document_entries right andalso
  D.observation_entries left=D.observation_entries right andalso
  D.inactive_reasons left=D.inactive_reasons right
fun v2c_same_stored left right =
  v2c_same_state (D.snapshot_projection left) (D.snapshot_projection right)
  andalso D.snapshot_retained_usage left=D.snapshot_retained_usage right
  andalso D.snapshot_inactive_count left=D.snapshot_inactive_count right
  andalso D.test_v2_retained_rows left=D.test_v2_retained_rows right
  andalso D.test_v2_projection_rows left=D.test_v2_projection_rows right
  andalso D.test_v2_stamps left=D.test_v2_stamps right

fun v2c_u n = String.implode (map (fn k => Char.chr ((n div k) mod 256))
  [16777216,65536,256,1])
fun v2c_text s = v2c_u (size s) ^ s
fun v2c_vec f xs = v2c_u (length xs) ^ String.concat (map f xs)
fun v2c_envelope magic body = let
  val prefix=magic ^ v2c_text body
in prefix ^ checksum prefix end

datatype v2c_type = V2CVar of string
  | V2COper of string * string * int list
datatype v2c_term = V2CFree of string * int | V2CBound of int * int
  | V2CConst of string * string * int | V2CApply of int * int
  | V2CAbs of int * int
datatype v2c_subject = V2CAnonymous of int | V2CSaved of int
type v2c_recipe =
  {descriptors:(string * string * string option) list,
   types:v2c_type list,terms:v2c_term list,goals:(int list * int) list,
   bindings:(int * string * int) list,
   documents:(int * v2c_subject * string list * int list) list,
   rows:(int * int list * string list * string * int * int) list}
fun v2c_insert x [] = [x]
  | v2c_insert x (y::ys) = case String.compare(x,y) of EQUAL => y::ys
      | LESS => x::y::ys | GREATER => y::v2c_insert x ys
fun v2c_sorted xs = foldl (fn (s,acc) => v2c_insert s acc) [] xs
fun v2c_atoms ({descriptors,types,terms,bindings,documents,rows,...}
    :v2c_recipe) = v2c_sorted
  (List.concat (map (fn (c,s,w) => c::s::
    (case w of NONE => [] | SOME value => [value])) descriptors) @
   List.concat (map (fn V2CVar n => [n]
     | V2COper(thy,name,_) => [thy,name]) types) @
   List.concat (map (fn V2CFree(n,_) => [n] | V2CConst(thy,n,_) => [thy,n]
     | _ => []) terms) @ map #2 bindings @
   List.concat (map #3 documents) @
   List.concat (map (fn (_,_,origins,representative,_,_) =>
     representative::origins) rows))
fun v2c_pack_numbers number atoms
    ({descriptors,types,terms,goals,bindings,documents,rows}:v2c_recipe) = let
  fun atom s = let
    fun find _ [] = raise Fail "v2 raw atom missing"
      | find i (x::xs) = if x=s then v2c_u i else find (i+1) xs
  in find 0 atoms end
  fun refs values = v2c_vec v2c_u values
  fun descriptor (c,s,w) = atom c ^ atom s ^
    (case w of NONE => v2c_u 0 | SOME value => v2c_u 1 ^ atom value)
  fun typ (V2CVar n) = v2c_u 0 ^ atom n
    | typ (V2COper(thy,name,args)) =
        v2c_u 1 ^ atom thy ^ atom name ^ refs args
  fun term (V2CFree(n,t)) = v2c_u 0 ^ atom n ^ v2c_u t
    | term (V2CBound(n,t)) = v2c_u 1 ^ v2c_u n ^ v2c_u t
    | term (V2CConst(thy,n,t)) = v2c_u 2 ^ atom thy ^ atom n ^ v2c_u t
    | term (V2CApply(f,x)) = v2c_u 3 ^ v2c_u f ^ v2c_u x
    | term (V2CAbs(t,b)) = v2c_u 4 ^ v2c_u t ^ v2c_u b
  fun document (d,subject,raw,features) = v2c_u d ^
    (case subject of V2CAnonymous g => v2c_u 0 ^ v2c_u g
      | V2CSaved b => v2c_u 1 ^ v2c_u b) ^ v2c_vec atom raw ^
    v2c_vec number features
  fun row (d,ps,origins,representative,bytes,incidences) =
    v2c_u d ^ refs ps ^ v2c_vec atom origins ^ atom representative ^
    v2c_u bytes ^ v2c_u incidences
in v2c_envelope "HHDLTA02" (String.concat
  [v2c_vec v2c_text atoms,v2c_vec descriptor descriptors,
   v2c_vec typ types,v2c_vec term terms,
   v2c_vec (fn (hs,c) => refs hs ^ v2c_u c) goals,
   v2c_vec (fn (d,n,g) => v2c_u d ^ atom n ^ v2c_u g) bindings,
   v2c_vec document documents,v2c_vec row rows]) end
fun v2c_pack atoms recipe =
  v2c_pack_numbers (v2c_text o Int.toString) atoms recipe
fun v2c_owner recipe = v2c_pack (v2c_atoms recipe) recipe
val v2c_origin = old_sequence "human" ["v2 raw"]
val v2c_raw : v2c_recipe =
  {descriptors=[("v2-compat-source",v2c_schema,SOME "first")],
   types=[V2COper("min","bool",[])],
   terms=[V2CConst("bool","T",0)],goals=[([],0)],bindings=[],
   documents=[(0,V2CAnonymous 0,["f"],[hash_string "f"])],
   rows=[(0,[],[v2c_origin],v2c_origin,8,0)]}

val symbol_inner=v2c_owner v2c_raw
val _ = check "symbol certificates: exact64 fill and ordinary miss debits"
  (D.test_symbol_capacity (v2c_context "symbol capacity") symbol_inner)
val _ = check "symbol certificates: fee eviction never double releases"
  (D.test_symbol_eviction (v2c_context "symbol eviction") symbol_inner)
val _ = check "symbol certificates: unpublished Fail and Interrupt roll back"
  (D.test_symbol_rollback (v2c_context "symbol rollback") symbol_inner)
val _ = check "symbol certificates: deferred IRQ keeps published fee"
  (D.test_symbol_async (v2c_context "symbol async") symbol_inner)

val _=check "symbol certificates: current fence remains exact"
  (D.test_symbol_fence(v2c_context "symbol fence")symbol_inner)

val _=check "symbol bytes: exact fees, shared neutral and literal kernel work"
  (D.test_symbol_bytes_parity(v2c_context "symbol bytes parity")symbol_inner)
val _=check "symbol bytes: arbitrary Standalone and custom hooks stay literal"
  (D.test_symbol_bytes_fallback
    (v2c_context "symbol bytes fallback")symbol_inner)
val _=check "symbol bytes: required eviction retires marks and refunds once"
  (D.test_symbol_bytes_lifecycle
    (v2c_context "symbol bytes lifecycle")symbol_inner)
val _=check "symbol bytes: IRQ, stale namespace and cleared owner publication"
  (D.test_symbol_bytes_interrupts(v2c_context "symbol bytes IRQ")symbol_inner)
fun sb_public()=let
  val theorem=DB.fetch "bool" "TRUTH"
  fun context()=D.context{environment=Context.snapshot(),
    compatibility="symbol byte public",schema="symbol byte schema",
    facts=[("p",theorem),("alias",theorem)]}
  val source=context()
  val obs=case D.human source{subject=D.Saved "p",theorem=theorem,
    features=["f"],dependencies=SOME["p","alias"],original_count=2,
    definition=false,provenance="byte public"}of D.Verified value=>value
    | _=>raise Fail "symbol byte observation"
  val state= #state(D.add{epoch=0,observation=obs}(D.empty source))
  val wire=PublicD.encode_snapshot(SOME(hhAuthority.fixture "first"))state
  fun load enabled=D.test_symbol_byte_mode enabled(fn()=>
    PublicD.decode_snapshot{context=context(),
      authority=SOME(hhAuthority.fixture "second")}wire)
  val(actual,admitted)=load true val(old,old_admitted)=load false
in admitted>0 andalso old_admitted=0 andalso
  v2c_same_stored actual old andalso
  PublicD.encode_retained actual=PublicD.encode_retained old end
val _=check "symbol bytes: public restore and bytes match literal certificates"
  (sb_public())

end
