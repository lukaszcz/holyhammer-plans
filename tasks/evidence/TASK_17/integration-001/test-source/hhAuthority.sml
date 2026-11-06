structure hhAuthority :> hhAuthority =
struct
  datatype witness = W of string
  type recorder = unit
  val generation = ref (0 : IntInf.int)
  fun namespace_generation () = SOME (!generation)
  fun fixture_enter binding =
    (#enterVal PolyML.globalNameSpace binding; generation := !generation + 1)
  fun fixture_recorder () = ()
  fun capture () _ = SOME (W "first")
  fun fixture s = W s
  fun descriptor (W s) = SOME s
  fun certify (W "interrupt") _ = raise Interrupt
    | certify (W "deny") _ = false
    | certify (W _) ({witness,...} :
      {compatibility:string, schema:string, witness:string}) =
        witness = "first" orelse witness = "second"
end
