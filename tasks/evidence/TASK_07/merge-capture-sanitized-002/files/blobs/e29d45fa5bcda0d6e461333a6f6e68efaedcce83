signature hhReadiness =
sig
  datatype condition = BaseEmpty | CachedDelta | RebuiltDelta | BaseFallback
  datatype outcome = Ready | Cancelled | Failed of string
  type query =
    {identity : string, filter : string, goal : Abbrev.goal, n : int}
  type request =
    {condition : condition, base_root : string, state_root : string,
     store_id : string, queries : unit -> query list, cancelled : unit -> bool,
     post_load_clock : unit -> Time.time,
     on_ready : {post_load : Time.time, ready_wall : Time.time} -> unit}
  type delta_identity =
    {epoch : IntInf.int, generation : IntInf.int, digest : string,
     evidence_sets : int, facts : int, documents : int,
     observations : int, source_proofs : int}
  (* Missing post-load timing is explicit; invalid component reports cannot
     certify readiness even after recoverable data errors. *)
  type sample =
    {outcome : outcome, post_load : Time.time, post_load_valid : bool,
     delta : delta_identity option,
     ready_wall : Time.time option, metrics : hhReadinessMetrics.report,
     cache : string, epoch : IntInf.int option,
     generation : IntInf.int option, canonical : string option,
     model : string option, pool : string list,
     rankings : (string * string list) list,
     candidates : int, documents : int, observations : int,
     source_cache_hits : int, assembled_bytes_read : IntInf.int,
     assembled_bytes_written : IntInf.int, shutdown : string}
  val check_setup : condition ->
    {state_root : string, store_id : string} -> delta_identity
  val condition_name : condition -> string
  val parse_condition : string -> condition
  (* Theory loading is the caller's boundary; all capture/publication,
     exact public selector construction and requested rankings occur here.
     A fallback selector is explicitly rejected as learner readiness. *)
  val measure : request -> sample
  (* Prepare the exact committed cache key in a separate process. Never use
     this operation inside a measured process. Evidence is read-only; the
     compatible derived cache is deliberately published. *)
  val prepare_cache :
    {base_root : string, state_root : string, store_id : string} -> unit
  (* Unmeasured hermetic worker setup: generate bases for the executable's
     actual sealed source set and commit a captured kernel-theorem proof. *)
  val prepare_fixture :
    {base_root : string, state_root : string, store_id : string} -> string list
  val nearest_rank : {percent : int, values : Time.time list} -> Time.time
  val median : Time.time list -> Time.time
end
