(* ===================================================================== *)
(* FILE          : hhReconstruct.sml                                     *)
(* DESCRIPTION   : Reconstruct a proof from the lemmas given by an ATP   *)
(*                 and optionally minimize them.                         *)
(* AUTHOR        : (c) Thibault Gauthier, University of Innsbruck        *)
(* DATE          : 2015                                                  *)
(* ===================================================================== *)

structure hhReconstruct :> hhReconstruct =
struct

open HolKernel Dep Tag boolLib aiLib smlExecute smlTimeout smlRedirect
  mlThmData psMinimize

val ERR = mk_HOL_ERR "hhReconstruct"

(* --------------------------------------------------------------------------
   Settings
   -------------------------------------------------------------------------- *)

val reconstruct_flag = ref true
val minimization_timeout = ref 1.0
val reconstruction_timeout = ref 1.0

val _ = hhConfig.register_reconstruction_timeouts
  (fn (preplay, minimize) =>
    (reconstruction_timeout := preplay;
     minimization_timeout := minimize))

(*----------------------------------------------------------------------------
   Minimization and pretty-printing
 -----------------------------------------------------------------------------*)

val (TC_OFF : tactic -> tactic) = trace ("show_typecheck_errors", 0)
fun timeout_tactic t tac g =
  (hhReplayTrace.record ("timeout", t);
   SOME (fst (timeout t (TC_OFF tac) g)))
  handle Interrupt => raise Interrupt | _ => NONE

type limits = {preplay : real, minimize : real}
fun default_limits () : limits =
  {preplay = !reconstruction_timeout, minimize = !minimization_timeout}

fun hh_reconstruct_with_limits (limits : limits) minimize lemmas g =
  if not (!reconstruct_flag)
  then (print_endline (mk_metis_call lemmas);
        raise ERR "hh_minimize" "reconstruction off")
  else
    let
      val stac = mk_metis_call lemmas
      val t1 = #minimize limits
      val t2 = #preplay limits
      val newstac =
        if minimize then
          (hhReplayTrace.record ("minimize", t1);
           psMinimize.minimize_stac t1 stac g [])
        else stac
      val tac = tactic_of_sml 1.0 newstac
    in
      case timeout_tactic t2 tac g of
        SOME _ => (newstac,tac)
      | NONE   => raise ERR "hh_reconstruct" "reconstruction failed"
    end

fun hh_reconstruct_with minimize lemmas g =
  hh_reconstruct_with_limits (default_limits ()) minimize lemmas g
fun hh_reconstruct lemmas = hh_reconstruct_with true lemmas

