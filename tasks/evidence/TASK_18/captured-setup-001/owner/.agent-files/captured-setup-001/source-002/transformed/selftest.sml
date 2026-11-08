structure selftest = struct
open HolKernel boolLib aiLib testutils
structure D = hhLearnDelta
structure B = hhNBData
structure R = hhNBDataReference
structure N = hhNB
val checks = ref 0
fun check label value = (checks := !checks+1; tprint label;
  if value then OK () else die label)
val original = Context.snapshot ()
val _ = new_theory "task18_captured_setup"
val prefix = mlThmData.namespace_tag ^ "Theory."
val a = prefix ^ "setup_a" and p = prefix ^ "setup_p"
val alias = prefix ^ "setup_alias"
val zero = numSyntax.mk_numeral Arbnum.zero
val tha = REFL zero and thp = TRUTH
val facts = [(a,tha),(p,thp),(alias,tha)]
val ctx = D.context {environment=Context.snapshot (),
  compatibility="setup-context",schema="mlFeature.sfea_of_goal/true",
  facts=facts}
val _ = check "capture computes purity once per context binding"
  (!D.test_context_purity=length facts)
val _ = check "capture keeps original statements dormant"
  (!D.test_statement_forces=0)
fun outcome action = case Exn.capture action () of Exn.Res _ => "success"
  | Exn.Exn e => General.exnMessage e
fun same_failure left right = let
  val x=outcome left and y=outcome right
in x<>"success" andalso x=y end
fun request name th = {name=name,theorem=th}
val info = valOf (D.captured_input ctx (request a tha))
val pure_info = valOf (D.captured_input ctx (request p thp))
val old_info = valOf (D.captured_binding ctx (request a tha))
val raw = ["z","a","z","", "a" ^ str (Char.chr 0)]
val deferred = #document info raw
val _ = check "captured document leaves sorting and identity dormant"
  (!D.test_feature_sorts=0 andalso !D.test_statement_forces=0)
val eager = #document old_info raw
val _ = check "existing binding preserves eager feature normalization"
  (!D.test_feature_sorts=1 andalso !D.test_statement_forces=0)
