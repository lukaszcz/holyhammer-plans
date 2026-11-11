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

val checks=ref 0
fun check label value=(checks:= !checks+1;tprint label;
  if value then OK() else die label)
fun u32 wire at = foldl (fn (i,n) => n * 256 +
  Char.ord (String.sub (wire, at+i))) 0 [0,1,2,3]
fun v2c_unpack wire = let
  fun owners 0 at acc = (rev acc,at)
    | owners n at acc = let val bytes=u32 wire at
      in owners (n-1) (at+4+bytes)
        (String.substring(wire,at+4,bytes)::acc) end
  val (values,at)=owners (u32 wire 16) 20 []
  fun stamps 0 _ acc = rev acc
    | stamps n at acc = stamps (n-1) (at+16)
      ((u32 wire at,u32 wire (at+4),u32 wire (at+8),u32 wire (at+12))::acc)
in (values,stamps (u32 wire at) (at+4) []) end
val _=check "old Sparse semantics" (D.test_scope_proofs_semantics())
val _=check "old Sparse collision" (D.test_scope_proofs_collision())
val _=check "old Sparse work" (D.test_scope_proofs_work())
val _=check "old Sparse hooks" (D.test_scope_proofs_hooks())
val _=check "old Sparse limits" (D.test_scope_proofs_limits())
val _=check "old Sparse allocation" (D.test_scope_proofs_allocation())
val _=check "old Sparse replacement" (D.test_scope_proofs_replacement())
val _=check "old Sparse publication" (D.test_scope_proofs_publication())
val _=check "old Dense semantics" (D.test_dense_scope_semantics())
val _=check "old Dense admission" (D.test_dense_scope_admission())
val _=check "old Dense guards" (D.test_dense_scope_guards())
val _=check "old Dense publication" (D.test_dense_scope_publication())
val _=check "packed Dense semantics" (D.test_packed_dense_semantics())
val _=check "packed Dense admission" (D.test_packed_dense_admission())
val _=check "packed Dense guards" (D.test_packed_dense_guards())
val _=check "packed Dense publication" (D.test_packed_dense_publication())
val _=check "packed Dense lifecycle" (D.test_packed_dense_lifecycle())
val _=check "old Compact capacity" (D.test_compact_scope_capacity())
val _=check "old Compact work" (D.test_compact_scope_work())
val _=check "old Compact publication" (D.test_compact_scope_publication())
val _=check "old Compact lifecycle" (D.test_compact_scope_lifecycle())
val _=check "balanced scopes capacity" (D.test_balanced_scope_capacity())
val _=check "balanced scopes semantics" (D.test_balanced_scope_semantics())
val _=check "balanced scopes guards" (D.test_balanced_scope_guards())
val _=check "balanced scopes publication" (D.test_balanced_scope_publication())
val _=check "balanced scopes lifecycle" (D.test_balanced_scope_lifecycle())
val joint_theorem=arithmeticTheory.ADD1
val joint_context=D.context{environment=Context.snapshot(),
  compatibility="joint envelope",schema="joint features",
  facts=[("p",joint_theorem)]}
val joint_observation=case D.human joint_context
  {subject=D.Saved "p",theorem=joint_theorem,features=[],
   dependencies=SOME["p"],original_count=1,definition=false,
   provenance="joint envelope"}of D.Verified obs=>obs
  | _=>raise Fail "joint fixture observation"
val joint_state= #state(D.add{epoch=0,observation=joint_observation}
  (D.empty joint_context))
val joint_wire=hd(#1(v2c_unpack(PublicD.encode_snapshot
  (SOME(hhAuthority.fixture "first"))joint_state)))
val _=check "joint scopes: only paid live Byte owner supplies scalar saving"
  (D.test_joint_scope_owner joint_context joint_wire)
val _=check "joint scopes: zero wrapper exact envelope and scratch denial"
  (D.test_joint_scope_capacity())
val _=check "joint scopes: paid failure queued IRQ eviction and retry refund"
  (D.test_joint_scope_failures())


val _=print("JOINT_SCOPE_CHECKS "^Int.toString(!checks)^"\n")
end
