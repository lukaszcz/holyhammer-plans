functor hhDeltaIOFn
  (Hooks : sig
     val checkpoint : string -> unit
     val write : Posix.IO.file_desc * Word8VectorSlice.slice -> int
   end) :> hhDeltaIO =
struct

datatype cause = Io of string | Format of string | Unsupported of string
               | Limit of string | Interrupted
type error = {stage : string, cause : cause,
              owned_temporary : string option, cleanup_error : cause option}
datatype save_result = Saved of {bytes : int}
                     | NotPublished of error
                     | PublishedUncertain of error
datatype load_result = Missing | Loaded of string | LoadError of error

val wire_limit = 285212672
val chunk = 65536
exception Failure of cause

fun cause error =
  if Exn.is_interrupt error then Interrupted else
  case error of
      Failure why => why
    | Size => Limit "Resources"
    | Overflow => Limit "Resources"
    | _ => if General.exnName error = "OutOfMemory" then Limit "Resources"
           else Io (General.exnMessage error)

fun missing (OS.SysErr (_, SOME code)) = code = Posix.Error.noent
  | missing _ = false

(* Resource ownership changes only with interrupts masked. A close is never
   retried: on Linux an error may still have consumed the descriptor. *)
fun close owned =
  case !owned of NONE => ()
    | SOME fd => (owned := NONE; Posix.IO.close fd)
fun close_quiet owned = close owned handle _ => ()

fun with_mask action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts action

(* fd is owned by this scope. Blocking read work may be interrupted, but
   acquisition, descriptor bookkeeping, and retirement cannot be separated. *)
fun read_file {path, limit, step, restore} =
  let
    val owned = ref NONE
    fun work () =
      let
        val _ = step "open"
        (* Nonblocking open avoids hanging on a FIFO before fstat rejects it.
           The trusted-directory contract excludes adversarial path races. *)
        val fd = Posix.FileSys.openf (path, Posix.FileSys.O_RDONLY,
          Posix.FileSys.O.flags [Posix.FileSys.O.nonblock])
        val _ = owned := SOME fd
        val _ = step "stat"
        val stat = Posix.FileSys.fstat fd
        val _ = if Posix.FileSys.ST.isReg stat then ()
                else raise Failure (Io "Not a regular file")
        val size = Posix.FileSys.ST.size stat
        val _ = if size <= Position.fromInt limit then ()
                else raise Failure (Limit "WireBytes")
        fun loop total pieces =
          let
            val _ = step "read"
            (* One extra byte detects growth without an unbounded inputAll.
               At most limit+1 bytes are ever read, in bounded chunks. *)
            val count = Int.min (chunk, limit - total + 1)
            val data = restore (fn () => Posix.IO.readVec (fd, count))
            val n = Word8Vector.length data
          in
            if n = 0 then String.concat (List.rev pieces)
            else if n > limit - total then
              raise Failure (Limit "WireBytes")
            else loop (total + n) (Byte.bytesToString data :: pieces)
          end
        val bytes = loop 0 []
        val _ = step "close"
        val _ = close owned
      in bytes end
  in work () handle error => (close_quiet owned; raise error) end

fun coarse_load {path, max_bytes} = with_mask (fn original =>
  let
    val stage = ref "input"
    fun step s = (stage := "read." ^ s; Hooks.checkpoint (!stage))
    fun restore f = Thread_Attributes.with_attributes original (fn _ => f ())
    fun work () =
      if max_bytes < 0 orelse max_bytes > wire_limit then
        raise Failure (Limit "WireBytes")
      else Loaded (read_file
        {path = path, limit = max_bytes, step = step, restore = restore})
  in
    work () handle error =>
      if !stage = "read.open" andalso missing error then Missing
      else LoadError {stage = !stage, cause = cause error,
                      owned_temporary = NONE, cleanup_error = NONE}
  end)

fun load args = hhRestoreCoarse.run "outer-io"
  (fn () => coarse_load args)

val temporary_lock = Lock.new "hhDeltaIO.temporary"
val temporary_counter = ref (0 : IntInf.int)
fun temporary_name path = Lock.synchronized temporary_lock (fn () =>
  let
    val next = !temporary_counter + 1
    val _ = temporary_counter := next
  in path ^ ".tmp." ^ Portable.unique_tmp_suffix () ^ "." ^
     IntInf.toString next
  end)

