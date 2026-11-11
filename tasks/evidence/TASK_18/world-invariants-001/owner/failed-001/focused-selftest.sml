structure selftest = struct
open HolKernel boolLib testutils
structure D=hhLearnDelta
val _=new_theory "task18_world_invariants"
fun check label value=(tprint label;if value then OK()else die label)
val truth=DB.fetch "bool" "TRUTH"
fun context label=D.context {environment=Context.snapshot(),
  compatibility=label,schema="world invariant",facts=[("p",truth)]}
fun world_case mode=D.test_world_guard(context "world")
  (context "foreign")mode
val _=List.app(fn mode=>check("world invariant guard "^Int.toString mode)
  (world_case mode))(List.tabulate(11,I))
val ctx=context "world certificates"
val observation=case D.human ctx {subject=D.Anonymous,theorem=truth,
  features=["f"],dependencies=SOME[],original_count=0,definition=false,
  provenance="world invariants"}of D.Verified value=>value
  | _=>raise Fail "world observation"
val state= #state(D.add{epoch=0,observation=observation}(D.empty ctx))
val outer=D.encode_snapshot(SOME(hhAuthority.fixture "first"))state
fun u32 at=List.foldl(fn(i,n)=>n*256+Char.ord(String.sub(outer,at+i)))0
  [0,1,2,3]
val _=if u32 16=1 then()else raise Fail "one world fixture owner"
val inner=String.substring(outer,24,u32 20)
val _=check "world certificates retain shared and standalone guards"
  (D.test_world_certificates ctx inner)
end
