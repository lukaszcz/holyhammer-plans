(* Request-independent data for the composite MaSh selector. *)
signature hhMash =
sig
  type context
  val make :
    {data : mlThmData.thmdata, facts : (string * Thm.thm) list,
     statures : hhStature.statures, known : string list,
     dependencies : string -> string list option} -> context
  type partial
  val numeric : context -> hhNB.model -> {features : int list, n : int} ->
    partial
  val numeric_paired : context -> hhNB.model ->
    {features : int list, n : int} -> partial
  val finish_with : (int -> real) -> context -> partial ->
    {ranking : string list, unknown : string list}
  val finish : context -> partial ->
    {ranking : string list, unknown : string list}
  val rank : context -> hhNB.model -> {goal : Abbrev.goal, n : int} ->
    string list
  val admitted : context -> string -> bool
  (* Finished standalone MaSh result and its remaining unknowns.  The
     features must be the ordinary integer features of the supplied goal. *)
  val details_with : (int -> real) -> context -> hhNB.model ->
    {features : int list, n : int} ->
    {ranking : string list, unknown : string list}
  val details : context -> hhNB.model -> {features : int list, n : int} ->
    {ranking : string list, unknown : string list}
  val mesh_with : (int -> real) -> context ->
    {n : int, mepo : string list, mash : string list, unknown : string list} ->
    string list
  val mesh : context -> {n : int, mepo : string list, mash : string list,
                         unknown : string list} -> string list
end
