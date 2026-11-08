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
   statures= #statures seed}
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
val _ = Context.restore original
val _ = print ("MEPO_SEED_CHECKS " ^ Int.toString (!checks) ^ "\n")
end
