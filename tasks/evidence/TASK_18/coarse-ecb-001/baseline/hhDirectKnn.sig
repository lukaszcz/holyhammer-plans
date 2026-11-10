signature hhDirectKnn =
sig
  include Abbrev
  (* Callers serialize HOL and namespace mutation throughout an invocation. *)
  val capture : unit ->
    mlThmData.thmdata * (string list -> (string * thm) list) *
    (unit -> unit)
  (* The token only exposes checked operations; callers still serialize
     HOL and namespace mutation throughout an invocation. *)
  type checked_resolver
  val capture_checked : unit -> mlThmData.thmdata * checked_resolver *
    (unit -> unit)
  (* Same admission/order and checked bindings, without feature extraction,
     TF-IDF construction or publication of a kNN view. *)
  val capture_names_checked : unit -> string list * checked_resolver *
    (unit -> unit)
  val checked_fresh : checked_resolver -> unit
  (* Membership in the captured binding index, not current name lookup. *)
  val checked_present : checked_resolver -> string list -> bool list
  val checked_resolve : checked_resolver -> string list -> (string * thm) list
  val rank : mlThmData.thmdata -> goal -> int -> string list
end
