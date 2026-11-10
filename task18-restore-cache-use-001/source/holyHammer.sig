signature holyHammer =
sig

  include Abbrev

  val set_timeout : int -> unit
  val holyhammer  : term -> thm
  val hh          : tactic
  val hh_fork     : goal -> Thread.thread
  (* string list is a list of premises of the form "fooTheory.bar" *)
  val hh_pb  : string -> string list -> string list -> goal -> tactic

  (* Serialized selection without problem generation or prover execution.
     Rankings are computed on demand; resolve the selected slice before use.
     The none filter returns all candidate names, ignoring its count. *)
  type selection
  val select_knn : goal -> (string * int) list -> selection
  val select_mepo : goal -> (string * int) list -> selection
  val select_mash : goal -> (string * int) list -> selection
  (* General request: completed equal-count legs and ordinary goal features
     are shared only within each call to selection_rankings. *)
  val select_current : goal -> (string * int) list -> selection
  val select_current_with_work : goal -> (string * int) list ->
    {rankings : (string * int * string list) list, work : hhSelection.work}
  (* Supplied data retains its own weights, order and candidate population. *)
  val select : mlThmData.thmdata -> (string * int) list -> goal ->
    (string * int * string list) list
  val selection_rankings : selection -> (string * int * string list) list
  val selection_check : selection -> unit
  val selection_resolve : selection -> string list -> (string * thm) list

  (* NB is captured and initialized only when requested. The caller
     serializes state publication with HOL and namespace mutation. *)
  val nb : int -> goal -> string list
  val mash : int -> goal -> string list
  val mesh : int -> goal -> string list
  val nb_library : unit -> hhNBData.library
  val nb_model : unit -> hhNB.model
  (* Publication rejects a state older than a successfully published reset in
     the same lineage. Independently created states have independent epochs.
     Callers serialize publication and own same-epoch immutable branching;
     deliberately resetting an older branch cannot be recognized here. *)
  val delta_lineage_limit : int
  val nb_set_delta : hhLearnDelta.state -> unit
  (* Synchronously acquire verified evidence while numeric setup completes.
     The callback must not mutate HOL or selector caches. *)
  val nb_initialize : (hhLearnDelta.context -> hhLearnDelta.state) -> unit
  (* Synchronously initialize the full public MaSh model and publish verified
     evidence together; caller serializes HOL and namespace mutation. *)
  val mash_initialize : (hhLearnDelta.context -> hhLearnDelta.state) -> unit

  (* For developers *)
  (* same as hh_pb but with all atps and premise selection *)
  val main_hh : string -> mlThmData.thmdata -> goal -> tactic
  val main_hh_lemmas : string -> mlThmData.thmdata -> goal -> string list option

  (* Foreground, caller-serialized, in-memory learning. A capture owns its
     context and reset epoch; only checked replay receipts or kernel theorems
     with complete resolvable dependencies are accepted. *)
  type learning_capture
  type learning_update =
    {outcome : hhLearnDelta.outcome, work : hhLearnDelta.work}
  val hh_learning_capture : unit -> learning_capture
  val hh_learning_state : unit -> hhLearnDelta.state
  (* Start from a trusted learning heap. In an interactive session call start
     as the first clean command; installation occurs at its successful end.
     begin is for trusted compiled entry points outside an active QUse. *)
  val hh_learning_start : unit -> bool
  val hh_learning_begin : unit -> bool
  val hh_learning_start_error : unit -> string option
  val hh_learning_recorder : unit -> hhAuthority.recorder option
  val hh_learning_after_command : (unit -> unit) -> bool
  (* Explicit single-writer persistence. The caller serializes operations
     with HOL/namespace mutation and uses an authorized trusted path. No
     load, save or reset is implicit in selection. Recorder NONE retains
     unwitnessed evidence inactive. *)
  datatype learning_load_result = LearningSkipped | LearningMissing
    | LearningLoaded of {observations : int, active : int, inactive : int}
    | LearningLoadError of string
  val hh_learning_load :
    {path : string, recorder : hhAuthority.recorder option,
     methods : string list} -> learning_load_result
  val hh_learning_save :
    {path : string, recorder : hhAuthority.recorder option} ->
    hhDeltaIO.save_result
  val hh_learning_dirty : unit -> bool
  (* Reproject retained evidence explicitly after a context change. *)
  val hh_learning_refresh : unit -> unit
  val hh_observe_human : learning_capture -> thm -> learning_update
  val hh_observe_saved : learning_capture -> string -> thm -> learning_update
  val hh_observe_checked : learning_capture -> hhReconstruct.checked_result ->
    learning_update
  val hh_learn : unit -> (string * hhLearnDelta.outcome) list
  val hh_unlearn : unit -> learning_update
  val hh_relearn : unit -> (string * hhLearnDelta.outcome) list
  (* evaluation of holyhammer (with premise selection).
     This function is used inside the tactictoe evaluation framework. *)
  (* val hh_eval : mlThmData.thmdata * mlTacticData.tacdata -> goal -> unit *)

end
