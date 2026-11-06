(* Actual foreground observation/update/next-ranking costs, not final selector
   certification. Fixed TASK04 inputs and all proof construction are charged. *)
open HolKernel boolLib
structure D = hhLearnDelta
open Reference
fun run () =
let
  fun env s = valOf (OS.Process.getEnv s)
  fun require s b = if b then () else raise Fail s
  fun now () = Timer.startRealTimer ()
  fun seconds t = Time.toReal (Timer.checkRealTimer t)
  fun time f = let val t = now () val x = f () in (x, seconds t) end
  fun stats xs =
    let val ys = sort (curry (op <=)) xs
        val n = length ys
        val median = if n mod 2 = 1 then List.nth (ys, n div 2)
          else (List.nth (ys, n div 2 - 1) + List.nth (ys, n div 2)) / 2.0
    in object [("median",realnum median),
      ("p95",realnum (List.nth (ys,(95*n+99) div 100-1))),
      ("max",realnum (List.last ys)),
      ("sum",realnum (foldl op+ 0.0 ys))] end
  val method = env "HHOBS_METHOD"
  val _ = require "method" (method = "nb" orelse method = "mesh")
  val entry = now ()
  val _ = loadPath := lines
    (env "HHOBS_PATHS") @ !loadPath
  val _ = app (fn thy => load (thy ^ "Theory"))
    (lines (env "HHOBS_THEORIES"))
  val _ = new_theory "ReferenceContext"
  val goals = map (fn row => case fields row of
      [id,thy,name,n] => (id, dest_thm (DB.fetch thy name), int n)
    | _ => raise Fail "goal row") (lines
      (env "HHOBS_GOALS"))
  val _ = require "eight n128 goals" (length goals = 8 andalso
    List.all (fn (_,_,n) => n = 128) goals)
  val (_, first_goal, _) = hd goals
  val postload = now ()
  val (capture, setup) = time holyHammer.hh_learning_capture
  val library = holyHammer.nb_library ()
  val baseline = holyHammer.nb_model ()
  val generation = hhNBData.capture_count ()
  fun rank "nb" g = holyHammer.nb 128 g
    | rank m g = #3 (hd (holyHammer.selection_rankings
        (holyHammer.select_current g [(m,128)])))
  fun knn g = rank "knn" g
  val original_knn = map (fn (_,g,_) => knn g) goals
  val original_nb = map (fn (_,g,_) => holyHammer.nb 128 g) goals
  val original_mesh = map (fn (_,g,_) => holyHammer.mesh 128 g) goals
  val _ = emit [("event",quote "setup"),("method",quote method),
    ("capture_seconds",realnum setup),
    ("postload_seconds",realnum (seconds postload)),
    ("entry_seconds",realnum (seconds entry)),
    ("candidates",integer (length (hhNB.names (hhNBData.baseline library))))]
  fun fetch name = case mlThmData.thm_of_name name of
      SOME (_,th) => th | NONE => raise Fail ("support missing: " ^ name)
  val proof_times = ref [] and update_times = ref []
  val first_proof = ref NONE
  val total_cells = ref 0 and total_premises = ref 0
  val total_features = ref 0
  val changed_nb = ref false and changed_mesh = ref false
  val input = TextIO.openIn (env "HHOBS_INPUT")
  fun checkpoint n =
    let
      val state = holyHammer.hh_learning_state ()
      val u = D.usage state
      val (ranking, next_time) = time (fn () => rank method first_goal)
      val next_model = holyHammer.nb_model ()
      val learned_nb = map (fn (_,g,_) => holyHammer.nb 128 g) goals
      val learned_mesh = map (fn (_,g,_) => holyHammer.mesh 128 g) goals
      val _ = changed_nb := (!changed_nb orelse learned_nb <> original_nb)
      val _ = changed_mesh :=
        (!changed_mesh orelse learned_mesh <> original_mesh)
      val _ = require "unchanged ordinary kNN"
        (map (fn (_,g,_) => knn g) goals = original_knn)
      val _ = require "update retrained or recaptured library"
        (hhNB.same_baseline (baseline,next_model) andalso
         hhNBData.capture_count () = generation)
      val _ = require "exact state prefix" (#observations u = n andalso
        #documents u = n andalso #active u = n)
      val counts = D.premise_counts state
      val duplicate_before = D.usage state
      val (duplicate, dup_time) = time (fn () =>
        holyHammer.hh_observe_human capture (valOf (!first_proof)))
      val _ = require "duplicate changed counts" (#outcome duplicate =
        D.Duplicate andalso #cells (#work duplicate) = 0 andalso
        D.usage (holyHammer.hh_learning_state ()) = duplicate_before andalso
        D.premise_counts (holyHammer.hh_learning_state ()) = counts)
    in emit [("event",quote "prefix"),("method",quote method),
      ("n",integer n),("next_ranking_seconds",realnum next_time),
      ("next_rank",array quote ranking),
      ("proof_seconds",stats (!proof_times)),
      ("observation_update_seconds",stats (!update_times)),
      ("observation_update_samples_seconds",array realnum (rev (!update_times))),
      ("duplicate_seconds",realnum dup_time),
      ("incidences",integer (#incidences u)),
      ("payload_bytes",integer (#payload_bytes u)),
      ("cells",integer (!total_cells)),
      ("premises",integer (!total_premises)),
      ("features",integer (!total_features))] end
  fun loop n = case TextIO.inputLine input of NONE => n
    | SOME row =>
      let
        val (names, expected) = case fields
            (String.substring (row,0,size row-1)) of
            [ns,fs] => (String.tokens (fn c => c = #",") ns,
              map int (String.tokens (fn c => c = #",") fs))
          | _ => raise Fail "observation row"
        val (proof, proof_time) = time (fn () => LIST_CONJ (map fetch names))
        val _ = require "fixed feature oracle" (expected =
          mlFeature.fea_of_goal true (dest_thm proof))
        val (result, update_time) = time (fn () =>
          holyHammer.hh_observe_human capture proof)
        val _ = require ("observation rejected at " ^ Int.toString (n+1))
          (#outcome result = D.Accepted andalso #library (#work result) = 0)
        val _ = if n = 0 then first_proof := SOME proof else ()
        val _ = proof_times := proof_time :: !proof_times
        val _ = update_times := update_time :: !update_times
        val _ = total_cells := !total_cells + #cells (#work result)
        val _ = total_premises := !total_premises + #premises (#work result)
        val _ = total_features := !total_features + #features (#work result)
        val _ = if List.exists (fn m => n+1 = m) [1024,4096,8192]
          then checkpoint (n+1) else ()
      in loop (n+1) end
  val n = loop 0 before TextIO.closeIn input
  val _ = require "fixed maximum dimensions"
    (n = 8192)
  val state = holyHammer.hh_learning_state ()
  val extra = CONJ (valOf (!first_proof)) TRUTH
  val (overflow, reject_time) = time (fn () =>
    holyHammer.hh_observe_human capture extra)
  val _ = require "M+1 rejected without publication"
    ((case #outcome overflow of D.Rejected (D.Limit _) => true | _ => false)
     andalso D.usage (holyHammer.hh_learning_state ()) = D.usage state)
  val (reset, reset_time) = time holyHammer.hh_unlearn
  val (_, reset_rank_time) = time (fn () => rank method first_goal)
  val _ = require "reset did not clear all counts"
    (#outcome reset = D.Reset andalso
     #observations (D.usage (holyHammer.hh_learning_state ())) = 0)
  val (stale, stale_time) = time (fn () =>
    holyHammer.hh_observe_human capture (valOf (!first_proof)))
  val _ = require "reset epoch bypass" (#outcome stale =
    D.Rejected D.StaleEpoch)
  val _ = require "no end-to-end learned ranking change"
    (!changed_nb andalso !changed_mesh)
  val _ = emit [("event",quote "complete"),("method",quote method),
    ("n",integer n),("limit_reject_seconds",realnum reject_time),
    ("reset_seconds",realnum reset_time),
    ("reset_next_ranking_seconds",realnum reset_rank_time),
    ("stale_seconds",realnum stale_time),
    ("entry_seconds",realnum (seconds entry)),
    ("changed_nb",Bool.toString (!changed_nb)),
    ("changed_mesh",Bool.toString (!changed_mesh)),
    ("status",array quote (List.filter (fn s =>
      String.isPrefix "VmRSS:" s orelse String.isPrefix "VmHWM:" s)
      (lines "/proc/self/status")))]
in () end
val _ = if OS.Process.getEnv "HHOBS_SYNTAX" = SOME "1" then ()
  else run ()
