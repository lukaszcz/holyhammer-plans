(* Poly/ML-only tracing for the declared pinned develop loader. *)
structure TrackedLoad =
struct
type observation = {name : string, alreadyLoaded : bool,
                    selectedUo : string option, selectedAfter : string option,
                    usedSources : string list}

fun load name = let
  val already = List.exists (fn entry => entry = name) (Meta.loaded ())
  val selected = Meta.findMod name
  val used = ref ([] : string list)
  fun observed path = (used := path :: !used; Meta.qquse path)
  val _ = Meta.loadPlan observed name
  val after = Meta.findMod name
in
  {name = name, alreadyLoaded = already, selectedUo = selected,
   selectedAfter = after, usedSources = rev (!used)} : observation
end
end
