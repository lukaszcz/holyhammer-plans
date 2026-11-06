val _ = if hhDeltaIOSelftest.child_mode () then
  hhDeltaIOSelftest.run_child () else hhDeltaIOSelftest.run ()
