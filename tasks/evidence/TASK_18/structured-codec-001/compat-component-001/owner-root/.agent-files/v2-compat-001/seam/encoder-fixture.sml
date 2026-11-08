(* Append inside the focused selftest structure after its legacy fixture
   prefix. Requires the fixture-only test_v2_encoder export above. *)
fun v2_context compatibility schema = D.context
  {environment=Context.snapshot (),compatibility=compatibility,schema=schema,
   facts=[("a",TRUTH),("alias",TRUTH)]}
val v2_old = v2_context "v2-old" "v2-schema"
val v2_other_schema = v2_context "v2-old" "v2-other-schema"
val v2_inactive = v2_context "v2-inactive" "v2-schema"
fun v2_observation ctx subject features dependencies provenance =
  case D.human ctx {subject=subject,theorem=TRUTH,features=features,
    dependencies=SOME dependencies,original_count=length dependencies,
    definition=false,provenance=provenance} of D.Verified value => value
  | _ => raise Fail "v2 encoder observation"
fun v2_add observation state = #state
  (D.add {epoch=D.epoch state,observation=observation} state)
val v2_anonymous = v2_observation v2_old D.Anonymous ["f","g"]
  ["a","alias"] "first"
val v2_saved = v2_observation v2_old (D.Saved "a") ["f","g"]
  ["a","alias"] "saved"
val v2_schema_saved = v2_observation v2_other_schema (D.Saved "a") ["f","g"]
  ["a","alias"] "other schema"
val v2_old_row = v2_observation v2_inactive D.Anonymous ["f","g"]
  ["a","alias"] "inactive"
val v2_duplicate = v2_observation v2_old D.Anonymous ["f","g"]
  ["a","alias"] "second"
val v2_state = foldl (fn (observation,state) => v2_add observation state)
  (D.empty v2_old)
  [v2_anonymous,v2_saved,v2_schema_saved,v2_old_row,v2_duplicate]
val v2_witness_calls = ref ([]:(string * string) list)
fun v2_witness {compatibility,schema} =
  (v2_witness_calls := (compatibility,schema):: !v2_witness_calls;
   if compatibility="v2-inactive" then NONE
   else SOME (old_sequence "witness" [compatibility,schema]))
val v2_result = D.test_v2_encoder v2_witness v2_state
val _ = check "codec v2 encoder: exact keys, aliases and provenance"
  (#exact v2_result andalso #rows v2_result=4 andalso
   #documents v2_result=4 andalso #bindings v2_result=4)
val _ = check "codec v2 encoder: globally shared symbolic goal and nodes"
  (#goals v2_result=1 andalso #types v2_result=1 andalso
   #terms v2_result=1)
val _ = check "codec v2 encoder: witness once per descriptor, exact values"
  (length (!v2_witness_calls)=3 andalso
   List.all (fn (compatibility,schema,witness) =>
     length (List.filter (fn pair => pair=(compatibility,schema))
       (!v2_witness_calls))=1 andalso
     witness=(if compatibility="v2-inactive" then NONE else
       SOME (old_sequence "witness" [compatibility,schema])))
     (#descriptors v2_result))
val v2_again = D.test_v2_encoder (fn {compatibility,schema} =>
  if compatibility="v2-inactive" then NONE else
    SOME (old_sequence "witness" [compatibility,schema])) v2_state
val _ = check "codec v2 encoder: deterministic complete owner envelope"
  (#wire v2_again= #wire v2_result andalso
   String.substring(#wire v2_result,0,8)="HHDLTA02")
val v2_empty_calls = ref 0
val v2_empty = D.test_v2_encoder
  (fn _ => (v2_empty_calls := !v2_empty_calls+1; SOME "private"))
  (D.empty v2_old)
val _ = check "codec v2 encoder: empty private owner has no unused tables"
  (#exact v2_empty andalso #atoms v2_empty=0 andalso
   #types v2_empty=0 andalso #terms v2_empty=0 andalso
   #goals v2_empty=0 andalso #bindings v2_empty=0 andalso
   #documents v2_empty=0 andalso #rows v2_empty=0 andalso
   null (#descriptors v2_empty) andalso !v2_empty_calls=0)

val v2_collision = String.implode (map Char.chr
  (if hash_modulo=1002487 then [14,129,194]
   else [2,103,239,128,99,20,144]))
val v2_collision_state = v2_add
  (v2_observation v2_old D.Anonymous ["",v2_collision] [] "collision")
  (D.empty v2_old)
val v2_collision_result = D.test_v2_encoder (fn _ => NONE) v2_collision_state
val _ = check "codec v2 encoder: colliding raw features stay distinct"
  (v2_collision<>"" andalso hash_string v2_collision=hash_string "" andalso
   #exact v2_collision_result andalso #raw_features v2_collision_result=2
   andalso #numeric_features v2_collision_result=1)

fun v2_theorem_observation theorem provenance = case D.human v2_old
  {subject=D.Anonymous,theorem=theorem,features=["constructors"],
   dependencies=SOME [],original_count=0,definition=false,
   provenance=provenance} of D.Verified value => value
  | _ => raise Fail "v2 encoder constructor observation"
val v2_variable = mk_var("v2_x",mk_vartype "'v2")
val v2_lambda = mk_abs(v2_variable,v2_variable)
val v2_p = mk_var("v2_p",bool)
val v2_q = mk_var("v2_q",bool)
val v2_constructor_state = foldl
  (fn (observation,state) => v2_add observation state) (D.empty v2_old)
  [v2_theorem_observation (REFL v2_variable) "free",
   v2_theorem_observation (REFL v2_lambda) "bound abstraction",
   v2_theorem_observation (CONJ (ASSUME v2_p) (ASSUME v2_q)) "hypotheses"]
val v2_constructor_result = D.test_v2_encoder (fn _ => NONE)
  v2_constructor_state
val _ = check "codec v2 encoder: all term forms and hypothesis roots roundtrip"
  (#exact v2_constructor_result andalso
   #term_forms v2_constructor_result=[0,1,2,3,4] andalso
   #goals v2_constructor_result=3)
