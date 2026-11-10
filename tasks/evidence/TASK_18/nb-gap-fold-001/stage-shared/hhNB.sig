signature hhNB =
sig
  type document = {identity : string, features : int list}
  type candidate =
    {name : string, identity : string, document : string, pure : bool}
  type observation =
    {document : string, premises : string list, effective : string list,
     active : bool}
  (* Internal adapter seam: exact immutable identity frontends normalize to
     these IDs before the SAME numeric compiler/attachment/scoring engine.
     Resolver callbacks run serially, return only IDs inside their bounds,
     and must be observationally pure over frozen inputs.
     NONE means unknown exact text.
     Fact IDs identify original bindings, independently of score-row aliases.
     Document IDs preserve full raw identities, including feature strings. *)
  type indexed_document = {identity:int,features:int list}
  type indexed_candidate =
    {name:string,identity:int,document:int,pure:bool}
  type indexed_observation =
    {document:int,premises:int list,effective:int list,active:bool}
  type identity_resolver =
    {facts:int,documents:int,fact:string -> int option,
     document:string -> int option}
  type counts = {total : int, frequencies : (int * int) list}
  type counts_row =
    {total : int, frequencies : ((int * int) -> unit) -> unit}
  type score_parts =
    {prior : real, positive : real, absent : real, negative : real,
     total : real}
  (* Internal trusted setup seam: immutable numerics contain no resolver.
     Binding checks the exact frozen identity-domain sizes. *)
  type numeric_core
  val compile_indexed_core_bounded : int ->
    {fact_bound:int,document_bound:int,documents:indexed_document list,
     candidates:indexed_candidate list,observations:indexed_observation list,
     aliases:(int * int) list} -> numeric_core
  type baseline
  val bind_indexed_core : identity_resolver -> numeric_core -> baseline
  type model
  (* All identities are exact, not hashes. Candidate order is preserved.
     Documents and proofs are sets; all complete premises must resolve.
     Each candidate has a 1000-use self prior. Compilation freezes private
     builders; published numeric tables are immutable. Serial identity
     frontends may complete context-owned retryable canonical string memos;
     those callbacks never run in numeric construction/scoring shards.
     Sparse rows use parallel integer vectors and unboxed positive/negative
     RealVector logs independent of DF. Exact total/key/count recipes share
     immutable coefficients; distinct candidates keep their original names,
     identities, order and count views. Current models project each used
     recipe once with current IDF, preserving ascending feature arithmetic.
     All used recipes are scored before pool filtering; repeated rows borrow
     the same request-local score. Immutable diagnostics expand original row
     order. Exact negative prefixes are used only when their observed
     projection mode matches the scoring range's observed IEEE rounding
     mode; unknown/different modes retain the original merge from zero.
     Product code never changes rounding mode. Unchanged raw counts/logs
     remain shared; no incremental-IDF
     rounding correction or retained interning builder.
     Private builders/correction scratch are discarded. Synchronous row
     shards (at most eight and the processor count) use existing parmap_exact
     and join even after startup failure. They access only numeric data. No
     retained
     workers/services or global flag changes. Published tables are read-only. *)
  val compile :
    {documents : document list, candidates : candidate list,
     observations : observation list} -> baseline
  (* Alias keys are captured premise identities and do not alter proof keys. *)
  val compile_with_aliases :
    {documents : document list, candidates : candidate list,
     observations : observation list, aliases : (string * string) list} ->
    baseline
  (* Bound nested numeric shards when the caller already owns other work. *)
  val compile_with_aliases_bounded : int ->
    {documents : document list, candidates : candidate list,
     observations : observation list, aliases : (string * string) list} ->
    baseline
  val compile_indexed_bounded : int ->
    {resolver:identity_resolver,documents:indexed_document list,
     candidates:indexed_candidate list,observations:indexed_observation list,
     aliases:(int * int) list} -> baseline
  (* NONE for an unknown identity; otherwise exact numeric feature-set
     equality. Canonical inputs compare directly with retained vectors. *)
  val document_matches : baseline -> document -> bool option
  val empty : baseline -> model
  (* No numeric baseline mutation or recompilation. Serial frontend lookup
     may complete context-owned identity memos. Proof fields resolve on
     demand during serial eligibility/deduplication: inactive fields, later
     premises after an unresolved premise, and ineligible replay documents
     stay inert. Replay ignores effective; supplied-count corrections use
     it and resolve documents when needed. Delta documents/proofs are
     unioned, not summed. Completed models retain the supplied baseline. *)
  val attach : baseline ->
    {documents : document list, observations : observation list} -> model
  (* Same union, using already accumulated canonical delta counts. Input
     must be the matching unique active observation/document/count views
     from hhLearnDelta after recontext to this library. Avoids replaying
     every repeated observation-feature incidence at large delta sizes. *)
  val attach_counts : baseline ->
    {documents : document list, observations : observation list,
     counts : (string * counts) list} -> model
  (* Same contract as attach_counts, without flattening immutable sparse
     rows. Each frequencies callback synchronously visits the row's counts
     without mutation, once per changed row. Canonical numeric fold buffers
     merge directly into final numeric buffers without slot lookups or key
     sorting. Unordered/duplicate fold inputs seed a private sparse fallback
     from the merged prefix and untouched old suffix; corrections use dense
     scratch. Every cell retains the original sequential addition semantics.
     No diagnostic count list or mutable builder survives attachment.
     As for attach_counts, supplied cells must match the active views; error
     precedence for a malformed row whose producer also raises is unspecified.
     A producer exception aborts attachment without publishing a model. *)
  val attach_count_rows : baseline ->
    {documents : document list, observations : observation list,
     counts : (string * counts_row) list} -> model
  val names : baseline -> string list
  val same_baseline : model * model -> bool
  (* Immutable baseline-only document frequencies, before learned deltas. *)
  val baseline_statistics : baseline ->
    {population : int, frequencies : (int, int) Redblackmap.dict}
  (* Internal opaque-key frontend. Caller comparison must preserve the old
     length-first byte order, and translators retain its lazy demand/error
     contract. Checked keys may return certified integer IDs directly. *)
  type 'id attachment_document = {identity:'id,features:int list}
  type 'id attachment_observation =
    {document:'id,premises:'id list,effective:'id list,active:bool}
  (* Shared exact attachment-domain translator factory. Creation/known and
     unknown maps belong to the caller's bounded temporary workspace. *)
  val attachment_ids_by :
    {compare:'id * 'id -> order,size:'id -> int} ->
    {facts:int,documents:int,fact:'id -> int option,
     document:'id -> int option} ->
    {fact:'id -> int,document:'id -> int}
  val attach_identity_count_rows : baseline ->
    {compare:'id * 'id -> order,fact:'id -> int,document:'id -> int} ->
    {documents:'id attachment_document list,
     observations:'id attachment_observation list,
     counts:('id * counts_row) list} -> model
  (* Internal checked adapter. Fact/document integer domains must be those
     of this exact baseline; unknown identities use distinct IDs beyond its
     bounds. Fact IDs are not candidate slots. The caller owns the opaque
     library/context/generation receipt and complete validation. Same engine
     and union/correction semantics as attach_count_rows; no text resolver. *)
  val attach_indexed_count_rows : baseline ->
    {documents:indexed_document list,observations:indexed_observation list,
     counts:(int * counts_row) list} -> model
  val population : model -> int
  val document_frequency : model -> int -> int option
  val counts : model -> string -> counts option
  val score_parts : model -> (int * real) list -> string ->
    score_parts option
  val scores : model ->
    {pool : string list, goal_features : (int * real) list} ->
    (string * real) list
  (* Scores start with prior + .2 times the ascending current-IDF negative
     sum, apply ascending query corrections, then add the common term LAST.
     Prefix sorting preserves full legacy score-only Listsort runs/merge ties,
     including rounded ties; no epsilon or near-tie exemption.
     Unknown names are omitted. Repeated pool names are retained. *)
  (* For a request already overlapping another selector; same results. *)
  val rank_two_shards : model ->
    {pool : string list, goal_features : (int * real) list, n : int} ->
    string list
  val rank : model ->
    {pool : string list, goal_features : (int * real) list, n : int} ->
    string list
  val test_original_parts : model -> (int * real) list -> string ->
    score_parts option
  val test_unguarded_parts : model -> (int * real) list -> string ->
    score_parts option
end
