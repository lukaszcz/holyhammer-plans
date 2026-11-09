(* The runner instruments only its staged checked capture. Hooks run after
   materialization and before the final live namespace fence, also on hits. *)
val _ = load "holyHammer"
val _ = load "testutils"
open HolKernel boolLib testutils
val _ = new_theory "task18_selection_during_check"
val task18_during_first = TRUTH
val task18_during_other = Thm.REFL boolSyntax.T
val global = PolyML.globalNameSpace
val first = valOf (#lookupVal global "task18_during_first")
val other = valOf (#lookupVal global "task18_during_other")
val selection = holyHammer.select_current ([],boolSyntax.T) [("mesh",8)]
val invoked = ref false
val _ = NamespaceMutationHook.after_enumeration := (fn () =>
  (NamespaceMutationHook.after_enumeration := (fn () => ());
   invoked := true; #enterVal global ("task18_during_first",other)))
val result = Exn.capture holyHammer.selection_check selection
val _ = tprint "mixed selection rejects mutation during shared enumeration"
val _ = if !invoked andalso (case result of Exn.Exn Interrupt => raise Interrupt
       | Exn.Exn _ => true | Exn.Res _ => false) then OK ()
  else die "mutation during shared enumeration was not rejected"
val _ = #enterVal global ("task18_during_first",first)
val _ = tprint "mixed selection accepts restored binding after failed check"
val _ = (holyHammer.selection_check selection; OK ())

fun expect label truth = (tprint label;
  if truth then OK () else die ("FAILED: " ^ label))
val _ = let
  val _ = mlThmData.capture_namespace_checked ()
  val initial_classes = !NamespaceMutationHook.classifications
  val initial_captures = !NamespaceMutationHook.captures
  val initial_materializations = !NamespaceMutationHook.materializations
  val initial_enumerations = !NamespaceMutationHook.enumerations
  val escaped = holyHammer.select_current ([],boolSyntax.T) [("mesh",8)]
  val names = #3 (hd (holyHammer.selection_rankings escaped))
  val _ = holyHammer.selection_check escaped
  val _ = holyHammer.selection_resolve escaped names
  val captures = !NamespaceMutationHook.captures - initial_captures
  val classifications =
    !NamespaceMutationHook.classifications - initial_classes
  val materializations =
    !NamespaceMutationHook.materializations - initial_materializations
  val enumerations =
    !NamespaceMutationHook.enumerations - initial_enumerations
  val _ = expect "stable metadata hits classification receipt across APIs"
    (captures > 0 andalso classifications = 0)
  val _ = expect "each checked capture still resolves and enumerates twice"
    (materializations = captures andalso enumerations = 2 * captures)
  val _ = print ("checked receipt counters: captures=" ^ Int.toString captures ^
    " classifications=" ^ Int.toString classifications ^
    " materializations=" ^ Int.toString materializations ^
    " enumerations=" ^ Int.toString enumerations ^ "\n")
  in () end

fun rejects action = case Exn.capture action () of
    Exn.Exn Interrupt => raise Interrupt
  | Exn.Exn _ => true | Exn.Res _ => false
fun mutation_during label call =
  let
    val escaped = holyHammer.select_current ([],boolSyntax.T) [("mesh",8)]
    val fired = ref false
    val _ = NamespaceMutationHook.after_enumeration := (fn () =>
      (NamespaceMutationHook.after_enumeration := (fn () => ());
       fired := true; #enterVal global ("task18_during_first",other)))
    val result = Exn.capture (fn () => rejects (fn () => call escaped)) ()
    val _ = NamespaceMutationHook.after_enumeration := (fn () => ())
    val _ = #enterVal global ("task18_during_first",first)
    val _ = expect (label ^ " rejects mutation inside checked capture")
      (!fired andalso Exn.release result)
    val _ = holyHammer.selection_check escaped
  in () end
val _ = mutation_during "select_current" (fn _ =>
  ignore (holyHammer.select_current ([],boolSyntax.T) [("mesh",8)]))
val _ = mutation_during "selection_rankings" (fn escaped =>
  ignore (holyHammer.selection_rankings escaped))
val _ = mutation_during "selection_check" holyHammer.selection_check
val _ = mutation_during "selection_resolve" (fn escaped =>
  ignore (holyHammer.selection_resolve escaped []))

val _ = let
  val _ = mlThmData.capture_namespace_checked ()
  val _ = #enterVal global ("task18_pending_receipt",other)
  val _ = NamespaceMutationHook.after_enumeration := (fn () =>
    (NamespaceMutationHook.after_enumeration := (fn () => ());
     #enterVal global ("task18_during_first",other)))
  val failed = rejects (fn () => ignore
    (mlThmData.capture_namespace_checked ()))
  val _ = #enterVal global ("task18_during_first",first)
  val _ = PolyML.Compiler.forgetValue "task18_pending_receipt"
  val failed_classes = !NamespaceMutationHook.classifications
  val _ = mlThmData.capture_namespace_checked ()
  val _ = expect "failed changed capture never replaces prior receipt"
    (failed andalso !NamespaceMutationHook.classifications = failed_classes)
  in () end

(* Change the compiler's qualified assignment target while leaving all value
   metadata untouched. The checked API must still execute legacy resolution.
   Restore the reserved structure even when either resolution raises. *)
structure CheckedReceiptScratch = struct
  open smlExecute
  val sml_thml_glob = ref ([] : Thm.thm list)
end
val _ = let
  val original = valOf (#lookupStruct global "smlExecute")
  val replacement = valOf (#lookupStruct global "CheckedReceiptScratch")
  val saved_many = !smlExecute.sml_thml_glob
  fun outcome f = case Exn.capture f () of
      Exn.Res thms => SOME (map #1 thms)
    | Exn.Exn Interrupt => raise Interrupt
    | Exn.Exn error => SOME ["exception:" ^ General.exnName error]
  fun exercise () =
    let
      val baseline = SOME (map #1 (mlThmData.namespace_thms
        (mlThmData.capture_namespace_checked ())))
      val _ = #enterStruct global ("smlExecute",replacement)
      val _ = smlExecute.sml_thml_glob := []
      val expected = outcome mlThmData.unsafe_namespace_thms
      val _ = smlExecute.sml_thml_glob := []
      val actual = outcome (fn () => mlThmData.namespace_thms
        (mlThmData.capture_namespace_checked ()))
    in expect "checked materialization observes current structure bindings"
      (expected <> baseline andalso expected = actual) end
  val result = Exn.capture exercise ()
  val _ = #enterStruct global ("smlExecute",original)
  val _ = smlExecute.sml_thml_glob := saved_many
  val _ = Exn.release result
  in () end

structure CheckedReceiptTypeAlias = struct type thm = int end
val _ = let
  val original_structure = valOf (#lookupStruct global "Thm")
  val alias_structure = valOf (#lookupStruct global "CheckedReceiptTypeAlias")
  val original_type = valOf (#lookupType global "thm")
  val alias_type = valOf (#lookupType global "int")
  fun same_thms (left, right) = ListPair.allEq
    (fn ((a,x),(b,y)) => a=b andalso PolyML.pointerEq (x,y)) (left,right)
  fun exercise () =
    let
      val _ = mlThmData.capture_namespace_checked ()
      val names = smlExecute.thm_value_names (#allVal global ())
      val classes = !NamespaceMutationHook.classifications
      val _ = #enterStruct global ("Thm",alias_structure)
      val _ = #enterType global ("thm",alias_type)
      val changed_names = smlExecute.thm_value_names (#allVal global ())
      val expected = mlThmData.unsafe_namespace_thms ()
      val actual = mlThmData.namespace_thms
        (mlThmData.capture_namespace_checked ())
    in expect "type and structure aliases preserve exact value classification"
      (names = changed_names andalso same_thms (expected,actual) andalso
       !NamespaceMutationHook.classifications = classes) end
  val result = Exn.capture exercise ()
  val _ = #enterStruct global ("Thm",original_structure)
  val _ = #enterType global ("thm",original_type)
  val _ = Exn.release result
  in () end
