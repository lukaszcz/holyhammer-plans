fun expect label truth = if truth then print("OK "^label^"\n")
  else raise Fail("FAILED "^label)
val _ = hhNBSelftest.run_rounding hhNB.test_original_parts
  hhNB.test_unguarded_parts expect
