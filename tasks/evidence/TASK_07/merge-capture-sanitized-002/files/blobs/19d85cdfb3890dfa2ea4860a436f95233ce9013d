signature hhPreparation =
sig
  (* Preparation only: bounded workers, ordered results, joined on every exit.
     Work must consume immutable captured inputs, never ambient contexts. *)
  val map : int -> ('a -> 'b) -> 'a list -> 'b list
  (* Short resource acquisition/ownership registration. Restore interrupts
     afterward while retaining the first operation exception. *)
  val register : (unit -> 'a) -> 'a
end
