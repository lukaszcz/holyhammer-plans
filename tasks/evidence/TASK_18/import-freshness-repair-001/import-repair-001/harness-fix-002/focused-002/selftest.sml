(* Extracted unchanged from the candidate's existing selftest section. *)
open testutils
val _ = Theory.new_theory "Task18DirectSnapshot"
val holyhammer_public_namespace_fixture = boolTheory.TRUTH
fun expect message truth =
  (tprint message; if truth then OK () else die ("FAILED: " ^ message))
fun test_hhDirectKnn () =
  let
    val expected = mlThmData.create_thmdata ()
    val (actual, resolve, _) = hhDirectKnn.capture ()
    fun weights (data : mlThmData.thmdata) =
      Redblackmap.listItems (#1 data)
    val same_weights = ListPair.allEq
      (fn ((a, x), (b, y)) => a = b andalso Real.== (x, y))
      (weights expected, weights actual)
    val goal = ([], boolSyntax.T)
    fun reference 0 = []
      | reference n = mlNearestNeighbor.thmknn_wdep expected n
          (mlFeature.fea_of_goal true goal)
    val counts = [0, 1, 2, 8, 32]
    val names = hhDirectKnn.rank actual goal 8
    val _ = expect "direct kNN preserves natural rows and weights"
      (#2 expected = #2 actual andalso same_weights)
    val _ = expect "direct kNN matches exact requested counts"
      (List.all (fn n => hhDirectKnn.rank actual goal n = reference n) counts)
    val _ = expect "direct kNN resolves selected captured names"
      (map #1 (resolve names) = names)
    val alias = "namespace_tagTheory.task07_direct_namespace"
    val (_, _, before_add) = hhDirectKnn.capture ()
    val _ = if smlExecute.quse_string
      "val task07_direct_namespace = boolTheory.TRUTH;" then ()
      else raise Fail "cannot install direct namespace fixture"
    val addition = Exn.capture before_add ()
    val (_, resolve_namespace, before_rebind) = hhDirectKnn.capture ()
    val _ = if smlExecute.quse_string
      "val task07_direct_namespace = boolTheory.T_DEF;" then ()
      else raise Fail "cannot rebind direct namespace fixture"
    val rebound = Exn.capture resolve_namespace [alias]
    val changed = Exn.capture before_rebind ()
    val _ = if smlExecute.quse_string
      "val task07_direct_namespace = boolTheory.TRUTH;" then ()
      else raise Fail "cannot restore direct namespace fixture"
    val restored = Exn.capture resolve_namespace [alias]
    val _ = expect "direct view rejects namespace addition and rebinding"
      (case (addition, changed) of (Exn.Exn _, Exn.Exn _) => true | _ => false)
    val _ = expect "direct resolver rejects namespace rebinding"
      (case rebound of Exn.Exn _ => true | _ => false)
    val _ = expect "direct resolver permits restored identical binding"
      (case restored of Exn.Res [(name, _)] => name = alias | _ => false)
    val (_, resolve_added, _) = hhDirectKnn.capture ()
    val _ = PolyML.Compiler.forgetValue "task07_direct_namespace"
    val removed = Exn.capture resolve_added [alias]
    val (_, resolve_removed, _) = hhDirectKnn.capture ()
    val absent = Exn.capture resolve_removed [alias]
    val _ = expect "direct resolver rejects deleted namespace binding"
      (case removed of Exn.Exn _ => true | _ => false)
    val _ = expect "new direct capture sees namespace deletion"
      (case absent of Exn.Exn _ => true | _ => false)
    val original = Context.snapshot ()
    val original_key = Context.snapshot_key original
    val _ = expect "direct snapshot key remains stable without mutation"
      (original_key = Context.snapshot_key (Context.snapshot ()))
    val (_, _, before_context) = hhDirectKnn.capture ()
    val (_, _, before_names) = hhDirectKnn.capture_names_checked ()
    val _ = Theory.new_constant ("task07_direct_freshness", Type.bool)
    val changed_key = Context.snapshot_key (Context.snapshot ())
    val context_changed = Exn.capture before_context ()
    val names_changed = Exn.capture before_names ()
    val (_, _, changed_capture) = hhDirectKnn.capture ()
    val _ = changed_capture ()
    val _ = expect "direct mutation creates a distinct snapshot identity"
      (original_key <> changed_key)
    val _ = Context.restore original
    val _ = expect "direct restoration preserves exact snapshot identity"
      (original_key = Context.snapshot_key (Context.snapshot ()))
    val restored = Exn.capture before_context ()
    val restored_names = Exn.capture before_names ()
    val changed_stale = Exn.capture changed_capture ()
    fun snapshot_stale result = case result of
        Exn.Exn (Fail message) => message =
          "HolyHammer: captured theorem inventory is stale: " ^
          "snapshot before namespace"
      | _ => false
    val _ = expect "direct view rejects changed theory context"
      (snapshot_stale context_changed andalso snapshot_stale names_changed)
    val _ = expect "direct restoration revives only the exact prior capture"
      ((case (restored, restored_names) of
           (Exn.Res (), Exn.Res ()) => true | _ => false) andalso
       snapshot_stale changed_stale)
  in () end

val _ = test_hhDirectKnn ()
