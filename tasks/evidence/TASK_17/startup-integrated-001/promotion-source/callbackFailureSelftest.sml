structure callbackFailureSelftest = struct
open HolKernel boolLib testutils
val expected_imports =
 ["bool", "coreboolSupport", "marker", "combin",
  "sat", "Canon_Port_Context", "InductiveDefinitionContext",
  "folMappingContext",
  "normalForms", "folToolsContext", "mesonLibContext", "boolSimpsContext",
  "canonContext", "normalFormsContext", "quotient", "relation",
  "pair", "num", "prim_rec", "arithmetic",
  "numeral", "pairToolsContext", "sum", "one",
  "option", "While", "NumConvContext", "cv",
  "BoolconvContext", "reduce", "SubAndCondContext", "EnumTypeContext",
  "basicSize", "numpair", "ind_type", "divides",
  "pred_set", "list", "rich_list", "ConseqConv",
  "quantHeuristics", "patternMatches", "indexedLists", "hol"]
val receipt = case TheoryReader.bootstrap_seal expected_imports of
    SOME b => b | NONE => raise Fail "cannot seal bootstrap"
val _ = hhAuthority.observe receipt
val _ = hhAuthority.run "new_theory \"Task17CallbackFailure\";"
val recorder = case hhAuthority.start receipt of
    SOME r => r | NONE => raise Fail "cannot start observed replay"
val _ = hhAuthority.run
  "val callback_saved = save_thm (\"callback_saved\", TRUTH);"
val theorem = DB.fetch "Task17CallbackFailure" "callback_saved"
val _ = hhPersistenceTestBridge.recorder := SOME recorder
val _ = hhPersistenceTestBridge.compatibility := "callback-session"
val _ = hhPersistenceTestBridge.name :=
  "Task17CallbackFailureTheory.callback_saved"
val _ = hhPersistenceTestBridge.theorem := SOME theorem
val _ = (hhAuthority.run
  "val _ = hhPersistenceTestBridge.request_callback_failure ();"; ())
  handle Fail _ => ()
val captured = !hhPersistenceTestBridge.witness
val _ = tprint "callback failure revokes a witness already published"
val _ = if !hhPersistenceTestBridge.accepted andalso
  !hhPersistenceTestBridge.completed andalso Option.isSome captured andalso
  not (Option.isSome (hhAuthority.descriptor (valOf captured))) then OK ()
  else die "callback failure retained authority"
end
