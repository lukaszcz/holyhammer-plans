structure hhBoundaryBridge =
struct
  val calls = ref 0
  val generation : IntInf.int option ref = ref NONE
  val escaped : hhGlobalObserver.token option ref = ref NONE
  fun complete () =
    (calls := !calls + 1; generation := hhGlobalObserver.namespace_generation ())
  fun fail () =
    (calls := !calls + 1;
     escaped := hhGlobalObserver.capture "boundary_saved";
     raise Fail "callback failure")
  fun interrupt () =
    (calls := !calls + 1;
     escaped := hhGlobalObserver.capture "boundary_saved";
     raise Interrupt)
  fun reenter () = hhGlobalObserver.run "val _ = 1 + 1;"
end
