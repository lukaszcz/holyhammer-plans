structure hhDeltaIOSelftest =
struct
open testutils
structure D = hhDeltaIO
fun check label b = (tprint label; if b then OK () else die label)

exception Injected of string
(* Poly/ML reports allocation exhaustion by this exception name. Inject the
   same name deterministically, without exhausting the process or host. *)
exception OutOfMemory
val checkpoint_action = ref (fn (_ : string) => ())
val write_action = ref Posix.IO.writeVec
val creates = ref 0
structure F = hhDeltaIOFn
  (struct
     fun checkpoint s =
       (if s = "create" then creates := !creates + 1 else ();
        (!checkpoint_action) s)
     fun write arg = (!write_action) arg
   end)

fun quiet f x = f x handle _ => ()
fun write_file path bytes =
  let val out = BinIO.openOut path
  in
    (BinIO.output (out, Byte.stringToBytes bytes); BinIO.closeOut out)
    handle error => (quiet BinIO.closeOut out; raise error)
  end
fun read_file path =
  let val input = BinIO.openIn path
  in
    (Byte.bytesToString (BinIO.inputAll input)
     before BinIO.closeIn input)
    handle error => (quiet BinIO.closeIn input; raise error)
  end
fun exists path = OS.FileSys.access (path, [])
fun children path =
  let
    val dir = OS.FileSys.openDir path
    fun loop acc = case OS.FileSys.readDir dir of
        NONE => List.rev acc | SOME s => loop (s :: acc)
  in loop [] before OS.FileSys.closeDir dir end
fun remove_children path =
  List.app (fn s => quiet OS.FileSys.remove (OS.Path.concat (path, s)))
    (children path)
fun reset_hooks () =
  (checkpoint_action := (fn _ => ()); write_action := Posix.IO.writeVec)
fun fail_at name = checkpoint_action :=
  (fn stage => if stage = name then raise Injected stage else ())
fun save path bytes = F.save
  {path = path, bytes = bytes, validate = fn _ => NONE}
fun dsave path bytes = D.save
  {path = path, bytes = bytes, validate = fn _ => NONE}
fun not_published (F.NotPublished {owned_temporary = NONE, ...}) = true
  | not_published _ = false
fun uncertain (F.PublishedUncertain {owned_temporary = NONE, ...}) = true
  | uncertain _ = false
fun saved (F.Saved _) = true | saved _ = false
fun loaded expected (D.Loaded bytes) = bytes = expected | loaded _ _ = false

val old_bytes = "old\000snapshot\255"
fun new_bytes () = String.implode (List.tabulate (150123,
  fn i => Char.chr (i mod 256)))

fun permission_checks root =
  let
    val readonly = OS.Path.concat (root, "readonly")
    val readable = loaded old_bytes (D.load
      {path = OS.Path.concat (readonly, "delta"), max_bytes = D.wire_limit})
    val unwritable = case dsave (OS.Path.concat (readonly, "delta"))
        (new_bytes ()) of
        D.NotPublished {cause = D.Io _, ...} => true | _ => false
    val denied = case D.load
        {path = OS.Path.concat (readonly, "denied"),
         max_bytes = D.wire_limit} of
        D.LoadError {cause = D.Io _, ...} => true | _ => false
  in readable andalso unwritable andalso denied end

