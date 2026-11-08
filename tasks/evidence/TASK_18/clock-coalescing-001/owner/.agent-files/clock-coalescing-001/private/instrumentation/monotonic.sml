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
