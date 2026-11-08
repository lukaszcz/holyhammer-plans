(* Fixture-only readback. Insert inside hhLearnDelta after the stored type and
   helper definitions; no hook constructs a checked row or certificate. *)
fun test_v2_state_rows (State {observations,...}) =
  map (fn (key,e:entry) => let
    val Observation {provenance,incidences,...} = #observation e
  in (key,map #1 (dlist (#provenance e)),provenance,incidences) end)
    (dlist observations)
fun test_v2_retained_rows (Stored {owners,...}) =
  map (fn {part=Codec.Loaded {retained,...},...}:owner =>
    test_v2_state_rows retained) owners
fun test_v2_projection_rows stored =
  test_v2_state_rows (snapshot_projection stored)
fun test_v2_stamps (Stored {stamps,...}) =
  map (fn (_,{owner,source,origin,time}:stamp) =>
    (owner,source,origin,time)) (dlist stamps)
fun test_v2_size_parity witness state = codec_guard Codec.limit (fn () => let
  val wire=Codec.encode_v2 witness state
  val meter=Codec.V2Syntax.new_meter ()
  val arena=Codec.V2Syntax.parse meter {owner=wire,start=0,len=size wire}
  val _ = Codec.V2Syntax.check_layout meter arena
  val materialized=Codec.V2Syntax.materializer meter arena
  val logical=Codec.V2Syntax.logical_size meter arena materialized
in logical=size (Codec.encode witness state) end) ()

(* Fixture signature additions (the parent owns the encoder/probe wrappers):
val test_encode_snapshot_v2 : hhAuthority.witness option -> state -> string
val test_encode_retained_v2 : stored -> string
val test_set_v2_probe : (string -> unit) -> unit
val test_v2_retained_rows : stored ->
  ((string * string list) * string list * string * int) list list
val test_v2_projection_rows : stored ->
  ((string * string list) * string list * string * int) list
val test_v2_stamps : stored ->
  (int * (string * string list) * string * int) list
val test_v2_size_parity :
  ({compatibility:string,schema:string} -> string option) -> state -> bool
*)
