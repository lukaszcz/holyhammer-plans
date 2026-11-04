signature hhStature =
sig
  type stature =
    {simp : bool, local_ : bool, def : bool, induction : bool}
  type statures
  type induction_concls

  (* A worker receives these rows from a captured source.  In particular,
     it must not rediscover DB classes or definition registrations through
     the live context while constructing statures. *)
  type captured_fact =
    {thmid : string, conclusion : Term.term, definition : bool}

  val simp_thmids_of_deltas : ThmSetData.setdelta list -> string list
  val induction_concls_of : Thm.thm list -> induction_concls
  val induction_by_concl : induction_concls -> Term.term -> bool
  val induction_by_shape : string -> Term.term -> bool

  val create_statures_for : string -> statures
  val create_statures : unit -> statures
  val make_statures :
    {current_theory : string,
     simp_thmids : string list,
     definition_thmids : string list,
     induction_conclusions : Term.term list,
     facts : captured_fact list} -> statures
  val create_statures_from_captured :
    {current_theory : string,
     simp_thmids : string list,
     definition_thmids : string list,
     induction_conclusions : Term.term list,
     facts : captured_fact list} -> statures
  (* Capture simp, definition, and datatype induction metadata from one
     immutable logical context; no live database is consulted.  BasicProvers
     must be initialized before this context is captured, so the simp
     metadata provider and theory-data codecs belong to the snapshot. *)
  val create_statures_from_context : Context.t ->
    {current_theory : string, facts : captured_fact list} -> statures
  (* Captured inventory constructor.  NONE retains metadata from every
     supplied loaded theory and gives no local stature.  SOME retains the
     target ancestry scope and ignores facts outside it.  All metadata is
     read from the supplied immutable context, never from live state.
     The same provider-ready snapshot precondition applies here. *)
  val create_statures_from_inventory : Context.t ->
    {current_theory : string option, theories : string list,
     facts : captured_fact list} -> statures
  val stature_of : statures -> string -> stature
end
