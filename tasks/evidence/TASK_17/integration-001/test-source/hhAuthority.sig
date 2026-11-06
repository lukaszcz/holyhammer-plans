signature hhAuthority =
sig
  type witness
  type recorder
  val fixture_recorder : unit -> recorder
  val namespace_generation : unit -> IntInf.int option
  val fixture_enter : string * PolyML.NameSpace.Values.value -> unit
  val capture : recorder ->
    {compatibility:string, schema:string} -> witness option
  val fixture : string -> witness
  val descriptor : witness -> string option
  val certify : witness ->
    {compatibility : string, schema : string, witness : string} -> bool
end
