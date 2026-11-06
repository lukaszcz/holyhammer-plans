structure hhObservation :> hhObservation =
struct
open HolKernel
structure D = hhLearnDelta
fun protect f = f ()
  handle Interrupt => raise Interrupt
       | e => D.Unverified (D.Invalid (General.exnMessage e))
fun human_acquirer context =
  let
    val environment = Context.snapshot ()
    val theories = ancestry (current_theory ()) @ [current_theory ()]
    val definitions = List.concat (map (fn thy =>
      DB.definitions thy @ List.mapPartial
        (fn {thmname = {Thy, Name}, ...} =>
          Option.map (fn th => (Name, th)) (Lib.total (DB.fetch Thy) Name))
        (DefnBaseCore.thy_userdefs {thyname = thy})) theories)
    val memo = ref (Redblackmap.mkDict
      (fn ((s, i), (t, j)) => case String.compare (s, t) of
          EQUAL => Int.compare (i, j) | order => order))
    fun depname (thy, number) =
      case List.find (fn (_, th) =>
          mlThmData.depnumber_of_thm th = number) (DB.thms thy) of
          NONE => NONE
        | SOME (name, _) =>
            (case Lib.total (DB.fetch thy) name of
                SOME th => if uptodate_thm th then
                  SOME (thy ^ "Theory." ^ name) else NONE
              | NONE => NONE)
    fun resolve id = case Redblackmap.peek (!memo, id) of
        SOME value => value
      | NONE => let val value = depname id
                in memo := Redblackmap.insert (!memo, id, value); value end
    fun acquire subject theorem = protect (fn () =>
    let
    val _ = if PolyML.pointerEq (environment, Context.snapshot ()) then ()
      else raise Fail "human acquisition context changed"
    val _ = case subject of D.Anonymous => ()
      | D.Saved name =>
          (case D.captured_theorem context name of
              SOME bound => if PolyML.pointerEq (bound, theorem) then ()
                else raise Fail "saved theorem binding differs"
            | NONE => raise Fail "saved theorem binding unavailable")
    val definition = List.exists (fn (_, th) =>
      PolyML.pointerEq (th, theorem)) definitions
    val raw = Dep.depidl_of (Tag.dep_of (tag theorem))
    val _ = if definition then raise Fail "definition source" else ()
    val _ = if length raw <= 20 then () else
      raise Fail "original dependency count outside 0..20"
    val resolved = map resolve raw
    val complete = List.all Option.isSome resolved
    val names = List.mapPartial (fn x => x) resolved
    val premises = List.mapPartial (D.captured_theorem context) names
    val background = List.concat (map (fn th =>
      #1 (Tag.dest_tag (tag th))) premises)
    val oracles = #1 (Tag.dest_tag (tag theorem))
    val safe = List.all (fn name => name = "DISK_THM" orelse
      List.exists (fn old => old = name) background) oracles
  in
    if not safe then D.Unverified (D.Invalid "human proof introduced oracle")
    else D.human context
      {subject = subject, theorem = theorem,
       features = mlFeature.sfea_of_goal true (dest_thm theorem),
       dependencies = if complete then SOME names else NONE,
       original_count = length raw, definition = definition,
       provenance = "explicit kernel proof"}
    end)
  in acquire end
fun human context theorem =
  protect (fn () => human_acquirer context D.Anonymous theorem)
fun checked context result = protect (fn () => D.checked context
  {subject = D.Anonymous, result = result,
   features = mlFeature.sfea_of_goal true
     (hhReconstruct.checked_result_goal result),
   provenance = "explicit checked/minimized delivery"})
end
