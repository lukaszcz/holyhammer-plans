(* Public instance uses the runtime thread launcher. *)
structure hhSchedule :> hhSchedule =
  hhScheduleCore (val fork = Thread.fork
                  val on_running = fn () => ()
                  val on_cleanup = fn () => ()
                  val reconstruct = hhReconstruct.hh_reconstruct_with_limits
                  val reconstruct_named =
                    hhReconstruct.hh_reconstruct_named_with_limits)
