val task18_mepo_seed_first = boolTheory.TRUTH
val task18_mepo_seed_other = Thm.REFL boolSyntax.T
structure selftest = struct
open HolKernel boolLib aiLib testutils
structure H = holyHammer
structure M = hhMePo
val checks = ref 0
fun check label value = (checks := !checks+1; tprint label;
  if value then OK () else die label)
val original = Context.snapshot ()
val _ = new_theory "task18_mepo_seed"
val alias_a = save_thm ("seed_alias_a",TRUTH)
val alias_b = save_thm ("seed_alias_b",TRUTH)
val definition = new_definition ("seed_definition",
  mk_eq(mk_var("seed_flag",bool),T))
val induction = save_thm ("seed_induct",numTheory.INDUCTION)
val prefix = "task18_mepo_seedTheory."
val goal = ([],T)
val goals = [goal,([T],T),([],concl definition),([],concl induction)]
fun reset () = (H.previous_mepo := NONE; H.test_reset_seed_counts ())
fun independent () = let val (value,_,_)=H.mepo_view () in value end
fun seeded seed = let val (value,_,_)=H.mepo_view_with (SOME seed)
  in value end
fun same_resolved (xs,ys) = ListPair.allEq
  (fn ((a,x),(b,y)) => a=b andalso PolyML.pointerEq (x,y)) (xs,ys)
