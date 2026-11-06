open HolKernel aiLib
val theories = ancestry (current_theory ()) @ [current_theory ()]
fun qualify thy (name, th) = (thy ^ "Theory." ^ name, th)
val now = List.filter (uptodate_thm o #2)
  (List.concat (map (fn thy => map (qualify thy) (DB.thms thy)) theories) @
   map (qualify mlThmData.namespace_tag) (mlThmData.unsafe_namespace_thms ()))
val old = Task12HeapFixture.facts
val oldmap = dnew String.compare old
val nowmap = dnew String.compare now
val extra = List.filter (fn (name, _) => not (dmem name oldmap)) now
val missing = List.filter (fn (name, _) => not (dmem name nowmap)) old
val differing = List.mapPartial (fn (name, theorem) =>
  case Redblackmap.peek (nowmap, name) of NONE => NONE
    | SOME current => if PolyML.pointerEq (theorem, current) then NONE
      else SOME name) old
val _ = print ("TASK12_INVENTORY old=" ^ Int.toString (length old) ^
  " current=" ^ Int.toString (length now) ^ " extra=" ^
  Int.toString (length extra) ^ " missing=" ^ Int.toString (length missing) ^
  " pointer_diff=" ^ Int.toString (length differing) ^ " snapshot_same=" ^
  Bool.toString (PolyML.pointerEq (Task12HeapFixture.snapshot,
                                  Context.snapshot ())) ^ "\n")
val _ = List.app (fn (name, _) => print ("TASK12_EXTRA " ^ name ^ "\n"))
  (List.take (extra, Int.min (20, length extra)))
val _ = List.app (fn (name, _) => print ("TASK12_MISSING " ^ name ^ "\n"))
  (List.take (missing, Int.min (20, length missing)))
