signature hhPosixFS =
sig
  val ensure_directory_with_checkpoint :
    (unit -> unit) -> string -> unit
  val ensure_directory : string -> unit
  val read_text : string -> string
  val sync_path : string -> unit
  type cursor = {next : unit -> string option, close : unit -> unit}
  val write_validated_stream_temp_with_checkpoint : (unit -> unit) ->
    {target : string, source : unit -> cursor,
     validate : string -> unit} -> string
  val write_validated_temp_with_checkpoint : (unit -> unit) ->
    {target : string, contents : string, validate : string -> unit} -> string
  val write_validated_temp :
    {target : string, contents : string, validate : string -> unit} -> string
  val atomic_publish_with_checkpoint : (unit -> unit) ->
    {temporary : string, target : string} -> unit
  val atomic_publish : {temporary : string, target : string} -> unit
  val with_advisory_lock : string -> (unit -> 'a) -> 'a
end
