(* Test-only instrumentation; this structure is absent from production. *)
structure Task07Probe =
struct
  val counts = Synchronized.var "task07 test probes" ([] : (string * int) list)
  fun reset () = Synchronized.change counts (fn _ => [])
  fun hit name = Synchronized.change counts (fn entries =>
    let val old = case List.find (fn (key, _) => key = name) entries of
          NONE => 0 | SOME (_, n) => n
    in (name, old + 1) :: List.filter (fn (key, _) => key <> name) entries end)
  val fault_mode = Unsynchronized.ref 0
  fun fault n = if !fault_mode = n then
      (fault_mode := 0; raise Fail ("task07 injected recovery " ^ Int.toString n))
    else ()
  fun count name = case List.find (fn (key, _) => key = name)
      (Synchronized.value counts) of
      NONE => 0 | SOME (_, n) => n
end
