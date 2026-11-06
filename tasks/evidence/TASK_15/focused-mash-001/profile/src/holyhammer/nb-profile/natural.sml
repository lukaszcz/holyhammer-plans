(* The frozen natural public kNN reference: construct on every call. *)
fun call goal =
  let val data = mlThmData.create_thmdata ()
      val features = mlFeature.fea_of_goal true goal
  in mlNearestNeighbor.thmknn_wdep data 128 features end
fun run phase (id, goal) = record phase id (measured (fn () => call goal))
val _ = run "first" (hd goals)
val _ = List.app (fn _ => List.app (run "warm") goals)
  (List.tabulate (20, fn i => i))
