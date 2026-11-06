val _ = Portable.with_heap_load (fn () =>
  PolyML.SaveState.loadState (valOf (OS.Process.getEnv "HHHEAP_OUT")))
val _ = load (valOf (OS.Process.getEnv "HOLDIR") ^
  "/src/holyhammer/holyHammer")
val _ = PolyML.use "diagnose.sml"
