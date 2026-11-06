structure failedCommandSelftest = struct
open testutils
val expected_imports =
 ["bool", "coreboolSupport", "marker", "combin",
  "sat", "Canon_Port_Context", "InductiveDefinitionContext", "folMappingContext",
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
val failed = ((hhAuthority.run
  "val _ = (hhPersistenceTestBridge.request_failure (); raise Fail \"x\");";
  false) handle Fail _ => true)
val _ = tprint "failed observed command discards the deferred callback"
val _ = if failed andalso !hhPersistenceTestBridge.accepted andalso
  not (!hhPersistenceTestBridge.invoked) then OK ()
  else die "failed observed command callback"
end
