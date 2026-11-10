signature hhMesh =
sig
  type scored_facts = (string * real) list
  type mesh_channel = real * (scored_facts * string list)
  type fact_eq = string * string -> bool
  datatype key = Name of string | Conclusion of Term.term
  val key_compare : key * key -> order

  (* Name equality first; otherwise alpha-equivalent CONCLUSIONS only.
     The injected lookup owns resolution. No theorem/DB access or cache. *)
  val conclusion_equivalence : (string -> Term.term option) -> fact_eq

  val steep_weight : int -> real
  (* Lazily memoize nonnegative ranks for one request. *)
  val memo_weights : (int -> real) -> int -> real
  val new_steep_weights : unit -> int -> real
  val smooth_weight : int -> real
  val weight_facts : (int -> real) -> 'a list -> ('a * real) list
  val weight_facts_steeply : 'a list -> ('a * real) list
  val weight_facts_smoothly : 'a list -> ('a * real) list
  val average : real list -> real
  val normalize_scores : int -> scored_facts -> scored_facts
  val scaled_average : real list -> int

  (* Normalize by the top-N mean, ceil the scaled sum BEFORE integer
     division by participating channels, then break ties by reverse
     first-insertion order. Unknowns abstain; known omissions score zero.
     The single-channel branch instead appends unknowns, then deduplicates
     after truncation (no refill). Inputs retain legacy zero-mean behavior. *)
  val mesh_facts_by : fact_eq -> int -> mesh_channel list -> string list
  val mesh_facts : int -> mesh_channel list -> string list
  (* key equality must be exactly the intended equivalence relation. *)
  val mesh_facts_keyed : (string -> key) -> int -> mesh_channel list ->
    string list
  (* Total, pure keys only; request-local candidate cells and key reuse. *)
  val mesh_facts_keyed_pure : (string -> key) -> int -> mesh_channel list ->
    string list
  val merge_mash_channels_keyed : (string -> key) ->
    {max_facts : int, suggestions : string list, facts : string list,
     chained : string list, unknown : string list} ->
    string list * string list
  (* Optimized only for total, pure key functions. *)
  val merge_mash_channels_keyed_pure_with : (int -> real) -> (string -> key) ->
    {max_facts : int, suggestions : string list, facts : string list,
     chained : string list, unknown : string list} ->
    string list * string list
  val merge_mash_channels_keyed_pure : (string -> key) ->
    {max_facts : int, suggestions : string list, facts : string list,
     chained : string list, unknown : string list} ->
    string list * string list
  val merge_mash_channels_by : fact_eq ->
    {max_facts : int, suggestions : string list, facts : string list,
     chained : string list, unknown : string list} ->
    string list * string list
  val merge_mash_channels :
    {max_facts : int, suggestions : string list, facts : string list,
     chained : string list, unknown : string list} ->
    string list * string list

  (* One-hop expansion, prediction then admitted dependencies in supplied
     order. Deduplicate by NAME, not conclusion, before truncation. *)
  val add_thmdep_if : (string -> bool) ->
    (string -> string list option) -> int -> string list -> string list
  val add_thmdep : (string -> string list option) -> string list -> int ->
    string list -> string list
  val over_request : int -> int
  val exclude_and_take : ('a -> bool) -> int -> 'a list -> 'a list
  val finish : (string -> bool) -> int -> string list -> string list

  (* Both legs must already be finished (induction exclusion and refill).
     unknown is the remaining MaSh unknown list, not its initial inventory.
     This function neither requests predictions nor expands dependencies. *)
  val mesh : fact_eq ->
    {max_facts : int, mepo : string list, mash : string list,
     unknown : string list} -> string list
end
