structure selftest=struct
open HolKernel testutils
structure D=hhLearnDelta
fun check label value=(tprint label;if value then OK()else die label)
val _=check "layout visits: shared constructors retain exact callbacks and work"
  (D.test_layout_visits_shared())
val _=check
  "layout visits: duplicate, unused and descriptor errors stay ordered"
  (D.test_layout_visits_malformed())
val _=check "layout visits: exact empty, scratch, fuel and depth boundaries"
  (D.test_layout_visits_bounds())
val _=check "layout visits: interruption frontier and same-meter retry match"
  (D.test_layout_visits_interrupts())
val layout_visit_thm=DB.fetch "bool" "TRUTH"
val layout_visit_ctx=D.context{environment=Context.snapshot(),
  compatibility="layout visit fixture",schema="layout visit schema",
  facts=[("p",layout_visit_thm),("alias",layout_visit_thm)]}
val _=check
  "layout visits: public restore bytes, state and guard callbacks match"
  (D.test_layout_visits_public layout_visit_ctx layout_visit_thm)

end
