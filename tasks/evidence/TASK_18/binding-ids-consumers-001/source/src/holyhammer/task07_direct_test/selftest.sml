open HolKernel boolLib testutils;
fun check name truth = (tprint name; if truth then OK () else die name);
val _ = new_theory "task07_dep_consumer";
val original = Context.snapshot ();
val _ = new_theory "task07_dep_foreign";
val foreign = save_thm ("dep", Thm.REFL (mk_var ("task07_dep_x", Type.bool)));
val _ = Context.restore original;
val info = {private = false, loc = DB.Unknown, class = DB.Thm};
val _ = DB.bindl "task07_dep_foreign" [("dep", foreign, info)];
val _ = save_thm ("task07_uses_foreign", CONJ foreign boolTheory.TRUTH);
val main = "task07_dep_consumerTheory.task07_uses_foreign";
val dep = "task07_dep_foreignTheory.dep";
val _ = if List.exists (fn x => x = "task07_dep_foreign")
    (Theory.ancestry (Theory.current_theory ()))
  then raise Fail "foreign became ancestor" else ();
val ds = mlThmData.validdep_of_thmid main;
val _ = if List.exists (fn x => x = dep) ds then ()
  else raise Fail "missing genuine foreign dependency";
val (data, resolve, fresh) = hhDirectKnn.capture ();
val name = List.find (fn (x, _) => x = main) (#2 data);
val _ = if Option.isSome name then () else raise Fail "main not admitted";
val _ = if map #1 (resolve [main,dep]) = [main,dep]
  then print "nonancestor dependency captured OK\n"
  else raise Fail "cannot resolve foreign dependency";
val goal = dest_thm (DB.fetch "task07_dep_consumer" "task07_uses_foreign");
val count = length (#2 data);
val actual = hhDirectKnn.rank data goal count;
val expected = mlNearestNeighbor.thmknn_wdep data count
  (mlFeature.fea_of_goal true goal);
val _ = if actual = expected andalso List.exists (fn x => x = dep) actual
  then print "expanded nonancestor ranking parity OK\n"
  else raise Fail "foreign ranking parity";

val _ = DB.bindl "task07_dep_foreign" [("alias", foreign, info)];
val stale = Exn.capture fresh ();
val _ = case stale of
    Exn.Exn _ => print "nonancestor inventory mutation rejected OK\n"
  | _ => raise Fail "accepted changed nonancestor inventory";
val _ = let
  fun failed f = case Exn.capture f () of
      Exn.Exn Interrupt => raise Interrupt
    | Exn.Exn _ => true | _ => false
  fun id context thy name = valOf
    (DB.binding_id_in context {Thy=thy,Name=name})
  val thy="task07_dep_consumer"
  val short="task07_uses_foreign"
  val theorem=DB.fetch thy short
  val captured_context=Context.snapshot()
  val old_id=id captured_context thy short
  val (data,resolve,fresh)=hhDirectKnn.capture()
  val (_,checked,names_fresh)=hhDirectKnn.capture_names_checked()
  val _=DB.bindl thy [(short,theorem,info)]
  val changed_id=id (Context.snapshot()) thy short
  val (changed,_,_)=hhDirectKnn.capture()
  val _=check "binding IDs: same-value local put invalidates both captures"
    (not(DB.same_binding_id(old_id,changed_id)) andalso failed fresh andalso
     failed names_fresh andalso failed(fn()=>ignore(resolve [main])) andalso
     failed(fn()=>ignore(hhDirectKnn.checked_resolve checked [main])))
  val _=check "binding IDs: same-value recapture preserves rows and scores"
    (#2 data= #2 changed andalso ListPair.allEq
      (fn ((f,w),(g,v))=>f=g andalso Real.==(w,v))
      (Redblackmap.listItems(#1 data),Redblackmap.listItems(#1 changed)))
  val _=Context.restore captured_context
  val _=fresh()
  val _=names_fresh()
  val _=check "binding IDs: exact restore revives original selected aliases"
    (DB.same_binding_id(old_id,id (Context.snapshot()) thy short) andalso
     map #1(resolve [main,dep,dep])=[main,dep,dep])
  val dependency_id=id captured_context "task07_dep_foreign" "dep"
  val _=DB.bindl "task07_dep_foreign" [("dep",foreign,info)]
  val _=check "binding IDs: same-value nonancestor put revokes resolution"
    (not(DB.same_binding_id(dependency_id,
       id (Context.snapshot()) "task07_dep_foreign" "dep")) andalso
     failed fresh andalso failed(fn()=>ignore(resolve [dep])))
  val _=Context.restore captured_context
  fun reserve ()=hhNBData.reserve_context
    {compatibility="binding-ids/reservation",schema="fixture",
     facts=[(main,theorem)]}
  val (reserved,commit)=reserve()
  val _=commit()
  val (_,stale_commit)=reserve()
  val _=DB.bindl thy [(short,theorem,info)]
  val _=check "binding IDs: same-value put rejects pending NB reservation"
    (failed stale_commit)
  val (replacement,commit_replacement)=reserve()
  val _=commit_replacement()
  val _=Context.restore captured_context
  val (restored,commit_restored)=reserve()
  val _=commit_restored()
  val original_identity=hhLearnDelta.fact_identity reserved main
  val _=check "binding IDs: NB session changes on put and restores exactly"
    (Option.isSome original_identity andalso
     hhLearnDelta.fact_identity replacement main<>original_identity andalso
     hhLearnDelta.fact_identity restored main=original_identity)
in () end;
val _ = Context.restore original;
