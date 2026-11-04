structure hhCanonicalStream :> hhCanonicalStream =
struct
type cursor = {next : unit -> string option, close : unit -> unit}
exception Mismatch
exception CollaboratorFailure of exn

fun protect action value = action value
  handle error => raise CollaboratorFailure error
fun protect_cursor ({next, close} : cursor) : cursor =
  {next = protect next, close = protect close}

fun choose (Exn.Exn error, _) = Exn.reraise error
  | choose (_, Exn.Exn error) = Exn.reraise error
  | choose (Exn.Res value, Exn.Res ()) = value

fun with_cursors current expected action =
  let
    val owned = ref ([] : cursor list)
    fun acquire make = hhPreparation.register (fn () =>
      let val cursor = protect_cursor (protect make ())
          val _ = owned := cursor :: !owned
      in cursor end)
    fun close_all [] = ()
      | close_all (cursor :: rest) =
          let val closed = Exn.capture (#close cursor) ()
              val remaining = Exn.capture close_all rest
          in choose (closed, remaining) end
    val result = Exn.capture (fn () =>
      let val left = acquire current val right = acquire expected
      in action (left, right) end) ()
    val closed = Exn.capture close_all (!owned)
  in choose (result, closed) end

fun segments checkpoint (cursor : cursor) =
  let
    val current = ref ""
    val offset = ref 0
    val ended = ref false
    fun available () =
      if !offset < String.size (!current) then true
      else if !ended then false
      else
        (checkpoint ();
         case #next cursor () of
             NONE => (current := ""; ended := true; false)
           | SOME piece =>
               (current := piece; offset := 0; available ()))
    fun take maximum =
      if maximum <= 0 then raise Size
      else if available () then
        let val count = Int.min (256,
              Int.min (maximum, String.size (!current) - !offset))
            val piece = String.substring (!current, !offset, count)
            val _ = offset := !offset + count
        in SOME piece end
      else NONE
  in take end

fun comparing_reader_core checkpoint {current, expected} =
  let
    val left = segments checkpoint current
    val right = segments checkpoint expected
    val completed = ref false
    val count = ref (0 : IntInf.int)
    fun compare piece offset =
      if offset = String.size piece then ()
      else
        (checkpoint ();
         case right (String.size piece - offset) of
             NONE => raise Mismatch
           | SOME other =>
               if String.substring (piece, offset, String.size other) = other
               then compare piece (offset + String.size other)
               else raise Mismatch)
    fun eof () =
      (case right 1 of NONE => completed := true | SOME _ => raise Mismatch)
    fun read ((), wanted) =
      let
        val _ = checkpoint ()
        val buffer = Word8Array.array (wanted, 0w0)
        fun fill offset =
          if offset = wanted then offset
          else case left (wanted - offset) of
              NONE => (eof (); offset)
            | SOME piece =>
                let
                  val _ = compare piece 0
                  val size = String.size piece
                  val _ = Word8Array.copyVec
                    {src = Byte.stringToBytes piece, dst = buffer, di = offset}
                  val _ = count := !count + IntInf.fromInt size
                  val _ = checkpoint ()
                in fill (offset + size) end
        val used = fill 0
        val result = Word8ArraySlice.vector
          (Word8ArraySlice.slice (buffer, 0, SOME used))
        val _ = checkpoint ()
      in (result, ()) end
  in {read = read, complete = fn () => !completed, bytes = fn () => !count} end

fun comparing_reader_with_checkpoint checkpoint {current, expected} =
  let
    val reader = comparing_reader_core (protect checkpoint)
      {current = protect_cursor current, expected = protect_cursor expected}
    fun read request = #read reader request
      handle CollaboratorFailure error => Exn.reraise error
  in {read = read, complete = #complete reader, bytes = #bytes reader} end

fun same_digest_with_checkpoint checkpoint {current, expected} =
  with_cursors current expected (fn (left, right) =>
    let
      val reader = comparing_reader_core (protect checkpoint)
        {current = left, expected = right}
      val digest = SHA1.sha1String (#read reader) ()
      val _ = if #complete reader () then () else raise Fail
        "SHA1 reader did not consume the complete canonical stream"
      val _ = protect checkpoint ()
    in SOME {digest = digest, bytes = #bytes reader ()} end
    handle Mismatch => NONE)
  handle CollaboratorFailure error => Exn.reraise error

fun digest_with_checkpoint checkpoint factory =
  (with_cursors factory
    (fn () => {next = fn () => NONE, close = fn () => ()})
    (fn (cursor, _) =>
      let
        val checked = protect checkpoint
        val take = segments checked cursor
        val count = ref (0 : IntInf.int)
        val ended = ref false
        fun read ((), wanted) =
          let
            val _ = checked ()
            val buffer = Word8Array.array (wanted, 0w0)
            fun fill offset =
              if offset = wanted then offset
              else case take (wanted - offset) of
                  NONE => (ended := true; offset)
                | SOME piece =>
                    (Word8Array.copyVec {src = Byte.stringToBytes piece,
                       dst = buffer, di = offset};
                     count := !count + IntInf.fromInt (String.size piece);
                     checked (); fill (offset + String.size piece))
            val used = fill 0
          in (Word8ArraySlice.vector
            (Word8ArraySlice.slice (buffer, 0, SOME used)), ()) end
        val digest = SHA1.sha1String read ()
        val _ = if !ended then () else raise Fail
          "SHA1 reader did not consume the complete binary stream"
        val _ = checked ()
      in {digest = digest, bytes = !count} end))
  handle CollaboratorFailure error => Exn.reraise error

fun equal_with_checkpoint checkpoint {current, expected} =
  (with_cursors current expected (fn (left, right) =>
    let val reader = comparing_reader_core (protect checkpoint)
          {current = left, expected = right}
        fun loop () =
          let val (bytes, ()) = #read reader ((), 256)
          in if Word8Vector.length bytes < 256 then #complete reader ()
             else loop () end
    in loop () end handle Mismatch => false))
  handle CollaboratorFailure error => Exn.reraise error
end
