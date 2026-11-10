structure selftest = struct
open HolKernel boolLib aiLib testutils
structure PublicD=hhLearnDelta
structure D=hhLearnDelta
val _=new_theory "task18_logical_controls"
fun check label value=(tprint label;if value then OK() else die label)
val _=check "logical controls: empty, zero, duplicates and exact collisions"
  (D.test_logical_controls_cases())
val _=check "logical controls: original custom traces and validation hook flips"
  (D.test_logical_controls_observers())
val _=check "logical controls: scratch, work, wire and validation failure order"
  (D.test_logical_controls_limits())
val _=check "logical controls: exact IRQ cuts preserve retry and old transcript"
  (D.test_logical_controls_interrupts())
fun lc_public()=let
  val theorem=DB.fetch "bool" "TRUTH"
  fun context()=D.context {environment=Context.snapshot(),
    compatibility="logical-controls",schema="logical-controls-features",
    facts=[("p",theorem),("alias",theorem)]}
  val source=context()
  fun observation origin=case D.human source
      {subject=D.Saved "p",theorem=theorem,
       features=["", "document", "saved-premise", "z"],
       dependencies=SOME["p","alias"],original_count=2,
       definition=false,provenance=origin} of D.Verified value=>value
    | _=>raise Fail "logical controls observation"
  fun add(origin,state)= #state(D.add
    {epoch=D.epoch state,observation=observation origin}state)
  val state=foldl add(D.empty source)["a","b"]
  val wire=PublicD.encode_snapshot(SOME(hhAuthority.fixture "first"))state
  val target=context()
  fun load old=D.test_logical_controls_mode old(fn()=>
    #1(D.test_checked_identity_mode true NONE(fn()=>
      PublicD.snapshot_projection(PublicD.decode_snapshot
        {context=target,authority=SOME(hhAuthority.fixture "second")}wire))))
  val old=load true
  val current=load false
in D.usage old=D.usage current andalso
  D.premise_counts old=D.premise_counts current andalso
  D.document_entries old=D.document_entries current andalso
  D.observation_entries old=D.observation_entries current andalso
  D.inactive_reasons old=D.inactive_reasons current end
val _=check "logical controls: public packed restore matches original search"
  (lc_public())

end
