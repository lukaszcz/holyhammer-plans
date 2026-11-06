structure failedCommandSelftest = struct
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
val _ = hhPersistenceTestBridge.compatibility := "failed-session"
val _ = hhPersistenceTestBridge.name := "fixtureTheory.truth"
val _ = hhPersistenceTestBridge.theorem := SOME TRUTH
val failed = ((hhAuthority.run
  ("val _ = (hhPersistenceTestBridge.build_ordinary (); " ^
   "hhPersistenceTestBridge.request_failure (); raise Fail \"x\");");
  false) handle Fail _ => true)
val _ = tprint "failed observed command discards the deferred callback"
val _ = if failed andalso !hhPersistenceTestBridge.accepted andalso
  not (!hhPersistenceTestBridge.invoked) then OK ()
  else die "failed observed command callback"
val _ = tprint "failed command context cannot later be promoted"
val _ = if not (!hhPersistenceTestBridge.inside_promoted) andalso
  (case !hhPersistenceTestBridge.context of NONE => false | SOME c =>
    not (Option.isSome (hhLearnDelta.persistence_context_of c))) then OK ()
  else die "failed command context promoted"
end
