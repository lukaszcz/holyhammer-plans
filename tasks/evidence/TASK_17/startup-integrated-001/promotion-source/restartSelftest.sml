(* Two fresh invocations run the same observed commands. The writer saves
   evidence under one session descriptor; the reader captures a different
   descriptor and must activate the saved proof under the portable lineage.
   The changed reader must retain the same evidence inactive. *)
structure restartSelftest = struct
open HolKernel boolLib testutils
structure D = hhLearnDelta
structure IO = hhDeltaIO
fun check label passed = (tprint label; if passed then OK () else die label)
fun env name = case OS.Process.getEnv name of
    SOME s => s | NONE => raise Fail ("missing " ^ name)
val mode = env "HHDELTA_RESTART_MODE"
val path = env "HHDELTA_RESTART_FILE"
val _ = if List.exists (fn s => s=mode) ["write","read","changed"] then ()
  else raise Fail "unknown restart mode"
(* This expected boot inventory is fixed independently of the reader ledger.
   Update it only when using a deliberately different declared heap. *)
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
val _ = hhAuthority.run "new_theory \"Task17Restart\";"
val recorder = case hhAuthority.start receipt of
    SOME r => r | NONE => raise Fail "cannot start observed replay"
val _ = hhAuthority.run
  "val task17_saved = save_thm (\"task17_saved\", TRUTH);"
val _ = hhAuthority.run
  "val task17_extension = save_thm (\"task17_extension\", TRUTH);"
val _ = hhAuthority.run
  "val task17_third = save_thm (\"task17_third\", TRUTH);"
val _ = hhAuthority.run
  "val task17_fourth = save_thm (\"task17_fourth\", TRUTH);"
val _ = if mode = "changed" then hhAuthority.run
  "val task17_extra = save_thm (\"task17_extra\", TRUTH);" else ()
val theorem = DB.fetch "Task17Restart" "task17_saved"
val name = "Task17RestartTheory.task17_saved"
val compatibility = if mode = "write" then "restart-session-one"
  else "restart-session-two"
fun make_context () = D.persistence_context {environment=Context.snapshot (),
  compatibility=compatibility, schema="restart-v1", facts=[(name,theorem)]}
val ordinary = D.context {environment=Context.snapshot (),
  compatibility=compatibility, schema="restart-v1", facts=[(name,theorem)]}
val _ = check "ordinary contexts cannot grant persistence authority"
  (not (Option.isSome (D.capture_authority recorder ordinary)))
val _ = hhAuthority.run "val task17_namespace_drift = TRUTH;"
val _ = hhAuthority.run "val task17_alternate = CONJ TRUTH TRUTH;"
val old_value = valOf (#lookupVal PolyML.globalNameSpace
  "task17_namespace_drift")
