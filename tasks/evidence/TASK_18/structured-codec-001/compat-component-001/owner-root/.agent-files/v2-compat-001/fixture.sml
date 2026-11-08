(* Append inside the focused selftest structure after all legacy195 checks.
   Every context below is captured after the prefix's Context.restore calls. *)
val v2c_truth = DB.fetch "bool" "TRUTH"
val v2c_add_thm = DB.fetch "arithmetic" "ADD_CLAUSES"
val v2c_mult_thm = DB.fetch "arithmetic" "MULT_CLAUSES"
val v2c_schema = "v2-compat-schema"
val v2c_facts = [("a",v2c_add_thm),("alias",v2c_add_thm),
  ("b",v2c_mult_thm),("pure",v2c_truth)]
fun v2c_context label = D.context {environment=Context.snapshot (),
  compatibility=label,schema=v2c_schema,facts=v2c_facts}
val v2c_source = v2c_context "v2-compat-source"
val v2c_other = v2c_context "v2-compat-other"
val v2c_target = v2c_context "v2-compat-target"
val v2c_schema_source = D.context {environment=Context.snapshot (),
  compatibility="v2-compat-source",schema="v2-compat-other-schema",
  facts=v2c_facts}
fun v2c_obs ctx subject theorem features dependencies provenance =
  case D.human ctx {subject=subject,theorem=theorem,features=features,
    dependencies=SOME dependencies,original_count=length dependencies,
    definition=false,provenance=provenance} of D.Verified value => value
  | _ => raise Fail "v2 compatibility observation"
fun v2c_add observation state = #state
  (D.add {epoch=D.epoch state,observation=observation} state)
fun v2c_observations ctx =
  [v2c_obs ctx D.Anonymous v2c_truth ["x","y"] ["a","alias"] "z",
   v2c_obs ctx D.Anonymous v2c_truth ["x","y"] ["a","alias"] "a",
   v2c_obs ctx (D.Saved "a") v2c_add_thm ["x"] ["a","alias"] "saved",
   v2c_obs ctx D.Anonymous v2c_truth ["pure"] ["pure"] "pure",
   v2c_obs ctx D.Anonymous v2c_truth ["x"] ["b"] "b"]
fun v2c_fold ctx observations = foldl
  (fn (observation,state) => v2c_add observation state)
  (D.empty ctx) observations
val v2c_state = v2c_fold v2c_source
  (v2c_observations v2c_source @
   [v2c_obs v2c_other D.Anonymous v2c_truth ["other"] ["b"] "other",
    v2c_obs v2c_schema_source (D.Saved "a") v2c_add_thm ["x"]
      ["a","alias"] "other schema"])
val v2c_first = SOME (hhAuthority.fixture "first")
val v2c_second = SOME (hhAuthority.fixture "second")
val v2c_deny = SOME (hhAuthority.fixture "deny")
val v2c_wire1 = D.encode_snapshot v2c_first v2c_state
val v2c_wire2 = D.test_encode_snapshot_v2 v2c_first v2c_state
fun v2c_decode context authority bytes =
  D.decode_snapshot {context=context,authority=authority} bytes
val v2c_load1 = v2c_decode v2c_target v2c_second v2c_wire1
val v2c_load2 = v2c_decode v2c_target v2c_second v2c_wire2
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
val _ = check "codec v2: full V1/V2 identity, counts, DF and provenance parity"
  (v2c_same_stored v2c_load1 v2c_load2 andalso
   #active (D.usage (D.snapshot_projection v2c_load2))>0 andalso
   D.snapshot_inactive_count v2c_load2>0)
val _ = check "codec v2: default V1 and retained per-owner bytes stay stable"
  (String.substring(v2c_wire1,0,8)="HHDLTA01" andalso
   String.substring(v2c_wire2,0,8)="HHDLTA02" andalso
   D.encode_retained v2c_load1=v2c_wire1 andalso
   D.encode_retained v2c_load2=v2c_wire2)

val v2c_ax = valOf (D.fact_identity v2c_target "a")
val v2c_bx = valOf (D.fact_identity v2c_target "b")
val v2c_baseline = hhNB.compile
  {documents=[{identity="v2-base-a",features=[]},
              {identity="v2-base-b",features=[]}],
   candidates=[{name="a",identity=v2c_ax,document="v2-base-a",pure=false},
               {name="b",identity=v2c_bx,document="v2-base-b",pure=false}],
   observations=[]}
fun v2c_rank stored = let
  val state=D.snapshot_projection stored
  val model=hhNB.attach_count_rows v2c_baseline
    {documents=D.document_entries state,
     observations=D.observation_entries state,counts=D.count_rows state}
in hhNB.rank model {pool=["a","b"],goal_features=[(hash_string "y",1.0)],
  n=2} end
val _ = check "codec v2: NB rank consumes equivalent fresh exact identities"
  (v2c_rank v2c_load1=v2c_rank v2c_load2 andalso
   v2c_rank v2c_load2=["a","b"])
val v2c_simple = v2c_fold v2c_source (v2c_observations v2c_source)
val v2c_expected = v2c_fold v2c_target (v2c_observations v2c_target)
val v2c_simple_wire = D.test_encode_snapshot_v2 v2c_first v2c_simple
val _ = check "codec v2: active public strings match fresh observation keys"
  (v2c_same_state v2c_expected (D.snapshot_projection
    (v2c_decode v2c_target v2c_second v2c_simple_wire)))

val v2c_denied1 = v2c_decode v2c_target v2c_deny v2c_wire1
val v2c_denied2 = v2c_decode v2c_target v2c_deny v2c_wire2
val v2c_none = v2c_decode v2c_target NONE v2c_wire2
val _ = check "codec v2: authority denial keeps exact inactive evidence"
  (v2c_same_stored v2c_denied1 v2c_denied2 andalso
   #active (D.usage (D.snapshot_projection v2c_denied2))=0 andalso
   #active (D.usage (D.snapshot_projection v2c_none))=0 andalso
   D.encode_retained v2c_denied2=v2c_wire2)
val v2c_reactivated = D.stored_refresh
  {context=v2c_target,authority=v2c_second} v2c_denied2
val v2c_reactivated1 = D.stored_refresh
  {context=v2c_target,authority=v2c_second} v2c_denied1
val _ = check "codec v2: fresh certification reactivates retained owners"
  (v2c_same_stored v2c_reactivated1 v2c_reactivated andalso
   v2c_same_stored v2c_load2 v2c_reactivated andalso
   D.encode_retained v2c_reactivated=v2c_wire2)
val v2c_source_document = #identity (hd (D.document_entries v2c_simple))
val v2c_source_binding = valOf (D.fact_identity v2c_source "a")
val v2c_schema_equals_binding = D.context
  {environment=Context.snapshot (),compatibility="v2-compat-source",
   schema=v2c_source_binding,facts=v2c_facts}
val v2c_cross_category = v2c_fold v2c_schema_equals_binding
  [v2c_obs v2c_schema_equals_binding D.Anonymous v2c_truth ["x"] ["a"]
    "schema equals saved identity"]
val _ = check "codec v2: logical owner size equals exact V1 gather size"
  (D.test_v2_size_parity (fn _ => SOME "first") v2c_state andalso
   D.test_v2_size_parity (fn _ => NONE) v2c_simple)
val _ = check "codec v2: logical size deduplicates cross-category equality"
  (D.test_v2_size_parity (fn _ => SOME v2c_source_document) v2c_simple
   andalso D.test_v2_size_parity (fn _ => SOME v2c_source_binding) v2c_simple
   andalso D.test_v2_size_parity (fn _ => SOME "first") v2c_cross_category)

val v2c_new_origin = v2c_obs v2c_target D.Anonymous v2c_truth ["x","y"]
  ["a","alias"] "newest sorts after a"
fun v2c_update stored = #stored (D.stored_add
  {epoch=D.epoch (D.snapshot_projection stored),observation=v2c_new_origin,
   authority=v2c_second} stored)
