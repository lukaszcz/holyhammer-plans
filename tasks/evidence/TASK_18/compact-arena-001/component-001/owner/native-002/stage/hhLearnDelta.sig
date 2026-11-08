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

  (* Explicitly opt in to persistence authority: capture the exact live
     namespace and observed-mutation generation at construction. If either
     is unavailable or cannot be captured within bounds, the context remains
     usable for learning but cannot issue authority.
     Facts and descriptor remain trusted caller inputs, as for context. *)
  val persistence_context :
    {environment : Context.t, compatibility : string, schema : string,
     facts : (string * Thm.thm) list} -> context

  (* Promote the exact existing context only if its captured environment and
     observed namespace fence remain current. A context constructed during a
     command can promote only after that command commits without later writes.
     This scans the namespace; ordinary construction does not scan it. *)
  val persistence_context_of : context -> context option

  (* Extend a captured context with verified bindings while preserving its
     exact environment, compatibility descriptor and feature schema. Existing
     names must still point to the identical theorem; caller verifies the live
     name-to-theorem mapping just as for context. *)
  val extend_context : context -> (string * Thm.thm) list -> context
  (* The recorder and context constructors are trusted caller inputs. Only
     persistence_context or a successfully promoted context can issue
     authority; ordinary contexts cannot.
     Capture fails closed after a context mutation or restore, even if the
     snapshot pointer returns to its prior value, and after observed namespace
     writes, including rebinding that restores the original value object.
     Explicit trusted rebasing refreshes the context fence, but preserves the
     original namespace fence. This does not authenticate fabricated
     contexts. *)
  val capture_authority : hhAuthority.recorder -> context ->
    hhAuthority.witness option
  (* The equivalence predicate is a trusted caller-supplied witness, like a
     compatibility descriptor. It must not ignore any relevant change.
     Production uses only the private service-token comparison, under
     serialized context and payload mutation. *)
  val rebase_context : context ->
    {environment : Context.t, equivalent : Context.t -> Context.t -> bool} ->
    context

  val captured_theorem : context -> string -> Thm.thm option
  (* Capture-time validation. Emitters use the ORIGINAL descriptor/term data;
     bounded forcing performs no current-context/namespace lookup. *)
  val captured_binding : context -> {name:string,theorem:Thm.thm} ->
    {identity:unit -> string,document:string list -> unit -> string} option
  (* Captured NB input only. Missing names remain absent; present names
     receive captured_binding's checks. Reuse purity only when theorem is
     pointer-identical to the requested theorem. Document normalization is
     deferred and uses only the original supplied feature strings. *)
  val captured_input : context -> {name:string,theorem:Thm.thm} ->
    {theorem:Thm.thm,pure:bool,identity:unit -> string,
     document:string list -> unit -> string} option
  (* Index hints only: callers must compare the complete exact identity. *)
  val captured_identity_name : string -> string option
  val captured_document_name : string -> string option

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
  (* Snapshots require trusted bytes. CRC detects corruption, not forgery.
     Codec operations use process-global resource and comparison hooks. The
     caller must serialize every call to this structure, including ordinary
     delta operations, against every codec operation in every thread. The
     caller also serializes context and namespace changes with publication.
     Portable activation requires an opaque authority witness. NONE records
     session-only evidence and never authorizes a restored record. *)
  datatype codec_error = Malformed of string | Unsupported of string
    | Resource of string | Io of string | Unauthorized of string
    | Internal of string
  exception CodecFailure of codec_error
  type stored
  val encode_snapshot : hhAuthority.witness option -> state -> string
  val decode_snapshot :
    {context : context, authority : hhAuthority.witness option}
    -> string -> stored
  val snapshot_projection : stored -> state
  val snapshot_retained_usage : stored ->
    {observations : int, documents : int, active : int,
     incidences : int, payload_bytes : int}
  val snapshot_inactive_count : stored -> int
  type stored_transition = {stored : stored, outcome : outcome, work : work}
  val stored_add : {epoch : IntInf.int, observation : observation,
                    authority : hhAuthority.witness option} ->
    stored -> stored_transition
  (* Reproject only records already authorized in this process. Previously
     unwitnessed owners stay inactive. Caller supplies an exact live context. *)
  val stored_recontext : context -> stored -> stored
  val stored_refresh : {context : context,
                        authority : hhAuthority.witness option}
    -> stored -> stored
  val stored_reset : stored -> stored
  val encode_retained : stored -> string

  val test_serialize_v2_numbers : unit -> bool
  val test_exact_index_hints : unit -> bool
  val test_exact_index_growth : unit -> bool
  val test_exact_index_collision : unit -> bool
  val test_exact_index_zero : unit -> bool
  val test_exact_index_suffix : unit -> bool
  val test_exact_index_eviction : unit -> bool
  val test_exact_index_interrupt : unit -> bool
  val test_v2_layout : string -> string list * string list
  val test_raw_refs_equivalence : string -> bool
  val test_raw_refs_bounds : string -> bool
  val test_raw_refs_prevalidation : string -> bool
  val test_compact_terms : string -> string -> bool
  val test_compact_materializer : string -> bool
  val test_compact_symbol_eviction : (unit -> 'a) -> 'a * int
  val test_v2_aggregate_limits : bool -> bool
  val test_scan_limit : int -> IntInf.int
  val test_scan_guard : int -> int -> int -> unit
  val test_scan_credit : int -> int list -> IntInf.int
  val test_scan_finish : int -> int -> unit
  val test_encode_general : hhAuthority.witness option -> state -> string
  val test_encode_mixed_owner : hhAuthority.witness option -> state ->
    string * string
  val test_decode_inner :
    {context : context, authority : hhAuthority.witness option} -> string ->
    state * state * int
  val test_project_general : stored -> state
  val test_set_active_probe : (unit -> unit) -> unit
  val test_set_restore_limit : int -> unit
  val test_goal_stats : unit -> int * int * int
  val test_without_premise_proofs : (unit -> 'a) -> 'a
  val test_dual_arity_rejects : bool -> bool
  val test_goal_budget_rejects : unit -> bool
  val test_set_combined_probe : (unit -> unit) -> unit
  val test_set_sequence_probe : (unit -> unit) -> unit
  val test_sequence : int -> string -> string list -> string
  val test_frames : bool -> int -> string -> string list
  val test_span_frame_parity : int -> string -> int -> int -> bool
  val test_span_bounds : unit -> bool
  type span_document_input =
    {key:string,compatibility:string,schema:string,subject:string option,
     features:int list}
  datatype span_document_result = SpanDocumentValue of int
    | SpanDocumentError of codec_error | SpanDocumentInterrupt
  val test_span_document : bool -> int -> int -> int -> int ->
    span_document_input -> span_document_result * int * int * int list *
      (string * bool * string) list
  val test_span_hash : string -> int -> int -> int
  val test_feature_document : bool -> int -> int -> int -> int ->
    span_document_input -> span_document_input ->
    span_document_result * int * int * int list *
      (string * bool * string) list
  val test_feature_hashes : {entries:int,bytes:int,budget:IntInf.int} ->
    (string * int * int) list -> int list * int
  val test_feature_hash_interrupt : unit -> bool
  val test_without_feature_hashes : (unit -> 'a) -> 'a
  val test_reset_feature_hash_calls : unit -> unit
  val test_feature_hash_calls_count : unit -> int
  val test_nat : bool -> string -> int
  val test_decimal_slice : bool -> string -> int -> int -> int
  val test_canonical_int : bool -> string -> int
  val test_active_goals : unit -> int
  val test_reset_active_goals : unit -> unit
  val test_neutral_arity_rejects : unit -> bool
  val test_compare : bool -> int -> int -> string * string -> order * int list
  val test_compare_recovery : bool -> string * string -> bool
  val test_atom_collisions : unit -> bool
  val test_key_collisions : unit -> bool
  val test_hash_charges : unit -> bool
  val test_ordinary_restore : (unit -> 'a) -> 'a
  val test_set_classification_probe : (unit -> unit) -> unit
  val test_ordinary_counts_restore : (unit -> 'a) -> 'a
  val test_count_cache_stats : unit -> int * int
  val test_set_observation_limit : int -> unit
  val test_persistent_membership_restore : (unit -> 'a) -> 'a
  val test_membership_limit : int -> (unit -> 'a) -> 'a
  val test_membership_ids : state -> string list
  val test_membership_stats : unit -> int * int
  val test_set_membership_probe : (unit -> unit) -> unit
  val test_uncached_rebound : (unit -> 'a) -> 'a
  val test_rebound_stats : unit -> int * int * int
  val test_set_rebound_limit : int -> unit
  val test_set_rebound_probe : (string -> unit) -> unit
  val test_persistent_df_restore : (unit -> 'a) -> 'a
  val test_trace_df_restore : (unit -> 'a) -> 'a * (string * int) list
  val test_set_df_probe : (int -> unit) -> unit
  datatype row_result = RowValue of int | RowError of codec_error | RowInterrupt
  val test_row_scalar :
    {legacy : bool, number : bool, wire : string, stop : int, initial : int} ->
    row_result * int
  val test_legacy_rows_restore : (unit -> 'a) -> 'a
  val test_set_row_probe : (string * bool -> unit) -> unit
  val test_native_goal : bool -> Abbrev.goal -> int * int * int * int * int * int
  val test_live_goals :
    {enabled:bool,entries:int,bytes:int,current:unit -> bool} -> string list ->
    {types:int,constants:int,type_checks:int,constant_checks:int,
     debits:IntInf.int list}
  val test_live_budget : IntInf.int -> (unit -> 'a) -> 'a
  val test_live_limits : IntInf.int * IntInf.int -> (unit -> 'a) -> 'a
  val test_live_debits : unit ->
    IntInf.int * IntInf.int * int * IntInf.int * int
  val test_live_step_probe : (unit -> unit) -> unit
  val test_live_past_fixed : int -> IntInf.int * bool * bool * bool
  val test_live_fence : unit -> bool
  val test_native_probe : (string -> unit) -> unit
  val test_native_stores : unit -> int * int
  val test_native_debits : unit -> IntInf.int list
  val test_native_text : int -> string -> unit
  val test_native_bound : IntInf.int -> string -> IntInf.int
  val test_goal_text : Abbrev.goal -> string
  val test_validate_goal : bool -> bool -> string -> unit
  val test_goal_snapshot : string -> string
  val test_legacy_validation : (unit -> 'a) -> 'a
val test_v2_encoder :
  ({compatibility:string,schema:string} -> string option) -> state ->
  {wire:string,exact:bool,atoms:int,types:int,terms:int,goals:int,
   bindings:int,documents:int,rows:int,
   descriptors:(string * string * string option) list,term_forms:int list,
   raw_features:int,numeric_features:int}
val test_encode_snapshot_v1 : hhAuthority.witness option -> state -> string
val test_encode_snapshot_v2 : hhAuthority.witness option -> state -> string
val test_encode_retained_v2 : stored -> string
val test_set_v2_probe : (string -> unit) -> unit
val test_v2_retained_rows : stored ->
  ((string * string list) * string list * string * int) list list
val test_v2_projection_rows : stored ->
  ((string * string list) * string list * string * int) list
val test_v2_stamps : stored ->
  (int * (string * string list) * string * int) list
val test_v2_size_parity :
  ({compatibility:string,schema:string} -> string option) -> state -> bool
end
