open HolKernel boolLib
(* The malformed namespace binding is installed only at the end of this
   selftest process, so the forced fallback cannot affect other tests. *)
local
  open aiLib smlExecute
  fun old_namespace () =
    let
      val values = #allVal PolyML.globalNameSpace ()
      val names = filter (fn name => is_thm_value values name andalso
                                     name <> "it") (map fst values)
    in
      case thml_of_sml names of
        SOME thms => combine (names, thms)
      | NONE => List.mapPartial thm_of_sml names
    end
  fun same_thms (left, right) = ListPair.allEq
    (fn ((a, x), (b, y)) => a = b andalso PolyML.pointerEq (x, y))
    (left, right)
  fun same_list (left, right) = ListPair.allEq PolyML.pointerEq (left, right)
  fun check label =
    let
      val prior = !sml_thm_glob
      val prior_many = !sml_thml_glob
      fun restore () = (sml_thm_glob := prior; sml_thml_glob := prior_many)
      fun compare () =
        let
          val _ = sml_thml_glob := []
          val expected = old_namespace ()
          val expected_one = !sml_thm_glob
          val expected_many = !sml_thml_glob
          val _ = sml_thm_glob := prior
          val _ = sml_thml_glob := []
          val actual = mlThmData.unsafe_namespace_thms ()
          val checked = mlThmData.namespace_thms
            (mlThmData.capture_namespace_checked ())
        in
          if same_thms (expected, actual) andalso
             same_thms (expected, checked) andalso
             PolyML.pointerEq (expected_one, !sml_thm_glob) andalso
             same_list (expected_many, !sml_thml_glob)
          then () else raise Fail label
        end
    in
      (compare () before restore ()) handle e => (restore (); raise e)
    end
  val _ = check "batched namespace extraction differs"
  val _ = if quse_string "infix 4 task09_extract_fixity" then ()
          else raise Fail "could not install extraction fixity"
  val _ = check "namespace extraction after fixity differs"
  val _ = if quse_string "nonfix task09_extract_fixity" then ()
          else raise Fail "could not restore extraction fixity"
  val _ = if quse_string "val task09_fallback_theorem = boolTheory.TRUTH"
          then () else raise Fail "fallback theorem fixture failed"
  val _ = check "checked namespace before theorem fixity differs"
  val _ = if quse_string "infix 4 task09_fallback_theorem" then ()
          else raise Fail "could not install theorem fixity"
  val _ = check "checked namespace after theorem fixity differs"
  val _ = if quse_string "nonfix task09_fallback_theorem" then ()
          else raise Fail "could not restore theorem fixity"
  val _ = check "checked namespace after restored theorem fixity differs"
  val theorem = case #lookupVal PolyML.globalNameSpace
                       "task09_fallback_theorem" of
      SOME value => value
    | NONE => raise Fail "fallback theorem fixture missing"
  val _ = #enterVal PolyML.globalNameSpace ("task09 invalid name", theorem)
  val values = #allVal PolyML.globalNameSpace ()
  val names = filter (fn name => is_thm_value values name andalso name <> "it")
    (map fst values)
  val _ = if List.exists (fn name => name = "task09 invalid name") names
          then () else raise Fail "fallback fixture name not classified"
  val saved_one = !sml_thm_glob
  val saved_many = !sml_thml_glob
  val batch = Exn.capture thml_of_sml names
  val _ = sml_thm_glob := saved_one
  val _ = sml_thml_glob := saved_many
  val _ = if Option.isSome (Exn.release batch)
          then raise Fail "namespace fallback batch unexpectedly compiled"
          else ()
  val _ = check "batched namespace fallback differs"
  val _ = print "TASK09 batched namespace extraction and fallback OK\n"
in end