val alternate = valOf (#lookupVal PolyML.globalNameSpace "task17_alternate")
val stale_context = make_context ()
fun observed_write value =
  (hhGlobalObserver.begin_command ();
   (#enterVal hhGlobalObserver.namespace) ("task17_namespace_drift",value);
   hhGlobalObserver.end_command NONE)
val _ = observed_write alternate
val _ = observed_write old_value
val restored = valOf (#lookupVal PolyML.globalNameSpace
  "task17_namespace_drift")
val _ = check "observed namespace ABA invalidates earlier delta context"
  (PolyML.pointerEq (old_value,restored) andalso
   not (Option.isSome (D.capture_authority recorder stale_context)))
val _ = hhPersistenceTestBridge.recorder := SOME recorder
val _ = hhPersistenceTestBridge.compatibility := compatibility
val _ = hhPersistenceTestBridge.name := name
val _ = hhPersistenceTestBridge.theorem := SOME theorem
val _ = hhPersistenceTestBridge.extra_name :=
  "Task17RestartTheory.task17_extension"
val _ = hhPersistenceTestBridge.extra_theorem :=
  SOME (DB.fetch "Task17Restart" "task17_extension")
val _ = hhPersistenceTestBridge.third_name :=
  "Task17RestartTheory.task17_third"
val _ = hhPersistenceTestBridge.third_theorem :=
  SOME (DB.fetch "Task17Restart" "task17_third")
val _ = hhPersistenceTestBridge.fourth_name :=
  "Task17RestartTheory.task17_fourth"
val _ = hhPersistenceTestBridge.fourth_theorem :=
  SOME (DB.fetch "Task17Restart" "task17_fourth")
val _ = hhAuthority.run
  "val _ = hhPersistenceTestBridge.build_and_extend ();"
val command_context = valOf (!hhPersistenceTestBridge.context)
val promoted = D.persistence_context_of command_context
val _ = check "extended command context cannot promote until commit"
  (not (!hhPersistenceTestBridge.inside_promoted))
val _ = check "extended command context promotes after successful commit"
  (case promoted of NONE => false | SOME c =>
    Option.isSome (D.capture_authority recorder c))
val _ = hhAuthority.run
  "val _ = hhPersistenceTestBridge.extend_committed ();"
val later_context = valOf (!hhPersistenceTestBridge.context)
val _ = check "later clean command extends and promotes committed context"
  (not (!hhPersistenceTestBridge.inside_promoted) andalso
   (case D.persistence_context_of later_context of NONE => false | SOME c =>
     Option.isSome (D.capture_authority recorder c)))
val _ = hhPersistenceTestBridge.context :=
  SOME (valOf (D.persistence_context_of later_context))
val _ = hhAuthority.run
  "val _ = hhPersistenceTestBridge.extend_promoted ();"
val promoted_extension = valOf (!hhPersistenceTestBridge.context)
val _ = check "clean command extends an already promoted context"
  (not (!hhPersistenceTestBridge.inside_promoted) andalso
   Option.isSome (D.capture_authority recorder promoted_extension))
val _ = hhAuthority.run "val task17_after_context = TRUTH;"
val _ = check "later observed namespace write revokes command contexts"
  (not (Option.isSome (D.persistence_context_of command_context)) andalso
   not (Option.isSome (D.persistence_context_of later_context)) andalso
   not (Option.isSome (D.capture_authority recorder promoted_extension)))
val _ = hhPersistenceTestBridge.context := NONE
val _ = hhAuthority.run "val _ = hhPersistenceTestBridge.request ();"
val _ = check "observed command completes requested authority at boundary"
  (!hhPersistenceTestBridge.accepted andalso
   !hhPersistenceTestBridge.completed andalso
   Option.isSome (!hhPersistenceTestBridge.witness))
val context = valOf (!hhPersistenceTestBridge.context)
val authority = case !hhPersistenceTestBridge.witness of
    SOME w => SOME w | NONE => raise Fail "cannot capture live authority"
val _ = check "real namespace and observed authority are fresh"
  (Option.isSome (hhAuthority.descriptor (valOf authority)))
fun decode bytes = D.decode_snapshot {context=context,authority=authority} bytes
fun valid bytes = ((ignore (decode bytes); NONE)
  handle D.CodecFailure _ => SOME (IO.Format "invalid snapshot"))
val _ = case mode of
  "write" =>
    let
      val observation = case D.human context
        {subject=D.Saved name, theorem=theorem, features=["restart-feature"],
         dependencies=SOME [], original_count=0, definition=false,
         provenance="restart-test"} of
          D.Verified v => v | _ => raise Fail "observation rejected"
      val state = #state (D.add {epoch=0,observation=observation}
        (D.empty context))
      val bytes = D.encode_snapshot authority state
    in check "writer saves the actual certified snapshot"
       (case IO.save {path=path,bytes=bytes,validate=valid} of
          IO.Saved {bytes=n} => n = size bytes | _ => false) end
| _ =>
    let
      val bytes = case IO.load {path=path,max_bytes=IO.wire_limit} of
          IO.Loaded b => b | _ => raise Fail "cannot read writer snapshot"
      val stored = decode bytes
      val active = #active (D.usage (D.snapshot_projection stored))
      val expected = if mode="read" then 1 else 0
    in check (if mode="read" then
                "fresh process activates compatible saved evidence"
              else "changed observed lineage retains evidence inactive")
       (active=expected andalso
        #observations (D.snapshot_retained_usage stored)=1
        andalso D.encode_retained stored = bytes) end
end
