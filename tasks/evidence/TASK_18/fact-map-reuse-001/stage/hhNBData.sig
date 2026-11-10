signature hhNBData =
sig
  type library
  (* Explicit requested-method setup. Caller supplies exact captured delta
     context, admitted compact rows in their natural order, and ALL captured
     bindings (including omitted aliases). No candidate recapture/cache here;
     ordinary dependency metadata is resolved in the live captured context. *)
  val make :
    {context : hhLearnDelta.context,
     rows : (string * int list) list,
     facts : (string * Thm.thm) list,
     definitions : string list} -> library
  (* Construct the complete captured population, extracting each binding's
     features once and returning its ordered numeric rows to the caller. *)
  val make_full :
    {context : hhLearnDelta.context, facts : (string * Thm.thm) list,
     definitions : string list} -> library * (string * int list) list
  (* Prepare all HOL-derived inputs serially, then overlap pure numeric
     compilation (bound 6) with acquire IN THE CALLER THREAD. The caller
     serializes HOL/namespace mutation; acquire must not mutate HOL or
     selector caches or retain background work. Every started branch joins
     before return/failure; a worker error precedes a caller error, following
     smlParallel.fork_join. Fork startup failure does not demand acquire.
     Context freshness is checked after the join; publication remains the
     caller's responsibility. make_full retains its original demand/error
     order. *)
  val make_full_acquiring :
    {context : hhLearnDelta.context, facts : (string * Thm.thm) list,
     definitions : string list} -> (hhLearnDelta.context -> 'a) ->
    (library * (string * int list) list) * 'a
  (* Internal already-read FILE restore. Authority is a caller-only deferred
     outcome. Worker inputs contain explicit Context/goals and numerics only;
     decoder, metadata, Susps and resolver binding stay on the caller. Both
     outcomes join before staged errors/freshness checks and publication. *)
  val make_full_restoring :
    {context:hhLearnDelta.context,facts:(string * Thm.thm) list,
     definitions:string list} ->
    {bytes:string,authority:CapturedSetupAuthority.witness option Exn.result} ->
    (library * (string * int list) list) * hhLearnDelta.stored
  (* The equivalence predicate is a trusted caller-supplied witness and must
     not ignore relevant changes. Production uses only the private service
     token comparison, with context/payload mutation serialized. Preserves
     the descriptor and invalidates compact resolver closures. *)
  val rebase_reserved :
    {before : Context.t, after : Context.t,
     equivalent : Context.t -> Context.t -> bool} -> bool
  val rebase_current : (Context.t -> Context.t -> bool) -> bool
  (* Explicit rows, validated against the current complete capture. *)
  val make_current : (string * int list) list -> library
  val context : library -> hhLearnDelta.context
  val baseline : library -> hhNB.baseline
  val facts : library -> (string * Thm.thm) list
  (* Resolve ordinary public dependencies in original first-binding order.
     Caller must check the captured context and serialize mutation. *)
  val dependencies : library -> string -> string list option
  val empty : library -> hhNB.model
  val attach : library -> hhLearnDelta.state -> hhNB.model
  (* Reserve a shared session context for the supplied captured bindings.
     The caller verifies each live name-to-theorem binding and serializes HOL
     mutation. No shared descriptor is published until commit succeeds.
     Commit checks the original context, namespace and generation again;
     abandon the closure after any acquisition or model-construction failure. *)
  val reserve_context :
    {compatibility : string, schema : string,
     facts : (string * Thm.thm) list} ->
    hhLearnDelta.context * (unit -> unit)
  (* Convenience requested-only capture; descriptor/schema are caller-owned.
     It captures compact rows, aliases, ordinary definition/dependency
     metadata and a matching delta context. No automatic restore/learning. *)
  (* Diagnostic number of requested captures; reading it initializes nothing. *)
  val capture_count : unit -> IntInf.int
  (* Weak snapshot keys have bounded strong binding witnesses. Entries whose
     keys die are pruned on the next lookup/publication. Capacity failure is
     explicit and preserves the prior reservation and learned state. Name
     bytes and binding counts bound metadata, not theorem graph RSS. *)
  val revision_limits : {views : int, bindings : int, name_bytes : int}
  val revision_capacity :
    {views : int, bindings : int, name_bytes : int} -> bool
  val revision_usage : unit -> {views : int, bindings : int, name_bytes : int}
  val capture : {compatibility : string, schema : string} ->
    library * (string list -> (string * Thm.thm) list)
  (* A fresh capture prepares all HOL-derived inputs in the caller, then
     overlaps numeric compilation with acquisition in the caller. The caller
     serializes theory/namespace mutation; acquire and complete must not
     mutate HOL or selector caches or retain background work. Both branches
     finish and freshness is checked before the completed capture is cached. *)
  val initialize : {compatibility : string, schema : string} ->
    (hhLearnDelta.context -> hhLearnDelta.state) ->
    (library -> hhLearnDelta.state -> 'a) ->
    (library * (string list -> (string * Thm.thm) list)) *
      hhLearnDelta.state * 'a
end
