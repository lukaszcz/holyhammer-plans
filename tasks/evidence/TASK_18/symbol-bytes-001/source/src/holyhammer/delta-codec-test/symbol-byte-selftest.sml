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
