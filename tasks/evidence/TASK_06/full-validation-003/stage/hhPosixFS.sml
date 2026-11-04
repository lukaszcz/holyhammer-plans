structure hhPosixFS :> hhPosixFS =
struct

fun ensure_directory_with_checkpoint checkpoint path =
  let val _ = checkpoint () in
    if OS.FileSys.isDir path handle OS.SysErr _ => false then ()
    else
      let val parent = OS.Path.dir path
          val _ = if parent = path orelse parent = "" then ()
                  else ensure_directory_with_checkpoint checkpoint parent
          val _ = checkpoint ()
      in
        OS.FileSys.mkDir path handle error as OS.SysErr _ =>
          if OS.FileSys.isDir path handle OS.SysErr _ => false then ()
          else raise error
      end
  end

fun ensure_directory path =
  ensure_directory_with_checkpoint (fn () => ()) path

fun read_text path =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      fun restore f x = Thread_Attributes.with_attributes original
        (fn _ => f x)
      val input = TextIO.openIn path
      fun close () = TextIO.closeIn input
      val result = restore TextIO.inputAll input
        handle error => (close () handle _ => (); raise error)
      val _ = close ()
    in result end)

fun write_text path contents =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      fun restore f x = Thread_Attributes.with_attributes original
        (fn _ => f x)
      val output = TextIO.openOut path
      fun close () = TextIO.closeOut output
      val _ = restore (fn () =>
        (TextIO.output (output, contents); TextIO.flushOut output)) ()
        handle error => (close () handle _ => (); raise error)
      val _ = close ()
    in () end)

fun sync_path path =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      fun restore f x = Thread_Attributes.with_attributes original
        (fn _ => f x)
      val fd = Posix.FileSys.openf
        (path, Posix.FileSys.O_RDONLY, Posix.FileSys.O.flags [])
      fun close () = Posix.IO.close fd
      val _ = restore Posix.IO.fsync fd
        handle error => (close () handle _ => (); raise error)
      val _ = close ()
    in () end)

val temporary_lock = Lock.new "hhPosixFS.temporary"
val temporary_counter = ref 0

fun unique_temporary target = Lock.synchronized temporary_lock (fn () =>
  let
    val next = !temporary_counter + 1
    val _ = temporary_counter := next
  in target ^ ".tmp." ^ Portable.unique_tmp_suffix () ^ "." ^
     Int.toString next
  end)

type cursor = {next : unit -> string option, close : unit -> unit}

fun write_validated_stream_temp_with_checkpoint checkpoint
      {target, source, validate} =
  let
    val temporary = unique_temporary target
    fun remove () = OS.FileSys.remove temporary handle OS.SysErr _ => ()
    fun write_chunks () =
      Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
        (fn original =>
          let
            fun restore action argument =
              Thread_Attributes.with_attributes original
                (fn _ => action argument)
            val owned = ref ([] : (unit -> unit) list)
            fun acquire make close =
              let val resource = make ()
                  val _ = owned := (fn () => close resource) :: !owned
              in resource end
            fun choose (Exn.Exn error, _) = Exn.reraise error
              | choose (_, Exn.Exn error) = Exn.reraise error
              | choose (Exn.Res value, Exn.Res ()) = value
            fun close_all [] = ()
              | close_all (close :: rest) =
                  choose (Exn.capture close (), Exn.capture close_all rest)
            val result = Exn.capture (fn () =>
              let
                val output = acquire (fn () => TextIO.openOut temporary)
                  TextIO.closeOut
                val cursor : cursor = acquire source (fn c => #close c ())
                fun emit text offset =
                  if offset = String.size text then () else
                    let
                      val count = Int.min (65536, String.size text - offset)
                      val piece = String.substring (text, offset, count)
                      val _ = restore checkpoint ()
                      val _ = restore TextIO.output (output, piece)
                    in emit text (offset + count) end
                fun loop () =
                  (restore checkpoint ();
                   case restore (#next cursor) () of
                       NONE => ()
                     | SOME piece => (emit piece 0; loop ()))
              in restore (fn () => (loop (); TextIO.flushOut output)) () end) ()
            val closed = Exn.capture close_all (!owned)
          in choose (result, closed) end)
  in
    (checkpoint ();
     write_chunks ();
     checkpoint ();
     sync_path temporary;
     checkpoint ();
     validate temporary;
     checkpoint ();
     temporary)
    handle error => (remove (); raise error)
  end

fun write_validated_temp_with_checkpoint checkpoint
      {target, contents, validate} =
  write_validated_stream_temp_with_checkpoint checkpoint
    {target = target, validate = validate, source = fn () =>
      let val offset = ref 0
          fun next () = if !offset = String.size contents then NONE else
            let val count = Int.min (65536, String.size contents - !offset)
                val piece = String.substring (contents, !offset, count)
                val _ = offset := !offset + count
            in SOME piece end
      in {next = next, close = fn () => ()} end}

fun write_validated_temp fields =
  write_validated_temp_with_checkpoint (fn () => ()) fields

(* The last checkpoint is before rename.  Once rename begins, publication is
   irreversible here; successful rename and directory synchronization must be
   reported truthfully even if cancellation becomes pending meanwhile. *)
fun atomic_publish_with_checkpoint checkpoint {temporary, target} =
  (checkpoint ();
   (OS.FileSys.rename {old = temporary, new = target};
    sync_path (OS.Path.dir target))
   handle error =>
     (OS.FileSys.remove temporary handle OS.SysErr _ => (); raise error))

fun atomic_publish fields =
  atomic_publish_with_checkpoint (fn () => ()) fields

val local_lock = Lock.new "hhPosixFS.advisory"

fun with_advisory_lock path action = Lock.synchronized local_lock (fn () =>
  let
    val path = OS.Path.concat
      (OS.FileSys.fullPath (OS.Path.dir path), OS.Path.file path)
    val fd = Posix.FileSys.createf (path, Posix.FileSys.O_WRONLY,
      Posix.FileSys.O.flags [], Posix.FileSys.S.flags
        [Posix.FileSys.S.irusr, Posix.FileSys.S.iwusr])
    val lock = Posix.IO.FLock.flock
      {ltype = Posix.IO.F_WRLCK, whence = Posix.IO.SEEK_SET,
       start = 0, len = 0, pid = NONE}
    fun close () = Posix.IO.close fd handle OS.SysErr _ => ()
    val _ = Posix.IO.setlkw (fd, lock)
      handle error => (close (); raise error)
  in
    (let val result = action () in close (); result end)
    handle error => (close (); raise error)
  end)

end
