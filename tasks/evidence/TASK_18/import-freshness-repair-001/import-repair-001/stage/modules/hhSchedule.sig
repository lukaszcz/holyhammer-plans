signature hhSchedule =
sig
  include Abbrev

  datatype event =
      SliceStarted of hhProver.slice
    | SliceDone of hhProver.slice * hhProver.szs * real
    | ProofFound of hhProver.slice * string list
    | Verified of suggestion
    | ScheduleDone of stop_reason
  and stop_reason = MaxProofs | Timeout | Exhausted | Interrupted
  withtype suggestion =
    {stac : string, tac : tactic, lemmas : string list,
     prover : string, slice : hhProver.slice,
     t_prover : real, t_recon : real}

  type result =
    {suggestions : suggestion list,
     slices_run : (hhProver.slice * hhProver.szs * real * bool) list,
     stopped : stop_reason, t_total : real}

  (* run_in and export_problems require a root reserved for this invocation. *)
  val new_problem_dir : string -> string
  val problem_path : string -> hhProver.slice -> string
  val default_progress : event -> unit
  val export_problems : string -> hhConfig.hh_options -> goal ->
    (string * string list) list ->
    (hhProver.prover_config * hhProver.slice) list -> unit
  val export_problems_resolved : string -> hhConfig.hh_options -> goal ->
    (string * string list) list ->
    (hhProver.prover_config * hhProver.slice) list ->
    (string list -> (string * Thm.thm) list) -> unit
  val run_in : string ->
    {options : hhConfig.hh_options, goal : goal,
     rankings : (string * string list) list,
     progress : (event -> unit) option} -> result
  (* Caller owns the invocation root and supplies all premise bindings. *)
  val run_in_resolved : string ->
    {options : hhConfig.hh_options, goal : goal,
     rankings : (string * string list) list,
     resolve : string list -> (string * Thm.thm) list,
     progress : (event -> unit) option} -> result
  (* Call-local lazy memo. The caller supplies the captured-view check and
     serializes context and namespace changes throughout its use. *)
  type name_resolver
  val new_name_resolver : (unit -> unit) ->
    (string list -> (string * thm) list) -> name_resolver
  val new_direct_name_resolver : hhDirectKnn.checked_resolver -> name_resolver
  val resolve_selected : name_resolver -> string list -> (string * thm) list
  val run_in_counted_prepared : string ->
    {options : hhConfig.hh_options, goal : goal,
     rankings : (string * int * string list) list,
     resolver : name_resolver,
     progress : (event -> unit) option} -> result
  (* Ranking for each requested filter and exact per-slice premise count. *)
  val run_in_counted_resolved : string ->
    {options : hhConfig.hh_options, goal : goal,
     rankings : (string * int * string list) list,
     resolve : string list -> (string * Thm.thm) list,
     progress : (event -> unit) option} -> result
  val run_in_counted : string ->
    {options : hhConfig.hh_options, goal : goal,
     rankings : (string * int * string list) list,
     progress : (event -> unit) option} -> result
  val run :
    {options : hhConfig.hh_options, goal : goal,
     rankings : (string * string list) list,
     progress : (event -> unit) option} -> result
  val run_resolved :
    {options : hhConfig.hh_options, goal : goal,
     rankings : (string * string list) list,
     resolve : string list -> (string * Thm.thm) list,
     progress : (event -> unit) option} -> result
end
