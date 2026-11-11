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
   features=CapturedSetupFeature.sfea_of_goal true (dest_thm tha),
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

(* Trusted FILE restore keeps authority, metadata and decoder on the caller;
   only explicit-context feature rows and resolver-free numerics cross over. *)
val _ = new_theory "task18_frozen_restore"
val restoring_caller = Thread.self ()
fun restoring_on_caller () = Thread.self () = restoring_caller
fun restoring_case label = let
  val context = D.context {environment=Context.snapshot (),
    compatibility="frozen-prepare/" ^ label,
    schema="mlFeature.sfea_of_goal/true",facts=facts}
  val args = {context=context,facts=facts,definitions=[p]}
  val bytes = D.encode_snapshot NONE (D.empty context)
in (args,bytes) end
fun restoring_failed text result = case result of
    Exn.Exn (Fail actual) => text=actual | _ => false
fun restoring_interrupted result = case result of
    Exn.Exn Interrupt => true | _ => false
fun restoring_run label probe numeric authority = let
  val (args,bytes) = restoring_case label
  val caller = ref ([] : string list)
  val worker = ref ([] : string list)
  fun record tag =
    let val log = if restoring_on_caller () then caller else worker
        val _ = log := tag :: !log
    in probe tag end
  val _ = B.test_probe := record
  val _ = N.test_compile_probe := numeric
  val _ = D.test_capture_probe := (fn () =>
    if restoring_on_caller () then () else raise Fail "worker D capture")
  val _ = D.test_sort_probe := (fn () =>
    if restoring_on_caller () then () else raise Fail "worker document Susp")
  val result = Exn.capture (fn () => B.make_full_restoring args
    {bytes=bytes,authority=authority}) ()
  val _ = B.test_probe := (fn _ => ())
  val _ = N.test_compile_probe := (fn () => ())
  val _ = D.test_capture_probe := (fn () => ())
  val _ = D.test_sort_probe := (fn () => ())
in (result,rev (!caller),rev (!worker),args,bytes) end
fun restoring_count key = length o List.filter (fn value => value=key)
val (restoring_ok,restoring_calls,restoring_workers,restoring_args,
     restoring_wire) = restoring_run "parity" (fn _ => ())
       (fn () => ()) (Exn.Res NONE)
val ((restoring_library,restoring_rows),restoring_stored) =
  Exn.release restoring_ok
