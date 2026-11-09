(* Mixed selection must detect direct namespace mutations without relying on
   an installed authority observer. *)
open HolKernel boolLib testutils
val _ = new_theory "task18_selection_namespace"
val task18_selection_first = TRUTH
val task18_selection_other = Thm.REFL boolSyntax.T
val global = PolyML.globalNameSpace
val first_value = valOf (#lookupVal global "task18_selection_first")
val other_value = valOf (#lookupVal global "task18_selection_other")
val selection = holyHammer.select_current ([],boolSyntax.T) [("mesh",8)]
fun rejected f = case Exn.capture f () of Exn.Exn Interrupt => raise Interrupt
  | Exn.Exn _ => true | Exn.Res _ => false
val _ = tprint "mixed selection initially current"
val _ = (holyHammer.selection_check selection; OK ())
val _ = #enterVal global ("task18_selection_first",other_value)
val _ = tprint "mixed selection rejects raw theorem rebinding"
val _ = if rejected (fn () => holyHammer.selection_check selection) andalso
  rejected (fn () => ignore (holyHammer.selection_rankings selection)) andalso
  rejected (fn () => ignore (holyHammer.selection_resolve selection []))
  then OK () else die "rebound selection remained current"
val _ = #enterVal global ("task18_selection_first",first_value)
val _ = tprint "mixed selection accepts identical restored binding"
val _ = (holyHammer.selection_check selection; OK ())
val _ = #enterVal global ("task18_selection_first",first_value)
val _ = tprint "mixed selection accepts same-object rebinding"
val _ = (holyHammer.selection_check selection; OK ())
val _ = #enterVal global ("task18_selection_added",other_value)
val _ = tprint "mixed selection rejects an added theorem binding"
val _ = if rejected (fn () => holyHammer.selection_check selection)
  then OK () else die "added theorem remained current"
val _ = PolyML.Compiler.forgetValue "task18_selection_added"
val _ = tprint "mixed selection accepts restored namespace"
val _ = (holyHammer.selection_check selection; OK ())

(* The captured selection escapes before each independent public call. Raw
   mutation must reject all three consumers; a new capture sees the change. *)
fun expect label truth = (tprint label;
  if truth then OK () else die ("FAILED: " ^ label))
fun capture () = holyHammer.select_current ([],boolSyntax.T)
  [("mesh",8),("none",0)]
fun pool selection = #3 (List.nth
  (holyHammer.selection_rankings selection,1))
fun contains short selection = List.exists
  (fn name => name = mlThmData.namespace_tag ^ "Theory." ^ short)
  (pool selection)
fun reject_consumers captured =
  rejected (fn () => ignore (holyHammer.selection_rankings captured)) andalso
  rejected (fn () => holyHammer.selection_check captured) andalso
  rejected (fn () => ignore (holyHammer.selection_resolve captured []))
fun restore_first () = #enterVal global ("task18_selection_first",first_value)
fun mutation_case label mutate restore wanted =
  let
    val captured = capture ()
    fun exercise () =
      let
        val _ = mutate ()
        val _ = expect (label ^ " rejects escaped rank/check/resolve")
          (reject_consumers captured)
        val fresh = capture ()
        val _ = holyHammer.selection_check fresh
        val _ = expect (label ^ " fresh public capture sees exact namespace")
          (wanted fresh)
      in () end
    val outcome = Exn.capture exercise ()
    val _ = restore ()
    val _ = Exn.release outcome
    val _ = holyHammer.selection_check captured
  in () end
val _ = mutation_case "theorem rebinding"
  (fn () => #enterVal global ("task18_selection_first",other_value))
  restore_first (contains "task18_selection_first")
val _ = mutation_case "theorem deletion"
  (fn () => PolyML.Compiler.forgetValue "task18_selection_first")
  restore_first (not o contains "task18_selection_first")
val _ = mutation_case "theorem addition"
  (fn () => #enterVal global ("task18_selection_new",other_value))
  (fn () => PolyML.Compiler.forgetValue "task18_selection_new")
  (contains "task18_selection_new")
val _ = let
  val captured = capture ()
  val _ = #enterVal global ("task18_selection_ordinary",first_value)
  val _ = #enterVal global ("task18_selection_ordinary",other_value)
  val _ = PolyML.Compiler.forgetValue "task18_selection_ordinary"
  (* Exact restoration is accepted, matching the original freshness policy. *)
  val _ = holyHammer.selection_check captured
  val _ = expect "identical namespace restoration accepts escaped selection"
    (not (null (holyHammer.selection_rankings captured)))
  val _ = expect "escaped selection resolves its current checked premises"
    (let val names = #3 (hd (holyHammer.selection_rankings captured))
     in map #1 (holyHammer.selection_resolve captured names) = names end)
  in () end

val _ = let
  val captured = capture ()
  val ordinary = valOf (#lookupVal global "first_value")
  val _ = #enterVal global ("task18_selection_non_theorem",ordinary)
  val result = Exn.capture (fn () =>
    (holyHammer.selection_check captured;
     ignore (holyHammer.selection_rankings captured);
     ignore (holyHammer.selection_resolve captured []))) ()
  val _ = PolyML.Compiler.forgetValue "task18_selection_non_theorem"
  val _ = Exn.release result
  in expect "benign non-theorem addition refreshes the checked receipt" true
  end