fun hh_reconstruct_named_with_limits (limits : limits) minimize premises g =
  if not (!reconstruct_flag) then
    (print_endline (mk_metis_call (map #1 premises));
     raise ERR "hh_reconstruct_named_with" "reconstruction off")
  else
    let
      fun tactic named = metisLib.METIS_TAC (map #2 named)
      fun usable named =
        Option.isSome (timeout_tactic (#minimize limits)
          (tactic named) g)
      fun remove_at index values =
        let
          fun loop _ [] = []
            | loop current (item :: rest) =
                if current = index then rest
                else item :: loop (current + 1) rest
        in
          loop 0 values
        end
      fun shrink index current =
        if not minimize orelse index >= length current then current
        else
          let val candidate = remove_at index current in
            if usable candidate then shrink index candidate
            else shrink (index + 1) current
          end
      val selected = shrink 0 premises
      val stac = mk_metis_call (map #1 selected)
      val tac = tactic selected
    in
      case timeout_tactic (#preplay limits) tac g of
          SOME _ => (stac, tac)
        | NONE => raise ERR "hh_reconstruct_named_with"
            "reconstruction failed"
    end

fun hh_reconstruct_named_with minimize premises g =
  hh_reconstruct_named_with_limits (default_limits ()) minimize premises g

datatype minimization = Minimized of
  {goal : goal, premises : (string * thm) list, tactic : string,
   background_oracles : string list}

fun checked_replay premises goal =
  let
    val tactic = psMinimize.minimize_stac (!minimization_timeout)
      (mk_metis_call premises) goal []
    val tac = tactic_of_sml 1.0 tactic
    val theorem = smlTimeout.timeout (!reconstruction_timeout)
      Tactical.TAC_PROOF (goal, tac)
  in (tactic, theorem) end

fun exact_replay premises goal =
  let
    val tactic = mk_metis_call premises
    val tac = tactic_of_sml 1.0 tactic
    val theorem = smlTimeout.timeout (!reconstruction_timeout)
      Tactical.TAC_PROOF (goal, tac)
  in (tactic, theorem) end

fun remove_at index values =
  let
    fun loop _ [] = []
      | loop current (item :: rest) =
          if current = index then rest
          else item :: loop (current + 1) rest
  in loop 0 values end

fun minimize premises goal =
  if not (!reconstruct_flag) then
    raise ERR "minimize" "reconstruction disabled"
  else
    let
      val named = mlThmData.thml_of_namel premises
      val _ = if length named = length premises then () else
        raise ERR "minimize" "premise identity is unresolved"
      val _ = (ignore (checked_replay premises goal)
        handle Interrupt => raise Interrupt
             | _ => raise ERR "minimize" "reconstruction failed")
      fun shrink index current =
        if index >= length current then current
        else
          let
            val candidate = remove_at index current
            val usable = ((ignore (checked_replay candidate goal); true)
              handle Interrupt => raise Interrupt | _ => false)
          in if usable then shrink index candidate
             else shrink (index + 1) current end
      val final_premises = shrink 0 premises
      (* The receipt's tactic is generated directly from the selected final
         identities.  The minimizer is used only to test candidate subsets;
         it cannot silently change the identities recorded in the receipt. *)
      val (tactic, _) = exact_replay final_premises goal
      val final_named = mlThmData.thml_of_namel final_premises
      val _ = if length final_named = length final_premises then () else
        raise ERR "minimize" "final premise identity is unresolved"
      val background_oracles = List.concat
        (map (fn (_, premise) => #1 (Tag.dest_tag (Thm.tag premise)))
          final_named)
    in
      Minimized {goal = goal, premises = final_named, tactic = tactic,
                 background_oracles = background_oracles}
    end

datatype checked_result = CheckedResult of
  {goal : goal, premises : (string * thm) list, theorem : thm,
   complete : unit, background_oracles : string list}

fun checked_reconstruct (Minimized
    {goal, premises, tactic, background_oracles}) =
  let
    (* Replay uses the tactic owned by the minimizer receipt.  The receipt is
       abstract, so a caller cannot claim completion or replace its premise
       identities after minimization. *)
    val names = map #1 premises
    val current = mlThmData.thml_of_namel names
    fun same_theorem ((_, old), (_, fresh)) =
      let
        val (old_hypotheses, old_conclusion) = Thm.dest_thm old
        val (fresh_hypotheses, fresh_conclusion) = Thm.dest_thm fresh
      in
        Term.aconv old_conclusion fresh_conclusion andalso
        ListPair.allEq (fn (left, right) => Term.aconv left right)
          (old_hypotheses, fresh_hypotheses) andalso
        Tag.dest_tag (Thm.tag old) = Tag.dest_tag (Thm.tag fresh)
      end
    val _ = if length current = length premises andalso
       ListPair.allEq same_theorem (premises, current) then () else
      raise ERR "checked_reconstruct" "premise identity is unresolved"
    val tac = tactic_of_sml 1.0 tactic
    val theorem =
      (smlTimeout.timeout (!reconstruction_timeout) Tactical.TAC_PROOF
         (goal, tac)
       handle Interrupt => raise Interrupt
            | _ => raise ERR "checked_reconstruct" "reconstruction failed")
  in
    CheckedResult {goal = goal, premises = premises, theorem = theorem,
                  complete = (), background_oracles = background_oracles}
  end

fun checked_result_goal (CheckedResult {goal, ...}) = goal
fun checked_result_premises (CheckedResult {premises, ...}) = premises
fun checked_result_theorem (CheckedResult {theorem, ...}) = theorem
fun checked_result_background_oracles
      (CheckedResult {background_oracles, ...}) = background_oracles

end
