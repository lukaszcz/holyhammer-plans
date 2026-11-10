val _=check "scalar goal: old constructor bytes and full debit traces agree"
  (D.test_scalar_goal_traces())
val _=check "scalar goal: validation omits decimal fields and preserves caches"
  (D.test_scalar_goal_fields())
val _=check "scalar goal: no-render and renderer record identical packed words"
  (D.test_scalar_goal_programs())
val _=check "scalar goal: exact output/work/scratch guards and optional denial"
  (D.test_scalar_goal_limits())
val _=check "scalar goal: IRQ cuts preserve trace, ownership and exact retry"
  (D.test_scalar_goal_interrupts())
val _ = check "Native goal framing saturates only at original output check"
  (D.test_scalar_goal_saturation())
val _ = check "Native goal framing preserves later child error and every IRQ"
  (D.test_scalar_goal_later_error())
