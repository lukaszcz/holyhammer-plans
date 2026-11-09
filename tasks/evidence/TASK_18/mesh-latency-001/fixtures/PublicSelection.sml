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
val _ = let
  val requests = [("mesh",8),("mash",8),("mepo",8),("knn",8),
    ("mesh",8),("mepo",0),("mesh",~1),("none",0)]
  val {rankings,work} = holyHammer.select_current_with_work
    ([],boolSyntax.T) requests
  val all_names = #3 (List.nth (rankings,7))
  val _ = tprint "public mixed methods share exact equal-count legs"
  val _ = if #3 (hd rankings) = #3 (List.nth (rankings,4)) andalso
      #features work=1 andalso #knn work=1 andalso #mepo work=1 andalso
      #mash work=1 andalso #mesh work=1 andalso
      null (#3 (List.nth (rankings,5))) andalso
      null (#3 (List.nth (rankings,6)))
    then OK () else die "mixed work changed"
  val _ = tprint "public learned pool retains theorem namespace aliases"
  val _ = if List.exists (String.isSuffix "Theory.task18_selection_first")
      all_names andalso
      List.exists (String.isSuffix "Theory.task18_selection_other") all_names
    then OK () else die "namespace aliases missing"
  val _ = tprint "public MeSh ranks and resolves checked captured premises"
  val names = #3 (hd (holyHammer.selection_rankings selection))
  val _ = if not (null names) andalso
      map #1 (holyHammer.selection_resolve selection names)=names
    then OK () else die "public ranking resolution changed"
  val _ = tprint "public NB completes with the same captured learning model"
  val _ = if not (null (holyHammer.nb 8 ([],boolSyntax.T)))
    then OK () else die "NB returned no premises"
  in () end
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