val v2c_updated1 = v2c_update v2c_load1
val v2c_updated2 = v2c_update v2c_load2
val v2c_updated_wire = D.test_encode_retained_v2 v2c_updated2
val v2c_updated_round = v2c_decode v2c_target v2c_second v2c_updated_wire
val _ = check "codec v2: stamps retain order and newest representative"
  (not (null (D.test_v2_stamps v2c_updated2)) andalso
   v2c_same_stored v2c_updated1 v2c_updated2 andalso
   v2c_same_stored v2c_updated2 v2c_updated_round andalso
   D.encode_retained v2c_updated_round=v2c_updated_wire)

(* Independent binary packing. No structured encoder or validator creates
   these owners, including the positive raw grammar control below. *)
fun v2c_u n = String.implode (map (fn k => Char.chr ((n div k) mod 256))
  [16777216,65536,256,1])
fun v2c_text s = v2c_u (size s) ^ s
fun v2c_vec f xs = v2c_u (length xs) ^ String.concat (map f xs)
fun v2c_envelope magic body = let
  val prefix=magic ^ v2c_text body
in prefix ^ checksum prefix end
fun v2c_outer owners stamps = v2c_envelope "HHDLTA02"
  (v2c_u 1 ^ v2c_vec v2c_text owners ^
   v2c_vec (fn (owner,row,origin,time) =>
     String.concat (map v2c_u [owner,row,origin,time])) stamps)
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
val (v2c_owners1,v2c_stamps1)=v2c_unpack v2c_wire1
val (v2c_owners2,v2c_stamps2)=v2c_unpack v2c_wire2
fun v2c_mix _ ([],[]) = []
  | v2c_mix i (a::aa,b::bb) = (if i mod 2=0 then a else b)::
      v2c_mix (i+1) (aa,bb)
  | v2c_mix _ _ = raise Fail "v2 owner cardinality mismatch"
