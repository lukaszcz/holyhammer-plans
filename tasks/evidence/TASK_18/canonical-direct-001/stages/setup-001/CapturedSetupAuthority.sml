structure CapturedSetupAuthority :> CapturedSetupAuthority =
struct
  datatype witness = W of string
  type recorder = unit
  val generation = ref (0 : IntInf.int)
  val pending = ref (NONE : bool ref option)
  type namespace_fence = IntInf.int * bool ref option
  fun capture_namespace_fence () = SOME (!generation,!pending)
  fun namespace_fence_current (saved,marker) = saved = !generation andalso
    not (Option.isSome (!pending)) andalso
    (case marker of NONE => true | SOME committed => !committed)
  fun namespace_fence_extendable (fence as (saved,marker)) =
    namespace_fence_current fence orelse
    (saved = !generation andalso case (marker,!pending) of
       (NONE,SOME _) => true
     | (SOME a,SOME b) => !a orelse PolyML.pointerEq (a,b)
     | _ => false)
  fun fixture_begin () = pending := SOME (ref false)
  fun fixture_commit () = case !pending of NONE => raise Fail "no command"
    | SOME marker => (marker := true; pending := NONE)
  fun namespace_generation () = SOME (!generation)
  fun fixture_enter binding =
    (#enterVal PolyML.globalNameSpace binding; generation := !generation + 1)
  fun fixture_recorder () = ()
  fun capture () _ = SOME (W "first")
  fun fixture s = W s
  fun descriptor (W s) = SOME s
  fun certify (W "interrupt") _ = raise Interrupt
    | certify (W "deny") _ = false
    | certify (W "old-only")
        ({compatibility,witness,...} :
         {compatibility:string, schema:string, witness:string}) =
          compatibility = "old-session" andalso witness = "first"
    | certify (W _) ({witness,...} :
      {compatibility:string, schema:string, witness:string}) =
        witness = "first" orelse witness = "second"
end