fun save_with_completion {path, bytes, validate} complete =
  with_mask (fn original =>
  let
    val stage = ref "input"
    val published = ref false
    val temporary = ref NONE
    val output = ref NONE
    val sync_fd = ref NONE
    fun restore f = Thread_Attributes.with_attributes original (fn _ => f ())
    fun step s = (stage := s; Hooks.checkpoint s)
    (* step itself stays masked, so a test can place a pending asynchronous
       interrupt at the publication boundary without interrupting bookkeeping.
       Before publication interruptible work explicitly restores attributes. *)
    fun create 0 = raise Failure (Io "Temporary collision retry limit")
      | create retries =
          let
            val name = temporary_name path
            val _ = step "create"
            val fd = SOME (Posix.FileSys.createf
              (name, Posix.FileSys.O_WRONLY,
               Posix.FileSys.O.flags [Posix.FileSys.O.excl],
               Posix.FileSys.S.flags
                 [Posix.FileSys.S.irusr, Posix.FileSys.S.iwusr]))
              handle error as OS.SysErr (_, SOME code) =>
                if code = Posix.Error.exist then NONE else raise error
          in
            case fd of
                NONE => create (retries - 1)
              | SOME fd =>
                  (temporary := SOME name; output := SOME fd; (name, fd))
          end
    fun write_all fd =
      let
        (* Byte.stringToBytes is a representation conversion, not a mutable
           caller buffer; bytes remains the exact acknowledged snapshot. *)
        val data = Byte.stringToBytes bytes
        val length = Word8Vector.length data
        fun loop offset =
          if offset = length then () else
          let
            val _ = step "write"
            val count = Int.min (chunk, length - offset)
            val slice = Word8VectorSlice.slice (data, offset, SOME count)
            val n = restore (fn () => Hooks.write (fd, slice))
            val _ = if n > 0 andalso n <= count then ()
                    else raise Failure (Io "Invalid/zero-length write")
          in loop (offset + n) end
      in loop 0 end
    fun sync prefix target interruptible =
      let
        val _ = step (prefix ^ ".open")
        val fd = Posix.FileSys.openf (target, Posix.FileSys.O_RDONLY,
          Posix.FileSys.O.flags [Posix.FileSys.O.nonblock])
        val _ = sync_fd := SOME fd
        val _ = step (prefix ^ ".sync")
        val _ = if interruptible then restore (fn () => Posix.IO.fsync fd)
                else Posix.IO.fsync fd
        val _ = step (prefix ^ ".close")
      in close sync_fd end
    fun cleanup () =
      let
        val first = ref NONE
        fun attempt f = f () handle error =>
          if Option.isSome (!first) then () else first := SOME (cause error)
        val _ = attempt (fn () => close output)
        val _ = attempt (fn () => close sync_fd)
        val _ = case !temporary of NONE => ()
          | SOME name => attempt (fn () =>
              (Hooks.checkpoint "cleanup";
               OS.FileSys.remove name; temporary := NONE))
      in !first end
    fun work () =
      let
        val _ = step "input"
        val _ = if String.size bytes <= wire_limit then ()
                else raise Failure (Limit "WireBytes")
        val _ = step "target.stat"
        val target = SOME (Posix.FileSys.lstat path)
          handle error => if missing error then NONE else raise error
        val _ = case target of NONE => ()
                  | SOME stat =>
                    if Posix.FileSys.ST.isReg stat then ()
                    else raise Failure (Io "Target is not a regular file")
        val (name, fd) = create 32
        val _ = write_all fd
        (* Unbuffered POSIX writes need no separate userspace flush. Close
           first, then reopen/sync the completed regular file. *)
        val _ = step "close-write"
        val _ = close output
        val _ = sync "file-sync" name true
        val actual = read_file {path = name, limit = String.size bytes,
          step = fn s => step ("read-back." ^ s), restore = restore}
        val _ = step "validate"
        val _ = if actual = bytes then ()
                else raise Failure (Format "Read-back differs from snapshot")
        val validation = restore (fn () => validate actual)
          handle error =>
            if Exn.is_interrupt error then raise error
            else (case error of
                Size => raise Failure (Limit "Resources")
              | Overflow => raise Failure (Limit "Resources")
              | _ => if General.exnName error = "OutOfMemory" then
                  raise Failure (Limit "Resources")
                else raise Failure (Format (General.exnMessage error)))
        val _ = case validation of NONE => ()
                  | SOME why => raise Failure why
        val _ = step "before-rename"
        (* Deliver prepublication cancellation before entering the irreversible
           phase. No restored attributes/interrupt points below this line. *)
        val _ = restore (fn () => Thread.testInterrupt ())
        val _ = step "rename"
        val _ = OS.FileSys.rename {old = name, new = path}
        val _ = published := true
        val _ = temporary := NONE
        val _ = step "after-rename"
        val parent = case OS.Path.dir path of "" => "." | dir => dir
        val _ = sync "directory" parent false
        val _ = step "complete"
      in Saved {bytes = String.size bytes} end
  in
    let val outcome = work () handle error =>
      let
        val failed_stage = !stage
        val why = cause error
        val cleanup_error = cleanup ()
        val detail = {stage = failed_stage, cause = why,
                      owned_temporary = !temporary,
                      cleanup_error = cleanup_error}
      in if !published then PublishedUncertain detail
         else NotPublished detail
      end
        val completion_error =
          (complete outcome; NONE) handle error => SOME error
    in {outcome = outcome, completion_error = completion_error} end
  end)

fun save args = #outcome (save_with_completion args (fn _ => ()))

end

structure hhDeltaIO :> hhDeltaIO = hhDeltaIOFn
  (struct
     fun checkpoint _ = ()
     val write = Posix.IO.writeVec
   end)
