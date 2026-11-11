signature CapturedSetupFeature =
sig

  include Abbrev

  type fea = int list
  type symfreq = (int, int) Redblackmap.dict
  type symweight = (int, real) Redblackmap.dict

  val fea_compare : fea * fea -> order

  (* set flag to false for constant features and to
     true for subterms features *)
  val sfea_of_term : bool -> term -> string list
  val sfea_of_goal : bool -> goal -> string list

  (* Captured extraction uses only the supplied immutable logical context.
     The witness lists every fresh-name membership answer on which binder
     opening depended; it can be checked against another captured context
     without installing either context globally.  The fingerprint is a
     versioned, exact, binder-preserving encoding of the feature input. *)
  type captured
  val sfea_of_goal_in_with_checkpoint :
    (unit -> unit) -> Context.t -> bool -> goal -> captured
  val sfea_of_goal_in : Context.t -> bool -> goal -> captured
  val captured_sfea : captured -> string list
  val captured_witness : captured -> (string * bool) list
  val captured_mode : captured -> bool
  val captured_extractor : captured -> string
  val captured_fingerprint : captured -> string
  val witness_valid_in_with_checkpoint : (unit -> unit) -> Context.t ->
    (string * bool) list -> bool
  val witness_valid_in : Context.t -> (string * bool) list -> bool

  val feature_extractor_schema : string
  val raw_format_schema : string
  (* This encodes the exact goal input only.  [captured_fingerprint] also
     frames the extractor descriptor, including the extraction mode. *)
  val feature_input_fingerprint_with_checkpoint : (unit -> unit) ->
    goal -> string
  val feature_input_fingerprint : goal -> string
  val feature_variant_input_with_checkpoint : (unit -> unit) -> bool ->
    goal -> {extractor : string, input : string}
  val feature_variant_input : bool -> goal ->
    {extractor : string, input : string}

  val fea_of_term : bool -> term -> fea
  val fea_of_term_mod : int -> bool -> term -> fea
  val fea_of_goal : bool -> goal -> fea
  (* Extract against an immutable context without constructing persistence
     witnesses or fingerprints. Callers must retain and validate that
     context. *)
  (* Uncached strings-only variant for the same explicit-context traversal;
     no persistence fingerprint, witness, cache or ambient binder opener. *)
  val sfea_strings_of_goal_in : Context.t -> bool -> goal -> string list
  val fea_of_goal_in : Context.t -> bool -> goal -> fea

  (* Cache entries are keyed by exact input syntax and validated against the
     captured context's fresh-name decisions. Concurrent cache operations are
     synchronized; clean does not fence an already-running computation. *)
  val clean_goalsubfea_cache : unit -> unit
  val clean_goalcfea_cache : unit -> unit
  val fea_of_goal_cached_in : Context.t -> bool -> goal ->
    fea * (string * bool) list
  val fea_of_goal_cached : bool -> goal -> fea

  (* tfidf *)
  val learn_tfidf : ('a * fea) list -> symweight
  val learn_tfidf_symfreq :int -> int list -> symfreq -> symweight
  val learn_tfidf_symfreq_nofilter : int -> symfreq -> symweight


end