val _ = check "metadata belongs to the exact winning theorem"
  (PolyML.pointerEq (#theorem info,tha) andalso not (#pure info) andalso
   #pure pure_info)
val _ = check "captured document matches original exact frame"
  (deferred ()=eager () andalso #identity info ()= #identity old_info ())
val sorted_once = !D.test_feature_sorts
val _ = deferred ()
val _ = check "deferred normalization memoizes its original input"
  (!D.test_feature_sorts=sorted_once)
fun inputs facts = {context=ctx,facts=facts,definitions=[]}
fun same_scores (xs,ys) = ListPair.allEq
  (fn ((n,x),(m,y)) => n=m andalso Real.==(x,y)) (xs,ys)
val queries = [[],[(1,1.0)],[(hash_string "=.bool.c",1.0)]]
fun model_parity (x,y) = let val pool=map #1 facts in
  N.population x=N.population y andalso
  List.all (fn name => N.counts x name=N.counts y name) pool andalso
  List.all (fn fs => same_scores
    (N.scores x {pool=pool,goal_features=fs},
     N.scores y {pool=pool,goal_features=fs})) queries end
fun parity (left,right) =
  N.names (B.baseline left)=N.names (R.baseline right) andalso
  model_parity (B.empty left,R.empty right)
val _ = B.test_purity_calls := 0
val _ = D.test_feature_sorts := 0
val _ = D.test_binding_lookups := 0
val (library,rows) = B.make_full (inputs facts)
val _ = check "captured setup resolves each winning context binding once"
  (!D.test_binding_lookups=length facts)
val _ = check "captured setup reuses context purity without traversal"
  (!B.test_purity_calls=0)
val _ = check "captured setup does not sort unused document strings"
  (!D.test_feature_sorts=0)
val _ = D.test_binding_lookups := 0
val (reference,old_rows) = R.make_full (inputs facts)
val _ = check "original setup oracle performs both binding lookups"
  (!D.test_binding_lookups=2*length facts)
val _ = check "captured numeric rows and exact model match old setup"
  (rows=old_rows andalso parity (library,reference))
fun observe subject = case D.human ctx
  {subject=subject,theorem=tha,
   features=mlFeature.sfea_of_goal true (dest_thm tha),
   dependencies=SOME [alias,a],original_count=2,definition=false,
   provenance="captured-setup"} of D.Verified obs => obs
  | D.Unverified _ => raise Fail "captured setup observation"
fun add subject state = #state (D.add
  {epoch=D.epoch state,observation=observe subject} state)
val learned = add D.Anonymous (add (D.Saved a) (D.empty ctx))
val _ = check "deferred saved documents preserve learned counts and scores"
  (#active (D.usage learned)=2 andalso
   model_parity (B.attach library learned,R.attach reference learned))
val _ = check "aliases retain distinct full fact candidates"
  (N.names (B.baseline library)=map #1 facts)
val duplicate_facts = facts @ [(a,tha)]
val _ = check "duplicate candidates preserve exact original rejection"
  (same_failure (fn () => B.make_full (inputs duplicate_facts))
    (fn () => R.make_full (inputs duplicate_facts)))
val separate = REFL zero
val _ = check "fallback fixture has a distinct theorem pointer"
  (not (PolyML.pointerEq (separate,tha)))
val _ = B.test_purity_calls := 0
val (fallback,fallback_rows) = B.make_full (inputs [(a,separate)])
val (old_fallback,old_fallback_rows) =
  R.make_full (inputs [(a,separate)])
val _ = check "equal-goal fallback retains original theorem and purity walk"
  (!B.test_purity_calls>0 andalso fallback_rows=old_fallback_rows andalso
   PolyML.pointerEq (hd (map #2 (B.facts fallback)),separate) andalso
   parity (fallback,old_fallback))
val _ = check "different captured statement still fails"
  (not (can B.make_full (inputs [(a,thp)])))
val _ = check "missing captured candidate still fails"
  (not (can B.make_full (inputs [(prefix ^ "absent",tha)])))
fun supplied rows = {context=ctx,rows=rows,facts=facts,definitions=[]}
val _ = B.test_purity_calls := 0
val _ = D.test_feature_sorts := 0
val supplied_library = B.make (supplied rows)
val supplied_sorts = !D.test_feature_sorts
val _ = check "Supplied keeps original purity and eager feature demand"
  (!B.test_purity_calls>0 andalso supplied_sorts=length rows)
val supplied_reference = R.make (supplied rows)
val _ = check "Supplied model matches original setup exactly"
  (parity (supplied_library,supplied_reference))
val bad_rows = [(a,[~987654])]
val _ = check "Supplied feature mismatch preserves exact original error"
  (same_failure (fn () => B.make (supplied bad_rows))
    (fn () => R.make (supplied bad_rows)))
val duplicate_rows = rows @ [hd rows]
val _ = check "Supplied duplicate rows preserve original rejection"
  (same_failure (fn () => B.make (supplied duplicate_rows))
    (fn () => R.make (supplied duplicate_rows)))
val alias_library = B.make (supplied [hd rows])
val alias_reference = R.make (supplied [hd rows])
val _ = check "Supplied aliases preserve original counts and scores"
  (parity (alias_library,alias_reference))
val _ = check "empty Supplied rows preserve original model"
  (parity (B.make (supplied []),R.make (supplied [])))
val _ = D.test_sort_probe := (fn () =>
  raise D.CodecFailure (D.Resource "supplied normalization"))
val _ = check "Supplied normalization Resource preserves original demand"
  (same_failure (fn () => B.make (supplied rows))
    (fn () => R.make (supplied rows)))
val _ = D.test_sort_probe := (fn () => ())
val _ = D.test_sort_probe := (fn () => raise Interrupt)
val lazy_interrupt = #document info ["interrupt"]
val delayed_interrupt = ((lazy_interrupt (); false)
  handle Interrupt => true)
val eager_interrupt = ((#document old_info ["interrupt"]; false)
  handle Interrupt => true)
val _ = D.test_sort_probe := (fn () => ())
val _ = check "normalization Interrupt follows each seam's demand"
  (delayed_interrupt andalso eager_interrupt)
val _ = D.test_output_limit := 1
val bounded = #document info raw
val bounded_error = ((bounded (); false)
  handle D.CodecFailure (D.Resource _) => true)
val _ = D.test_output_limit := 134217728
val _ = check "captured document retains force-time output bounds"
  bounded_error
val frozen_document = #document info ["later","original"]
val expected_document = #document old_info ["later","original"] ()
val entry = Context.snapshot ()
val _ = D.test_capture_probe := (fn () =>
  (Theory.new_constant ("setup_context_changed",bool);
   Context.restore entry))
val _ = check "capture rejects generation change with restored snapshot"
  (not (can (D.captured_input ctx) (request a tha)))
val _ = D.test_capture_probe := (fn () => ())
val _ = Context.restore original
val _ = check "frozen emitter keeps its original context after mutation"
  (frozen_document ()=expected_document)
val _ = check "present captured metadata rejects stale context"
  (not (can (D.captured_input ctx) (request a tha)))
val _ = check "existing binding still rejects stale context"
  (not (can (D.captured_binding ctx) (request a tha)))
val _ = check "missing captured metadata keeps original skip semantics"
  (not (Option.isSome (D.captured_input ctx
    (request (prefix ^ "absent") tha))))
val _ = print ("CAPTURED_SETUP_CHECKS " ^ Int.toString (!checks) ^ "\n")
end