val v2c_mixed_wire = v2c_outer
  (v2c_mix 0 (v2c_owners1,v2c_owners2)) v2c_stamps2
val v2c_mixed = v2c_decode v2c_target v2c_second v2c_mixed_wire
val _ = check "codec v2: grouped outer accepts mixed V1/V2 owner payloads"
  (length v2c_owners1>=2 andalso v2c_stamps1=v2c_stamps2 andalso
   v2c_same_stored v2c_load1 v2c_mixed andalso
   D.encode_retained v2c_mixed=v2c_mixed_wire)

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
fun v2c_change_types (r:v2c_recipe) types : v2c_recipe =
  {descriptors= #descriptors r,types=types,terms= #terms r,goals= #goals r,
   bindings= #bindings r,documents= #documents r,rows= #rows r}
fun v2c_change_terms (r:v2c_recipe) terms goals : v2c_recipe =
  {descriptors= #descriptors r,types= #types r,terms=terms,goals=goals,
   bindings= #bindings r,documents= #documents r,rows= #rows r}
fun v2c_change_docs (r:v2c_recipe) documents rows : v2c_recipe =
  {descriptors= #descriptors r,types= #types r,terms= #terms r,
   goals= #goals r,bindings= #bindings r,documents=documents,rows=rows}
fun v2c_raw_wire recipe = v2c_outer [v2c_owner recipe] []
val v2c_raw_good = v2c_raw_wire v2c_raw
val v2c_raw_loaded = v2c_decode v2c_target v2c_second v2c_raw_good
val v2c_raw_expected = v2c_fold v2c_target
  [v2c_obs v2c_target D.Anonymous v2c_truth ["f"] [] "v2 raw"]
val _ = check "codec v2: independently packed positive owner reaches load"
  (v2c_same_state v2c_raw_expected (D.snapshot_projection v2c_raw_loaded))

fun v2c_is_malformed bytes = case Exn.capture
    (v2c_decode v2c_target v2c_second) bytes of
    Exn.Exn (D.CodecFailure (D.Malformed _)) => true
  | Exn.Exn Interrupt => raise Interrupt | _ => false
fun v2c_is_resource bytes = case Exn.capture
    (v2c_decode v2c_target v2c_second) bytes of
    Exn.Exn (D.CodecFailure (D.Resource _)) => true
  | Exn.Exn Interrupt => raise Interrupt | _ => false
fun v2c_resource_reason reason bytes = case Exn.capture
    (v2c_decode v2c_target v2c_second) bytes of
    Exn.Exn (D.CodecFailure (D.Resource actual)) => actual=reason
  | Exn.Exn Interrupt => raise Interrupt | _ => false
fun v2c_bad label recipe = check ("codec v2 malformed: " ^ label)
  (v2c_is_malformed (v2c_raw_wire recipe))
val _ = check "codec v2 malformed: duplicate and unordered atom tables"
  (v2c_is_malformed (v2c_outer [v2c_pack
     (hd (v2c_atoms v2c_raw)::v2c_atoms v2c_raw) v2c_raw] []) andalso
   v2c_is_malformed (v2c_outer
     [v2c_pack (rev (v2c_atoms v2c_raw)) v2c_raw] []))
val _ = check "codec v2 malformed: unused atom is rejected"
  (v2c_is_malformed (v2c_outer [v2c_pack
    (v2c_sorted ("unused-atom"::v2c_atoms v2c_raw)) v2c_raw] []))
val _ = v2c_bad "out-of-range type reference"
  (v2c_change_terms v2c_raw [V2CConst("bool","T",1)] [([],0)])
val _ = v2c_bad "forward and cyclic type reference"
  (v2c_change_types v2c_raw [V2COper("min","fun",[0,0])])
val _ = v2c_bad "forward term reference"
  (v2c_change_terms v2c_raw
    [V2CApply(1,1),V2CConst("bool","T",0)] [([],0)])
val _ = v2c_bad "cyclic term reference"
  (v2c_change_terms v2c_raw [V2CApply(0,0)] [([],0)])
val _ = v2c_bad "non-boolean root"
  (v2c_change_terms
    (v2c_change_types v2c_raw [V2CVar "'v2_nonbool"])
    [V2CFree("x",0)] [([],0)])
val _ = v2c_bad "application of a boolean as a function"
  (v2c_change_terms v2c_raw
    [V2CConst("bool","T",0),V2CApply(0,0)] [([],1)])
val _ = v2c_bad "application domain mismatch"
  (v2c_change_terms (v2c_change_types v2c_raw
    [V2COper("min","bool",[]),V2COper("min","fun",[0,0]),
     V2CVar "'v2_wrong_domain"])
    [V2CFree("f",1),V2CFree("x",2),V2CApply(0,1)] [([],2)])
val _ = v2c_bad "out-of-scope bound variable"
  (v2c_change_terms v2c_raw [V2CBound(0,0)] [([],0)])
val _ = v2c_bad "bound variable type differs from binder environment"
  (v2c_change_terms (v2c_change_types v2c_raw
    [V2CVar "'v2_binder",V2COper("min","bool",[])])
    [V2CBound(0,1),V2CAbs(0,0),V2CFree("x",0),V2CApply(1,2)] [([],3)])
val _ = v2c_bad "hypothesis order follows term ordering"
  (v2c_change_terms v2c_raw [V2CFree("q",0),V2CFree("p",0),
    V2CConst("bool","T",0)] [([0,1],2)])
val _ = v2c_bad "duplicate hypothesis roots"
  (v2c_change_terms v2c_raw
    [V2CFree("p",0),V2CConst("bool","T",0)] [([0,0],1)])
val v2c_scoped_control = v2c_change_terms v2c_raw
  [V2CBound(0,0),V2CAbs(0,0),V2CConst("bool","T",0),V2CApply(1,2)]
  [([],3)]
val _ = check "codec v2: bound recipe is valid in its original environment"
  (#active (D.usage (D.snapshot_projection (v2c_decode v2c_target v2c_second
    (v2c_raw_wire v2c_scoped_control))))=1)
