structure diagnostic_selftest = struct
open HolKernel testutils
structure D=hhLearnDelta
fun one names = let
  fun context()=D.context {environment=Context.snapshot(),
    compatibility="compact-identity",schema="compact-features",
    facts=map(fn n=>(n,arithmeticTheory.ADD1)) names}
  val source=context()
  fun observation origin=case D.human source {subject=D.Saved "p",
    theorem=arithmeticTheory.ADD1,features=["","a\000","long-feature"],
    dependencies=SOME names,original_count=length names,definition=false,
    provenance=origin} of D.Verified item=>item
    | _=>raise Fail "observation"
  fun add (origin,state)= #state(D.add{epoch=D.epoch state,
    observation=observation origin} state)
  val state=foldl add (D.empty source) ["z","a"]
  val wire=D.encode_snapshot(SOME(hhAuthority.fixture "first")) state
  val target=context()
  val events=ref ([]:string list)
  val _=D.test_checked_identity_probe(fn e=>events:=e:: !events)
  val (stored,stats)=D.test_checked_identity_mode true NONE (fn()=>
    D.decode_snapshot{context=target,authority=SOME(hhAuthority.fixture "second")}
      wire)
  val _=D.test_checked_identity_probe(fn _=>())
  val chosen= #chosen stats
  val packed=List.exists(fn e=>e="packed-enabled") (!events)
  val cold=List.all(fn n=>D.test_match_state target n="available") names
  val _=print("DIAG names="^Int.toString(length names)^" chosen="^
    Int.toString chosen^" packed="^Bool.toString packed^" cold="^
    Bool.toString cold^"\n")
in () end
val _=one ["p","alias"]
val _=one ["p","alias","other"]
end
