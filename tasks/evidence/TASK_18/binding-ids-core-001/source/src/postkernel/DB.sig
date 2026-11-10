signature DB =
sig

 type term = Term.term
 type thm = Thm.thm
 datatype theory = datatype DB_dtype.theory
 datatype class = datatype DB_dtype.class
 datatype selector = datatype DB_dtype.selector
 datatype thm_src_location = datatype DB_dtype.thm_src_location
 type data = DB_dtype.data
 type public_data = DB_dtype.public_data
 type data_value = DB_dtype.data_value
 type 'a named = 'a DB_dtype.named
 datatype location = datatype DB_dtype.location
 type hol_type = Type.hol_type
 type thminfo = {private:bool,loc:thm_src_location,class:class}

  val thy         : string -> data list
  (* Immutable bindings owned by the supplied context.  "-" resolves in
     that context.  Historical theorems need freshness checks at live use. *)
  val thy_in      : Context.t -> string -> data list
  (* Bounded complete named-theory inventory, including private entries. *)
  val bounded_thy_in : Context.t -> string -> data list option
  val fetch       : string -> string -> thm
  (* "-" uses the supplied context; without a current theory its error is
     reported by Theory.current_theory_in. *)
  val fetch_in    : Context.t -> string -> string -> thm
  val fetch_knm   : KernelSig.kernelname -> thm
  val lookup      : KernelSig.kernelname -> DB_dtype.data_value option
  val lookup_in   : Context.t -> KernelSig.kernelname ->
                    DB_dtype.data_value option
  (* Process-local identity of an exact DB binding, independent of immutable
     theorem representation. Every replacement mints a new ID, including a
     put of the same value. Exact Context.restore restores the old IDs.
     IDs are opaque ordinary references; they are not portable authority. *)
  type binding_id
  val binding_id_in : Context.t -> KernelSig.kernelname -> binding_id option
  val local_binding_id_in : Context.t -> string -> binding_id option
  val same_binding_id : binding_id * binding_id -> bool
  val thms        : string -> (string * thm) list

  val theorem     : string -> thm
  val definition  : string -> thm
  val axiom       : string -> thm

  val axioms      : string -> (string * thm) list
  val theorems    : string -> (string * thm) list
  val definitions : string -> (string * thm) list
  val find_all    : string -> data list (* includes private theorems *)
  val find        : string -> public_data list
  val find_in     : string -> 'a named list -> 'a named list
  val matchp      : (thm -> bool) -> string list -> public_data list
  val matcher     : (term -> term -> 'a) -> string list -> term ->
                    public_data list
  val match       : string list -> term -> public_data list
  val matches     : term -> thm -> bool
  val apropos     : term -> public_data list
  val apropos_in  : term -> public_data list -> public_data list
  val selectDB    : selector list -> public_data list
  val listDB      : unit -> data list
  val listDB_in   : Context.t -> data list
  val revlookup   : thm -> location list

  val polarity_search : bool -> term -> public_data list

  val store_local : thminfo -> string -> thm -> unit
  val local_thm   : string -> thm option

  (* Experimental serialized lineage. The local inventory is the actual
     context-owned localmap, including private entries and full metadata. *)
  val local_bindings_in : Context.t -> (string * data_value) list
  datatype local_event = NamedPut of string * string * thm * thminfo
    | NamedDelete of string * string
    | LocalPut of string * thm * thminfo
    | Unsupported of string
  type local_journal
  val start_local_journal : unit -> local_journal option
  val cancel_empty_local_journal : local_journal -> bool
  val local_journal_snapshot : local_journal ->
    (IntInf.int * (local_event * IntInf.int) list) option
  (* The same journal and weak-payload failure rules, with committed IDs for
     put events. Retaining an ID cannot retain its weak theorem anchor. *)
  val local_journal_snapshot_with_ids : local_journal ->
    (IntInf.int * ((local_event * binding_id option) * IntInf.int) list) option
  (* Regression only: throw after an update, before journal append. *)
  val test_journal_fail_next : bool -> unit
  (* Regression only: model a weak referent being collected. *)
  val test_journal_forget_first : unit -> bool

  val dest_theory  : string -> theory
  val bindl : string -> (string * thm * thminfo) list -> unit
  (* Reserved for the trusted theory reader. Imported slots are checked
     against its one-read ledger before any portable authority is issued. *)
  val bindl_import : string -> (string * thm * thminfo) list -> unit
  (* Trusted reader receipt: IDs come from the same committed slot update,
     never a later readback that could observe another writer's bindings. *)
  val bindl_import_with_ids : string -> (string * thm * thminfo) list ->
                             (string * binding_id) list

  (* Derived search functions *)
  val find_consts_thy : string list -> hol_type -> term list
  val find_consts : hol_type -> term list

end