val v2c_shared_bound = v2c_change_terms
  (v2c_change_types v2c_raw
    [V2COper("min","bool",[]),V2COper("min","fun",[0,0])])
  [V2CBound(0,0),V2CAbs(0,0),V2CConst("bool","T",0),V2CApply(1,2),
   V2CAbs(1,0),V2CFree("f",1),V2CApply(4,5)] [([],3),([],6)]
val _ = v2c_bad "shared bound is checked in each goal environment"
  (v2c_change_docs v2c_shared_bound
    [(0,V2CAnonymous 0,["f"],[hash_string "f"]),
     (0,V2CAnonymous 1,["f"],[hash_string "f"])]
    [(0,[],[v2c_origin],v2c_origin,8,0),
     (1,[],[v2c_origin],v2c_origin,8,0)])
val _ = v2c_bad "unused recipe"
  (v2c_change_terms v2c_raw
    [V2CConst("bool","T",0),V2CConst("bool","F",0)] [([],0)])
val _ = v2c_bad "duplicate exact type recipe"
  (v2c_change_types v2c_raw
    [V2COper("min","bool",[]),V2COper("min","bool",[])])
val _ = v2c_bad "duplicate exact term recipe"
  (v2c_change_terms v2c_raw
    [V2CConst("bool","T",0),V2CConst("bool","T",0)] [([],1)])
