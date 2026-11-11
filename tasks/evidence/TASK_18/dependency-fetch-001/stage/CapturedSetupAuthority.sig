signature CapturedSetupAuthority =
sig
  type witness
  type recorder
  val fixture_recorder : unit -> recorder
  type namespace_fence
  val capture_namespace_fence : unit -> namespace_fence option
  val namespace_fence_current : namespace_fence -> bool
  val namespace_fence_extendable : namespace_fence -> bool
  val fixture_available : bool -> unit
  val fixture_dirty : bool -> unit
  val fixture_checks : unit -> int
  val fixture_reset_checks : unit -> unit
  val fixture_check_probe : (unit -> unit) -> unit
  val fixture_begin : unit -> unit
  val fixture_commit : unit -> unit
  val namespace_generation : unit -> IntInf.int option
  val fixture_enter : string * PolyML.NameSpace.Values.value -> unit
  val capture : recorder -> {compatibility:string, schema:string} ->
    witness option
  val fixture : string -> witness
  val descriptor : witness -> string option
  val certify : witness ->
    {compatibility : string, schema : string, witness : string} -> bool
end
