(* Pure user evidence, not a theorem database or a persistence interface. *)
signature hhLearnDelta =
sig
  type context
  (* compatibility is an EXACT caller-owned revision/closure/extractor
     descriptor, NOT a digest alone. Saved fact names must be exact qualified
     names; the caller verifies the name-to-theorem mapping and this module
     does not validate name syntax or look it up. Distinct bindings are not
     merged on statement equality. Facts and environment are immutable.
     Context facts and oracle labels are trusted caller inputs: this API
     does not authenticate fabricated facts or spoofed labels.
     Capture/serialize context mutation outside this module. Context and
     verified-observation construction require this environment to be current;
     the pure state transitions need no ambient context or proof replay. *)
  val context :
    {environment : Context.t, compatibility : string, schema : string,
     facts : (string * Thm.thm) list} -> context

  (* Extend a captured context with verified bindings while preserving its
     exact environment, compatibility descriptor and feature schema. Existing
     names must still point to the identical theorem; caller verifies the live
     name-to-theorem mapping just as for context. *)
  val extend_context : context -> (string * Thm.thm) list -> context
  (* The equivalence predicate is a trusted caller-supplied witness, like a
     compatibility descriptor. It must not ignore any relevant change.
     Production uses only the private service-token comparison, under
     serialized context and payload mutation. *)
  val rebase_context : context ->
    {environment : Context.t, equivalent : Context.t -> Context.t -> bool} ->
    context

  val captured_theorem : context -> string -> Thm.thm option

  type observation
  datatype subject = Anonymous | Saved of string
  datatype rejection = Invalid of string | Limit of string | StaleEpoch
  datatype verified = Verified of observation | Unverified of rejection
  (* The caller chooses Anonymous or names a captured Saved binding.  Saved
     subjects must exist and match the goal; no anonymous/saved promotion is
     inferred. Human metadata is captured complete dependency evidence, not
     guessed dependencies. NONE means broken, SOME [] means a complete proof.
     The kernel theorem is checked in the captured environment and cannot
     introduce oracle tags absent from the trusted context (apart from the
     established DISK_THM tag). Producer authentication belongs to the
     caller; a tag name is not a proof of its provenance. *)
  val human : context ->
    {subject : subject, theorem : Thm.thm, features : string list,
     dependencies : string list option, original_count : int,
     definition : bool, provenance : string} -> verified
  (* Only hhReconstruct's abstract minimized, checked replay can enter here. *)
  val checked : context ->
    {subject : subject, result : hhReconstruct.checked_result,
     features : string list,
     provenance : string} -> verified

  type state
  (* Each empty state starts an independent owner lineage. Derived immutable
     states retain it across add/recontext/reset. This token carries no
     learned data and supports owner-scoped publication fences. *)
  type lineage
  val lineage : state -> lineage
  type weak_lineage
  val weak_lineage : lineage -> weak_lineage
  val get_lineage : weak_lineage -> lineage option
  val touch_lineage : lineage -> unit
  type work = {observations : int, premises : int, cells : int,
               features : int, library : int}
  datatype outcome = Accepted | Duplicate | Rejected of rejection
    | Incompatible of string | Reset
    | Recontextualized of {activated : int, deactivated : int, inactive : int}
  type transition = {state : state, outcome : outcome, work : work}
  val empty : context -> state
  val epoch : state -> IntInf.int
  (* The caller serializes publication. A pre-reset token cannot update the
     post-reset state. Incompatible additions are retained inactive. *)
  val add : {epoch : IntInf.int, observation : observation} ->
    state -> transition
  val reset : state -> transition
  val recontext : context -> state -> transition

  val limits : {observations : int, documents : int, features : int,
                premises : int, incidences : int, total_incidences : int,
                payload_bytes : int, increment : int}
  val usage : state ->
    {observations : int, documents : int, active : int,
     incidences : int, payload_bytes : int}
  (* Sparse learned increments ONLY. Baseline self-priors/dependencies and
     candidate-only kNN IDF belong to the selector, never to this state. *)
  val premise_counts : state -> (string *
    {total : int, frequencies : (int * int) list}) list
  (* Read-only folds over the same immutable sparse rows, in feature order. *)
  val count_rows : state -> (string *
    {total : int, frequencies : ((int * int) -> unit) -> unit}) list
  val document_counts : state -> {total : int, frequencies : (int * int) list}
  val inactive_reasons : state -> (string * string) list
  val fact_identity : context -> string -> string option
  (* Exact union boundaries for an NB adapter. Do NOT simply add aggregate
     delta document counts to baseline IDF: shared documents count once.
     Likewise deduplicate ordinary proofs against observation_entries. *)
  val document_identity : context ->
    {subject : subject, goal : Abbrev.goal, features : string list} -> string
  (* Fast path for the identical captured saved theorem. Returns NONE when
     the supplied object differs; callers may use document_identity instead. *)
  val captured_saved_document : context ->
    {name : string, theorem : Thm.thm, features : string list} -> string option
  val document_entries : state ->
    {identity : string, features : int list} list
  val observation_entries : state ->
    {document : string, premises : string list, effective : string list,
     active : bool} list
  datatype prototype_error = Malformed of string | Unsupported of string
    | Resource of string | Io of string | Unauthorized of string
    | Internal of string | InterruptedCleanup of string
  exception PrototypeFailure of prototype_error
  type prototype_loaded
  val prototype_save : string -> state -> int
  val prototype_load_groups : string option -> context -> string -> prototype_loaded
  val prototype_projection : prototype_loaded -> state
  val prototype_retained_usage : prototype_loaded ->
    {observations:int, documents:int, active:int, incidences:int,
     payload_bytes:int}
  val prototype_inactive_count : prototype_loaded -> int
  val prototype_resave : string -> prototype_loaded -> int
  val prototype_merge : prototype_loaded -> observation list -> state
  type prototype_grouped
  val prototype_grouped_empty : context -> (string * string) list ->
    (unit -> bool) -> prototype_grouped
  val prototype_grouped_load : (string * string) list -> context ->
    (unit -> bool) -> string -> prototype_grouped
  val prototype_grouped_save : string -> prototype_grouped -> int
  val prototype_grouped_update : prototype_grouped -> string -> string ->
    int option -> observation -> prototype_grouped * outcome
  val prototype_grouped_projection : prototype_grouped -> state
  val prototype_grouped_groups : prototype_grouped -> (int * string * string * bool) list
  val prototype_grouped_summary : prototype_grouped ->
    {groups:int,observations:int,documents:int,incidences:int,payload_bytes:int}
  val prototype_grouped_reset : prototype_grouped -> prototype_grouped
  val prototype_grouped_test_update_calls : unit -> int
  val prototype_grouped_test_join : (string * string) list -> context ->
    (unit -> bool) -> string -> string -> prototype_grouped
  val prototype_grouped_test_save_fault : string -> prototype_grouped -> bool -> bool
  val prototype_grouped_test_handoff_interrupt : string -> prototype_grouped -> bool
  val prototype_grouped_test_exclusive_collision : string -> prototype_grouped -> bool
  val prototype_grouped_test_collision_interrupt : string -> prototype_grouped -> bool
  val prototype_grouped_test_owned_fault : string -> prototype_grouped -> string -> bool
  val prototype_grouped_test_cleanup_failure : string -> prototype_grouped -> bool
  val prototype_grouped_test_mutation_load : (string * string) list -> context ->
    (unit -> bool) -> string -> unit
  val prototype_grouped_test_load_probe_clean : unit -> bool
  val prototype_grouped_test_interrupt : prototype_grouped -> string -> string ->
    observation -> unit
  val prototype_grouped_test_probe_clean : unit -> bool
  val prototype_grouped_test_bad_order : string -> string
  val prototype_grouped_test_bad_stamp : string -> string
  val prototype_grouped_test_bad_extension : string -> string
  val prototype_grouped_test_bad_representative : string -> string

  val prototype_load_rebind : string -> context -> string -> state
  val prototype_test_restore_limit : string -> context -> string -> unit
  val prototype_test_interrupt : string -> context -> string -> unit
  val prototype_test_hooks_clean : unit -> bool
  val prototype_check_inactive_goal : string -> unit
  val prototype_check_binder_collision : unit -> unit
  val prototype_check_descriptor_version : int -> unit
  val prototype_test_bad_descriptor : string -> string
  val prototype_test_bad_string_order : string -> string
  val prototype_test_bad_constant : string -> string -> string
  val prototype_check_control : string * string -> unit
  val prototype_check_origin : string -> unit
  val prototype_check_integer : string -> int
  val prototype_test_compare_limit : unit -> unit
  val prototype_test_canonical_scan : unit -> IntInf.int
  val prototype_test_scan_limit : int -> IntInf.int
  val prototype_test_scan_policy : int -> int -> unit
  val prototype_test_reference_policy : int -> int -> int
  val prototype_test_work_policy : int -> int -> int -> unit
  val prototype_test_numeric_work : bool -> int list list -> int
  val prototype_test_numeric_promotion_interrupt : unit -> bool
  val prototype_test_numeric_key_interrupt : unit -> bool
  val prototype_test_numeric_keys : bool -> int -> int -> int list list ->
    (int * bool) list * (int * int * int)
  val prototype_test_atom_hash_bytes : string -> int
  val prototype_test_atom_index : bool -> int -> int -> string list ->
    int list * (int * int * int)
  val prototype_test_atom_promotion_interrupt : unit -> bool
  val prototype_test_atom_interrupt : unit -> bool
  val prototype_test_alpha_goals : unit -> bool
  val prototype_test_goal_interrupt : string -> bool
  val prototype_test_goal_equivalence : bool -> string -> bool
  val prototype_test_collision : unit -> bool
  val prototype_test_goal_stats : unit -> int * int * int
  val prototype_test_goal_cache : int -> int -> (string * bool) list ->
    string list -> bool list * (int * int * int)
  val prototype_test_envelope : string -> string
  val prototype_test_scanned_compare : string * string -> order * int
  val prototype_test_save_limit : string -> state -> int
  val prototype_test_type_name_cache_hits : unit -> int
  val prototype_test_type_name_stats : unit -> int * int
  val prototype_test_compare_stats : unit -> int * int

  val prototype_fixture_entries : state ->
    ((string * string list) * string * string * string * string option *
     int list * string list * string * int * int * string list *
     string option * string list) list
end
