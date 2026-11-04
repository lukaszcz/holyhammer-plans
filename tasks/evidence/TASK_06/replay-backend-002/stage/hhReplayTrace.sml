structure hhReplayTrace =
struct
  val events = Synchronized.var "replay backend calls" ([] : (string * real) list)
  fun record event = Synchronized.change events (fn rows => event :: rows)
  fun reset () = Synchronized.change events (fn _ => [])
  fun observed () = List.rev (Synchronized.value events)
end
