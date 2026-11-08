(* poly-init.ML - Poly/ML Bootstrap Initialization
   ===============================================

   This file provides early bootstrap initialization for Poly/ML builds.
   It loads compatibility shims and core infrastructure before the main
   HOL sources can be compiled:

   - Moscow ML compatibility layer (Mosml.sml, Binarymap, Binaryset, Listsort)
   - Path database (holpathdb)
   - Compiler-specific hooks (CompilerSpecific.ML)
   - System interface (Systeml)

   This is one of the first files loaded during HOL build and is used
   before the full kernel is available.
*)

(* this is an -*- sml -*- file *)

val _ = use "poly/Mosml.sml";
val _ = use "poly/Binarymap.sig";
val _ = use "poly/Binarymap.sml";
val _ = use "poly/Binaryset.sig";
val _ = use "poly/Binaryset.sml";
val _ = use "poly/Listsort.sig";
val _ = use "poly/Listsort.sml";
val _ = use "../src/portableML/DString.sig";
val _ = use "../src/portableML/DString.sml";
val _ = use "../src/portableML/DArray.sig";
val _ = use "../src/portableML/DArray.sml";
val _ = use "../tools/Holmake/toml/TOMLerror.sml";
val _ = use "../tools/Holmake/toml/TOMLvalue_dtype.sml";
val _ = use "../tools/Holmake/toml/TOMLvalue.sig";
val _ = use "../tools/Holmake/toml/TOMLvalue.sml";
val _ = use "../tools/Holmake/toml/parseTOMLUtil.sml";
val _ = use "../tools/Holmake/toml/parseTOMLFunctor.sml";
val _ = use "../tools/Holmake/toml/parseTOML.sml";
val _ = use "../tools/Holmake/toml/TOML.sig";
val _ = use "../tools/Holmake/toml/TOML.sml";
val _ = use "../tools/Holmake/hfs/holpathdb.sig";
val _ = use "../tools/Holmake/hfs/holpathdb.sml";
val _ = use "../tools-poly/Holmake/CompilerSpecific.ML";
val _ = use "../tools/Holmake/Systeml.sig";
val _ = use "../tools/Holmake/Systeml.sml";

(* Heap launchers load this bootstrap before they load a saved state.  Keep
   the lifecycle registry here so both compiled hol and generated launchers
   address the same parent object across loadState. *)
datatype 'a result = Result of 'a | Raised of exn
fun benchmark_uninterruptible action =
  let
    val original = Thread.Thread.getAttributes ()
    fun interrupt (Thread.Thread.InterruptState _) = true
      | interrupt _ = false
    val deferred = Thread.Thread.InterruptState
      Thread.Thread.InterruptDefer ::
      List.filter (not o interrupt) original
    (* AsyncOnce prevents a second delivery while the exception handler
       restores the deferred state.  It preserves normal interruptibility. *)
    fun safe (Thread.Thread.InterruptState
        Thread.Thread.InterruptAsynch) =
          Thread.Thread.InterruptState Thread.Thread.InterruptAsynchOnce
      | safe attr = attr
    val restored = map safe original
    fun release (Result value) = value
      | release (Raised exn) = PolyML.Exception.reraise exn
    fun restore f =
      let val result =
            ((Thread.Thread.setAttributes restored;
              let val value = f ()
                  val _ = Thread.Thread.setAttributes deferred
              in Result value end)
             handle exn =>
               (Thread.Thread.setAttributes deferred; Raised exn))
      in release result end
    val result = ((Thread.Thread.setAttributes deferred;
                   Result (action restore)) handle exn => Raised exn)
    val _ = Thread.Thread.setAttributes original
  in release result end

(* Linux/glibc 64-bit ABI. Both roles use these same retained bytes.
   Timer in upstream Poly/ML 5.9.2 uses gettimeofday, so use the POSIX clock
   directly. The libc, ABI and actual call are qualification dependencies. *)
structure hhPostColdMonotonic =
struct
  val timespec_type = Foreign.cStruct2 (Foreign.cLong,Foreign.cLong)
  val _ = if SysWord.wordSize=64 andalso
    #size (#ctype (Foreign.breakConversion Foreign.cLong))=0w8 andalso
    #size (#ctype (Foreign.breakConversion Foreign.cInt))=0w4 andalso
    #size (#ctype (Foreign.breakConversion timespec_type))=0w16 then ()
    else raise Fail "post-cold clock requires Linux glibc 64-bit ABI"
  val clock_gettime = Foreign.buildCall2
    (Foreign.getSymbol (Foreign.loadLibrary "libc.so.6") "clock_gettime",
     (Foreign.cInt,
      Foreign.cStar timespec_type),
     Foreign.cInt)
  fun now () = let
    val timespec = ref (0,0)
    val result = clock_gettime (1,timespec) (* CLOCK_MONOTONIC on Linux *)
    val (seconds,nanoseconds) = !timespec
  in if result <> 0 orelse seconds < 0 orelse nanoseconds < 0 orelse
        nanoseconds >= 1000000000 then raise Fail "clock_gettime failed"
     else Time.fromNanoseconds
       (IntInf.fromInt seconds * 1000000000 + IntInf.fromInt nanoseconds)
  end
end
structure hhPostColdTimer =
struct
  type real_timer = Time.time
  val startRealTimer = hhPostColdMonotonic.now
  fun checkRealTimer start = Time.- (hhPostColdMonotonic.now (),start)
end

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

structure PolyThread = Thread;
val _ = use "../src/portableML/poly/MLHeapLifecycle.sig";
val _ = use "../src/portableML/poly/MLHeapLifecycle.sml";

val polyInitStatus = 1;
