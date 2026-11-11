structure selftest=struct
open HolKernel testutils
structure D=hhLearnDelta
fun check label value=(tprint label;if value then OK()else die label)
val owned_step_thm=DB.fetch "bool" "TRUTH"
val owned_step_fact=arithmeticTheory.ADD_CLAUSES
val owned_step_ctx=D.context{environment=Context.snapshot(),
  compatibility="owned step fixture",schema="owned step schema",
  facts=[("p",owned_step_fact),("alias",owned_step_fact)]}
val _=check "owned step: both default Batch paths keep exact counts and bytes"
  (D.test_owned_step_default owned_step_ctx owned_step_thm)
val _=check "owned step: custom replacement and failure remain dynamic"
  (D.test_owned_step_custom owned_step_ctx owned_step_thm)
val _=check "owned step: exact fuel boundary and partial failed write match"
  (D.test_owned_step_limits owned_step_ctx owned_step_thm)
val _=check "owned step: debit IRQ and queued cleanup retain callback counts"
  (D.test_owned_step_interrupts owned_step_ctx owned_step_thm)
val _=check "owned step: artificial owned-probe self replacement stays literal"
  (D.test_owned_step_probe owned_step_ctx owned_step_thm)

end