val _ = v2c_bad "duplicate exact goal recipe"
  (v2c_change_terms v2c_raw (#terms v2c_raw) [([],0),([],0)])
val _ = v2c_bad "duplicate document ignores derived numeric features"
  (v2c_change_docs v2c_raw
    [(0,V2CAnonymous 0,["f"],[hash_string "f"]),
     (0,V2CAnonymous 0,["f"],[hash_string "g"])]
    [(0,[],[v2c_origin],v2c_origin,8,0),
     (1,[],[v2c_origin],v2c_origin,8,0)])
val _ = v2c_bad "duplicate observation row"
  (v2c_change_docs v2c_raw (#documents v2c_raw)
    [hd (#rows v2c_raw),hd (#rows v2c_raw)])
val _ = v2c_bad "legacy semantic row order"
  (v2c_change_docs v2c_raw
    [(0,V2CAnonymous 0,["g"],[hash_string "g"]),
     (0,V2CAnonymous 0,["f"],[hash_string "f"])]
    [(0,[],[v2c_origin],v2c_origin,8,0),
     (1,[],[v2c_origin],v2c_origin,8,0)])
val _ = v2c_bad "unordered raw features"
  (v2c_change_docs v2c_raw
    [(0,V2CAnonymous 0,["g","f"],
      if hash_string "f"<hash_string "g" then
        [hash_string "f",hash_string "g"]
      else [hash_string "g",hash_string "f"])] (#rows v2c_raw))
val _ = v2c_bad "numeric feature set must match exact raw hashes"
  (v2c_change_docs v2c_raw [(0,V2CAnonymous 0,["f"],[])] (#rows v2c_raw))
val _ = v2c_bad "numeric feature duplicates"
  (v2c_change_docs v2c_raw
    [(0,V2CAnonymous 0,["f"],[hash_string "f",hash_string "f"])]
    (#rows v2c_raw))
val _ = check "codec v2 malformed: signed feature text is canonical"
  (List.all (fn text => v2c_is_malformed (v2c_outer
    [v2c_pack_numbers (fn _ => v2c_text text) (v2c_atoms v2c_raw) v2c_raw]
    [])) ["00","~0","+0","-1"," 0","0x0"])
val _ = v2c_bad "representative must belong to origin set"
  (v2c_change_docs v2c_raw (#documents v2c_raw)
    [(0,[],[v2c_origin],old_sequence "human" ["absent"],8,0)])
val _ = v2c_bad "duplicate provenance"
  (v2c_change_docs v2c_raw (#documents v2c_raw)
    [(0,[],[v2c_origin,v2c_origin],v2c_origin,8,0)])
val _ = v2c_bad "base bytes"
  (v2c_change_docs v2c_raw (#documents v2c_raw)
    [(0,[],[v2c_origin],v2c_origin,16,0)])
val _ = v2c_bad "exact raw incidences"
  (v2c_change_docs v2c_raw (#documents v2c_raw)
    [(0,[],[v2c_origin],v2c_origin,8,1)])

val v2c_cross_schema : v2c_recipe =
  {descriptors=[("v2-compat-source",v2c_schema,SOME "first"),
    ("v2-compat-source","v2-compat-other-schema",SOME "first")],
   types= #types v2c_raw,terms= #terms v2c_raw,goals= #goals v2c_raw,
   bindings=[(0,"pure",0)],
   documents=[(0,V2CSaved 0,["f"],[hash_string "f"]),
              (1,V2CSaved 0,["f"],[hash_string "f"])],
   rows=[(0,[],[v2c_origin],v2c_origin,8,0),
         (1,[],[v2c_origin],v2c_origin,8,0)]}
val v2c_cross_loaded = v2c_decode v2c_target v2c_second
  (v2c_raw_wire v2c_cross_schema)
val _ = check "codec v2: binding identity shares across schema descriptors"
  (#observations (D.snapshot_retained_usage v2c_cross_loaded)=2 andalso
   D.snapshot_inactive_count v2c_cross_loaded=1 andalso
   #active (D.usage (D.snapshot_projection v2c_cross_loaded))=1)
fun v2c_cross_bindings bindings : v2c_recipe =
  {descriptors= #descriptors v2c_cross_schema,
   types= #types v2c_cross_schema,terms= #terms v2c_cross_schema,
   goals= #goals v2c_cross_schema,bindings=bindings,
   documents= #documents v2c_cross_schema,rows= #rows v2c_cross_schema}
val _ = v2c_bad "binding representative descriptor is first-use document"
  (v2c_cross_bindings [(1,"pure",0)])
val _ = v2c_bad "binding duplicate key excludes schema"
  (v2c_change_docs (v2c_cross_bindings [(0,"pure",0),(1,"pure",0)])
    [(0,V2CSaved 0,["f"],[hash_string "f"]),
     (1,V2CSaved 1,["f"],[hash_string "f"])] (#rows v2c_cross_schema))

val v2c_collision = String.implode (map Char.chr
  (if hash_modulo=1002487 then [14,129,194]
   else [2,103,239,128,99,20,144]))
val v2c_collision_recipe = v2c_change_docs v2c_raw
  [(0,V2CAnonymous 0,["",v2c_collision],[0])] (#rows v2c_raw)
val v2c_collision_load = v2c_decode v2c_target v2c_second
  (v2c_raw_wire v2c_collision_recipe)
val v2c_collision_expected = v2c_fold v2c_target
  [v2c_obs v2c_target D.Anonymous v2c_truth ["",v2c_collision] [] "v2 raw"]
val _ = check "codec v2: raw collisions preserve exact document identity"
  (v2c_collision<>"" andalso hash_string v2c_collision=hash_string ""
   andalso v2c_same_state v2c_collision_expected
     (D.snapshot_projection v2c_collision_load))

val (v2c_updated_owners,v2c_updated_stamps)=v2c_unpack v2c_updated_wire
val _ = check "codec v2 malformed: stamp owner, row, origin and time"
  (not (null v2c_updated_stamps) andalso
   List.all (fn stamp => v2c_is_malformed
     (v2c_outer v2c_updated_owners [stamp]))
     [(length v2c_updated_owners,0,0,1),(0,4294967295,0,1),
      (0,0,4294967295,1),(0,0,0,0)] andalso
   v2c_is_malformed (v2c_outer v2c_updated_owners
     [hd v2c_updated_stamps,hd v2c_updated_stamps]))

(* These complete, well-typed recipes share symbolic DAGs. Their unfolded
   type work or logical legacy document bytes exceed the independent caps. *)
fun v2c_type_growth n = let
  val chain=V2CVar "'v2_expansion" :: List.tabulate(n,
    fn i => V2COper("min","fun",[i,i]))
  val types=chain @ [V2COper("min","bool",[]),
    V2COper("min","fun",[n,n+1]),V2COper("min","fun",[n,n+2])]
in v2c_change_terms (v2c_change_types v2c_raw types)
  [V2CConst("min","=",n+3),V2CFree("x",n),
   V2CApply(0,1),V2CApply(2,1)] [([],3)] end
fun v2c_formula depth count = let
  fun build 0 _ last acc = (last,rev acc)
    | build n next last acc = build (n-1) (next+2) (next+1)
        (V2CApply(next,1)::V2CApply(0,last)::acc)
  val (last,terms)=build depth 2 1
    [V2CConst("bool","T",0),V2CConst("bool","/\\",2)]
  val recipe=v2c_change_terms (v2c_change_types v2c_raw
    [V2COper("min","bool",[]),V2COper("min","fun",[0,0]),
     V2COper("min","fun",[0,1])]) terms [([],last)]
  fun feature i = "feature" ^ StringCvt.padLeft #"0" 4 (Int.toString i)
in v2c_change_docs recipe
  (List.tabulate(count,fn i => (0,V2CAnonymous 0,[feature i],
    [hash_string (feature i)])))
  (List.tabulate(count,fn i => (i,[],[v2c_origin],v2c_origin,8,0))) end
val v2c_formula_control = v2c_decode v2c_target v2c_second
  (v2c_raw_wire (v2c_formula 3 4))
val _ = check "codec v2 resources: shared symbolic formula control loads"
  (#observations (D.snapshot_retained_usage v2c_formula_control)=4 andalso
   #active (D.usage (D.snapshot_projection v2c_formula_control))=4)
val v2c_expansion_wire = v2c_raw_wire (v2c_type_growth 28)
val _ = check "codec v2 resources: unfolded type work exceeds compressed size"
  (size v2c_expansion_wire<65536 andalso v2c_is_resource v2c_expansion_wire)
val v2c_depth_wire = v2c_raw_wire (v2c_type_growth 4096)
val _ = check "codec v2 resources: deep backward recipes retain depth cap"
  (size v2c_depth_wire<1048576 andalso
   v2c_resource_reason "type depth" v2c_depth_wire)
val v2c_logical_wire = v2c_raw_wire (v2c_formula 1800 8192)
val _ = check "codec v2 resources: expanded semantic bytes precede allocation"
  (size v2c_logical_wire<1048576 andalso
   v2c_resource_reason "semantic state" v2c_logical_wire)
val v2c_count_control = v2c_decode v2c_target v2c_second
  (v2c_raw_wire (v2c_formula 1 (#observations D.limits)))
val _ = check "codec v2 resources: exact observation/document count cap loads"
  (#observations (D.snapshot_retained_usage v2c_count_control)=
     #observations D.limits andalso
   #documents (D.snapshot_retained_usage v2c_count_control)=
     #documents D.limits)
val _ = check "codec v2 resources: count cap plus one rejects early"
  (v2c_is_resource (v2c_raw_wire
     (v2c_formula 1 (#observations D.limits+1))) andalso
   v2c_is_resource (v2c_outer [v2c_envelope "HHDLTA02"
     (v2c_u 4294967295 ^ String.concat
       (List.tabulate(7,fn _ => v2c_u 0)))] []))
val _ = check "codec v2 resources: raw feature count is independently bounded"
  (v2c_is_resource (v2c_raw_wire (v2c_change_docs v2c_raw
    [(0,V2CAnonymous 0,List.tabulate(#features D.limits+1,
      fn i => "f" ^ StringCvt.padLeft #"0" 4 (Int.toString i)),[])]
    (#rows v2c_raw))))
val v2c_premise_limit : v2c_recipe =
  {descriptors= #descriptors v2c_raw,types= #types v2c_raw,
   terms= #terms v2c_raw,goals= #goals v2c_raw,
   bindings=List.tabulate(21,fn i => (0,"p" ^ Int.toString i,0)),
   documents= #documents v2c_raw,
   rows=[(0,List.tabulate(21,fn i => i),[v2c_origin],v2c_origin,176,21)]}
val _ = check "codec v2 resources: premise vector keeps exact per-row cap"
  (v2c_is_resource (v2c_raw_wire v2c_premise_limit))
val _ = check "codec v2 resources: failed preflights publish no partial owner"
  (D.encode_retained v2c_load2=v2c_wire2 andalso
   v2c_same_stored v2c_load2
     (v2c_decode v2c_target v2c_second v2c_wire2))

val v2c_probe_tags = ["preflight","neutral-before","neutral-after",
  "live-before","live-after","certificate-hit",
  "admission-before","admission-after"]
fun v2c_abort_at interrupt tag = let
  val calls=ref 0
  val before=D.encode_retained v2c_load2
  val _ = D.test_set_v2_probe (fn stage => if stage=tag then
    (calls := !calls+1;
     if interrupt then raise Interrupt else raise Fail "v2 injected failure")
    else ())
  val outcome=Exn.capture (v2c_decode v2c_target v2c_second) v2c_wire2
  val _ = D.test_set_v2_probe (fn _ => ())
  val rejected=case outcome of
      Exn.Exn Interrupt => interrupt
    | Exn.Exn (D.CodecFailure (D.Malformed "v2 injected failure")) =>
        not interrupt
    | _ => false
in !calls=1 andalso rejected andalso before=D.encode_retained v2c_load2
  andalso v2c_same_stored v2c_load2
    (v2c_decode v2c_target v2c_second v2c_wire2) end
val _ = List.app (fn tag => check ("codec v2 Interrupt cleanup: " ^ tag)
  (v2c_abort_at true tag)) v2c_probe_tags
val _ = List.app (fn tag => check ("codec v2 Fail cleanup: " ^ tag)
  (v2c_abort_at false tag)) v2c_probe_tags

(* Every restore advances the mutation serial, even if the environment
   pointer agrees. Capture new contexts on every iteration and recovery. *)
fun v2c_restore_at tag = let
  val target=v2c_context "v2-compat-target"
  val snapshot=Context.snapshot ()
  val calls=ref 0
  val _ = D.test_set_v2_probe (fn stage => if stage=tag andalso !calls=0 then
    (calls := 1; Context.restore snapshot) else ())
  val outcome=Exn.capture (v2c_decode target v2c_second) v2c_wire2
  val _ = D.test_set_v2_probe (fn _ => ())
  val rejected=case outcome of
      Exn.Exn (D.CodecFailure (D.Unauthorized _)) => true
    | Exn.Exn Interrupt => raise Interrupt | _ => false
  val fresh=v2c_context "v2-compat-target"
in !calls=1 andalso rejected andalso
  v2c_same_stored (v2c_decode fresh v2c_second v2c_wire1)
    (v2c_decode fresh v2c_second v2c_wire2) end
val _ = List.app (fn tag => check ("codec v2 Context.restore fence: " ^ tag)
  (v2c_restore_at tag)) v2c_probe_tags

(* An actual namespace write leaves Context's pointer and serial unchanged.
   Fixture generation records both legs of the observed ABA transition. *)
val _ = if smlExecute.quse_string
  "val task18_v2_compat_namespace = boolTheory.TRUTH" then ()
  else raise Fail "v2 namespace setup"
val _ = if smlExecute.quse_string
  "val task18_v2_compat_other = arithmeticTheory.ADD_CLAUSES" then ()
  else raise Fail "v2 namespace alternate setup"
val v2c_namespace_original = valOf (#lookupVal PolyML.globalNameSpace
  "task18_v2_compat_namespace")
val v2c_namespace_other = valOf (#lookupVal PolyML.globalNameSpace
  "task18_v2_compat_other")
fun v2c_persistence_context () = D.persistence_context
  {environment=Context.snapshot (),compatibility="v2-compat-target",
   schema=v2c_schema,facts=v2c_facts}
fun v2c_namespace_at tag = let
  val target=v2c_persistence_context ()
  val snapshot=Context.snapshot ()
  val generation=Context.mutation_serial ()
  val calls=ref 0
  val initially_current=Option.isSome
    (D.capture_authority (hhAuthority.fixture_recorder ()) target)
  val _ = D.test_set_v2_probe (fn stage => if stage=tag andalso !calls=0 then
    (calls := 1;
     hhAuthority.fixture_enter
       ("task18_v2_compat_namespace",v2c_namespace_other);
     hhAuthority.fixture_enter
       ("task18_v2_compat_namespace",v2c_namespace_original)) else ())
  val outcome=Exn.capture (v2c_decode target v2c_second) v2c_wire2
  val _ = D.test_set_v2_probe (fn _ => ())
  val rejected=case outcome of
      Exn.Exn (D.CodecFailure (D.Unauthorized _)) => true
    | Exn.Exn Interrupt => raise Interrupt | _ => false
  val fresh=v2c_persistence_context ()
in initially_current andalso !calls=1 andalso rejected andalso
  PolyML.pointerEq(snapshot,Context.snapshot ()) andalso
  generation=Context.mutation_serial () andalso
  not (Option.isSome
    (D.capture_authority (hhAuthority.fixture_recorder ()) target)) andalso
  v2c_same_stored (v2c_decode fresh v2c_second v2c_wire1)
    (v2c_decode fresh v2c_second v2c_wire2) end
val _ = List.app (fn tag => check ("codec v2 namespace ABA fence: " ^ tag)
  (v2c_namespace_at tag))
  ["live-before","live-after","certificate-hit","admission-after"]
