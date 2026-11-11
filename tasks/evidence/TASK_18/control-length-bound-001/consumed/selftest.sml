structure selftest = struct
open HolKernel boolLib aiLib testutils
structure D=hhLearnDelta
val _=new_theory "task18_control_length_fixture"
fun check label value=(tprint label;if value then OK()else die label)
val _=check "control length: equal, above, below, empty, witness and origins"
  (D.test_control_length_values())
val _=check "control length: generic/custom calls and observer replacement"
  (D.test_control_length_observers())
val _=check "control length: same scratch/bytes and actual bounded search work"
  (D.test_control_length_limits())
val _=check "control length: validation/error/IRQ precedence and retry"
  (D.test_control_length_interrupts())
val _=check
  "control length: exact public V1/V2 counts, wire and malformed parity"
  (D.test_control_length_public())
end
