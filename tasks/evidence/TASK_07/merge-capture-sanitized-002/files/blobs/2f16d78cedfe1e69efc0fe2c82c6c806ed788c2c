signature hhCanonicalStream =
sig
  type cursor = {next : unit -> string option, close : unit -> unit}
  (* Fill the requested length unless the current stream truly ends. Empty
     chunks are skipped. Equality is independent of producer chunk bounds. *)
  val comparing_reader_with_checkpoint : (unit -> unit) ->
    {current : cursor, expected : cursor} ->
    {read : unit * int -> Word8Vector.vector * unit,
     complete : unit -> bool, bytes : unit -> IntInf.int}
  (* Both factories and cursors are owned and closed on every exit. Hashing
     consumes current bytes in the same traversal as exact comparison. NONE
     means an internal byte/length mismatch. Collaborator exceptions
     propagate unchanged. *)
  val same_digest_with_checkpoint : (unit -> unit) ->
    {current : unit -> cursor, expected : unit -> cursor} ->
    {digest : string, bytes : IntInf.int} option
  val digest_with_checkpoint : (unit -> unit) ->
    (unit -> cursor) -> {digest : string, bytes : IntInf.int}
  val equal_with_checkpoint : (unit -> unit) ->
    {current : unit -> cursor, expected : unit -> cursor} -> bool
end