val (restoring_old,restoring_old_rows) = R.make_full restoring_args
val _ = check "FILE restore: exact old model rows and caller-only metadata"
  (restoring_rows=restoring_old_rows andalso
   parity (restoring_library,restoring_old) andalso
   D.encode_retained restoring_stored=restoring_wire andalso
   restoring_count "feature" restoring_workers=length facts andalso
   restoring_count "worker-finish" restoring_workers=1 andalso
   restoring_count "feature" restoring_calls=0 andalso
   restoring_count "decode" restoring_calls=1 andalso
   restoring_count "document" restoring_calls=length facts andalso
   List.all (fn tag => tag="feature" orelse tag="worker-finish")
     restoring_workers andalso
   List.all (fn name => B.dependencies restoring_library name=
     R.dependencies restoring_old name) (map #1 facts))

val (fallback_args,fallback_wire) = restoring_case "equal-goal-fallback"
val fallback_args = {context= #context fallback_args,
  facts=[(a,REFL zero)],definitions=[]}
val fallback_calls = ref ([] : string list)
val fallback_features_caller = ref true
val _ = B.test_probe := (fn tag =>
  (fallback_calls := tag :: !fallback_calls;
   if tag="feature" then fallback_features_caller :=
     (!fallback_features_caller andalso restoring_on_caller ()) else ()))
val ((fallback_file,fallback_file_rows),_) = B.make_full_restoring
  fallback_args {bytes=fallback_wire,authority=Exn.Res NONE}
val _ = B.test_probe := (fn _ => ())
val (fallback_original,fallback_original_rows) = R.make_full fallback_args
val _ = check "FILE restore: nonidentical theorem uses original fallback"
  (!fallback_features_caller andalso
   restoring_count "worker-finish" (!fallback_calls)=0 andalso
   fallback_file_rows=fallback_original_rows andalso
   parity (fallback_file,fallback_original))

(* The arbitrary callback entry retains its original sequential feature
   demand and polymorphic result. This is not the new FILE speculation. *)
val (public_args,_) = restoring_case "public-acquire"
val public_acquires = ref 0
val public_caller = ref true
fun public_acquire _ =
  (public_acquires := !public_acquires+1;
   public_caller := (!public_caller andalso restoring_on_caller ());
   "arbitrary callback result")
val _ = B.test_probe := (fn tag =>
  if tag="feature" then raise Fail "public-feature" else ())
val public_failed = Exn.capture
  (fn () => B.make_full_acquiring public_args public_acquire) ()
val public_nondemand = !public_acquires=0
val _ = B.test_probe := (fn _ => ())
val ((public_library,public_rows),public_value) =
  B.make_full_acquiring public_args public_acquire
val public_numeric_worker = ref false
val _ = N.test_compile_probe := (fn () =>
  (public_numeric_worker := not (restoring_on_caller ());
   raise Fail "public-numeric"))
val public_paired = Exn.capture (fn () =>
  B.make_full_acquiring public_args
    (fn _ => raise Fail "public-callback")) ()
val _ = N.test_compile_probe := (fn () => ())
val public_contract =
  (restoring_failed "public-feature" public_failed andalso public_nondemand
   andalso !public_acquires=1 andalso !public_caller andalso
   public_value="arbitrary callback result" andalso
   public_rows=restoring_rows andalso
   model_parity (B.empty public_library,B.empty restoring_library) andalso
   !public_numeric_worker andalso
   restoring_failed "public-numeric" public_paired)

fun restoring_priority label failtag expected = let
  val (result,calls,workers,_,_) = restoring_run label
    (fn tag => if tag="feature" then raise Fail "feature-first"
      else if tag=failtag then raise Fail expected else ())
    (fn () => raise Fail "numeric-later") (Exn.Res NONE)
in restoring_failed "feature-first" result andalso
   restoring_count "worker-finish" workers=1 andalso
   (if failtag="purity" orelse failtag="metadata" then
      restoring_count "decode" calls=0 else true) end
val prefix_features = ref 0
val (prefix_result,_,prefix_workers,_,_) = restoring_run "prefix-document"
  (fn tag => if tag="feature" then
      (prefix_features := !prefix_features+1;
       if !prefix_features=2 then raise Fail "later-feature" else ())
    else if tag="document" then raise Fail "prefix-document" else ())
  (fn () => ()) (Exn.Res NONE)
val _ = check "FILE restore: prefix and feature errors precede metadata"
  (public_contract andalso
   restoring_failed "prefix-document" prefix_result andalso
   restoring_count "worker-finish" prefix_workers=1 andalso
   restoring_priority "feature-purity" "purity" "purity-later" andalso
   restoring_priority "feature-proof" "metadata" "proof-later" andalso
   restoring_priority "feature-decode" "decode" "decode-later")

val (purity_result,purity_calls,_,_,_) = restoring_run "purity-proof"
  (fn tag => if tag="purity" then raise Fail "purity-first"
    else if tag="metadata" then raise Fail "proof-later" else ())
  (fn () => ()) (Exn.Res NONE)
val (proof_result,proof_calls,_,_,_) = restoring_run "proof-numeric"
  (fn tag => if tag="metadata" then raise Fail "proof-first" else ())
  (fn () => raise Fail "numeric-later") (Exn.Res NONE)
val (numeric_result,numeric_calls,numeric_workers,_,_) =
  restoring_run "numeric-decode"
    (fn tag => if tag="decode" then raise Fail "decode-later" else ())
    (fn () => raise Fail "numeric-first") (Exn.Res NONE)
val (deferred_authority,deferred_authority_calls,_,_,_) =
  restoring_run "known-metadata-before-authority"
    (fn tag => if tag="metadata" then raise Fail "metadata-first" else ())
    (fn () => ()) (Exn.Exn Interrupt)
val _ = check "FILE restore: purity proof numeric and decoder first causes"
  (restoring_failed "purity-first" purity_result andalso
   restoring_count "metadata" purity_calls=0 andalso
   restoring_count "decode" purity_calls=0 andalso
   restoring_failed "proof-first" proof_result andalso
   restoring_count "decode" proof_calls=0 andalso
   restoring_failed "numeric-first" numeric_result andalso
   restoring_count "decode" numeric_calls=1 andalso
   restoring_count "worker-finish" numeric_workers=1 andalso
   restoring_failed "metadata-first" deferred_authority andalso
   restoring_count "decode" deferred_authority_calls=0)

val (startup_result,startup_calls,startup_workers,_,_) =
  restoring_run "startup"
    (fn tag => if tag="fork" then raise Fail "fork-start" else ())
    (fn () => ()) (Exn.Res NONE)
val (decoder_irq,decoder_irq_calls,decoder_irq_workers,_,_) =
  restoring_run "authority-interrupt" (fn _ => ())
    (fn () => ()) (Exn.Exn Interrupt)
val (worker_irq,worker_irq_calls,worker_irq_workers,_,_) =
  restoring_run "worker-interrupt"
    (fn tag => if tag="feature" then raise Interrupt else ())
    (fn () => ()) (Exn.Res NONE)
fun restoring_self_interrupt () =
  Thread_Attributes.with_attributes Thread_Attributes.private_interrupts
    (fn _ => Thread.interrupt (Thread.self ()))
val (actual_caller_irq,_,actual_caller_workers,_,_) =
  restoring_run "actual-caller-interrupt"
    (fn tag => if tag="decode" then restoring_self_interrupt () else ())
    (fn () => ()) (Exn.Res NONE)
val (actual_worker_irq,actual_worker_calls,actual_worker_workers,_,_) =
  restoring_run "actual-worker-interrupt"
    (fn tag => if tag="feature" then restoring_self_interrupt () else ())
    (fn () => ()) (Exn.Res NONE)
val _ = check "FILE restore: startup nondemand and joined Interrupts"
  (restoring_failed "fork-start" startup_result andalso
   restoring_count "decode" startup_calls=0 andalso null startup_workers
   andalso restoring_interrupted decoder_irq andalso
   restoring_count "decode" decoder_irq_calls=1 andalso
   restoring_count "worker-finish" decoder_irq_workers=1 andalso
   restoring_count "joined" decoder_irq_calls=1 andalso
   restoring_interrupted worker_irq andalso
   restoring_count "worker-finish" worker_irq_workers=1 andalso
   restoring_count "joined" worker_irq_calls=1 andalso
   restoring_interrupted actual_caller_irq andalso
   restoring_count "worker-finish" actual_caller_workers=1 andalso
   restoring_interrupted actual_worker_irq andalso
   restoring_count "worker-finish" actual_worker_workers=1 andalso
   restoring_count "joined" actual_worker_calls=1)

val restoring_mutations = ref 0
fun restoring_aba () = let
  val snapshot_before = Context.snapshot ()
  val n = !restoring_mutations
  val _ = restoring_mutations := n+1
  val _ = Theory.new_constant ("restoring_aba_" ^ Int.toString n,bool)
  val _ = Context.restore snapshot_before
in () end
val (prefork_result,prefork_calls,prefork_workers,_,_) =
  restoring_run "prefork-freshness"
    (fn tag => if tag="fork" then restoring_aba () else ())
    (fn () => ()) (Exn.Res NONE)
val prefork_rejected = case prefork_result of
    Exn.Exn (HOL_ERR error) =>
      Feedback.top_function_of error="make_full_restoring"
  | _ => false
fun restoring_diagnostic label result calls workers accepted =
  if accepted then true else let
    val description = case result of Exn.Res _ => "success"
      | Exn.Exn error => General.exnMessage error ^
          (case error of HOL_ERR detail =>
             " top=" ^ Feedback.top_function_of detail | _ => "")
    val _ = print ("RESTORING_DIAGNOSTIC " ^ label ^
      " result=" ^ description ^ " caller=" ^ String.concatWith "," calls ^
      " worker=" ^ String.concatWith "," workers ^ "\n")
    val _ = TextIO.flushOut TextIO.stdOut
  in false end
fun restoring_freshness label failtag numeric_failure = let
  val (result,calls,workers,_,_) = restoring_run label
    (fn tag => if tag="joined" then restoring_aba ()
      else if tag=failtag then raise Fail "original-first" else ())
    (fn () => if numeric_failure then raise Fail "original-first" else ())
    (Exn.Res NONE)
in restoring_diagnostic label result calls workers
  (restoring_failed "original-first" result andalso
   restoring_count "joined" calls=1 andalso
   restoring_count "worker-finish" workers=1) end
val (freshness_result,freshness_calls,_,_,_) = restoring_run "freshness-only"
  (fn tag => if tag="joined" then restoring_aba () else ())
  (fn () => ()) (Exn.Res NONE)
val freshness_rejected = case freshness_result of
    Exn.Exn (HOL_ERR error) =>
      Feedback.top_function_of error="make_full_restoring"
  | _ => false
val _ = check "FILE restore: staged failures precede final ABA freshness fence"
  (restoring_diagnostic "prefork" prefork_result
     prefork_calls prefork_workers
     (prefork_rejected andalso null prefork_workers andalso
      restoring_count "decode" prefork_calls=0) andalso
   restoring_freshness "aba-feature" "feature" false andalso
   restoring_freshness "aba-numeric" "unused" true andalso
   restoring_freshness "aba-decode" "decode" false andalso
   restoring_diagnostic "successful-ABA" freshness_result freshness_calls []
     (freshness_rejected andalso
      restoring_count "document" freshness_calls=length facts))

(* The cutoff must use the supplied opener too. A different-typed free
   variable forces binder renaming; the old context must remain usable even
   while the ambient signature has acquired a colliding fresh name. *)
val cutoff_variable = mk_var ("restoring_clash",bool)
val cutoff_free = mk_var ("restoring_clash",type_of zero)
val cutoff_atom = mk_eq (cutoff_free,cutoff_free)
fun cutoff_body 0 = cutoff_atom
  | cutoff_body n = boolSyntax.mk_conj (cutoff_atom,cutoff_body (n-1))
val cutoff_abs = mk_abs (cutoff_variable,cutoff_body 1050)
val cutoff_goal = ([],mk_eq (cutoff_abs,cutoff_abs))
val cutoff_environment = Context.snapshot ()
val cutoff_checkpoints = ref 0
val cutoff_captured = CapturedSetupFeature.sfea_of_goal_in_with_checkpoint
  (fn () => cutoff_checkpoints := !cutoff_checkpoints+1)
  cutoff_environment true cutoff_goal
val cutoff_strings = CapturedSetupFeature.sfea_strings_of_goal_in
  cutoff_environment true cutoff_goal
val cutoff_witness = CapturedSetupFeature.captured_witness cutoff_captured
val _ = Theory.new_constant ("restoring_clash'",bool)
val cutoff_changed = Context.snapshot ()
val _ = check "FILE features: explicit-context binder cutoff and witness"
  (cutoff_strings=CapturedSetupFeature.captured_sfea cutoff_captured andalso
   cutoff_strings=CapturedSetupFeature.sfea_strings_of_goal_in
     cutoff_environment true cutoff_goal andalso
   CapturedSetupFeature.fea_of_goal_in cutoff_environment true cutoff_goal=
     mk_fast_set Int.compare (map hash_string cutoff_strings) andalso
   !cutoff_checkpoints>0 andalso not (null cutoff_witness) andalso
   CapturedSetupFeature.witness_valid_in cutoff_environment cutoff_witness andalso
   not (CapturedSetupFeature.witness_valid_in cutoff_changed cutoff_witness))
val _ = Context.restore original


(* The indexed frontend shares the ordinary attachment engine, including
   aliases, complete-premise eligibility and supplied-count corrections. *)
val ia_fact_names = [("a",0),("pure",1),("alias",2),("b",3)]
val ia_document_names = [("base-a",0),("base-pure",1)]
fun ia_lookup entries name = Option.map #2
  (List.find (fn (key,_) => key=name) entries)
val ia_resolver_calls = ref ([] : string list)
fun ia_resolve tag entries key =
  (ia_resolver_calls := (tag ^ key) :: !ia_resolver_calls;
   if key="unreached" then raise Fail "late resolver demanded"
   else ia_lookup entries key)
val ia_baseline = N.compile_indexed_bounded 1
  {resolver={facts=4,documents=2,
     fact=ia_resolve "fact:" ia_fact_names,
     document=ia_resolve "doc:" ia_document_names},
   documents=[{identity=0,features=[1,2]},
              {identity=1,features=[2]}],
   candidates=[{name="candidate-b",identity=3,document=0,pure=false},
               {name="candidate-a",identity=0,document=0,pure=false},
               {name="candidate-pure",identity=1,document=1,pure=true}],
   observations=[{document=0,premises=[0,1],effective=[],active=true}],
   aliases=[(2,0)]}
val ia_pool = N.names ia_baseline
fun ia_models (left,right) =
  N.population left=N.population right andalso
  List.all (fn name => N.counts left name=N.counts right name) ia_pool
  andalso List.all (fn f => N.document_frequency left f=
    N.document_frequency right f) [~7,1,2,3,999]
  andalso List.all (fn features => same_scores
    (N.scores left {pool=ia_pool,goal_features=features},
     N.scores right {pool=ia_pool,goal_features=features}))
    [[],[(1,1.0)],[(~7,0.75),(2,1.0),(3,0.25)]]
fun ia_count (total,frequencies) =
  {total=total,frequencies=fn visit => List.app visit frequencies}
val ia_fold_error = ref (NONE : exn option)
fun ia_b_count visit =
  (case !ia_fold_error of SOME error => raise error | NONE =>
    List.app visit [(~7,1),(2,1),(3,1)])
val ia_string_documents =
  [{identity="base-a",features=[1,2]},
   {identity="new-a",features=[2,3]},
   {identity="new-a",features=[3,2,2]},
   {identity="new-b",features=[~7,2,3]}]
val ia_int_documents =
  [{identity=0,features=[1,2]},
   {identity=2,features=[2,3]},
   {identity=2,features=[3,2,2]},
   {identity=3,features=[~7,2,3]}]
val ia_string_observations =
  [{document="base-a",premises=["a","pure"],effective=["a"],
    active=true},
   {document="new-a",premises=["a","alias","pure"],
    effective=["a","alias"],active=true},
   {document="new-b",premises=["a","unknown"],effective=["a"],
    active=true},
   {document="new-b",premises=["b"],effective=["b"],active=true},
   {document="unreached",premises=["unreached"],
    effective=["unreached"],active=false}]
val ia_int_observations =
  [{document=0,premises=[0,1],effective=[0],active=true},
   {document=2,premises=[0,2,1],effective=[0,2],active=true},
   {document=3,premises=[0,4],effective=[0],active=true},
   {document=3,premises=[3],effective=[3],active=true},
   {document= ~1,premises=[~1],effective=[~1],active=false}]
val ia_string_counts =
  [("a",ia_count (3,[(~7,1),(1,1),(2,3),(3,2)])),
   ("alias",ia_count (1,[(2,1),(3,1)])),
   ("b",{total=1,frequencies=ia_b_count}),
   ("unknown",{total=1,frequencies=fn _ =>
      raise Fail "unknown count fold demanded"})]
val ia_int_counts =
  [(0,ia_count (3,[(~7,1),(1,1),(2,3),(3,2)])),
   (2,ia_count (1,[(2,1),(3,1)])),
   (3,{total=1,frequencies=ia_b_count}),
   (4,{total=1,frequencies=fn _ =>
      raise Fail "unknown count fold demanded"})]
fun ia_string_attach () = N.attach_count_rows ia_baseline
  {documents=ia_string_documents,observations=ia_string_observations,
   counts=ia_string_counts}
fun ia_indexed_attach () = N.attach_indexed_count_rows ia_baseline
  {documents=ia_int_documents,observations=ia_int_observations,
   counts=ia_int_counts}
val ia_string_model = ia_string_attach ()
val ia_indexed_model = ia_indexed_attach ()
val _ = check "indexed attach: aliases corrections and exact DF union"
  (ia_models (ia_string_model,ia_indexed_model) andalso
   N.population ia_indexed_model=4 andalso
   N.document_frequency ia_indexed_model 2=SOME 4 andalso
   N.document_frequency ia_indexed_model 3=SOME 2 andalso
   N.names ia_baseline=["candidate-b","candidate-a","candidate-pure"])

val ia_empty = N.empty ia_baseline
val _ = ia_resolver_calls := []
val ia_missing = N.attach_count_rows ia_baseline
  {documents=[],observations=[{document="unreached",
    premises=["unreached","u"],effective=[],active=true}],counts=[]}
val ia_missing_calls = rev (!ia_resolver_calls)
val ia_missing_indexed = N.attach_indexed_count_rows ia_baseline
  {documents=[],observations=[{document= ~1,premises=[99,4],
    effective=[],active=true}],counts=[]}
val _ = ia_resolver_calls := []
val ia_pure = N.attach_count_rows ia_baseline
  {documents=[],observations=[{document="unreached",
    premises=["pure"],effective=[],active=true}],counts=[]}
val ia_pure_calls = rev (!ia_resolver_calls)
val ia_pure_indexed = N.attach_indexed_count_rows ia_baseline
  {documents=[],observations=[{document= ~1,premises=[1],
    effective=[],active=true}],counts=[]}
datatype ia_opaque = IAKey of string
val ia_opaque_calls = ref ([] : string list)
fun ia_opaque_compare (IAKey x,IAKey y) = N.text_compare (x,y)
fun ia_opaque_fact (IAKey text) =
  (ia_opaque_calls := text :: !ia_opaque_calls;
   if text="u" then 4 else raise Fail "opaque late fact demanded")
val ia_opaque_missing = N.attach_identity_count_rows ia_baseline
  {compare=ia_opaque_compare,fact=ia_opaque_fact,
   document=fn _ => raise Fail "opaque late document demanded"}
  {documents=[],observations=[{document=IAKey "unreached",
    premises=[IAKey "unreached",IAKey "u"],effective=[],active=true}],
   counts=[]}
val _ = check "indexed attach: complete premises and lazy inert proof fields"
  (ia_missing_calls=["fact:u"] andalso ia_pure_calls=["fact:pure"] andalso
   ia_models (ia_missing,ia_missing_indexed) andalso
   ia_models (ia_pure,ia_pure_indexed) andalso
   ia_models (ia_missing_indexed,ia_empty) andalso
   !ia_opaque_calls=["u"] andalso ia_models (ia_opaque_missing,ia_empty))

val _ = check "indexed attach: exact document consistency and ID guards"
  (same_failure
    (fn () => N.attach_count_rows ia_baseline
      {documents=[{identity="base-a",features=[9]}],
       observations=[],counts=[]})
    (fn () => N.attach_indexed_count_rows ia_baseline
      {documents=[{identity=0,features=[9]}],observations=[],counts=[]})
   andalso not (can (N.attach_indexed_count_rows ia_baseline)
     {documents=[{identity= ~1,features=[]}],observations=[],counts=[]})
   andalso not (can (N.attach_indexed_count_rows ia_baseline)
     {documents=[],observations=[{document=0,premises=[],effective=[],
       active=false}],counts=[(~1,ia_count (0,[]))]}))

val ia_before = map (N.counts ia_empty) ia_pool
val _ = ia_fold_error := SOME (Fail "fold source")
val ia_fail_string = Exn.capture ia_string_attach ()
val ia_fail_indexed = Exn.capture ia_indexed_attach ()
val _ = ia_fold_error := SOME Interrupt
val ia_irq_string = Exn.capture ia_string_attach ()
val ia_irq_indexed = Exn.capture ia_indexed_attach ()
val _ = ia_fold_error := NONE
val _ = check "indexed attach: fold failure Interrupt and baseline retry"
  (restoring_failed "fold source" ia_fail_string andalso
   restoring_failed "fold source" ia_fail_indexed andalso
   restoring_interrupted ia_irq_string andalso
   restoring_interrupted ia_irq_indexed andalso
   ia_before=map (N.counts ia_empty) ia_pool andalso
   ia_models (ia_string_attach (),ia_indexed_attach ()) andalso
   ia_models (ia_string_model,ia_indexed_attach ()))


(* Immutable library metadata keeps actual captured winners distinct from
   caller-requested equal-goal theorem objects, and never equates raw sets
   merely because their feature hashes coincide. *)
val _ = check "indexed metadata: old stale library retains ordinary purity"
  (model_parity (B.attach library learned,R.attach reference learned))
val _ = new_theory "task18_indexed_metadata"
val im_context = D.context {environment=Context.snapshot (),
  compatibility="indexed-metadata",schema="mlFeature.sfea_of_goal/true",
  facts=facts}
val im_separate = REFL zero
val im_features = CapturedSetupFeature.sfea_of_goal true (dest_thm im_separate)
val im_args = {context=im_context,rows=[(a,
    mk_fast_set Int.compare (map hash_string im_features))],
  facts=[(a,im_separate),(p,thp),(alias,tha)],definitions=[]}
val im_library = B.make im_args
val im_reference = R.make im_args
val B.Library {index=im_index,...} = im_library
val im_alias_id = valOf (#fact im_index (alias,tha))
val N.Baseline {identities=im_candidate_ids,...} = B.baseline im_library
val im_alias_slot = valOf (Redblackmap.peek(im_candidate_ids,im_alias_id))
val im_collision_bytes = if hash_modulo=1002487 then [14,129,194]
  else [2,103,239,128,99,20,144]
val im_collision = String.implode (map Char.chr im_collision_bytes)
val im_other_features = case im_features of [] =>
    raise Fail "metadata fixture requires nonempty extracted features"
  | first::rest => mk_fast_set String.compare
      ((im_collision ^ first)::rest)
val im_forces = !D.test_statement_forces
val _ = check "indexed metadata: winners aliases and raw feature identity"
  (not (PolyML.pointerEq(tha,im_separate)) andalso
   Option.isSome (#fact im_index (a,tha)) andalso
   not (Option.isSome (#fact im_index (a,im_separate))) andalso
   im_alias_id<>im_alias_slot andalso
   Option.isSome (#document im_index (a,tha,im_features)) andalso
   not (Option.isSome (#document im_index (alias,tha,im_features))) andalso
   im_other_features<>im_features andalso
   mk_fast_set Int.compare (map hash_string im_other_features)=
     mk_fast_set Int.compare (map hash_string im_features) andalso
   not (Option.isSome (#document im_index (a,tha,im_other_features))) andalso
   !D.test_statement_forces=im_forces andalso
   parity (im_library,im_reference))

val im_snapshot = Context.snapshot ()
val im_thy = Theory.current_theory_in im_snapshot
val im_locals = map (fn ((_,name),_) =>
  (name,valOf (DB.binding_id_in im_snapshot {Thy=im_thy,Name=name})))
  (DB.thy_in im_snapshot im_thy)
val im_namespace = mlThmData.unsafe_namespace_thms ()
val im_extended = D.extend_context im_context [(prefix ^ "extra",TRUTH)]
val im_saved_reservation = !B.reservation
val _ = B.reservation := SOME (im_snapshot,im_locals,im_namespace,
  "indexed-metadata","mlFeature.sfea_of_goal/true",im_extended)
val (im_reused,_) = B.with_reserved im_snapshot im_locals im_namespace
  "indexed-metadata" "mlFeature.sfea_of_goal/true"
  (im_library,fn names => map (fn name => (name,tha)) names)
val _ = B.reservation := im_saved_reservation
val B.Library {index=im_reused_index,...} = im_reused
val im_workspace = valOf (B.attachment_workspace
  {documents=3,observations=5,premises=7})
val im_huge = case Int.maxInt of SOME maximum =>
    B.attachment_workspace
      {documents=maximum,observations=maximum,premises=maximum}
  | NONE => NONE
val _ = check "indexed metadata: shared domains and bounded fees"
  (PolyML.pointerEq(B.context im_reused,im_extended) andalso
   PolyML.pointerEq(B.baseline im_reused,B.baseline im_library) andalso
   #facts (#resolver im_reused_index)= #facts (#resolver im_index) andalso
   #documents (#resolver im_reused_index)= #documents (#resolver im_index)
   andalso #fact im_reused_index (alias,tha)=SOME im_alias_id andalso
   #document im_reused_index (a,tha,im_features)=
     #document im_index (a,tha,im_features) andalso
   im_workspace>0 andalso not (Option.isSome im_huge) andalso
   not (Option.isSome (B.attachment_workspace
     {documents= ~1,observations=0,premises=0})))
val _ = Context.restore original


(* Real private-stage portable decode, with the unchanged codec authority
   fixture. Run the indexed arm before rendering the ordinary oracle. *)
val _ = new_theory "task18_indexed_view"
fun iv_case label collision = let
  val compatibility="indexed-view/" ^ label
  fun context () = D.context {environment=Context.snapshot (),
    compatibility=compatibility,schema="mlFeature.sfea_of_goal/true",
    facts=facts}
  val source=context ()
  val raw=if collision then im_other_features else im_features
  fun observation subject = case D.human source
    {subject=subject,theorem=tha,features=raw,
     dependencies=SOME [a,alias,p],original_count=3,definition=false,
     provenance="indexed-view"} of D.Verified obs => obs
    | D.Unverified _ => raise Fail "indexed view source observation"
  val state= #state (D.add {epoch=0,observation=observation (D.Saved a)}
    (D.empty source))
  val state=if collision then state else #state (D.add
    {epoch=D.epoch state,observation=observation D.Anonymous} state)
  val wire=D.encode_snapshot (SOME (CapturedSetupAuthority.fixture "first")) state
  val target=context ()
  val args={context=target,facts=facts,definitions=[]}
  val (library,rows)=B.make_full args
  val (reference,old_rows)=R.make_full args
  val stored=D.decode_snapshot
    {context=target,authority=SOME (CapturedSetupAuthority.fixture "second")} wire
  val state=D.snapshot_projection stored
  val view=valOf (D.projection_view target state)
  val scratch= !D.test_workspace_read
in {context=target,library=library,reference=reference,state=state,
    view=view,scratch=scratch,rows=rows,old_rows=old_rows} end
val iv_primary=iv_case "primary" false
val iv_checked=D.with_view_workspace (#view iv_primary) 4096 (fn () =>
  List.all (fn {identity,...} =>
    not (Option.isSome (D.identity_literal identity)))
    (D.view_documents (#view iv_primary)))
val iv_render_before= !D.test_checked_renders
val iv_emit_before= !D.test_statement_forces
val iv_model=B.attach (#library iv_primary) (#state iv_primary)
val iv_rank=N.rank iv_model {pool=map #1 facts,goal_features=[(1,1.0)],n=3}
val iv_no_render= !D.test_checked_renders=iv_render_before andalso
  !D.test_statement_forces=iv_emit_before
val iv_reference=R.attach (#reference iv_primary) (#state iv_primary)
val _ = check "indexed view: checked model adds no canonical views after load"
  (iv_checked=SOME true andalso iv_no_render andalso
   #rows iv_primary= #old_rows iv_primary andalso
   model_parity (iv_model,iv_reference) andalso
   iv_rank=N.rank iv_reference
     {pool=map #1 facts,goal_features=[(1,1.0)],n=3})

val iv_collision=iv_case "raw-collision" true
val iv_collision_model=B.attach (#library iv_collision) (#state iv_collision)
val iv_collision_reference=R.attach (#reference iv_collision)
  (#state iv_collision)
val iv_population= #population
  (N.baseline_statistics (B.baseline (#library iv_collision)))
val _ = check "indexed view: equal feature hashes keep distinct raw documents"
  (model_parity (iv_collision_model,iv_collision_reference) andalso
   N.population iv_collision_model=iv_population+1)

fun iv_at label action = action () handle error =>
  (print ("INDEXED FAILURE " ^ label ^ ": " ^
    General.exnMessage error ^ "\n"); raise error)
val iv_subset_args={context= #context iv_primary,
  rows=[(a,mk_fast_set Int.compare (map hash_string im_features))],
  facts=[(a,tha)],definitions=[]}
val iv_subset=iv_at "subset library" (fn()=>B.make iv_subset_args)
val iv_subset_reference=iv_at "subset oracle library"
  (fn()=>R.make iv_subset_args)
val iv_text_observation=iv_at "Text observation" (fn()=>
  case D.human (#context iv_primary)
  {subject=D.Anonymous,theorem=tha,features=im_features,
   dependencies=SOME [alias],original_count=1,definition=false,
   provenance="indexed-text-add"} of D.Verified obs => obs
  | D.Unverified _ => raise Fail "indexed Text update")
val iv_before_update= !D.test_checked_renders
val iv_mixed=iv_at "mixed Text add" (fn()=> #state (D.add
  {epoch=D.epoch (#state iv_primary),observation=iv_text_observation}
  (#state iv_primary)))
val iv_view_calls= !D.test_text_view_calls
val iv_mixed_model=iv_at "mixed indexed attach"
  (fn()=>B.attach iv_subset iv_mixed)
val iv_mixed_no_render= !D.test_checked_renders=iv_before_update andalso
  !D.test_text_view_calls=iv_view_calls
val iv_mixed_reference=iv_at "mixed ordinary oracle"
  (fn()=>R.attach iv_subset_reference iv_mixed)
(* Public projections may render the same immutable checked owner more than
   once. Every attachment must use its current operation budget, never the
   already-completed decoder's work counter. *)
fun iv_repeat_oracle 0 = true
  | iv_repeat_oracle n =
      model_parity (R.attach iv_subset_reference iv_mixed,
        iv_mixed_reference) andalso iv_repeat_oracle (n-1)
val iv_repeated_oracle=iv_repeat_oracle 4
val _ = check "indexed view: Text updates keep old checked keys unforced"
  (Option.isSome (D.projection_view (#context iv_primary) iv_mixed) andalso
   iv_mixed_no_render andalso iv_repeated_oracle andalso
   model_parity (iv_mixed_model,iv_mixed_reference))

val iv_scratch_before= #scratch iv_collision ()
val _ = B.test_attachment_probe := (fn (stage,_) =>
  if stage="fact" then raise Interrupt else ())
val iv_interrupt=Exn.capture
  (fn () => B.attach (#library iv_collision) (#state iv_collision)) ()
val _ = B.test_attachment_probe := (fn _ => ())
val iv_after_interrupt= #scratch iv_collision ()
val iv_retry=B.attach (#library iv_collision) (#state iv_collision)
val iv_entries=ref 0
val _ = B.test_attachment_extra := 33554432
val _ = B.test_attachment_probe := (fn _ => iv_entries := !iv_entries+1)
val iv_denied=B.attach (#library iv_collision) (#state iv_collision)
val _ = B.test_attachment_extra := 0
val _ = B.test_attachment_probe := (fn _ => ())
val iv_after_denied= #scratch iv_collision ()
val iv_namespace= #allVal PolyML.globalNameSpace ()
val (iv_namespace_name,iv_namespace_original)=hd iv_namespace
val iv_namespace_other= #2 (hd (tl iv_namespace))
val iv_scope_snapshot=Context.snapshot ()
val iv_scope_serial=Context.mutation_serial ()
val iv_current_calls=ref 0
val _ = B.test_attachment_probe := (fn (stage,_) =>
  if stage<>"current" then () else
    (iv_current_calls := !iv_current_calls+1;
     if !iv_current_calls<>2 then () else
       (CapturedSetupAuthority.fixture_enter (iv_namespace_name,iv_namespace_other);
        CapturedSetupAuthority.fixture_enter
          (iv_namespace_name,iv_namespace_original))))
val iv_stale=Exn.capture
  (fn () => B.attach (#library iv_collision) (#state iv_collision)) ()
val _ = B.test_attachment_probe := (fn _ => ())
val iv_after_stale= #scratch iv_collision ()
val iv_stale_rejected=case iv_stale of
    Exn.Exn (D.CodecFailure (D.Unauthorized _)) => true | _ => false
val iv_old_pure=B.attach (#library iv_collision) (#state iv_collision)
val _ = check "indexed view: denial IRQ cleanup and namespace fence"
  (restoring_interrupted iv_interrupt andalso
   iv_scratch_before=iv_after_interrupt andalso
   iv_after_denied=iv_scratch_before andalso !iv_entries=0 andalso
   model_parity (iv_retry,iv_collision_reference) andalso
   model_parity (iv_denied,iv_collision_reference) andalso
   iv_stale_rejected andalso !iv_current_calls=2 andalso
   PolyML.pointerEq(iv_scope_snapshot,Context.snapshot ()) andalso
   iv_scope_serial=Context.mutation_serial () andalso
   iv_after_stale=iv_scratch_before andalso
   not (Option.isSome (D.projection_view (#context iv_collision)
     (#state iv_collision))) andalso
   model_parity (iv_old_pure,iv_collision_reference))
(* Exercise ordinary DB dependency resolution, not namespace shortcuts. *)
val dep_thy = current_theory ()
val dep_a = save_thm ("single_fetch_premise",REFL zero)
val dep_b = save_thm ("single_fetch_source",CONJ dep_a dep_a)
val dep_name = dep_thy ^ "Theory.single_fetch_premise"
val dep_source = dep_thy ^ "Theory.single_fetch_source"
val dep_facts = [(dep_name,dep_a),(dep_source,dep_b)]
fun dep_libraries () = let
  val context = D.context {environment=Context.snapshot (),
    compatibility="single-fetch",schema="mlFeature.sfea_of_goal/true",
    facts=dep_facts}
  val args = {context=context,facts=dep_facts,definitions=[]}
in (#1 (B.make_full args),#1 (R.make_full args)) end
val (dep_new,dep_old) = dep_libraries ()
val dep_raw = Dep.depidl_of (Tag.dep_of (tag dep_b))
val _ = check "dependency fetch: real saved dependencies retain old result"
  (not (null dep_raw) andalso
   B.dependencies dep_new dep_source=SOME [dep_name] andalso
   B.dependencies dep_new dep_source=R.dependencies dep_old dep_source)
val _ = Theory.delete_binding "single_fetch_premise"
val (dep_missing,dep_missing_old) = dep_libraries ()
val _ = check "dependency fetch: removed live binding retains old fallback"
  (B.dependencies dep_missing dep_source=SOME [] andalso
   B.dependencies dep_missing dep_source=
     R.dependencies dep_missing_old dep_source)

(* Exercise the memo's real DB reads and its exact call-local lifetime. *)
val memo_thy = current_theory ()
val memo_a = save_thm ("memo_cell",REFL zero)
val memo_b = save_thm ("memo_other",TRUTH)
val memo_source = save_thm ("memo_source",CONJ memo_a memo_a)
val memo_calls = ref 0
fun memo_count _ = memo_calls:= !memo_calls+1
val _ = B.test_metadata_fetch_probe := memo_count
fun memo_same (SOME x,y) = PolyML.pointerEq(x,y)
  | memo_same _ = false
val memo_repeat = B.with_metadata_thms 1 (fn fetch =>
  memo_same(fetch memo_thy "memo_cell",memo_a) andalso
  memo_same(fetch memo_thy "memo_cell",memo_a) andalso
  not (Option.isSome(fetch memo_thy "memo_absent")) andalso
  not (Option.isSome(fetch memo_thy "memo_absent")) andalso
  memo_same(fetch memo_thy "memo_other",memo_b) andalso
  memo_same(fetch memo_thy "memo_other",memo_b) andalso
  memo_same(fetch memo_thy "memo_cell",memo_a))
val _ = check "metadata memo: repeated real fetch missing and bounded miss"
  (memo_repeat andalso !memo_calls=5)
val memo_snapshot = Context.snapshot ()
val memo_serial = Context.mutation_serial ()
val _ = memo_calls:=0
val memo_aba = B.with_metadata_thms 2 (fn fetch => let
  val first = fetch memo_thy "memo_cell"
  val _ = Theory.delete_binding "memo_cell"
  val replacement = save_thm ("memo_cell",TRUTH)
  val second = fetch memo_thy "memo_cell"
  val _ = Context.restore memo_snapshot
  val third = fetch memo_thy "memo_cell"
  val fourth = fetch memo_thy "memo_cell"
in memo_same(first,memo_a) andalso memo_same(second,replacement) andalso
   memo_same(third,memo_a) andalso memo_same(fourth,memo_a) end)
val _ = check "metadata memo: replacement and exact restore ABA refetch"
  (memo_aba andalso !memo_calls=3 andalso
   Context.snapshot_key memo_snapshot=
     Context.snapshot_key(Context.snapshot ()) andalso
   Context.mutation_serial()>memo_serial)
val memo_name = memo_thy ^ "Theory.memo_source"
val memo_premise = memo_thy ^ "Theory.memo_cell"
val memo_ctx = D.context {environment=Context.snapshot (),
  compatibility="metadata-memo",schema="mlFeature.sfea_of_goal/true",
  facts=[(memo_name,memo_source),(memo_premise,memo_a)]}
val memo_plan = B.preparation {context=memo_ctx,inputs=B.Captured,
  facts=[(memo_name,memo_source),(memo_premise,memo_a)],definitions=[]}
val memo_initial_sources = #frozen_sources memo_plan ()
val (_,_,memo_source_id,_) = valOf (List.find
  (fn (name,_,_,_) => name=memo_name) memo_initial_sources)
val memo_sources = memo_initial_sources @
  [(memo_name,memo_source,memo_source_id,length memo_initial_sources)]
val memo_candidates = #candidates memo_plan memo_sources
val memo_fresh = ref 0
val _ = memo_calls:=0
val _ = B.test_metadata_fresh_probe := (fn _ =>
  (memo_fresh:= !memo_fresh+1;
   if !memo_fresh=2 then raise Fail "memo freshness" else ()))
val memo_fresh_error = Exn.capture
  (fn () => #metadata memo_plan memo_sources memo_candidates) ()
val _ = B.test_metadata_fresh_probe := (fn _ => ())
val memo_fresh_calls = !memo_calls
val memo_stale_snapshot = Context.snapshot ()
val _ = new_constant ("memo_stale",bool)
val memo_stale = save_thm ("memo_stale_fact",
  REFL (mk_thy_const {Thy=memo_thy,Name="memo_stale",Ty=bool}))
val memo_stale_ok = B.with_metadata_thms 1 (fn fetch => let
  val first = valOf(fetch memo_thy "memo_stale_fact")
  val good = uptodate_thm first
  val _ = Theory.delete_const "memo_stale"
  val second = valOf(fetch memo_thy "memo_stale_fact")
in good andalso not (uptodate_thm second) andalso
   PolyML.pointerEq(second,memo_stale) end)
val _ = Context.restore memo_stale_snapshot
val _ = check "metadata memo: freshness repeats outside catcher and stale DB"
  (memo_stale_ok andalso !memo_fresh=2 andalso memo_fresh_calls=1 andalso
   (case memo_fresh_error of Exn.Exn (Fail "memo freshness")=>true
     | _=>false))
fun memo_cleanup interrupt = let
  val escaped = ref (NONE : (string -> string -> thm option) option)
  val result = Exn.capture (fn () => B.with_metadata_thms 1 (fn fetch =>
    (escaped:=SOME fetch;
     ignore(fetch memo_thy "memo_cell");
     if interrupt then raise Interrupt else raise Fail "memo action"))) ()
  val prior_calls = !memo_calls
  val fetch = valOf (!escaped)
  val first = fetch memo_thy "memo_cell"
  val second = fetch memo_thy "memo_cell"
in memo_same(first,memo_a) andalso memo_same(second,memo_a) andalso
   !memo_calls=prior_calls+2 andalso
   (case result of Exn.Exn Interrupt=>interrupt
      | Exn.Exn (Fail "memo action")=>not interrupt | _=>false) end
val memo_durable_ctx = D.context {environment=Context.snapshot (),
  compatibility="memo-durable",schema="mlFeature.sfea_of_goal/true",
  facts=[(memo_name,memo_source)]}
val (memo_library,_) = B.make_full {context=memo_durable_ctx,
  facts=[(memo_name,memo_source)],definitions=[]}
val memo_closed_calls = !memo_calls
val memo_deps1 = B.dependencies memo_library memo_name
val memo_deps2 = B.dependencies memo_library memo_name
val memo_closed_ok = !memo_calls=memo_closed_calls+2 andalso
  memo_deps1=SOME [memo_premise] andalso memo_deps2=memo_deps1
val _ = check "metadata memo: failure IRQ and durable closure drop cached THM"
  (memo_closed_ok andalso memo_cleanup false andalso memo_cleanup true)
val _ = B.test_metadata_fetch_probe := (fn _ => ())
val _ = Context.restore original

val _ = print ("CAPTURED_SETUP_CHECKS " ^ Int.toString (!checks) ^ "\n")
end