fun parity (left:H.mepo_view,right:H.mepo_view) =
  #pool left= #pool right andalso
  M.context_thmids (#context left)=M.context_thmids (#context right) andalso
  List.all (fn name => hhStature.stature_of (#statures left) name=
    hhStature.stature_of (#statures right) name) (#pool left) andalso
  List.all (fn query => List.all (fn n =>
    M.mepo_rank (#context left) query n=
    M.mepo_rank (#context right) query n) [0,1,8,32]) goals andalso
  same_resolved (#resolve left [prefix ^ "seed_alias_a"],
    #resolve right [prefix ^ "seed_alias_a"])
val _ = reset ()
val plain = independent ()
val _ = check "standalone MePo builds only its own original capture"
  (!H.test_inventories=1 andalso !H.test_statures=1 andalso
   !H.test_typed_builds=1 andalso !H.test_seed_reuses=0 andalso
   not (Option.isSome (!H.previous_mash)) andalso
   not (Option.isSome (!H.published_delta)))
val plain_selection = H.select_current goal [("mepo",8)]
val _ = H.selection_rankings plain_selection
val _ = check "plain MePo requests never initialize learning or direct kNN"
  (not (Option.isSome (!H.previous_mash)) andalso
   !H.test_direct_captures=0 andalso hhNBData.capture_count ()=0)
val _ = H.mash_initialize (fn context => hhLearnDelta.empty context)
val owner = H.mash_view ()
val seed = #inventory owner
val _ = check "seed belongs to the existing exact captured MaSh owner"
  (PolyML.pointerEq (#snapshot seed,#snapshot owner) andalso
   #generation seed=Context.mutation_serial () andalso
   #current seed=Theory.current_theory ())
val _ = reset ()
val (fast,fast_fresh,_) = H.mepo_view_with (SOME seed)
val _ = check "seed reuses inventory and statures but builds typed MePo"
  (!H.test_inventories=0 andalso !H.test_statures=0 andalso
   !H.test_typed_builds=1 andalso !H.test_seed_reuses=1)
val _ = H.test_reset_seed_counts ()
val cached = seeded seed
val _ = check "existing MePo cache avoids all repeated setup"
  (!H.test_inventories=0 andalso !H.test_statures=0 andalso
   !H.test_typed_builds=0 andalso !H.test_seed_reuses=0 andalso
   PolyML.pointerEq (fast,cached))
val _ = reset ()
val slow = independent ()
val _ = check "unseeded oracle retains complete original construction"
  (!H.test_inventories=1 andalso !H.test_statures=1 andalso
   !H.test_typed_builds=1 andalso !H.test_seed_reuses=0)
val _ = check "seeded pool, statures, ranks and resolution exactly match"
  (parity (fast,slow))
val _ = check "captured aliases remain separate ordered pool entries"
  (List.exists (equal (prefix ^ "seed_alias_a")) (#pool fast) andalso
   List.exists (equal (prefix ^ "seed_alias_b")) (#pool fast) andalso
   #pool fast= #pool slow)
val _ = check "definition and induction classifications are retained"
  (#def (hhStature.stature_of (#statures fast)
     (prefix ^ "seed_definition")) andalso
   #induction (hhStature.stature_of (#statures fast)
     (prefix ^ "seed_induct")))
fun selection use_seed counts = let
  val _ = reset ()
  val _ = H.test_use_seed := use_seed
  val selected = H.select_current goal counts
  val rankings = H.selection_rankings selected
  val names = List.concat (map #3 rankings)
  val _ = H.selection_check selected
  val resolved = H.selection_resolve selected names
in (rankings,resolved) end
val _ = reset ()
val mash_only = H.select_current goal [("mash",8)]
val _ = H.selection_rankings mash_only
val _ = check "MaSh alone never demands the optional MePo setup"
  (!H.test_typed_builds=0 andalso !H.test_seed_reuses=0 andalso
   !H.test_inventories=0 andalso !H.test_direct_captures=0)
val (mesh_fast,mesh_fast_resolved) = selection true [("mesh",16)]
val _ = check "public mesh actually uses seed without direct kNN capture"
  (!H.test_seed_reuses=1 andalso !H.test_inventories=0 andalso
   !H.test_direct_captures=0)
val (mesh_slow,mesh_slow_resolved) = selection false [("mesh",16)]
val _ = check "public mesh preserves exact unseeded ranks and bindings"
  (mesh_fast=mesh_slow andalso
   same_resolved (mesh_fast_resolved,mesh_slow_resolved))
val mixed = [("mepo",8),("mash",8),("mesh",8)]
val (mixed_fast,mixed_fast_resolved) = selection true mixed
val (mixed_slow,mixed_slow_resolved) = selection false mixed
val _ = H.test_use_seed := true
val _ = check "mixed methods preserve exact request order and bindings"
  (mixed_fast=mixed_slow andalso
   same_resolved (mixed_fast_resolved,mixed_slow_resolved))
val global = PolyML.globalNameSpace
val first_value = valOf (#lookupVal global "task18_mepo_seed_first")
val other_value = valOf (#lookupVal global "task18_mepo_seed_other")
val _ = #enterVal global ("task18_mepo_seed_first",other_value)
val _ = check "captured MePo freshness rejects a raw namespace rebind"
  (not (can fast_fresh ()))
val _ = reset ()
val rebound = seeded seed
val _ = check "changed namespace uses the complete original fallback"
  (!H.test_seed_reuses=0 andalso !H.test_inventories=1 andalso
   !H.test_statures=1 andalso !H.test_typed_builds=1)
val _ = reset ()
val rebound_original = independent ()
val _ = check "namespace fallback preserves original ranks and resolution"
  (parity (rebound,rebound_original))
val _ = #enterVal global ("task18_mepo_seed_first",first_value)
val _ = reset ()
val restored_namespace = seeded seed
val _ = check "exact restored namespace qualifies the same seed again"
  (!H.test_seed_reuses=1 andalso !H.test_inventories=0 andalso
   parity (restored_namespace,slow))
fun changed_seed namespace current : H.inventory_seed =
  {snapshot= #snapshot seed,generation= #generation seed,current=current,
   namespace=namespace,theories= #theories seed,database= #database seed,
   statures= #statures seed,pending_mepo=ref NONE}
val _ = reset ()
val reordered = seeded (changed_seed (rev (#namespace seed)) (#current seed))
val _ = check "namespace theorem order is required for seed qualification"
  (!H.test_seed_reuses=0 andalso !H.test_inventories=1 andalso
   parity (reordered,slow))
val _ = reset ()
val wrong_theory = seeded
  (changed_seed (#namespace seed) "different_current_theory")
val _ = check "different current theory selects original capture fallback"
  (!H.test_seed_reuses=0 andalso !H.test_inventories=1 andalso
   parity (wrong_theory,slow))
val _ = H.test_typed_probe := (fn () => raise Interrupt)
val _ = reset ()
val seeded_interrupt = ((seeded seed; false) handle Interrupt => true)
val seeded_unpublished = not (Option.isSome (!H.previous_mepo))
val _ = reset ()
val plain_interrupt = ((independent (); false) handle Interrupt => true)
val _ = H.test_typed_probe := (fn () => ())
val _ = check "typed construction Interrupt propagates without publication"
  (seeded_interrupt andalso plain_interrupt andalso seeded_unpublished andalso
   not (Option.isSome (!H.previous_mepo)))
val captured = Context.snapshot ()
val serial = Context.mutation_serial ()
val _ = Theory.new_constant ("seed_generation_change",bool)
val _ = Context.restore captured
val _ = reset ()
val generation_fallback = seeded seed
val _ = check "restored snapshot with a new serial cannot reuse the seed"
  (PolyML.pointerEq (captured,Context.snapshot ()) andalso
   serial<>Context.mutation_serial () andalso !H.test_seed_reuses=0 andalso
   !H.test_inventories=1 andalso !H.test_statures=1)
val _ = reset ()
val generation_original = independent ()
val _ = check "generation fallback preserves exact original results"
  (parity (generation_fallback,generation_original))
val _ = new_theory "task18_mepo_seed_changed"
val added = save_thm ("new_context_alias",TRUTH)
val _ = check "old captured freshness rejects a different context"
  (not (can fast_fresh ()))
val _ = reset ()
val other_context = seeded seed
val _ = check "different context captures its current ordered binding pool"
  (!H.test_seed_reuses=0 andalso !H.test_inventories=1 andalso
   List.exists (equal
     "task18_mepo_seed_changedTheory.new_context_alias") (#pool other_context))
val _ = reset ()
val other_original = independent ()
val _ = check "different-context fallback preserves original MePo results"
  (parity (other_context,other_original))
(* The speculative value is private until the original first build point. *)
val owner2 = H.mash_view ()
val seed2 = #inventory owner2
fun seed_with candidate : H.inventory_seed =
  {snapshot= #snapshot seed2,generation= #generation seed2,
   current= #current seed2,namespace= #namespace seed2,
   theories= #theories seed2,database= #database seed2,
   statures= #statures seed2,pending_mepo=ref candidate}
val candidate = valOf (H.prepare_mepo (#snapshot seed2) (#generation seed2)
  (#current seed2) (#namespace seed2) (#database seed2) (#statures seed2))
val _ = reset ()
val ready_seed = seed_with (SOME candidate)
val ready = seeded ready_seed
val _ = check "prepared context adopts once at the original build point"
  (!H.test_typed_builds=0 andalso !H.test_seed_reuses=1 andalso
   not (Option.isSome (!(#pending_mepo ready_seed))) andalso
   PolyML.pointerEq (#context ready,#context candidate))
val _ = reset ()
val ready_original = independent ()
val _ = check "prepared real MePo ranks and resolver match original"
  (parity (ready,ready_original))
val _ = check "usable MePo and non-MeSh requests suppress speculation"
  (not (H.need_prepared_mepo true (#snapshot seed2) (#namespace seed2))
   andalso not (H.need_prepared_mepo false (#snapshot seed2)
     (#namespace seed2)))
val _ = reset ()
val (scope_result,_) = hhReadinessMetrics.capture
  {clock=Time.now,cancelled=fn () => false} (fn () =>
    (hhReadinessMetrics.has_scope (),H.need_prepared_mepo true
      (#snapshot seed2) (#namespace seed2)))
val _ = check "optional caller metrics scope disables launch without replay"
  (Exn.release scope_result=(true,false) andalso
   not (hhReadinessMetrics.has_scope ()))
val _ = reset ()
val scope_seed = seed_with (SOME candidate)
val (scope_adoption,_) = hhReadinessMetrics.capture
  {clock=Time.now,cancelled=fn () => false} (fn () => seeded scope_seed)
val _ = check "active adoption scope runs the original typed constructor"
  (!H.test_typed_builds=1 andalso
   not (Option.isSome (!(#pending_mepo scope_seed))) andalso
   parity (Exn.release scope_adoption,ready_original))
fun with_mode mode action = let
  val old=IEEEReal.getRoundingMode ()
  val _=IEEEReal.setRoundingMode mode
  val result=Exn.capture action ()
  val _=IEEEReal.setRoundingMode old
in Exn.release result end
val modes = [IEEEReal.TO_NEAREST,IEEEReal.TO_NEGINF,
  IEEEReal.TO_POSINF,IEEEReal.TO_ZERO]
val _ = List.app (fn mode => with_mode mode (fn () => let
  val _=reset ()
  val chosen=seeded (seed_with (SOME candidate))
  val reused= !H.test_typed_builds=0
  val _=reset ()
  val original=independent ()
in check "prepared mode matches caller or preserves original fallback"
  (reused=(mode= #mode candidate) andalso parity (chosen,original)) end)) modes
val lock=Thread.Mutex.mutex ()
val ready_signal=Thread.ConditionVar.conditionVar ()
val caller_seen=ref false
val worker_done=ref false
fun wait_caller () =
  if !caller_seen then ()
  else (Thread.ConditionVar.wait (ready_signal,lock);wait_caller ())
val (joined_value,joined_candidate)=H.restore_with_mepo true
  (fn () => (Thread.Mutex.lock lock;wait_caller ();
    worker_done:=true;Thread.Mutex.unlock lock;SOME candidate))
  (fn () => (Thread.Mutex.lock lock;caller_seen:=true;
    Thread.ConditionVar.signal ready_signal;Thread.Mutex.unlock lock;17))
val _ = check "one worker overlaps caller and is joined before returning"
  (joined_value=17 andalso !worker_done andalso
   Option.isSome joined_candidate)
exception SpeculativeFailure
exception RestoreFailure
val failure_worker_done=ref false
val failed=Exn.capture (fn () => H.restore_with_mepo true
  (fn () => (failure_worker_done:=true;raise SpeculativeFailure))
  (fn () => raise RestoreFailure)) ()
val _ = check "joined restore failure precedes speculative worker failure"
  (!failure_worker_done andalso
   (case failed of Exn.Exn RestoreFailure => true | _ => false))
val (survived,failed_candidate)=H.restore_with_mepo true
  (fn () => raise SpeculativeFailure) (fn () => 23)
val _ = check "worker failure leaves restore success and demand fallback"
  (survived=23 andalso not (Option.isSome failed_candidate))
val disabled_called=ref false
val _=H.restore_with_mepo false
  (fn () => (disabled_called:=true;SOME candidate)) (fn () => ())
val _=check "disabled overlap never invokes the speculative constructor"
  (not (!disabled_called))
val _=H.test_deny_fork:=true
val denied_called=ref false
val denied_restores=ref 0
val (denied_value,denied_candidate)=H.restore_with_mepo true
  (fn () => (denied_called:=true;SOME candidate))
  (fn () => (denied_restores:= !denied_restores+1;29))
val _=H.test_deny_fork:=false
val _=check "fork denial invokes the original restore exactly once"
  (denied_value=29 andalso !denied_restores=1 andalso
   not (!denied_called) andalso not (Option.isSome denied_candidate))
val path=OS.FileSys.tmpName ()
val _=if OS.FileSys.access (path,[]) then OS.FileSys.remove path else ()
val saved=H.hh_learning_save {path=path,recorder=NONE}
val _=check "explicit public snapshot is saved for load integration"
  (case saved of hhDeltaIO.Saved _ => true | _ => false)
fun loaded methods=case H.hh_learning_load
    {path=path,recorder=NONE,methods=methods} of
  H.LearningLoaded _ => true | _ => false
val _=reset ()
val _= #pending_mepo seed2 := NONE
val mesh_loaded=loaded ["mesh"]
val load_owner=H.mash_view ()
val _=check "mesh load joins private construction without early publication"
  (mesh_loaded andalso !H.test_typed_builds=1 andalso
   not (Option.isSome (!H.previous_mepo)) andalso
   Option.isSome (!(#pending_mepo (#inventory load_owner))))
val (public_fast,public_fast_resolved)=selection true [("mesh",16)]
val _=check "public first MeSh selection adopts the load-owned context"
  (!H.test_typed_builds=0 andalso !H.test_seed_reuses=1)
val (public_slow,public_slow_resolved)=selection false [("mesh",16)]
val _=check "public loaded MeSh ranks and resolutions equal original setup"
  (public_fast=public_slow andalso
   same_resolved (public_fast_resolved,public_slow_resolved))
val _=H.test_use_seed:=true
val _=reset ()
val other_loaded=List.all loaded [["mash"],["nb"]]
val other_skipped=List.all (fn methods => case H.hh_learning_load
    {path=path,recorder=NONE,methods=methods} of
    H.LearningSkipped => true | _ => false) [["knn"],["mepo"]]
val _=check "other explicit methods do not create speculative MePo contexts"
  (other_loaded andalso other_skipped andalso !H.test_typed_builds=0)
val _=reset ()
val (scoped_load,_)=hhReadinessMetrics.capture
  {clock=Time.now,cancelled=fn () => false} (fn () => loaded ["mesh"])
val _=check "public load under caller metrics retains sequential MePo demand"
  (Exn.release scoped_load andalso !H.test_typed_builds=0 andalso
   not (Option.isSome (!H.previous_mepo)))
val _=reset ()
val _=H.test_typed_probe:=(fn () => raise SpeculativeFailure)
val worker_failed_load=loaded ["mesh"]
val _=H.test_typed_probe:=(fn () => ())
val _=check "public successful restore discards a failed speculative build"
  (worker_failed_load andalso !H.test_typed_builds=1 andalso
   not (Option.isSome (!(#pending_mepo (#inventory (H.mash_view ()))))))
val (failed_fast,failed_resolved)=selection true [("mesh",16)]
val _=check "failed speculative work is rebuilt only at public demand"
  (!H.test_typed_builds=1 andalso failed_fast=public_slow andalso
   same_resolved (failed_resolved,public_slow_resolved))
val badpath=OS.FileSys.tmpName ()
val badout=TextIO.openOut badpath
val _=TextIO.output (badout,"not a snapshot")
val _=TextIO.closeOut badout
val old_publication= !H.nb_publication
val old_mash= !H.previous_mash
val _=H.test_typed_probe:=(fn () => raise SpeculativeFailure)
val broken=H.hh_learning_load {path=badpath,recorder=NONE,methods=["mesh"]}
val _=H.test_typed_probe:=(fn () => ())
val _=check "public decoder failure keeps old model and no speculative error"
  ((case broken of H.LearningLoadError message =>
      not (String.isSubstring "SpeculativeFailure" message) | _ => false)
   andalso PolyML.pointerEq (old_publication,!H.nb_publication)
   andalso PolyML.pointerEq (old_mash,!H.previous_mash))
val _=OS.FileSys.remove path
val _=OS.FileSys.remove badpath
val _=reset ()
val stale_namespace=seed_with (SOME candidate)
val _= #enterVal global ("task18_mepo_seed_first",other_value)
val stale=seeded stale_namespace
val _=check "prepared contexts never bypass a changed namespace inventory"
  (!H.test_typed_builds=1 andalso !H.test_seed_reuses=0 andalso
   not (Option.isSome (!(#pending_mepo stale_namespace))))
val _= #enterVal global ("task18_mepo_seed_first",first_value)
val snapshot2=Context.snapshot ()
val generation2=Context.mutation_serial ()
val _=H.test_typed_probe:=(fn () => Context.restore snapshot2)
val invalidated=H.prepare_mepo snapshot2 generation2 (#current seed2)
  (#namespace seed2) (#database seed2) (#statures seed2)
val _=H.test_typed_probe:=(fn () => ())
val _=check "worker snapshot restore invalidates speculation by serial"
  (not (Option.isSome invalidated) andalso
   Context.snapshot_key snapshot2=Context.snapshot_key (Context.snapshot ())
   andalso generation2<>Context.mutation_serial ())
fun cancelled_build use_seed = let
  val _=reset ()
  val calls=ref 0
  val saved=Context.snapshot ()
  fun cancel ()=(calls:= !calls+1;
    if !calls=2 then Context.restore saved else ();!calls=3)
  val (result,_)=hhReadinessMetrics.capture
    {clock=Time.now,cancelled=cancel} (fn () =>
      if use_seed then seeded (seed_with (SOME candidate)) else independent ())
in (!calls,case result of Exn.Exn error =>
  hhReadinessMetrics.is_cancelled error | _ => false) end
val cancelled_fast=cancelled_build true
val cancelled_old=cancelled_build false
val _=check "mutating cancellation callbacks keep original order and failure"
  (cancelled_fast=(3,true) andalso cancelled_old=cancelled_fast)
val _ = Context.restore original
val _ = print ("MEPO_SEED_CHECKS " ^ Int.toString (!checks) ^ "\n")
end
