structure selftest = struct
open HolKernel boolLib aiLib testutils
structure D=hhLearnDelta
fun check label value=(tprint label;if value then OK() else die label)
val _=check "compact observations: exact old/new state and public bytes"
  (D.test_compact_observation_active())
val _=check "compact observations: aliases, pure targets and origin lists"
  (D.test_compact_observation_aliases())
val _=check "compact observations: inactive and generic paths stay literal"
  (D.test_compact_observation_fallback())
val _=check "compact observations: every selected IRQ retains callback order"
  (D.test_compact_observation_interrupts())
val _=check "compact observations: live namespace fences and retry stay exact"
  (D.test_compact_observation_fences())
end
