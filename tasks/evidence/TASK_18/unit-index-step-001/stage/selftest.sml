structure selftest = struct
open HolKernel boolLib aiLib testutils
structure D=hhLearnDelta
fun check label value=(tprint label;if value then OK() else die label)
val _=check "unit index: alias and distinct owners match literal debit"
  (D.test_unit_index_aliases())
val _=check "unit index: exact and large integer boundaries retain failures"
  (D.test_unit_index_boundaries())
val _=check "unit index: aggregate denial retains the old partial owner write"
  (D.test_unit_index_partial())
val _=check "unit index: changed Work and alias state are read afresh each call"
  (D.test_unit_index_replacements())
val _=check "unit index: existing post-debit IRQ observers retain retry state"
  (D.test_unit_index_interrupts())
val _=check "unit index: existing scalar bytes, traces and quotas remain equal"
  (D.test_scalar_goal_traces() andalso D.test_scalar_goal_limits())


end
