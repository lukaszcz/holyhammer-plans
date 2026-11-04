(* Test-only fault and barrier controls; never linked into production. *)
structure hhDebugFault =
struct
val lock = Mutex.mutex ()
val mode = ref ""
val reached = ref false
val released = ref false
val acknowledged = ref false
val owner = ref (NONE : Thread.thread option)
fun locked f = (Mutex.lock lock;
  (f () before Mutex.unlock lock)
  handle e => (Mutex.unlock lock; raise e))
fun configure value = locked (fn () =>
  (mode := value; reached := false; released := false; acknowledged := false;
   owner := NONE))
fun seen () = locked (fn () => !reached)
fun ack () = locked (fn () => !acknowledged)
fun release () = locked (fn () => released := true)
fun enable_interrupts () = Thread.setAttributes
  [Thread.InterruptState Thread.InterruptAsynchOnce]
fun interrupt_owner () =
  case locked (fn () => !owner) of
      NONE => raise Fail "writer owner not captured"
    | SOME thread => Thread.interrupt thread
fun active value = locked (fn () => !mode = value)
fun checkpoint value =
  if active value then
    let
      val current = Thread.self ()
      val _ = locked (fn () => (owner := SOME current; reached := true))
      fun wait () = if locked (fn () => !released) then ()
        else (OS.Process.sleep (Time.fromMilliseconds 10); wait ())
    in
      wait () handle Thread.Interrupt =>
        (locked (fn () => acknowledged := true); raise Thread.Interrupt)
    end
  else ()
fun writeVec (fd, slice) =
  if active "writefail" then
    (ignore (Posix.IO.writeVec (fd, Word8VectorSlice.subslice
       (slice, 0, SOME 1))); raise Fail "injected debug write failure")
  else Posix.IO.writeVec (fd, slice)
fun close fd =
  if active "closefail" then
    (Posix.IO.close fd; raise Fail "injected debug close failure")
  else Posix.IO.close fd
end