(* The declaring selftest must dispatch these BEFORE any main tests:
     if hhDeltaIOSelftest.child_mode () then
       hhDeltaIOSelftest.run_child () else ()
   HOL's run command loads that same selftest, not a nested parent harness.
   Override HHDELTA_IO_HOL / HHDELTA_IO_SELFTEST only to name its declared
   HOL executable / run target (defaults: this runtime's bin/hol, selftest). *)
fun child_mode () = Option.isSome (OS.Process.getEnv "HHDELTA_IO_CHILD")
fun child_env name = case OS.Process.getEnv name of
    SOME value => value | NONE => raise Fail ("missing " ^ name)
fun run_child () =
  let
    fun work () =
      let val root = child_env "HHDELTA_IO_ROOT"
      in
        case child_env "HHDELTA_IO_CHILD" of
            "permission" =>
              (if Posix.ProcEnv.geteuid () = Posix.ProcEnv.wordToUid 0w0
               then Posix.ProcEnv.setuid (Posix.ProcEnv.wordToUid 0w65534)
               else ();
               permission_checks root)
          | "barrier" =>
              let
                val barrier = child_env "HHDELTA_IO_BARRIER"
                val marker = OS.Path.concat (root, "barrier")
                val _ = checkpoint_action := (fn stage =>
                  if stage = barrier then
                    (write_file marker "ready";
                     OS.Process.sleep (Time.fromSeconds 60))
                  else ())
                (* Same production functor and real filesystem operations;
                   the hook only pauses at the requested checkpoint. *)
                val _ = save (OS.Path.concat (root, "delta")) (new_bytes ())
              in false end
          | _ => raise Fail "unknown delta IO child mode"
      end
    val success = work () handle error =>
      (TextIO.output (TextIO.stdErr, General.exnMessage error ^ "\n"); false)
  in OS.Process.exit
    (if success then OS.Process.success else OS.Process.failure) end

fun await seconds predicate =
  let
    val deadline = Time.+ (Time.now (), Time.fromSeconds seconds)
    fun loop () = if predicate () then true
      else if Time.>= (Time.now (), deadline) then false
      else (OS.Process.sleep (Time.fromMilliseconds 5); loop ())
  in loop () end
fun shell_quote s = "'" ^ String.translate
  (fn #"'" => "'\\''" | c => str c) s ^ "'"
fun env_default name fallback =
  Option.getOpt (OS.Process.getEnv name, fallback)

(* Unix has no pid accessor. Its native execute avoids ML after fork. The
   native shell publishes its own pid, then execs env and HOL without spawning
   a wrapper. That pid stays our direct child through the barrier save. *)
fun with_child root mode barrier action =
  let
    val pidfile = OS.Path.concat (root, "child.pid")
    val logfile = OS.Path.concat (root, "child.log")
    val _ = quiet OS.FileSys.remove pidfile
    val hol = env_default "HHDELTA_IO_HOL"
      (OS.Path.concat (Systeml.HOLDIR, "bin/hol"))
    val target = env_default "HHDELTA_IO_SELFTEST" "selftest"
    val command = "exec </dev/null >" ^ shell_quote logfile ^ " 2>&1; " ^
      "printf '%s\\n' \"$$\" >" ^ shell_quote pidfile ^ " || exit 125; " ^
      "exec env " ^ String.concatWith " " (map shell_quote
        ["HHDELTA_IO_CHILD=" ^ mode, "HHDELTA_IO_ROOT=" ^ root,
         "HHDELTA_IO_BARRIER=" ^ barrier, hol, "--gcthreads=1", "run",
         target])
    val proc = Unix.execute ("/bin/sh", ["-c", command])
    (* A launch failure before publishing the pid still belongs to this Unix
       handle. Kill before starting the reaper (no pid-reuse race), and never
       let a blocking reap stall the parent harness. *)
    fun failed_launch () =
      let
        val _ = quiet Unix.kill (proc, Posix.Signal.kill)
        val finished = Synchronized.var "delta IO launch reap" NONE
        val _ = Thread.fork (fn () =>
          let val result = Exn.capture (fn () => ignore (Unix.reap proc)) ()
          in Synchronized.change finished (fn _ => SOME result) end, [])
      in
        if await 5 (fn () => Option.isSome (Synchronized.value finished))
        then Exn.release (valOf (Synchronized.value finished))
        else raise Fail "delta IO launch kill/reap timed out"
      end
    fun read_pid () =
      let val text = read_file pidfile
      in
        case Int.fromString text of
            SOME n => if n > 0 andalso text = Int.toString n ^ "\n" then
              SOME (Posix.Process.wordToPid (SysWord.fromInt n)) else NONE
          | NONE => NONE
      end
    val pid =
      ((if await 10 (fn () => exists pidfile andalso
            Option.isSome (read_pid ())) then valOf (read_pid ())
        else raise Fail ("delta IO child launch timed out; see " ^ logfile))
       handle error => (failed_launch (); raise error))
    val status = ref NONE
    fun poll () = case !status of SOME result => SOME result
      | NONE =>
          (case Posix.Process.waitpid_nh (Posix.Process.W_CHILD pid, []) of
              NONE => NONE
            | SOME (_, result) => (status := SOME result; SOME result))
    fun wait seconds =
      if await seconds (fn () => Option.isSome (poll ())) then !status
      else NONE
    fun stop () =
      case poll () of SOME _ => ()
        | NONE =>
            (Posix.Process.kill (Posix.Process.K_PROC pid, Posix.Signal.kill);
             if Option.isSome (wait 5) then ()
             else raise Fail ("delta IO child kill/reap timed out; see " ^
                              logfile))
    (* waitpid_nh above already reaps; Unix.reap would wait a second time.
       Retire its two unused pipe descriptors explicitly instead. *)
    val closed = ref false
    fun close_pipes () = if !closed then () else
      (closed := true;
       quiet (fn () => TextIO.closeIn (Unix.textInstreamOf proc)) ();
       quiet (fn () => TextIO.closeOut (Unix.textOutstreamOf proc)) ())
    fun finish () =
      (stop () before close_pipes ())
      handle error => (close_pipes (); raise error)
    val result = Exn.capture action {wait = wait, poll = poll, stop = stop}
    val _ = finish ()
  in Exn.release result end

fun run () =
  let
    (* No tmpName-create/remove race: create this test's directory exclusively.
       All recursive-looking cleanup below is confined to this owned directory
       and removes only files, never arbitrary caller-selected paths. *)
    val root = OS.Path.concat (OS.FileSys.getDir (),
      "hhDeltaIO-test-" ^ Portable.unique_tmp_suffix ())
    val _ = OS.FileSys.mkDir root
    val path = OS.Path.concat (root, "delta")
    val old = old_bytes
    val new = new_bytes ()
    fun exact bytes = exists path andalso read_file path = bytes
    fun no_temps () = List.all (fn s =>
      not (String.isPrefix "delta.tmp." s)) (children root)
    fun cleanup () =
      (reset_hooks (); remove_children root; OS.FileSys.rmDir root)
    fun tests () =
      let
        val _ = check "delta IO: missing file and missing parent"
          ((case D.load {path = path, max_bytes = D.wire_limit} of
              D.Missing => true | _ => false) andalso
           (case D.load {path = OS.Path.concat (root, "absent/file"),
                         max_bytes = D.wire_limit} of
              D.Missing => true | _ => false))
        val _ = check "delta IO: production acknowledges exact binary bytes"
          ((case dsave path new of D.Saved {bytes} => bytes = size new
              | _ => false) andalso exact new andalso no_temps ())
        val _ = check "delta IO: bounded production load roundtrip"
          (loaded new (D.load {path = path, max_bytes = size new}))
        val _ = check "delta IO: wire bound and invalid bound are errors"
          (List.all (fn limit =>
            case D.load {path = path, max_bytes = limit} of
                D.LoadError {cause = D.Limit "WireBytes", ...} => true
              | _ => false) [size new - 1, ~1, D.wire_limit + 1])
        val sparse = OS.Path.concat (root, "oversized")
        val sparse_fd = Posix.FileSys.createf (sparse,
          Posix.FileSys.O_WRONLY, Posix.FileSys.O.flags [],
          Posix.FileSys.S.flags [Posix.FileSys.S.irusr,
                                 Posix.FileSys.S.iwusr])
        val _ =
          ((ignore (Posix.IO.lseek (sparse_fd,
              Position.fromInt D.wire_limit, Posix.IO.SEEK_SET));
            ignore (Posix.IO.writeVec (sparse_fd,
              Word8VectorSlice.full (Byte.stringToBytes "x")));
            Posix.IO.close sparse_fd)
           handle error => (quiet Posix.IO.close sparse_fd; raise error))
        val _ = check "delta IO: hard wire cap rejects sparse oversized input"
          (case D.load {path = sparse, max_bytes = D.wire_limit} of
              D.LoadError {stage = "read.stat",
                cause = D.Limit "WireBytes", ...} => true | _ => false)
        val _ = OS.FileSys.remove sparse
        val _ = write_file path ""
        val _ = check "delta IO: empty raw bytes are not Missing"
          (loaded "" (D.load {path = path, max_bytes = 0}))
        val _ = check "delta IO: nonregular directory is an error"
          (case D.load {path = root, max_bytes = D.wire_limit} of
              D.LoadError {cause = D.Io _, ...} => true | _ => false)
        val fifo = OS.Path.concat (root, "fifo")
        val _ = Posix.FileSys.mkfifo (fifo,
          Posix.FileSys.S.flags [Posix.FileSys.S.irusr])
        val _ = check "delta IO: FIFO rejected without blocking open"
          (case D.load {path = fifo, max_bytes = D.wire_limit} of
              D.LoadError {cause = D.Io _, ...} => true | _ => false)
        val _ = check "delta IO: nonregular save target is never replaced"
          ((case dsave fifo new of
              D.NotPublished {stage = "target.stat", ...} => true
            | _ => false) andalso
           Posix.FileSys.ST.isFIFO (Posix.FileSys.lstat fifo))
        val _ = OS.FileSys.remove fifo
        val _ = check "delta IO: save never creates missing parent"
          ((case dsave (OS.Path.concat (root, "absent/file")) new of
              D.NotPublished {owned_temporary = NONE, ...} => true
            | _ => false) andalso
           not (exists (OS.Path.concat (root, "absent"))))

        (* O_EXCL collisions are never owned/removed, and retry is bounded.
           Each create checkpoint follows one private candidate allocation. *)
        fun candidate n = path ^ ".tmp." ^ Portable.unique_tmp_suffix () ^
          "." ^ Int.toString n
        val collision = candidate (!creates + 1)
        val _ = write_file collision "unowned"
        val _ = check "delta IO: exclusive creation preserves a collision"
          (saved (save path new) andalso read_file collision = "unowned"
           andalso exact new)
        val _ = OS.FileSys.remove collision
        val first = !creates + 1
        val collisions = List.tabulate (32, fn i => candidate (first + i))
        val _ = List.app (fn p => write_file p "unowned") collisions
        val result = save path old
        val _ = check "delta IO: collision retry bound preserves all unowned"
          (not_published result andalso exact new andalso
           List.all (fn p => read_file p = "unowned") collisions)
        val _ = List.app OS.FileSys.remove collisions

        (* Read follows a trusted final symlink; save refuses to replace it. *)
        val link = OS.Path.concat (root, "link")
        val _ = write_file path old
        val _ = Posix.FileSys.symlink {old = path, new = link}
        val _ = check "delta IO: load follows final symlink; save rejects it"
          (loaded old (D.load {path = link, max_bytes = D.wire_limit}) andalso
           (case dsave link new of D.NotPublished {stage = "target.stat", ...}
              => true | _ => false) andalso exact old andalso
           Posix.FileSys.ST.isLink (Posix.FileSys.lstat link))
        val _ = OS.FileSys.remove link

        (* Callback exceptions cannot erase the already classified result. *)
        fun completion_failure expected failure =
          let
            val _ = reset_hooks ()
            val _ = write_file path old
            val _ = if expected = "uncertain" then fail_at "directory.sync"
                    else if expected = "not published" then fail_at "write"
                    else ()
            val result = F.save_with_completion
              {path = path, bytes = new, validate = fn _ => NONE}
              (fn _ => raise failure)
            val classification = case (#outcome result, expected) of
                (F.Saved _, "saved") => exact new
              | (F.PublishedUncertain _, "uncertain") => exact new
              | (F.NotPublished _, "not published") => exact old
              | _ => false
          in classification andalso Option.isSome (#completion_error result)
             andalso no_temps () end
        val _ = check "delta IO: completion failure retains Saved"
          (completion_failure "saved" (Injected "completion"))
        val _ = check "delta IO: completion failure retains uncertain"
          (completion_failure "uncertain" (Injected "completion"))
        val _ = check "delta IO: completion failure retains NotPublished"
          (completion_failure "not published" (Injected "completion"))
        val _ = reset_hooks ()
        val interrupt_result = F.save_with_completion
          {path = path, bytes = new, validate = fn _ => NONE}
          (fn _ => raise Interrupt)
        val _ = check "delta IO: completion Interrupt retains Saved"
          (case interrupt_result of
              {outcome = F.Saved _, completion_error = SOME error} =>
                Exn.is_interrupt error andalso exact new andalso no_temps ()
            | _ => false)
        val _ = reset_hooks ()

        (* Every prepublication operation fails with an existing and absent
           target. The injected operation is not silently retried. *)
        val pre = ["input", "target.stat", "create", "write", "close-write",
          "file-sync.open", "file-sync.sync", "file-sync.close",
          "read-back.open", "read-back.stat", "read-back.read",
          "read-back.close", "validate", "before-rename", "rename"]
        fun pre_failure present stage =
          let
            val _ = reset_hooks ()
            val _ = if present then write_file path old
                    else quiet OS.FileSys.remove path
            val _ = fail_at stage
            val result = save path new
            val correct_stage = case result of
                F.NotPublished {stage = s, cause = F.Io _, ...} => s = stage
              | _ => false
          in
            check ("delta IO: prepublication " ^ stage ^
                   (if present then " preserves old" else " preserves absent"))
              (not_published result andalso correct_stage andalso
               (if present then exact old else not (exists path)) andalso
               no_temps ())
          end
        val _ = List.app (pre_failure true) pre
        val _ = List.app (pre_failure false) pre
        val _ = reset_hooks ()
        val _ = write_file path old
        val result = F.save {path = path, bytes = new,
          validate = fn _ => SOME (F.Format "bad structure")}
        val _ = check "delta IO: structural validation rejects transactionally"
          ((case result of
              F.NotPublished {stage = "validate",
                cause = F.Format "bad structure", ...} => true
            | _ => false) andalso exact old andalso no_temps ())
        val result = F.save {path = path, bytes = new,
          validate = fn _ => raise Fail "validator exception"}
        val _ = check "delta IO: validator exceptions are Format failures"
          ((case result of F.NotPublished {cause = F.Format _, ...} => true
              | _ => false) andalso exact old andalso no_temps ())
        fun validator_resource error =
          let val result = F.save {path = path, bytes = new,
            validate = fn _ => raise error}
          in check ("delta IO: validator " ^ General.exnName error ^
                    " is transactional Limit")
            ((case result of F.NotPublished {stage = "validate",
                cause = F.Limit "Resources", owned_temporary = NONE, ...} => true
              | _ => false) andalso exact old andalso no_temps ()) end
        val _ = List.app validator_resource [Size, Overflow, OutOfMemory]
        fun allocation_failure present stage =
          let
            val _ = if present then write_file path old
                    else quiet OS.FileSys.remove path
            val _ = checkpoint_action := (fn s =>
              if s = stage then raise OutOfMemory else ())
            val result = save path new
          in check ("delta IO: OutOfMemory at " ^ stage ^
                    (if present then " preserves old" else " preserves absent"))
            ((case result of F.NotPublished {stage = s,
                cause = F.Limit "Resources", owned_temporary = NONE, ...} =>
                  s = stage | _ => false) andalso no_temps () andalso
             (if present then exact old else not (exists path))) end
        val _ = List.app (fn present =>
          List.app (allocation_failure present) pre) [true, false]
        val _ = reset_hooks ()
        val _ = write_file path old
        val _ = write_action := (fn _ => raise OutOfMemory)
        val _ = check "delta IO: write allocation exhaustion is Limit"
          ((case save path new of F.NotPublished {stage = "write",
              cause = F.Limit "Resources", owned_temporary = NONE, ...} => true
            | _ => false) andalso exact old andalso no_temps ())
        val _ = reset_hooks ()
        fun load_resource stage =
          let val _ = checkpoint_action := (fn s =>
            if s = stage then raise OutOfMemory else ())
          in check ("delta IO: load OutOfMemory at " ^ stage ^ " is Limit")
            ((case F.load {path = path, max_bytes = D.wire_limit} of
                F.LoadError {stage = s, cause = F.Limit "Resources",
                  owned_temporary = NONE, ...} => s = stage
              | _ => false) andalso exact old andalso no_temps ()) end
        val _ = List.app load_resource
          ["read.open", "read.stat", "read.read", "read.close"]
        fun published_resource stage =
          let
            val _ = write_file path old
            val _ = checkpoint_action := (fn s =>
              if s = stage then raise OutOfMemory else ())
          in check ("delta IO: published OutOfMemory at " ^ stage ^
                    " is uncertain Limit")
            ((case save path new of F.PublishedUncertain {stage = s,
                cause = F.Limit "Resources", owned_temporary = NONE, ...} =>
                  s = stage | _ => false) andalso exact new andalso
             no_temps ()) end
        val _ = List.app published_resource
          ["after-rename", "directory.open", "directory.sync",
           "directory.close", "complete"]
        val _ = reset_hooks ()

        val writes = ref 0
        val _ = write_action := (fn (fd, slice) =>
          (writes := !writes + 1;
           Posix.IO.writeVec (fd, Word8VectorSlice.subslice
             (slice, 0, SOME (Int.min (17,
               Word8VectorSlice.length slice))))))
        val result = save path new
        val _ = check "delta IO: thousands of actual partial writes complete"
          (saved result andalso !writes > 8000 andalso exact new)
        val _ = write_file path old
        val _ = write_action := (fn _ => 0)
        val _ = check "delta IO: zero write fails, never spins or publishes"
          (not_published (save path new) andalso exact old andalso no_temps ())
        val _ = writes := 0
        val _ = write_action := (fn (fd, slice) =>
          (writes := !writes + 1;
           if !writes = 2 then raise Injected "partial-write" else
           Posix.IO.writeVec (fd, Word8VectorSlice.subslice
             (slice, 0, SOME 7))))
        val _ = check "delta IO: error after partial write preserves old"
          (not_published (save path new) andalso exact old andalso no_temps ())
        val _ = reset_hooks ()
        val changed = ref false
        val _ = checkpoint_action := (fn stage =>
          if stage = "read-back.read" andalso not (!changed) then
            let
              val names = List.filter (String.isPrefix "delta.tmp.")
                (children root)
              val temp = OS.Path.concat (root, hd names)
            in changed := true; write_file temp "corrupt" end
          else ())
        val _ = check "delta IO: actual read-back mismatch cannot publish"
          (not_published (save path new) andalso exact old andalso no_temps ())

        val _ = reset_hooks ()
        val _ = checkpoint_action := (fn s =>
          if s = "write" orelse s = "cleanup" then raise Injected s else ())
        val result = save path new
        val orphan = case result of
            F.NotPublished {stage = "write", owned_temporary = SOME p,
              cleanup_error = SOME (F.Io _), ...}
              => SOME p
          | _ => NONE
        val _ = check "delta IO: cleanup failure reports only owned temp"
          (case orphan of NONE => false | SOME p =>
            String.isPrefix (path ^ ".tmp.") p andalso exists p andalso
            exact old)
        val _ = reset_hooks ()
        val _ = check "delta IO: orphan is ignored by ordinary load"
          (loaded old (D.load {path = path, max_bytes = D.wire_limit}))
        val _ = Option.app OS.FileSys.remove orphan

        (* These execute the REAL rename. Injected directory failures are
           postpublication even when fsync itself has already succeeded. *)
        fun post_failure stage =
          let
            val _ = write_file path old
            val _ = fail_at stage
            val result = save path new
          in
            check ("delta IO: real rename then " ^ stage ^ " is uncertain")
              (uncertain result andalso exact new andalso no_temps () andalso
               (case result of F.PublishedUncertain {stage = s, ...} =>
                  s = stage | _ => false))
          end
        val _ = List.app post_failure
          ["after-rename", "directory.open", "directory.sync",
           "directory.close", "complete"]
        val _ = reset_hooks ()
        val _ = check "delta IO: explicit retry resolves uncertainty"
          (saved (save path new) andalso exact new andalso no_temps ())

        fun read_failure stage =
          let val _ = fail_at stage
          in check ("delta IO: load failure " ^ stage ^ " is not Missing")
            ((case F.load {path = path, max_bytes = D.wire_limit} of
                F.LoadError {stage = s, owned_temporary = NONE, ...} =>
                  s = stage
              | _ => false) andalso exact new)
          end
        val _ = List.app read_failure
          ["read.open", "read.stat", "read.read", "read.close"]
        val _ = reset_hooks ()
        val _ = write_file path old
        val grew = ref false
        val _ = checkpoint_action := (fn s =>
          if s = "read.read" andalso not (!grew) then
            (grew := true; write_file path new) else ())
        val _ = check "delta IO: growth after fstat is bounded"
          (case F.load {path = path, max_bytes = size old} of
              F.LoadError {cause = F.Limit "WireBytes", ...} => true
            | _ => false)
        val _ = reset_hooks ()
        val _ = write_file path new
        val shrank = ref false
        val _ = checkpoint_action := (fn s =>
          if s = "read.read" andalso not (!shrank) then
            (shrank := true; write_file path "short") else ())
        val _ = check "delta IO: truncation gives actual bytes for decoding"
          (case F.load {path = path, max_bytes = size new} of
              F.Loaded "short" => true | _ => false)

        (* Real pending asynchronous interruption, not a synchronous stand-in.
           The API permits loss of the receipt at mask restoration, but the
           entire irreversible phase must finish before it is delivered. *)
        val _ = reset_hooks ()
        val _ = write_file path old
        val complete = ref false
        val handed_off = ref false
        val _ = checkpoint_action := (fn s =>
          if s = "rename" then Thread.interrupt (Thread.self ())
          else if s = "complete" then complete := true else ())
        val interrupted = Thread_Attributes.with_attributes
          Thread_Attributes.public_interrupts (fn _ =>
            Exn.capture (fn () => F.save_with_completion
              {path = path, bytes = new, validate = fn _ => NONE}
              (fn result =>
                (handed_off := (case result of F.Saved _ => true | _ => false);
                 ()))) ())
        val _ = check "delta IO: pending async waits through durable phase"
          (!complete andalso !handed_off andalso exact new andalso no_temps () andalso
           (case interrupted of Exn.Exn error => Exn.is_interrupt error
              | Exn.Res {outcome = F.Saved _, completion_error = NONE} => true
              | _ => false))
        (* Drain a pending synchronous interrupt if the harness was already
           running with deferred attributes. *)
        val _ = Exn.capture Thread.testInterrupt ()
        val _ = reset_hooks ()
        val _ = write_file path old
        val _ = checkpoint_action := (fn s =>
          if s = "before-rename" then Thread.interrupt (Thread.self ())
          else ())
        val cancelled = Thread_Attributes.with_attributes
          Thread_Attributes.public_interrupts (fn _ => save path new)
        val _ = check "delta IO: prepublication async cleans up, old survives"
          ((case cancelled of
              F.NotPublished {cause = F.Interrupted, ...} => true
            | _ => false) andalso exact old andalso no_temps ())
        val _ = reset_hooks ()

        (* Actual permission checks run without root's DAC bypass. If the
           harness is root, only this task-owned child drops to uid 65534.
           No privileged filesystem operation is required by production. *)
        val readonly = OS.Path.concat (root, "readonly")
        val readonly_file = OS.Path.concat (readonly, "delta")
        val denied_file = OS.Path.concat (readonly, "denied")
        val _ = OS.FileSys.mkDir readonly
        val _ = write_file readonly_file old
        val _ = write_file denied_file old
        val read_mode = Posix.FileSys.S.flags
          [Posix.FileSys.S.irusr, Posix.FileSys.S.irgrp,
           Posix.FileSys.S.iroth]
        val search_mode = Posix.FileSys.S.flags
          [read_mode, Posix.FileSys.S.ixusr, Posix.FileSys.S.ixgrp,
           Posix.FileSys.S.ixoth]
        val _ = Posix.FileSys.chmod (root,
          Posix.FileSys.S.flags [search_mode, Posix.FileSys.S.iwusr])
        val _ = Posix.FileSys.chmod (readonly_file, read_mode)
        val _ = Posix.FileSys.chmod (denied_file, Posix.FileSys.S.flags [])
        val _ = Posix.FileSys.chmod (readonly, search_mode)
        fun remove_readonly () =
          (Posix.FileSys.chmod (readonly,
             Posix.FileSys.S.flags [search_mode, Posix.FileSys.S.iwusr]);
           OS.FileSys.remove readonly_file;
           OS.FileSys.remove denied_file;
           OS.FileSys.rmDir readonly)
        val permissions =
          ((if Posix.ProcEnv.geteuid () <> Posix.ProcEnv.wordToUid 0w0 then
              permission_checks root
            else with_child root "permission" "" (fn {wait, ...} =>
              wait 10 = SOME Posix.Process.W_EXITED))
           before remove_readonly ())
          handle error => (quiet remove_readonly (); raise error)
        val _ = check "delta IO: unprivileged readonly load/save/access denial"
          permissions

        (* Task-owned children only. A bounded parent wait always kills and
           reaps the exact child, including assertion/timeout failures. These
           process-kill checks make no hardware power-loss claim. *)
        fun kill_barrier present barrier expect_new =
          let
            val _ = if present then write_file path old
                    else quiet OS.FileSys.remove path
            val marker = OS.Path.concat (root, "barrier")
            val _ = quiet OS.FileSys.remove marker
          in
            with_child root "barrier" barrier (fn {poll, stop, ...} =>
                let
                  val reached = await 10 (fn () =>
                    (exists marker andalso read_file marker = "ready") orelse
                    Option.isSome (poll ()))
                  val ready = reached andalso exists marker andalso
                    read_file marker = "ready" andalso
                    not (Option.isSome (poll ()))
                  val _ = stop ()
                  val _ = reset_hooks ()
                  val correct = if expect_new then exact new
                    else if present then exact old else not (exists path)
                  val _ = check ("delta IO: SIGKILL at " ^ barrier ^
                    (if present then " with old" else " with absent"))
                    (ready andalso correct)
                  val _ = check "delta IO: killed temp is never promoted"
                    (case D.load {path = path, max_bytes = D.wire_limit} of
                        D.Missing => not present andalso not expect_new
                      | D.Loaded bytes => bytes =
                          (if expect_new then new else old)
                      | _ => false)
                  val _ = List.app (fn s =>
                    if String.isPrefix "delta.tmp." s then
                      OS.FileSys.remove (OS.Path.concat (root, s)) else ())
                    (children root)
                  val _ = OS.FileSys.remove marker
                in () end)
          end
        val barriers = [("file-sync.sync", false),
          ("file-sync.close", false), ("before-rename", false),
          ("after-rename", true), ("complete", true)]
        val _ = List.app (fn (stage, newer) =>
          (kill_barrier true stage newer; kill_barrier false stage newer))
          barriers
      in () end
  in
    (tests (); cleanup ()) handle error => (quiet cleanup (); raise error)
  end
end
