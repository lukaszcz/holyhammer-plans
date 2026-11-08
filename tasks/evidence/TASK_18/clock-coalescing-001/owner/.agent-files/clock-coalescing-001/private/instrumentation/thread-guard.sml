(* Early shared wrapper, before saving the minimal heap or compiling any
   ordinary theory. threadsTotal increments after a child is scheduled, so
   retain fork handles as well to catch a not-yet-scheduled child. *)
structure hhPostColdNativeThread = Thread
structure Thread =
struct
  open hhPostColdNativeThread
  structure Thread =
  struct
    open hhPostColdNativeThread.Thread
    val benchmark_children = ref ([] : thread list)
    val benchmark_pending = ref 0
    val benchmark_lock = hhPostColdNativeThread.Mutex.mutex ()
    fun benchmark_locked f =
      let val _ = hhPostColdNativeThread.Mutex.lock benchmark_lock
          val result = (SOME (f ()),NONE) handle exn => (NONE,SOME exn)
          val _ = hhPostColdNativeThread.Mutex.unlock benchmark_lock
      in case result of (SOME value,_) => value
        | (_,SOME exn) => PolyML.Exception.reraise exn
        | _ => raise Fail "thread registry invariant" end
    fun fork action =
      (* The root compiler thread cannot test readiness before fork returns.
         Async cleanup uses the same deferred/restored protocol as QUse. *)
      benchmark_uninterruptible (fn restore =>
        let val _ = benchmark_locked (fn () =>
              benchmark_pending := !benchmark_pending + 1)
            val child = restore (fn () =>
              hhPostColdNativeThread.Thread.fork action)
            val _ = benchmark_locked (fn () =>
              (benchmark_children := child :: !benchmark_children;
               benchmark_pending := !benchmark_pending - 1))
        in child end)
    fun benchmark_no_children () = benchmark_uninterruptible (fn _ =>
      benchmark_locked (fn () =>
        let val active = List.filter isActive (!benchmark_children)
        in benchmark_children := active;
           !benchmark_pending=0 andalso null active end))
  end
end
