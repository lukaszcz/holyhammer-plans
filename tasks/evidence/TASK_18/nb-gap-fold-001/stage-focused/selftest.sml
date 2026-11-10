fun expect label truth = if truth then print("OK "^label^"\n")
  else raise Fail("FAILED "^label)
val _ = hhNBSelftest.run_gaps hhNB.test_original_parts expect
