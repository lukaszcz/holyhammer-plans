fun read_lines path = String.tokens (fn character => character = #"\n")
      (hhPosixFS.read_text path)
    fun cleanup () =
      (remove_tree root; remove_tree reservation)
    fun action () =
      let
        val _ = mkdirs fake_bin
        val _ = mkdirs fake_hammer
        val _ = executable fake_hol "#!/bin/sh\nexit 0\n"
        val _ = executable fake_generator
          ("#!/bin/sh\n" ^
           ": > \"$HAMMER_CAPTURE\"\n" ^
           "for argument\n" ^
           "do\n" ^
           "  printf '%s\\n' \"$argument\" >> \"$HAMMER_CAPTURE\"\n" ^
           "done\n")
        fun dispatch coverage =
          let
            val status = Systeml.systeml
              ["env", "HOLDIR=" ^ root, "HAMMER_CAPTURE=" ^ capture,
               wrapper, "--resume", "--coverage=" ^ coverage,
               "--theory", "theory with spaces"]
            val arguments = if OS.Process.isSuccess status
              then read_lines capture else []
          in
            OS.Process.isSuccess status andalso arguments =
              ["--resume", "--coverage=" ^ coverage,
               "--theory", "theory with spaces"]
          end
        val full_dispatch = dispatch "full"
        val partial_dispatch = dispatch "partial"
        val _ = OS.FileSys.remove fake_generator
        val missing_status = Systeml.systeml
          ["env", "HOLDIR=" ^ root, "HAMMER_CAPTURE=" ^ capture,
           wrapper, "--resume", "--coverage=full"]
        val _ = write_file dispatch_script
          ("fun child_failure error =\n" ^
           "  (TextIO.output (TextIO.stdErr, General.exnMessage error ^\n" ^
           "     \"\\n\");\n" ^
           "   OS.Process.exit OS.Process.failure);\n" ^
           "val _ = (Meta.qquse " ^ Portable.mlquote dispatch_signature ^
           ";\n" ^
           "         Meta.qquse " ^ Portable.mlquote dispatch_source ^
           ") handle error => child_failure error;\n" ^
           "exception MissingPrerequisite;\n" ^
           "fun flag true = \"true\" | flag false = \"false\";\n" ^
           "fun observe cmdline full built missing =\n" ^
           "  let val events = ref ([] : string list)\n" ^
           "      val failed = ref false\n" ^
           "      fun note event = events := event :: !events\n" ^
           "      val _ = (buildtarget.dispatch\n" ^
           "        {cmdline = cmdline, fullbuild = full,\n" ^
           "         holyhammer_built = built,\n" ^
           "         build = fn () => note \"build\",\n" ^
           "         hammer = fn request =>\n" ^
           "           (note (\"hammer:\" ^ flag (#fullbuild request) ^\n" ^
           "             \":\" ^ flag (#holyhammer_built request));\n" ^
           "            if missing then raise MissingPrerequisite\n" ^
           "            else ()),\n" ^
           "         invalid_target = fn target =>\n" ^
           "           note (\"invalid:\" ^ target),\n" ^
           "         invalid_arguments = fn () => note \"arguments\"}\n" ^
           "        handle MissingPrerequisite => failed := true)\n" ^
           "  in (rev (!events), !failed) end;\n" ^
           "fun require true = ()\n" ^
           "  | require false = raise Fail \"dispatch\";\n" ^
           "fun run_tests () =\n" ^
           "  let\n" ^
           "    val _ = require (observe [] false true false =\n" ^
           "      ([\"build\"], false))\n" ^
           "    val _ = require (observe [\"hammer-learn-base\"] true true\n" ^
           "      false = ([\"build\", \"hammer:true:true\"], false))\n" ^
           "    val _ = require (observe\n" ^
           "      [\"hammer-learn-base\"] false true\n" ^
           "      false = ([\"build\", \"hammer:false:true\"], false))\n" ^
           "    val _ = require (observe\n" ^
           "      [\"hammer-learn-base\"] false false\n" ^
           "      true = ([\"build\", \"hammer:false:false\"], true))\n" ^
           "    val _ = require (observe [\"unknown\"] true true false =\n" ^
           "      ([\"invalid:unknown\"], false))\n" ^
           "    val _ = require (observe [\"one\", \"two\"] true true\n" ^
           "      false = ([\"arguments\"], false))\n" ^
           "  in () end;\n" ^
           "val _ = (run_tests (); OS.Process.exit OS.Process.success)\n" ^
           "  handle error => child_failure error;\n")
        val shared_status = Systeml.systeml
          [hol, "run", "--poly", "--quiet", dispatch_script]
        val _ = mkdirs clean_fixtures
        val _ = mkdirs (join clean_root "basedata")
        val _ = mkdirs (join clean_root "state")
        val copy_status = Systeml.systeml
          ["cp", holmakefile, join clean_root "Holmakefile"]
        val _ = if OS.Process.isSuccess copy_status then () else
          raise Fail "could not stage HolyHammer clean contract"
        val _ = write_file clean_worker "generated worker"
        val _ = write_file clean_inventory "installed inventory"
        val _ = write_file clean_journal "user journal"
        val clean_status = in_directory clean_root (fn () =>
          Systeml.systeml [holmake, "--poly_not_hol", "clean"])
      in
        {dispatch = full_dispatch andalso partial_dispatch,
         missing = not (OS.Process.isSuccess missing_status),
         shared = OS.Process.isSuccess shared_status,
         clean = OS.Process.isSuccess clean_status andalso
           not (OS.FileSys.access (clean_worker, [])) andalso
           OS.FileSys.access (clean_inventory, [OS.FileSys.A_READ]) andalso
           OS.FileSys.access (clean_journal, [OS.FileSys.A_READ])}
      end
    val _ = cleanup ()
    val outcome = Exn.capture action ()
    val _ = cleanup ()
    val {dispatch, missing, shared, clean} = Exn.release outcome
  in
    expect "learning-base wrapper preserves argv for full and partial dispatch"
      dispatch;
    expect "learning-base wrapper rejects a missing native generator" missing;
    expect "shared build-driver dispatch preserves exact target outcomes"
      shared;
    expect "HolyHammer clean removes the worker and preserves base and journal"
      clean
  end

val _ = run_primary test_hhLearnBaseCommand_dispatch_contract

(* Exercise normal and exceptional output-owner cleanup without hiding the
   top-level namespace used by the remaining production capture fixtures. *)
fun test_hhSelftestDirectory_lifetime () =
  let
    val directory = OS.FileSys.getDir ()
    val slot = Context.Data.new
      {name = "holyhammer-selftest-owner", empty = 0, pp = Int.toString}
    val owned = Unsynchronized.ref ""
    fun action () =
      let
        val output = OS.FileSys.getDir ()
        val _ = owned := output
        val _ = Context.Data.write slot 1
        val _ = write_file (join output "owned-output") "fixture"
      in output <> directory end
    val normal = hhSelftestDirectory.with_directory action
    val removed = not (OS.FileSys.access (!owned, []))
    val exceptional = Exn.capture (fn () =>
      hhSelftestDirectory.with_directory (fn () =>
        (ignore (action ()); raise Fail "owned fixture failure"))) ()
  in
    expect "selftest output owner restores and removes on success and failure"
      (normal andalso removed andalso
       OS.FileSys.getDir () = directory andalso
       Context.Data.get slot (Context.snapshot ()) = 0 andalso
       not (OS.FileSys.access (!owned, [])) andalso
       (case exceptional of
          Exn.Exn (Fail message) => message = "owned fixture failure"
        | _ => false))
  end

val _ = run_primary test_hhSelftestDirectory_lifetime

(* Exercise real token ownership, not a flag standing in for retirement.
   The callback faults below are deliberate synchronous controls; pending
   interrupts are actual runtime requests delivered on attribute restore. *)
fun test_hhSelftestDirectory_transactions () =
  let
    exception AllocationAbort of unit Unsynchronized.ref
    val identity = Unsynchronized.ref ()
    fun registered_case queued abort =
      hhSelftestDirectory.with_directory (fn () =>
        let
          val owned = Unsynchronized.ref NONE
          val deferred = Unsynchronized.ref false
          val result = Exn.capture (fn () =>
            Thread_Attributes.with_attributes
              Thread_Attributes.public_interrupts (fn _ =>
                hhSelftestDirectory.allocate_child_owned (fn token =>
                  (owned := SOME token;
                   deferred :=
                     (Thread_Attributes.convert_attributes
                        (Thread_Attributes.get_attributes ()) =
                      Thread_Attributes.convert_attributes
                        Thread_Attributes.no_interrupts);
                   if queued then Thread.interrupt (Thread.self ()) else ();
                   if abort then raise AllocationAbort identity else ())))) ()
          val token = valOf (!owned)
          val absent = not (OS.FileSys.access
            (hhSelftestDirectory.child_directory token, []))
          val first = case result of
              Exn.Exn (AllocationAbort payload) => abort andalso
                payload = identity
            | Exn.Exn error => not abort andalso Exn.is_interrupt error
            | _ => false
          val retried = Exn.capture hhSelftestDirectory.release_child token
        in expect "child allocation keeps token and exact first cause"
             (first andalso !deferred andalso absent andalso
              (case retried of Exn.Res () => true | _ => false))
        end)
    val _ = registered_case false true
    val _ = registered_case true true
    val _ = registered_case true false
    val _ = hhSelftestDirectory.with_directory (fn () =>
      let
        val first = hhSelftestDirectory.allocate_child ()
        val second = hhSelftestDirectory.allocate_child_owned (fn _ => ())
        val third = hhSelftestDirectory.allocate_child ()
        val _ = hhSelftestDirectory.release_child second
        val _ = hhSelftestDirectory.release_child second
        val _ = expect "retirement removes only its own sibling"
          (OS.FileSys.isDir (hhSelftestDirectory.child_directory first)
           andalso OS.FileSys.isDir
             (hhSelftestDirectory.child_directory third)
           andalso not (OS.FileSys.access
             (hhSelftestDirectory.child_directory second, [])))
        val _ = hhSelftestDirectory.release_child first
      in hhSelftestDirectory.release_child third end)
    val _ = hhSelftestDirectory.with_directory (fn () =>
      let
        val previous = hhSelftestDirectory.allocate_child ()
        val leaf = OS.Path.file
          (hhSelftestDirectory.child_directory previous)
        val serial = valOf (IntInf.fromString
          (String.extract (leaf, size "child-", NONE)))
        val occupied = join (OS.FileSys.getDir ())
          ("child-" ^ IntInf.toString (serial + 1))
        val marker = join occupied "retained"
        val _ = mkdir occupied
        val _ = write_file marker "pre-existing output"
        val owned = Unsynchronized.ref NONE
        val result = Exn.capture (fn () =>
          hhSelftestDirectory.allocate_child_owned
            (fn token => owned := SOME token)) ()
        val token = valOf (!owned)
        val _ = hhSelftestDirectory.release_child token
        val _ = expect "failed allocation never retires a colliding directory"
          ((case result of Exn.Exn (OS.SysErr (_, SOME code)) =>
              OS.errorName code = "EEXIST" | _ => false) andalso
           hhSelftestDirectory.child_directory token = occupied andalso
           hhPosixFS.read_text marker = "pre-existing output")
        val _ = remove_tree occupied
      in hhSelftestDirectory.release_child previous end)
  in () end

val _ = if primary_harness () andalso
    (not holyhammer_extended_selftest orelse
     holyhammer_extended_part = SOME "task29")
  then test_hhSelftestDirectory_transactions () else ()

(* Real kernel-object lifetime checks complement the resistant-tail fixture.
   The unrelated live group is never used as a numeric replacement target. *)
fun test_hhSelftestDirectory_stable_groups () =
  hhSelftestDirectory.with_directory (fn () =>
    let
      (* Restore process ownership before the regression harness reports a
         failed oracle; testutils.die exits without unwinding this body. *)
      val report = expect
      fun expect label truth =
        if truth then report label truth else raise Fail label
      val tokens = Unsynchronized.ref
        ([] : (hhSelftestDirectory.child_output *
          Posix.Process.exit_status option Unsynchronized.ref) list)
      fun retire (token, receipt) =
        (ignore (hhSelftestDirectory.retire_owned_group
           {token = token, status = receipt,
                  poll_members = fn () => ()});
         hhSelftestDirectory.release_child token)
      fun cleanup () = List.app retire (!tokens)
      fun launch command register =
        let
          val token = hhSelftestDirectory.allocate_child ()
          val receipt = Unsynchronized.ref NONE
          val _ = tokens := (token, receipt) :: !tokens
          val pid = hhSelftestDirectory.fork_group token register
            (fn () =>
              (Posix.ProcEnv.setpgid {pid = NONE, pgid = NONE};
               Posix.Process.exece
                 ("/bin/sh", ["/bin/sh", "-c", command], [])))
          val _ = Posix.ProcEnv.setpgid {pid = SOME pid, pgid = SOME pid}
            handle OS.SysErr _ => ()
        in (pid, token, receipt) end
      fun body () =
        let
          val (old_pid, old, receipt) = launch "exit 7" (fn _ => ())
          val observed = hhSelftestDirectory.drain_child old_pid
            (fn value => receipt := SOME value)
            (Time.+ (Time.now (), Time.fromSeconds 5))
          val (_, unrelated, _) = launch "while :; do :; done" (fn _ => ())
          val _ = expect "stable empty group cannot signal another live group"
            (observed = SOME (Posix.Process.W_EXITSTATUS 0w7) andalso
             hhSelftestDirectory.group_gone old andalso
             not (hhSelftestDirectory.group_signal old Posix.Signal.term)
             andalso
             not (hhSelftestDirectory.group_signal old Posix.Signal.kill)
             andalso not (hhSelftestDirectory.group_gone unrelated))
          val first = hhSelftestDirectory.retire_owned_group
            {token = old, status = receipt, poll_members = fn () => ()}
          val again = hhSelftestDirectory.retire_owned_group
            {token = old, status = receipt, poll_members = fn () => ()}
          val early = Exn.capture hhSelftestDirectory.release_child unrelated
          val _ = expect
            "completed group uses cached retirement without signals"
            (first = again andalso
             not (hhSelftestDirectory.group_signal old Posix.Signal.kill)
             andalso not (hhSelftestDirectory.group_gone unrelated))
          val _ = expect "live group keeps its caller-owned output subtree"
            ((case early of Exn.Exn (Fail _) => true | _ => false) andalso
             OS.FileSys.isDir
               (hhSelftestDirectory.child_directory unrelated))
          exception RegisterAbort of unit Unsynchronized.ref
          val identity = Unsynchronized.ref ()
          fun faulty queued abort =
            let
              val registered = Unsynchronized.ref false
              val result = Exn.capture (fn () =>
                Thread_Attributes.with_attributes
                  Thread_Attributes.public_interrupts (fn _ =>
                    launch "while :; do :; done" (fn _ =>
                      (registered := true;
                       if queued then Thread.interrupt (Thread.self ())
                       else ();
                       if abort then raise RegisterAbort identity
                       else ())))) ()
              val (token, receipt) = hd (!tokens)
              val outcome = hhSelftestDirectory.retire_owned_group
                {token = token, status = receipt, poll_members = fn () => ()}
              val first = case result of
                  Exn.Exn (RegisterAbort payload) => abort andalso
                    payload = identity
                | Exn.Exn error => not abort andalso Exn.is_interrupt error
                | _ => false
              val _ = expect "group registration preserves exact first cause"
                (first andalso !registered andalso
                 Option.isSome (!receipt) andalso
                 #status outcome = valOf (!receipt) andalso
                 hhSelftestDirectory.group_gone token andalso
                 OS.FileSys.isDir
                   (hhSelftestDirectory.child_directory token))
            in hhSelftestDirectory.release_child token end
          val _ = faulty false true
          val _ = faulty true true
          val _ = faulty true false
          val legacy = Exn.capture hhSelftestDirectory.retire_group
            {pid = old_pid, status = receipt, poll_members = fn () => ()}
        in expect "numeric-only legacy group retirement fails closed"
             (case legacy of Exn.Exn (Fail _) => true | _ => false)
        end
      val result = Exn.capture body ()
      val cleaned = Exn.capture cleanup ()
    in case result of Exn.Exn error => Exn.reraise error
      | Exn.Res () => Exn.release cleaned
    end)

val _ = if primary_harness () andalso
    holyhammer_extended_part = SOME "task29"
  then test_hhSelftestDirectory_stable_groups () else ()

fun task15_real_close left right =
  Real.abs (left - right) < 0.0000000001

fun test_hhLearnData_chunk_compare () =
  let
    val long = String.implode (List.tabulate (10017, fn _ => #"x"))
    val binary = String.implode [Char.chr 0, Char.chr 128, Char.chr 255]
    val cases = [("", ""), ("", long), (long, ""), (long, long),
      (long, long ^ "z"), (long ^ "z", long),
      (long ^ "a", long ^ "b"), (long ^ "b", long ^ "a"),
      (binary, binary), (binary, binary ^ "a"),
      (String.substring (long, 0, 1023) ^ "a",
       String.substring (long, 0, 1023) ^ "b"),
      (String.substring (long, 0, 1024) ^ "b",
       String.substring (long, 0, 1024) ^ "a")]
    val _ = expect "bounded canonical chunks preserve exact native byte order"
      (List.all (fn pair =>
        hhLearnData.compare_canonical_strings_with_checkpoint
        (fn () => ()) pair = String.compare pair) cases)
    exception ComparisonStop of string
    fun interrupt error =
      let val called = ref 0
          fun checkpoint () =
            (called := !called + 1;
             if !called > 2 then raise error else ())
      in Exn.capture
        (hhLearnData.compare_canonical_strings_with_checkpoint checkpoint)
        (long, long) end
    val _ = expect "bounded comparison retains late cancellation exceptions"
      (case interrupt (ComparisonStop "exact payload") of
         Exn.Exn (ComparisonStop message) => message = "exact payload"
       | _ => false)
    val _ = expect "bounded comparison retains Interrupt"
      (case interrupt Interrupt of Exn.Exn error => Exn.is_interrupt error
       | _ => false)
  in () end
val _ = run_primary test_hhLearnData_chunk_compare

fun test_hhCanonicalStream () =
  let
    exception StreamStop of string
    fun cursor closed chunks : hhCanonicalStream.cursor =
      let val remaining = ref chunks
      in {next = fn () => case !remaining of
              [] => NONE
            | piece :: rest => (remaining := rest; SOME piece),
          close = fn () => (remaining := []; closed := !closed + 1)} end
    fun request left right checkpoint =
      let val closed = ref 0
          val result = Exn.capture (fn () =>
            hhCanonicalStream.same_digest_with_checkpoint checkpoint
              {current = fn () => cursor closed left,
               expected = fn () => cursor closed right}) ()
      in (result, !closed) end
    val text = String.implode (List.tabulate (513, fn i =>
      Char.chr (i mod 256)))
    fun split n = ["", String.substring (text, 0, n), "",
      String.extract (text, n, NONE), ""]
    fun legacy text =
      let fun read (offset, wanted) =
            let val n = Int.min (wanted, String.size text - offset)
            in (Byte.stringToBytes (String.substring (text, offset, n)),
                offset + n) end
      in SHA1.sha1String read 0 end
    val _ = expect "canonical streams compare boundaries and hash exact bytes"
      (List.all (fn n => case request [text] (split n) (fn () => ()) of
          (Exn.Res (SOME proof), 2) => #digest proof = legacy text andalso
            #bytes proof = 513
        | _ => false) [0, 1, 63, 64, 255, 256, 512, 513])
    val _ = expect "canonical empty chunks are not end of stream"
      (case request ["", ""] [] (fn () => ()) of
         (Exn.Res (SOME proof), 2) => #bytes proof = 0 andalso
           #digest proof = legacy "" | _ => false)
    val unequal = [("a" ^ text, "b" ^ text),
      (text ^ "a", text ^ "b"), (text, text ^ "a"),
      (text ^ "a", text), ("3:abc2:de", "2:ab3:cde")]
    val _ = expect "canonical streams reject bytes lengths and frame changes"
      (List.all (fn (left, right) => case
          request [left] ["", right, ""] (fn () => ()) of
            (Exn.Res NONE, 2) => true
          | _ => false) unequal)
    val filled = ref 0
    val reader = hhCanonicalStream.comparing_reader_with_checkpoint
      (fn () => ())
      {current = cursor filled (map str (String.explode text)),
       expected = cursor filled (split 255)}
    val (first, ()) = #read reader ((), 257)
    val (last, ()) = #read reader ((), 257)
    val _ = expect "canonical reader fills requests until true EOF"
      (Byte.bytesToString first = String.substring (text, 0, 257) andalso
       Byte.bytesToString last = String.extract (text, 257, NONE) andalso
       #complete reader () andalso #bytes reader () = 513)
    fun exact expected result = case (expected, result) of
        (StreamStop message, Exn.Exn (StreamStop actual)) => message = actual
      | (Interrupt, Exn.Exn error) => Exn.is_interrupt error
      | _ => false
    val baseline = ref 0
    val _ = request [text] (split 63)
      (fn () => baseline := !baseline + 1)
    val _ = expect "canonical failure sweep closes cursors and keeps payload"
      (List.all (fn failure => List.all (fn limit =>
        let val calls = ref 0
            val (result, closed) = request [text] (split 63) (fn () =>
              (calls := !calls + 1;
               if !calls = limit then raise failure else ()))
        in exact failure result andalso
          (* Constructor callbacks may fail before acquiring both cursors. *)
          closed = 2 end)
        (List.tabulate (Int.min (64, !baseline), fn i => i + 1)))
        [StreamStop "canonical callback", Interrupt])
    (* Even an exception captured from the public reader is a collaborator
       failure when raised by a callback, not an internal comparison result. *)
    val mismatch_reader = hhCanonicalStream.comparing_reader_with_checkpoint
      (fn () => ()) {current = cursor (ref 0) ["x"],
                    expected = cursor (ref 0) ["y"]}
    val borrowed_failure = case Exn.capture (#read mismatch_reader) ((), 1) of
        Exn.Exn error => error | _ => raise Fail "missing mismatch fixture"
    val borrowed = Exn.capture (fn () =>
      hhCanonicalStream.equal_with_checkpoint (fn () => raise borrowed_failure)
        {current = fn () => cursor (ref 0) [],
         expected = fn () => cursor (ref 0) []}) ()
    val _ = expect "canonical callbacks retain captured mismatch provenance"
      (case borrowed of Exn.Exn _ => true | _ => false)
    val mismatch_close = Exn.capture (fn () =>
      hhCanonicalStream.equal_with_checkpoint (fn () => ())
        {current = fn () =>
           {next = fn () => SOME "x",
            close = fn () => raise StreamStop "mismatch close"},
         expected = fn () => cursor (ref 0) ["y"]}) ()
    val _ = expect "canonical mismatch does not hide real cleanup failure"
      (case mismatch_close of
         Exn.Exn (StreamStop "mismatch close") => true | _ => false)
    fun failure_case fail_next fail_close fail_factory =
      let
        val closed = ref 0
        fun left () : hhCanonicalStream.cursor =
          {next = fn () => if fail_next then raise StreamStop "next"
                           else NONE,
           close = fn () => (closed := !closed + 1;
             if fail_close then raise StreamStop "close" else ())}
        fun right () = if fail_factory then raise StreamStop "factory"
          else cursor closed []
        val result = Exn.capture (fn () =>
          hhCanonicalStream.same_digest_with_checkpoint (fn () => ())
            {current = left, expected = right}) ()
      in (result, !closed) end
    val _ = expect
      "canonical ownership retains primary errors and joins cleanup"
      ((case failure_case true true false of
          (Exn.Exn (StreamStop "next"), 2) => true | _ => false) andalso
       (case failure_case false true false of
          (Exn.Exn (StreamStop "close"), 2) => true | _ => false) andalso
       (case failure_case false false true of
          (Exn.Exn (StreamStop "factory"), 1) => true | _ => false))
  in () end
val _ = run_primary test_hhCanonicalStream
val _ = run_extended_part "streaming" test_hhCanonicalStream

(* Explicit bounded constituent gate. It reads one caller-supplied certified
   artifact, never theories or a corpus, and compares against the legacy API. *)
fun test_hhCanonicalStream_constituent () =
  let
    fun supplied name = case OS.Process.getEnv name of
        SOME text => text | NONE => raise Fail ("missing " ^ name)
    val path = supplied "HH_STREAM_CONSTITUENT_ARTIFACT"
    val expected_sha1 = supplied "HH_STREAM_CONSTITUENT_SHA1"
    val expected_bytes = valOf (IntInf.fromString
      (supplied "HH_STREAM_CONSTITUENT_BYTES"))
    exception ConstituentDeadline of string
    val deadline = Time.+ (Time.now (), Time.fromSeconds 600)
    val phase = ref "start"
    val calls = ref 0
    fun say text = (print (text ^ "\n"); TextIO.flushOut TextIO.stdOut)
    fun bounded () = if Time.> (Time.now (), deadline)
      then raise ConstituentDeadline (!phase) else ()
    fun checkpoint () =
      (calls := !calls + 1;
       if !calls mod 4096 = 0 then bounded () else ())
    fun measure label action =
      let val _ = phase := label
          val _ = calls := 0
          val _ = bounded ()
          val start = Time.now ()
          val result = action ()
          val us = Time.toMicroseconds (Time.- (Time.now (), start))
          val _ = say (label ^ " elapsed_us=" ^ IntInf.toString us ^
            " guarded_checkpoints=" ^ Int.toString (!calls))
          val _ = bounded ()
      in result end
    val _ = say ("constituent_bytes=" ^
      IntInf.toString (OS.FileSys.fileSize path) ^
      "; deadline600s; one artifact, no theory/corpus load")
    val artifact = measure "actual-artifact-read-decode" (fn () =>
      hhLearnBase.read_artifact_with_checkpoint checkpoint path)
    val rows = hhLearnBase.artifact_evidence artifact
    val _ = say ("validated_rows=" ^ Int.toString (length rows))
    val compatible = hhLearnData.evidence_compatibility (hd rows)
    val activation = hhLearnData.activation
      {scope = hhLearnData.compatibility_scope compatible,
       extractor = hhLearnData.compatibility_extractor compatible,
       mode = hhLearnData.compatibility_mode compatible,
       witness = hhLearnData.compatibility_witness compatible}
    val merged = measure "actual-single-source-merge" (fn () =>
      hhLearnData.merged_active
        (hhLearnData.merge_evidence_with_checkpoint checkpoint activation
          {base = rows, delta = []}))
    val encoded = measure "actual-legacy-evidence-string" (fn () =>
      hhLearnData.encode_evidence_with_checkpoint checkpoint merged)
    val prefix = Int.toString (String.size encoded) ^ ":"
    val legacy_bytes = IntInf.fromInt
      (String.size prefix + String.size encoded)
    fun legacy_cursor () : hhCanonicalStream.cursor =
      let val offset = ref 0
          val prefix_pending = ref true
      in {next = fn () =>
            if !prefix_pending then
              (prefix_pending := false; SOME prefix)
            else if !offset = String.size encoded then NONE else
              let val n = Int.min (127, String.size encoded - !offset)
                  val piece = String.substring (encoded, !offset, n)
                  val _ = offset := !offset + n
              in SOME piece end,
          close = fn () =>
            (prefix_pending := false; offset := String.size encoded)} end
    val proof = measure "actual-stream-count-compare-SHA1" (fn () =>
      hhCanonicalStream.same_digest_with_checkpoint checkpoint
        {current = fn () => hhLearnAssemble.evidence_cursor_with_checkpoint
           checkpoint [merged], expected = legacy_cursor})
    val _ = expect "full-size canonical stream has exact legacy frame bytes"
      (case proof of SOME result => #bytes result = expected_bytes andalso
         #bytes result = legacy_bytes andalso
         #digest result = expected_sha1
       | NONE => false)
    val _ = say ("candidate_framed_bytes=" ^ IntInf.toString expected_bytes ^
      " sha1=" ^ expected_sha1 ^
      "; constituent parity, not the live69-theory aggregate")
  in () end
val _ = run_extended_part "streaming-constituent"
  test_hhCanonicalStream_constituent

(* Independent legacy recomputation: only public immutable data accessors.
   This does not use the optimized comparison to calculate its expectation. *)
fun task28_legacy_source_proof_key proof =
  let
    fun frame text = Int.toString (String.size text) ^ ":" ^ text
    fun sequence tag fields = frame tag ^ frame (Int.toString (length fields))
      ^ String.concat (map frame fields)
    val witness = hd (hhLearnData.source_proof_witnesses proof)
    val evidence = hhLearnData.source_witness_evidence witness
    val source = case hhLearnData.dependency_source evidence of
        hhLearnData.KernelDependencies => sequence "kernel-dependencies"
          [Int.toString (hhLearnData.dependency_original_count evidence),
           sequence "raw-dependencies" (map (fn (name, number) =>
             sequence "dependency-id" [name, Int.toString number])
             (hhLearnData.dependency_raw_ids evidence))]
      | hhLearnData.SuppliedPremises => sequence "supplied-premises"
          (map hhLearnData.fact_id_canonical
            (hhLearnData.dependency_resolved evidence))
    val provenance = case hhLearnData.source_witness_provenance witness of
        hhLearnData.HumanProof => "human"
      | hhLearnData.HammerSuccess => "hammer"
  in sequence "hh-source-proof-key-v1"
    [hhLearnData.fact_id_canonical (hhLearnData.source_proof_owner proof),
     hhLearnData.document_canonical (hhLearnData.source_proof_document proof),
     provenance, source] end

(* These Linux persistence fixtures observe our own exact cache descriptor.
   A positive kernel offset is independent read progress, not a callback count.
   Read-only observations never create a production hook or change the
   reader. *)
fun cache_descriptor_progress matches =
  List.exists (fn leaf =>
    let
      val target = Posix.FileSys.readlink (join "/proc/self/fd" leaf)
      val fields = String.tokens Char.isSpace
        (hhPosixFS.read_text (join "/proc/self/fdinfo" leaf))
      fun field name [] = NONE
        | field name (key :: value :: rest) =
            if key = name then SOME value else field name (value :: rest)
        | field _ [_] = NONE
      val position = Option.mapPartial IntInf.fromString (field "pos:" fields)
      val flags = Option.mapPartial
        (StringCvt.scanString (IntInf.scan StringCvt.OCT))
        (field "flags:" fields)
    in matches target andalso
      (case (position, flags) of
         (SOME count, SOME access) => count > 0 andalso access mod 4 = 0
       | _ => false)
    end handle OS.SysErr _ => false | IO.Io _ => false)
    (directory_entries "/proc/self/fd")

fun cache_same_file path identity contents =
  OS.FileSys.compare (OS.FileSys.fileId path, identity) = EQUAL andalso
  hhPosixFS.read_text path = contents

exception CacheCallbackPayload of string

fun cache_exact_failure expected result = case (expected, result) of
    (CacheCallbackPayload text, Exn.Exn (CacheCallbackPayload actual)) =>
      text = actual
  | (Interrupt, Exn.Exn Interrupt) => true
  | (IO.Io {name, function, cause = Interrupt},
     Exn.Exn (IO.Io {name = actual, function = operation,
                    cause = Interrupt})) => name = actual andalso
        function = operation
  | _ => false

val cache_callback_causes =
  [CacheCallbackPayload "first cache callback", Interrupt,
   IO.Io {name = "cache-callback", function = "checkpoint",
          cause = Interrupt}]

fun test_hhLearnAssemble () =
  let
    val context = Context.snapshot ()
    val theory = "hhLearnBaseFixture"
    val parent_theory = "hhLearnBaseFixtureParent"
    val base_root = OS.FileSys.tmpName () ^ "-task15-base"
    val relocated_root = OS.FileSys.tmpName () ^ "-task15-relocated"
    val state_root = OS.FileSys.tmpName () ^ "-task15-state"
    val readonly_state = OS.FileSys.tmpName () ^ "-task15-readonly-state"
    val _ = remove_tree base_root
    val _ = remove_tree relocated_root
    val _ = remove_tree state_root
    val _ = remove_tree readonly_state
    val generated = hhLearnBase.generate
      {context = context, theories = [parent_theory, theory],
       output_root = base_root}
    val plain = hhLearnBase.load
      {context = context, theories = [theory], base_root = base_root,
       delta = []}
    val serial_progress = ref []
    val parallel_progress = ref []
    fun load_pair workers progress = hhLearnBase.load_with_preparation
      {workers = workers, progress = progress}
      {context = context, theories = [parent_theory, theory],
       base_root = base_root, delta = []}
    val serial_pair = load_pair 1 (fn message =>
      serial_progress := message :: !serial_progress)
    val parallel_pair = load_pair 2 (fn message =>
      parallel_progress := message :: !parallel_progress)
    fun parity (loaded : hhLearnBase.load_result) =
      (hhLearnData.encode_evidence (#evidence loaded),
       map (fn source => (hhLearnBase.loaded_source_theory source,
         hhLearnBase.loaded_source_ordinal_offset source,
         map hhLearnData.encode_evidence
           (hhLearnBase.loaded_source_evidence source))) (#sources loaded),
       map (fn (row : hhLearnBase.resolver_binding) =>
         (#name row, hhLearnData.fact_id_canonical (#id row)))
         (#resolver loaded),
       #hits loaded, #misses loaded, #reextractions loaded)
    val _ = expect "preparation validates real artifacts with serial parity"
      (parity serial_pair = parity parallel_pair andalso
       !serial_progress = !parallel_progress andalso
       #hits parallel_pair = 2 andalso #reextractions parallel_pair = 0)
    val child_entry = valOf (List.find (fn entry => #theory entry = theory)
      (hhLearnBase.read_manifest (join base_root "manifest")))
    val child_path = join base_root (#file child_entry)
    val child_bytes = hhPosixFS.read_text child_path
    val fallback_parity = Exn.capture (fn () =>
      let
        val _ = write_file child_path "malformed preparation fixture"
        val serial = load_pair 1 (fn _ => ())
        val parallel = load_pair 2 (fn _ => ())
      in parity serial = parity parallel andalso
        #hits parallel = 1 andalso #reextractions parallel = 1 end) ()
    val _ = write_file child_path child_bytes
    val _ = expect "parallel rejection retains ordered serial fallback"
      (Exn.release fallback_parity)
    val base_set = hd (hhLearnBase.artifact_evidence
      (hhLearnBase.loaded_source_artifact (hd (#sources plain))))
    val source_proof = hd (hhLearnData.evidence_source_proofs base_set)
    val repeated = valOf (hhLearnData.source_proof_projection source_proof)
    val repeated_delta = hhLearnData.evidence_set
      {compatibility = hhLearnData.evidence_compatibility base_set,
       facts = [],
       documents = [hhLearnData.document_record
         (hhLearnData.observation_document repeated)],
       source_proofs = [], observations = [repeated]}
    val inactive_goal = ([], boolSyntax.mk_eq
      (Term.mk_var ("task15_inactive", Type.bool),
       Term.mk_var ("task15_inactive", Type.bool)))
    val inactive_owner = hhLearnData.local_fact_id_in context inactive_goal
    val inactive_variant = hhLearnData.feature_variant
      {subject = hhLearnData.fact_subject inactive_owner,
       extractor = "task15-inactive-extractor", mode = true,
       input = "task15-inactive-input", witness = []}
    val inactive_document = hhLearnData.document_id
      {variant = inactive_variant, features = ["task15-inactive-feature"]}
    val inactive_dependency = hhLearnData.dependency_evidence
      {source = hhLearnData.KernelDependencies,
       raw_ids = [("task15MissingTheory", 1500)], original_count = 1,
       intact = false, resolved = [],
       unresolved = [("task15MissingTheory", 1500)]}
    val inactive_witness = hhLearnData.source_witness
      {source = "task15-incomplete-history", evidence = inactive_dependency,
       db_class = hhLearnData.TheoremClass, definition = false,
       pure_logic = false, admitted = false, eligible = false,
       provenance = hhLearnData.HumanProof, audit = ["retained"]}
    val inactive_proof = hhLearnData.source_proof
      {owner = inactive_owner, document = inactive_document,
       witness = inactive_witness}
    val inactive = hhLearnData.evidence_set
      {compatibility = hhLearnData.compatibility
         {scope = hhLearnData.fact_id_scope inactive_owner,
          extractor = "task15-inactive-extractor", mode = true,
          witness = []},
       facts = [], documents = [hhLearnData.document_record inactive_document],
       source_proofs = [inactive_proof], observations = []}
    val active_variant = hhLearnData.feature_variant
      {subject = hhLearnData.fact_subject inactive_owner,
       extractor = hhLearnData.compatibility_extractor
         (hhLearnData.evidence_compatibility base_set),
       mode = true, input = "task15-owner-outside-c", witness = []}
    val active_document = hhLearnData.document_id
      {variant = active_variant, features = ["task15-owner-outside-c"]}
    val active_proof = hhLearnData.source_proof
      {owner = inactive_owner, document = active_document,
       witness = inactive_witness}
    val active_orphan = hhLearnData.evidence_set
      {compatibility = hhLearnData.compatibility
         {scope = hhLearnData.fact_id_scope inactive_owner,
          extractor = hhLearnData.compatibility_extractor
            (hhLearnData.evidence_compatibility base_set),
          mode = true, witness = []},
       facts = [], documents = [hhLearnData.document_record active_document],
       source_proofs = [active_proof], observations = []}
    val loaded = hhLearnBase.load
      {context = context, theories = [theory], base_root = base_root,
       delta = [repeated_delta, active_orphan, inactive]}
    val duplicated : hhLearnBase.load_result =
      {evidence = #evidence loaded, resolver = #resolver loaded,
       sources = #sources loaded @ #sources loaded, delta = #delta loaded,
       activation = #activation loaded, hits = #hits loaded,
       misses = #misses loaded, reextractions = #reextractions loaded}
    val allowed = map (fn {name, id, ...} : hhLearnBase.resolver_binding =>
      {id = id, name = name} : hhLearn.training_allowed) (#resolver loaded)
    val canonical_views = hhLearn.training_views_of_evidence
      {evidence = #evidence loaded, allowed = allowed}
    val canonical_model = hhLearn.train_nb_from_views
      hhLearn.default_constants canonical_views
    val cache = hhLearnAssemble.cache_handle
      {state_root = state_root,
       access = hhLearnAssemble.CacheReadWrite}
    fun assemble cache loaded epoch generation view =
      hhLearnAssemble.assemble_loaded
        {cache = cache, loaded = loaded, delta_source = "task15-journal",
         epoch = epoch, generation = generation, view = view,
         allowed = allowed, constants = hhLearn.default_constants}
    val first = assemble cache duplicated 7 11 "task15-view"
    val second = assemble cache duplicated 7 11 "task15-view"
    val prepared = hhLearnAssemble.prepare_sources (#sources duplicated)
    fun prepared_request cache (loaded : hhLearnBase.load_result) epoch
        generation view allowed delta_source =
      hhLearnAssemble.assemble_prepared
        {cache = cache, prepared = prepared, activation = #activation loaded,
         delta = #delta loaded, expected = #evidence loaded,
         delta_source = delta_source, epoch = epoch, generation = generation,
         view = view, allowed = allowed, constants = hhLearn.default_constants}
    val reused = prepared_request cache duplicated 7 11 "task15-view"
      allowed "task15-journal"
    fun full_parity (left : hhLearnAssemble.result)
        (right : hhLearnAssemble.result) =
      hhLearnData.encode_evidence (#evidence left) =
        hhLearnData.encode_evidence (#evidence right) andalso
      map hhLearnData.encode_evidence (#history left) =
        map hhLearnData.encode_evidence (#history right) andalso
      hhLearnCache.key_canonical (#key (#diagnostics left)) =
        hhLearnCache.key_canonical (#key (#diagnostics right)) andalso
      hhLearn.nb_model_identity (#model left) =
        hhLearn.nb_model_identity (#model right) andalso
      hhLearn.nb_integer_model_counts (#model left) =
        hhLearn.nb_integer_model_counts (#model right) andalso
      hhLearn.nb_rank_allowed (#model left) {goal_features = [], n = 32} =
        hhLearn.nb_rank_allowed (#model right) {goal_features = [], n = 32}
    val prepared_cache = hhLearnAssemble.cache_handle
      {state_root = readonly_state ^ "-prepared",
       access = hhLearnAssemble.CacheDisabled}
    fun traced_call checkpoint observer cache =
      hhLearnAssemble.assemble_prepared_with_timing checkpoint observer
        {cache = cache, prepared = prepared,
         activation = #activation duplicated, delta = #delta duplicated,
         expected = #evidence duplicated, delta_source = "task15-journal",
         epoch = 7, generation = 11, view = "task15-view", allowed = allowed,
         constants = hhLearn.default_constants}
    val components = ref ([] : hhLearnAssemble.assembly_timing list)
    val traced = traced_call (fn () => ())
      (fn item => components := item :: !components) prepared_cache
    val component_names = map #phase (List.rev (!components))
    val _ = expect "assembly component tracing preserves full fresh results"
      (full_parity traced (prepared_request prepared_cache duplicated 7 11
         "task15-view" allowed "task15-journal") andalso
       List.all (fn item => #elapsed_us item >= 0) (!components) andalso
       component_names =
         ["evidence-merge", "canonical-verification",
          "training-views", "assembled-identity", "assembled-path",
          "model-metadata", "assembled-probe-restore", "source-integer-cache",
          "delta-projection", "delta-integer-cache", "integer-composition",
          "model-construction", "model-validation", "model-counts",
          "assembled-artifact", "training-counts"])
    val hit_components = ref ([] : hhLearnAssemble.assembly_timing list)
    val traced_hit = traced_call (fn () => ())
      (fn item => hit_components := item :: !hit_components) cache
    val _ = expect "assembly hit tracing keeps source cache reads lazy"
      (full_parity traced_hit reused andalso
       map #phase (List.rev (!hit_components)) =
         ["evidence-merge", "canonical-verification",
          "training-views", "assembled-identity", "assembled-path",
          "model-metadata", "assembled-probe-restore", "training-counts"]
       andalso
       #source_metrics (#diagnostics traced_hit) = hhLearnCache.empty_metrics)
    exception AssemblyObserverStop of string
    fun observer_failure error = Exn.capture
      (traced_call (fn () => ()) (fn item =>
        if #phase item = "source-integer-cache" then raise error else ()))
      prepared_cache
    val _ = expect "assembly late observer failure retains exact payload"
      (case observer_failure (AssemblyObserverStop "source phase payload") of
         Exn.Exn (AssemblyObserverStop message) =>
           message = "source phase payload"
       | _ => false)
    val _ = expect "assembly late observer retains Interrupt"
      (case observer_failure Interrupt of
         Exn.Exn error => Exn.is_interrupt error | _ => false)
    val cancellation_pending = ref false
    val cancelled_trace = Exn.capture (traced_call
      (fn () => if !cancellation_pending then
        raise AssemblyObserverStop "checkpoint payload" else ())
      (fn item => if #phase item = "training-views" then
        cancellation_pending := true else ())) prepared_cache
    val _ = expect "assembly trace preserves cancellation after real views"
      (case cancelled_trace of Exn.Exn (AssemblyObserverStop message) =>
         message = "checkpoint payload" | _ => false)
    fun canonical_abort boundary limit failure =
      let
        val armed = ref false
        val calls = ref 0
        val completed = ref []
        fun checkpoint () = if !armed then
          (calls := !calls + 1;
           if !calls = limit then raise failure else ()) else ()
        fun observer ({phase, ...} : hhLearnAssemble.assembly_timing) =
          (completed := phase :: !completed;
           if phase = boundary then armed := true else ())
        val result = Exn.capture
          (traced_call checkpoint observer) prepared_cache
      in (result, !calls = limit andalso hd (!completed) = boundary) end
    fun stopped_canonical boundary = List.all (fn limit =>
      let
        val (payload, stopped) = canonical_abort boundary limit
          (AssemblyObserverStop "canonical payload")
        val (interrupted, stopped_interrupt) = canonical_abort boundary limit
          Interrupt
      in stopped andalso stopped_interrupt andalso
        (case payload of Exn.Exn (AssemblyObserverStop message) =>
           message = "canonical payload" | _ => false) andalso
        (case interrupted of Exn.Exn error => Exn.is_interrupt error
         | _ => false) end) [1, 8, 64]
    val _ = expect "assembly canonical copies retain callback provenance"
      (stopped_canonical "evidence-merge")
    val dynamic_fields : (IntInf.int * IntInf.int * string) list =
      [(8, 11, "task15-prepared-epoch"),
       (7, 12, "task15-prepared-generation"),
       (7, 11, "task15-prepared-view")]
    val dynamic_parity = List.all (fn (epoch, generation, view) =>
      full_parity (assemble prepared_cache duplicated epoch generation view)
        (prepared_request prepared_cache duplicated epoch generation view
          allowed "task15-journal")) dynamic_fields
    val plain_parity = full_parity
      (assemble prepared_cache plain 9 0 "task15-no-delta")
      (prepared_request prepared_cache plain 9 0 "task15-no-delta" allowed
        "task15-journal")
    val restricted = prepared_request prepared_cache duplicated 7 11
      "task15-view" [] "task15-journal"
    val restricted_views = hhLearn.training_views_of_evidence
      {evidence = #evidence duplicated, allowed = []}
    val restricted_model = hhLearn.train_nb_from_views
      hhLearn.default_constants restricted_views
    val allowed_discriminator =
      #candidates (#diagnostics reused) > 0 andalso
      #candidates (#diagnostics restricted) =
        #candidates (#diagnostics reused) andalso
      #documents (#diagnostics restricted) =
        #documents (#diagnostics reused) andalso
      #observations (#diagnostics restricted) =
        #observations (#diagnostics reused) andalso
      #source_proofs (#diagnostics restricted) =
        #source_proofs (#diagnostics reused) andalso
      #witnesses (#diagnostics restricted) =
        #witnesses (#diagnostics reused) andalso
      hhLearn.nb_integer_model_counts (#model restricted) =
        hhLearn.nb_integer_model_counts (#model reused) andalso
      null (hhLearn.nb_allowed_thmids (#model restricted)) andalso
      null (hhLearn.nb_rank_allowed (#model restricted)
        {goal_features = [], n = 32}) andalso
      hhLearn.nb_integer_model_counts (#model restricted) =
        hhLearn.nb_integer_model_counts restricted_model andalso
      hhLearnCache.key_canonical (#key (#diagnostics restricted)) <>
        hhLearnCache.key_canonical (#key (#diagnostics reused))
    val changed_source = prepared_request prepared_cache duplicated 7 11
      "task15-view" allowed "task15-changed-delta-source"
    val source_discriminator =
      hhLearnCache.key_canonical (#key (#diagnostics changed_source)) <>
        hhLearnCache.key_canonical (#key (#diagnostics reused)) andalso
      hhLearn.nb_integer_model_counts (#model changed_source) =
        hhLearn.nb_integer_model_counts (#model reused)
    val inactive_activation = hhLearnData.activation
      {scope = hhLearnData.compatibility_scope
         (hhLearnData.evidence_compatibility (#evidence duplicated)),
       extractor = "assembly-new-activation", mode = true, witness = []}
    val recomposed = hhLearnData.merged_active (hhLearnData.merge_evidence
      inactive_activation
      {base = List.concat (map hhLearnBase.loaded_source_evidence
         (#sources plain)), delta = #delta duplicated})
    val changed_activation = hhLearnAssemble.assemble_prepared
      {cache = prepared_cache, prepared = prepared,
       activation = inactive_activation,
       delta = #delta duplicated, expected = recomposed,
       delta_source = "task15-journal", epoch = 7, generation = 11,
       view = "task15-view", allowed = allowed,
       constants = hhLearn.default_constants}
    val activation_discriminator =
      #documents (#diagnostics changed_activation) = 0 andalso
      not (null (#history changed_activation)) andalso
      hhLearnCache.key_canonical (#key (#diagnostics changed_activation)) <>
        hhLearnCache.key_canonical (#key (#diagnostics reused))
    val bad_expected = Exn.capture hhLearnAssemble.assemble_prepared
      {cache = prepared_cache, prepared = prepared,
       activation = #activation duplicated,
       delta = #delta duplicated, expected = #evidence plain,
       delta_source = "task15-journal", epoch = 7, generation = 11,
       view = "task15-view", allowed = allowed,
       constants = hhLearn.default_constants}
    (* Test indexed projection against the unchanged direct list predicate. *)
    val selected_id = hhLearnData.fact_record_id
      (hd (hhLearnData.evidence_facts base_set))
    val selected_scope = hhLearnData.fact_id_scope selected_id
    val extractor = hhLearnData.compatibility_extractor
      (hhLearnData.evidence_compatibility base_set)
    val variant = hhLearnData.feature_variant
      {subject = hhLearnData.fact_subject selected_id, extractor = extractor,
       mode = true, input = "assembly-index-negative-answer",
       witness = [("assembly-index-query", false)]}
    val document = hhLearnData.document_id
      {variant = variant, features = ["assembly-index-feature"]}
    val indexed_evidence = hhLearnData.evidence_set
      {compatibility = hhLearnData.evidence_compatibility base_set,
       facts = [], documents = [hhLearnData.document_record document],
       source_proofs = [], observations = []}
    val variant_descriptor = hhLearnData.compatibility
      {scope = hhLearnData.subject_scope
         (hhLearnData.feature_variant_subject variant),
       extractor = hhLearnData.feature_variant_extractor variant,
       mode = hhLearnData.feature_variant_mode variant,
       witness = hhLearnData.feature_variant_witness variant}
    fun indexed_parity (scope, extractor, mode, witness) =
      let
        val active = hhLearnData.activation
          {scope = scope, extractor = extractor, mode = mode,
           witness = witness}
        val expected = hhLearnData.compatibility_applies active
          variant_descriptor
        val merged = hhLearnData.merge_evidence active
          {base = [indexed_evidence], delta = []}
      in (not (null (hhLearnData.evidence_documents
          (hhLearnData.merged_active merged)))) = expected andalso
        null (hhLearnData.merged_history merged) = expected end
    val scope_entries = hhLearnData.revision_scope_entries selected_scope
    val captured_revisions = map (fn (name, _) =>
      hhLearnData.theory_revision_in context name) scope_entries
    val captured_scope = hhLearnData.revision_scope_of_revisions
      captured_revisions
    val required_entries = hhLearnData.revision_scope_entries
      (hhLearnData.compatibility_scope variant_descriptor)
    val (changed_name, original_hash) =
      case List.find (fn (name, _) => name <> "min") required_entries of
          SOME entry => entry
        | NONE => raise Fail "indexed revision fixture needs a required theory"
    val changed_hash = original_hash ^ "-changed"
    fun change_descriptor
        ({name, hash, parents} : hhLearnData.revision_descriptor) =
      {name = name, hash = if name = changed_name then changed_hash else hash,
       parents = parents} : hhLearnData.revision_descriptor
    fun change_revision revision = hhLearnData.theory_revision
      {owner = hhLearnData.theory_revision_name revision,
       closure = map change_descriptor
         (hhLearnData.theory_revision_descriptors revision)}
    val wrong_revision_scope = hhLearnData.revision_scope_of_revisions
      (map change_revision captured_revisions)
    fun direct_revision_applies scope = hhLearnData.compatibility_applies
      (hhLearnData.activation
        {scope = scope, extractor = extractor, mode = true,
         witness = [("assembly-index-query", false)]}) variant_descriptor
    val revision_discriminator =
      hhLearnData.revision_scope_equal (captured_scope, selected_scope) andalso
      List.exists (fn entry => entry = (changed_name, original_hash))
        scope_entries andalso original_hash <> changed_hash andalso
      not (hhLearnData.revision_scope_equal
        (wrong_revision_scope, selected_scope)) andalso
      List.exists (fn entry => entry = (changed_name, changed_hash))
        (hhLearnData.revision_scope_entries wrong_revision_scope) andalso
      direct_revision_applies captured_scope andalso
      not (direct_revision_applies wrong_revision_scope)
    val conflict = Exn.capture hhLearnData.activation
      {scope = selected_scope, extractor = extractor, mode = true,
       witness = [("assembly-index-query", false),
                  ("assembly-index-query", true)]}
    val indexed_cases =
      [(selected_scope, extractor, true, [("assembly-index-query", false)]),
       (selected_scope, extractor, true, []),
       (selected_scope, extractor, true, [("assembly-index-query", true)]),
       (selected_scope, extractor, true,
         [("assembly-index-query", false), ("assembly-index-query", false)]),
       (selected_scope, extractor, false, [("assembly-index-query", false)]),
       (selected_scope, "other-extractor", true,
         [("assembly-index-query", false)]),
       (wrong_revision_scope, extractor, true,
         [("assembly-index-query", false)]),
       (hhLearnData.empty_revision_scope, extractor, true,
         [("assembly-index-query", false)])]
    val indexed_ok = not (null scope_entries) andalso
      revision_discriminator andalso
      List.all indexed_parity indexed_cases andalso
      (case conflict of Exn.Exn _ => true | _ => false)

    val combination = hhLearnBase.load
      {context = context, theories = [parent_theory, theory],
       base_root = base_root, delta = []}
    val combination_allowed = map (fn
      {name, id, ...} : hhLearnBase.resolver_binding =>
        {id = id, name = name} : hhLearn.training_allowed)
      (#resolver combination)
    val combination_result = hhLearnAssemble.assemble_loaded
      {cache = cache, loaded = combination,
       delta_source = "task15-empty-journal", epoch = 0, generation = 0,
       view = "task15-unseen-ancestor-combination",
       allowed = combination_allowed, constants = hhLearn.default_constants}
    val combination_canonical = hhLearn.train_nb_from_views
      hhLearn.default_constants (#views combination_result)
    val combination_rows = hhLearnCache.canonical_candidates
      [#evidence combination]
    fun strictly_ordered [] = true
      | strictly_ordered [_] = true
      | strictly_ordered (left :: (rest as right :: _)) =
          #ordinal left < #ordinal right andalso strictly_ordered rest
    val combination_ok = length (#sources combination) = 2 andalso
      strictly_ordered combination_rows andalso
      hhLearn.nb_integer_model_counts (#model combination_result) =
        hhLearn.nb_integer_model_counts combination_canonical
    val combination_prepared = hhLearnAssemble.prepare_sources
      (#sources combination)
    val accumulation_root = OS.FileSys.tmpName () ^ "-task15-accumulation"
    val delta_failure_root =
      OS.FileSys.tmpName () ^ "-task15-delta-failure"
    val _ = remove_tree accumulation_root
    val _ = remove_tree delta_failure_root
    val accumulation_readonly = hhLearnAssemble.cache_handle
      {state_root = accumulation_root,
       access = hhLearnAssemble.CacheReadOnly}
    val accumulation_writable = hhLearnAssemble.cache_handle
      {state_root = accumulation_root,
       access = hhLearnAssemble.CacheReadWrite}
    val source_locators = map (valOf o hhLearnBase.loaded_source_integer)
      (#sources combination)
    val installation_bytes = map (fn {path, ...} =>
      (path, hhPosixFS.read_text path)) source_locators
    val _ = List.app (fn {path, ...} => write_file path "abc")
      source_locators
    fun accumulation_request cache view = hhLearnAssemble.assemble_prepared
      {cache = cache, prepared = combination_prepared,
       activation = #activation combination, delta = #delta combination,
       expected = #evidence combination,
       delta_source = "task15-empty-accumulation", epoch = 0,
       generation = 0, view = view, allowed = combination_allowed,
       constants = hhLearn.default_constants}
    (* Populate writable source caches without a usable installed cache.
       Each subsequent call misses its assembled key and must read the exact
       user source file before this one-shot callback aborts. *)
    val callback_root = OS.FileSys.tmpName () ^ "-cache-callback-assembly"
    val callback_cache = hhLearnAssemble.cache_handle
      {state_root = callback_root, access = hhLearnAssemble.CacheReadWrite}
    fun callback_request checkpoint observer view =
      hhLearnAssemble.assemble_prepared_with_timing checkpoint observer
        {cache = callback_cache, prepared = combination_prepared,
         activation = #activation combination, delta = #delta combination,
         expected = #evidence combination,
         delta_source = "cache-callback-user-source", epoch = 0,
         generation = 0, view = view, allowed = combination_allowed,
         constants = hhLearn.default_constants}
    val callback_seed = callback_request (fn () => ()) (fn _ => ())
      "cache-callback-seed"
    val callback_sources = List.filter (fn (path, _) =>
      String.isSubstring "/source-" path)
      (#rebuilds (#source_metrics (#diagnostics callback_seed)))
    val callback_user_path = #1 (hd callback_sources)
    val callback_user_bytes = hhPosixFS.read_text callback_user_path
    val callback_user_id = OS.FileSys.fileId callback_user_path
    val callback_before = directory_entries
      (OS.Path.dir callback_user_path)
    fun callback_assembly_case (index, cause) =
      let
        val fired = ref false
        val later = ref 0
        val phases = ref ([] : string list)
        val attributes = Thread_Attributes.convert_attributes
          (Thread_Attributes.get_attributes ())
        fun checkpoint () =
          if !fired then later := !later + 1
          else if cache_descriptor_progress
              (fn path => path = callback_user_path) then
            (fired := true; raise cause)
          else ()
        val result = Exn.capture (fn () => callback_request checkpoint
          (fn item => phases := #phase item :: !phases)
          ("cache-callback-miss-" ^ Int.toString index)) ()
      in !fired andalso !later = 0 andalso
        cache_exact_failure cause result andalso
        not (List.exists (fn phase => phase = "source-integer-cache" orelse
          phase = "model-construction" orelse phase = "assembled-publish")
          (!phases)) andalso
        cache_same_file callback_user_path callback_user_id
          callback_user_bytes andalso
        not (cache_descriptor_progress
          (fn path => path = callback_user_path)) andalso
        Listsort.sort String.compare
          (directory_entries (OS.Path.dir callback_user_path)) =
          Listsort.sort String.compare callback_before andalso
        Thread_Attributes.convert_attributes
          (Thread_Attributes.get_attributes ()) = attributes
      end
    val callback_assembly_ok = length callback_sources = 2 andalso
      List.all (fn {path, ...} => case hhLearnCache.probe path of
        hhLearnCache.ArtifactReadFailure _ => true | _ => false)
        source_locators andalso
      #conversions (#source_metrics (#diagnostics callback_seed)) > 0 andalso
      List.all callback_assembly_case
        (ListPair.zip (List.tabulate (3, fn x => x), cache_callback_causes))
    val callback_successor = callback_request (fn () => ()) (fn _ => ())
      "cache-callback-successor"
    val _ = expect "cache callback writable assembly aborts before replacement"
      (callback_assembly_ok andalso
       #cache_hits (#source_metrics (#diagnostics callback_successor)) = 2
       andalso #conversions
         (#source_metrics (#diagnostics callback_successor)) = 0 andalso
       hhLearn.nb_integer_model_counts (#model callback_successor) =
         hhLearn.nb_integer_model_counts (#model callback_seed))
    val _ = remove_tree callback_root
    val accumulation_preview = accumulation_request accumulation_readonly
      "task15-source-accumulation"
    val preview_metrics = #source_metrics (#diagnostics accumulation_preview)
    val user_paths = map #1 (List.filter (fn (path, _) =>
      String.isSubstring "/source-" path) (#rebuilds preview_metrics))
    val first_user_path = hd user_paths
    val second_user_path = hd (tl user_paths)
    val _ = mkdirs second_user_path
    val accumulation_assembled_path =
      #cache_path (#diagnostics accumulation_preview)
    val _ = write_file accumulation_assembled_path "abc"
    val (assembled_rejection, assembled_rejection_bytes) =
      case hhLearnCache.probe_assembled accumulation_assembled_path of
          hhLearnCache.AssembledReadFailure (error, bytes) =>
            (hhLearnCache.Rejected (General.exnMessage error), bytes)
        | _ => raise Fail "task15 malformed assembled cache was accepted"
    fun probe_rejection path = case hhLearnCache.probe path of
        hhLearnCache.ArtifactReadFailure (error, 0) =>
          hhLearnCache.Rejected (General.exnMessage error)
      | _ => raise Fail "task15 failure target did not reject at zero bytes"
    val second_user_rejection = probe_rejection second_user_path
    val first_source_failure =
      ((ignore (accumulation_request accumulation_writable
          "task15-source-accumulation"); NONE)
       handle hhLearnCache.CacheFailure fields => SOME fields)
    val {cause = first_source_cause, metrics = first_source_metrics} =
      valOf first_source_failure
    val (first_user_artifact, first_user_bytes) =
      hhLearnCache.read first_user_path
    val _ = hhLearnCache.validate_against_canonical
      (hhLearnBase.artifact_evidence
        (hhLearnBase.loaded_source_artifact (hd (#sources combination))))
      first_user_artifact
    fun replace_reason target replacement (path, reason) =
      if path = target then (path, replacement) else (path, reason)
    val assembled_accumulation_reason =
      (accumulation_assembled_path, assembled_rejection)
    val first_source_reasons = assembled_accumulation_reason ::
      map (replace_reason second_user_path second_user_rejection)
        (#rebuilds preview_metrics)
    fun directory_cause (OS.SysErr (_, SOME code)) =
          OS.errorName code = "EISDIR"
      | directory_cause (IO.Io {cause, ...}) = directory_cause cause
      | directory_cause _ = false
    fun exact_metrics (expected : hhLearnCache.metrics)
                      (actual : hhLearnCache.metrics) =
      #conversions actual = #conversions expected andalso
      #cache_hits actual = #cache_hits expected andalso
      #bytes_read actual = #bytes_read expected andalso
      #bytes_written actual = #bytes_written expected andalso
      #rebuilds actual = #rebuilds expected
    val first_source_expected : hhLearnCache.metrics =
      {conversions = #conversions preview_metrics,
       cache_hits = #cache_hits preview_metrics,
       bytes_read = #bytes_read preview_metrics + assembled_rejection_bytes,
       bytes_written = first_user_bytes,
       rebuilds = first_source_reasons}
    val source_conversion_counts = map (fn source =>
      let
        val artifact = hhLearnBase.loaded_source_artifact source
      in #2 (hhLearnCache.convert
        {key = hhLearnBase.integer_key artifact,
         evidence = hhLearnBase.artifact_evidence artifact})
      end) (#sources combination)
    fun hit_reasons [] = []
      | hit_reasons ((path, reason) :: rest) =
          if path = first_user_path then hit_reasons rest
          else if path = second_user_path then
            (path, second_user_rejection) :: hit_reasons rest
          else (path, reason) :: hit_reasons rest
    val earlier_write_accumulated =
      directory_cause first_source_cause andalso
      exact_metrics first_source_expected first_source_metrics
    val earlier_hit_failure =
      ((ignore (accumulation_request accumulation_writable
          "task15-source-accumulation"); NONE)
       handle hhLearnCache.CacheFailure fields => SOME fields)
    val {cause = earlier_hit_cause, metrics = earlier_hit_metrics} =
      valOf earlier_hit_failure
    val earlier_hit_expected : hhLearnCache.metrics =
      {conversions = hd (tl source_conversion_counts), cache_hits = 1,
       bytes_read = #bytes_read preview_metrics + first_user_bytes +
         assembled_rejection_bytes,
       bytes_written = 0,
       rebuilds = assembled_accumulation_reason ::
         hit_reasons (#rebuilds preview_metrics)}
    val earlier_hit_accumulated = directory_cause earlier_hit_cause andalso
      exact_metrics earlier_hit_expected earlier_hit_metrics
    val _ = OS.FileSys.rmDir second_user_path
    val _ = List.app (fn (path, contents) => write_file path contents)
      installation_bytes
    val delta_loaded = hhLearnBase.load
      {context = context, theories = [parent_theory, theory],
       base_root = base_root, delta = [repeated_delta]}
    val delta_readonly = hhLearnAssemble.cache_handle
      {state_root = delta_failure_root,
       access = hhLearnAssemble.CacheReadOnly}
    val delta_writable = hhLearnAssemble.cache_handle
      {state_root = delta_failure_root,
       access = hhLearnAssemble.CacheReadWrite}
    fun delta_request cache = hhLearnAssemble.assemble_loaded
      {cache = cache, loaded = delta_loaded,
       delta_source = "task15-delta-accumulation", epoch = 2,
       generation = 3, view = "task15-delta-accumulation",
       allowed = combination_allowed, constants = hhLearn.default_constants}
    val delta_preview = delta_request delta_readonly
    val delta_preview_metrics = #source_metrics (#diagnostics delta_preview)
    val delta_path = #1 (valOf (List.find (fn (path, _) =>
      String.isSubstring "/delta-" path)
      (#rebuilds delta_preview_metrics)))
    val _ = mkdirs delta_path
    val delta_rejection = probe_rejection delta_path
    val delta_failure =
      ((ignore (delta_request delta_writable); NONE)
       handle hhLearnCache.CacheFailure fields => SOME fields)
    val {cause = delta_cause, metrics = delta_metrics} = valOf delta_failure
    val delta_expected : hhLearnCache.metrics =
      {conversions = #conversions delta_preview_metrics,
       cache_hits = #cache_hits delta_preview_metrics,
       bytes_read = #bytes_read delta_preview_metrics,
       bytes_written = 0,
       rebuilds =
         [(#cache_path (#diagnostics delta_preview), hhLearnCache.Missing),
          (delta_path, delta_rejection)]}
    val delta_work_accumulated = directory_cause delta_cause andalso
      exact_metrics delta_expected delta_metrics
    val alias_fact = hd (hhLearnData.evidence_facts base_set)
    val alias_variant = hhLearnData.fact_record_variant alias_fact
    val alias_document = valOf (List.find (fn record =>
      hhLearnData.feature_variant_canonical
        (hhLearnData.document_variant
          (hhLearnData.document_record_id record)) =
      hhLearnData.feature_variant_canonical alias_variant)
      (hhLearnData.evidence_documents base_set))
    val delta_alias = "task15-delta-alias"
    val alias_delta_fact = hhLearnData.fact_record
      {id = hhLearnData.fact_record_id alias_fact,
       aliases = [delta_alias], variant = alias_variant,
       db_class = hhLearnData.fact_record_db_class alias_fact,
       definition = hhLearnData.fact_record_definition alias_fact,
       pure_logic = hhLearnData.fact_record_pure_logic alias_fact,
       inventory_ordinal = hhLearnData.fact_record_inventory_ordinal alias_fact,
       human_dependency_order =
         hhLearnData.fact_record_human_dependency_order alias_fact}
    val alias_delta = hhLearnData.evidence_set
      {compatibility = hhLearnData.evidence_compatibility base_set,
       facts = [alias_delta_fact], documents = [alias_document],
       source_proofs = [], observations = []}
    val alias_loaded = hhLearnBase.load
      {context = context, theories = [theory], base_root = base_root,
       delta = [alias_delta]}
    val alias_first = assemble cache alias_loaded 7 13 "task15-alias-union"
    val alias_reload = assemble cache alias_loaded 7 13 "task15-alias-union"
    val merged_alias_fact = valOf (List.find (fn fact =>
      hhLearnData.fact_id_equal (hhLearnData.fact_record_id fact,
        hhLearnData.fact_record_id alias_fact))
      (hhLearnData.evidence_facts (#evidence alias_first)))
    val alias_canonical = hhLearn.train_nb_from_views
      hhLearn.default_constants (#views alias_first)
    val alias_union_ok =
      hhLearnData.fact_record_aliases merged_alias_fact =
        hhLearnData.fact_record_aliases alias_fact @ [delta_alias] andalso
      hhLearnData.fact_record_human_dependency_order merged_alias_fact =
        hhLearnData.fact_record_human_dependency_order alias_fact andalso
      hhLearn.training_human_dependency_order (#views alias_first) =
        hhLearn.training_human_dependency_order (#views alias_reload) andalso
      hhLearn.nb_integer_model_counts (#model alias_first) =
        hhLearn.nb_integer_model_counts alias_canonical andalso
      hhLearn.nb_integer_model_counts (#model alias_reload) =
        hhLearn.nb_integer_model_counts alias_canonical andalso
      (case #status (#diagnostics alias_reload) of
          hhLearnAssemble.AssembledHit => true | _ => false)
    val canonical_counts = hhLearn.nb_integer_model_counts canonical_model
    val first_counts = hhLearn.nb_integer_model_counts (#model first)
    val second_counts = hhLearn.nb_integer_model_counts (#model second)
    val retracted = hhLearn.apply_delta (hhLearn.model_delta
      {source = "task15-retract", schema = "task15-schema",
       policy = hhLearn.training_policy_schema}
      [hhLearn.RemoveSourceProof source_proof,
       hhLearn.RemoveObservation (hhLearnData.observation_id repeated)])
      (#model second)
    val reinstated = hhLearn.apply_delta (hhLearn.model_delta
      {source = "task15-reinstate", schema = "task15-schema",
       policy = hhLearn.training_policy_schema}
      [hhLearn.AddSourceProof source_proof,
       hhLearn.AddObservation repeated]) retracted
    val incremental_restore =
      (hhLearn.validate_model retracted; hhLearn.validate_model reinstated;
       hhLearn.nb_integer_model_counts reinstated = second_counts)
    val features = aiLib.mk_fast_set Int.compare (List.concat (map #features
      (#documents canonical_counts)))
    fun same_optional_real (SOME left) (SOME right) =
          Real.abs (left - right) < 0.0000000001
      | same_optional_real NONE NONE = true
      | same_optional_real _ _ = false
    fun model_agrees model =
      hhLearn.nb_document_count model =
        hhLearn.nb_document_count canonical_model andalso
      List.all (fn feature =>
        hhLearn.nb_document_frequency model feature =
          hhLearn.nb_document_frequency canonical_model feature andalso
        same_optional_real (hhLearn.nb_idf model feature)
          (hhLearn.nb_idf canonical_model feature)) features andalso
      hhLearn.nb_rank_allowed model {goal_features = [], n = length allowed} =
        hhLearn.nb_rank_allowed canonical_model
          {goal_features = [], n = length allowed}
    val first_status = case #status (#diagnostics first) of
        hhLearnAssemble.AssembledRebuilt hhLearnCache.Missing => true
      | _ => false
    val second_status = case #status (#diagnostics second) of
        hhLearnAssemble.AssembledHit => true
      | _ => false
    val stable_model_identity =
      hhLearn.nb_model_identity (#model first) =
        hhLearn.nb_model_identity (#model second)
    val contribution_reuse =
      #cache_hits (#source_metrics (#diagnostics first)) = 1 andalso
      #conversions (#source_metrics (#diagnostics first)) > 0 andalso
      #cache_hits (#source_metrics (#diagnostics second)) = 0 andalso
      #conversions (#source_metrics (#diagnostics second)) = 0 andalso
      null (#rebuilds (#source_metrics (#diagnostics second))) andalso
      #assembled_bytes_read (#diagnostics second) > 0
    val assembled_path = #cache_path (#diagnostics second)
    val _ = hhLearnCache.validate_assembled_file assembled_path
    val (assembled, _) = hhLearnCache.read_assembled assembled_path
    val original_key = hhLearnCache.assembled_key assembled
    val counts = hhLearnCache.assembled_counts assembled
    fun changed field : hhLearnCache.compatibility_key =
      {canonical_digest = #canonical_digest original_key,
       canonical_schema = #canonical_schema original_key,
       extractor = #extractor original_key,
       variant_digest = if field = 1 then "wrong-variant" else
         #variant_digest original_key,
       hash_algorithm = if field = 2 then "wrong-hash" else
         #hash_algorithm original_key,
       hash_modulus = #hash_modulus original_key,
       kernel_schema = if field = 7 then "wrong-kernel" else
         #kernel_schema original_key,
       raw_schema = #raw_schema original_key,
       policy = if field = 3 then "wrong-policy" else #policy original_key,
       constants = if field = 6 then "wrong-constants" else
         #constants original_key,
       revision = #revision original_key,
       view = if field = 8 then SOME "wrong-source-view" else
         #view original_key,
       epoch = if field = 4 then SOME 8 else #epoch original_key,
       generation = if field = 5 then SOME 12 else #generation original_key}
    fun mismatch_rebuild field =
      let
        val wrong = hhLearnCache.assembled_artifact
          {key = changed field, counts = counts}
        val _ = hhLearnCache.publish_assembled assembled_path wrong
        val rebuilt = assemble cache duplicated 7 11 "task15-view"
      in case #status (#diagnostics rebuilt) of
          hhLearnAssemble.AssembledRebuilt (hhLearnCache.Rejected _) => true
        | _ => false
      end
    val mismatches = List.all mismatch_rebuild [1, 2, 3, 4, 5, 6, 7, 8]
    val observation_states = #observations counts
    val semantic_rebuild = case observation_states of
        [] => false
      | row :: _ =>
          let
            val invalid_row : hhLearn.integer_observation_state =
              {observation = #observation row, active = not (#active row),
               effective = [],
               features = #features row}
            val invalid_counts : hhLearn.integer_model_counts =
              {documents = #documents counts, references = #references counts,
               candidates = #candidates counts,
               observations = map (fn old =>
                 if #observation old = #observation row then invalid_row
                 else old) observation_states}
            val invalid = hhLearnCache.assembled_artifact
              {key = original_key, counts = invalid_counts}
            val _ = hhLearnCache.publish_assembled assembled_path invalid
            val rebuilt = assemble cache duplicated 7 11 "task15-view"
          in case #status (#diagnostics rebuilt) of
              hhLearnAssemble.AssembledRebuilt
                (hhLearnCache.Rejected _) => true
            | _ => false
          end
    val epoch_result = assemble cache duplicated 8 11 "task15-view"
    val generation_result = assemble cache duplicated 7 12 "task15-view"
    val view_result = assemble cache duplicated 7 11 "task15-other-view"
    val restricted_allowed : hhLearn.training_allowed list = []
    val restricted = hhLearnAssemble.assemble_loaded
      {cache = cache, loaded = duplicated, delta_source = "task15-journal",
       epoch = 7, generation = 11, view = "task15-view",
       allowed = restricted_allowed, constants = hhLearn.default_constants}
    val separate_v = hhLearn.nb_document_count (#model restricted) =
        hhLearn.nb_document_count (#model first) andalso
      hhLearn.nb_allowed_thmids (#model restricted) = map #name
        restricted_allowed andalso
      #cache_path (#diagnostics restricted) <> assembled_path
    fun missing_rebuild result = case #status (#diagnostics result) of
        hhLearnAssemble.AssembledRebuilt hhLearnCache.Missing => true
      | _ => false
    val distinct_keys = #cache_path (#diagnostics epoch_result) <>
        assembled_path andalso
      #cache_path (#diagnostics generation_result) <> assembled_path andalso
      #cache_path (#diagnostics view_result) <> assembled_path
    val distinct_model_identities =
      hhLearn.nb_model_identity (#model epoch_result) <>
        hhLearn.nb_model_identity (#model first) andalso
      hhLearn.nb_model_identity (#model generation_result) <>
        hhLearn.nb_model_identity (#model first) andalso
      hhLearn.nb_model_identity (#model view_result) <>
        hhLearn.nb_model_identity (#model first)
    val inactive_retained = List.exists (fn evidence =>
      List.exists (fn proof => hhLearnData.source_proof_compare
        (proof, inactive_proof) = EQUAL)
        (hhLearnData.evidence_source_proofs evidence)) (#history first)
    val inactive_excluded = not (List.exists (fn record =>
      hhLearnData.document_equal (hhLearnData.document_record_id record,
        inactive_document))
      (hhLearnData.evidence_documents (#evidence first)))
    val owner_outside_c = List.exists (fn proof =>
      hhLearnData.source_proof_compare (proof, active_proof) = EQUAL)
      (hhLearnData.evidence_source_proofs (#evidence first)) andalso
      not (List.exists (fn fact => hhLearnData.fact_id_equal
        (hhLearnData.fact_record_id fact, inactive_owner))
        (hhLearnData.evidence_facts (#evidence first)))
    val duplicate_observation_count =
      hhLearn.training_observation_count (#views first) =
        hhLearn.training_observation_count canonical_views
    val single_priors = List.all (fn row => #total row >=
      #def_prior_weight hhLearn.default_constants) (#candidates first_counts)
      andalso first_counts = canonical_counts
    val entry = valOf (List.find (fn entry => #theory entry = theory)
      (hhLearnBase.read_manifest (join base_root "manifest")))
    val canonical_path = join base_root (#file entry)
    val canonical_bytes = hhPosixFS.read_text canonical_path
    val canonical_artifact = hhLearnBase.read_artifact canonical_path
    val integer_path = hhLearnBase.integer_cache_path
      {base_path = canonical_path, artifact = canonical_artifact}
    val original_integer_bytes = hhPosixFS.read_text integer_path
    fun corrupt_alias fact = hhLearnData.fact_record
      {id = hhLearnData.fact_record_id fact,
       aliases = ["task15-corrupt-cache-alias"],
       variant = hhLearnData.fact_record_variant fact,
       db_class = hhLearnData.fact_record_db_class fact,
       definition = hhLearnData.fact_record_definition fact,
       pure_logic = hhLearnData.fact_record_pure_logic fact,
       inventory_ordinal = hhLearnData.fact_record_inventory_ordinal fact,
       human_dependency_order =
         hhLearnData.fact_record_human_dependency_order fact}
    fun corrupt_source evidence = hhLearnData.evidence_set
      {compatibility = hhLearnData.evidence_compatibility evidence,
       facts = map corrupt_alias (hhLearnData.evidence_facts evidence),
       documents = hhLearnData.evidence_documents evidence,
       source_proofs = hhLearnData.evidence_source_proofs evidence,
       observations = hhLearnData.evidence_observations evidence}
    val source_locator = valOf
      (hhLearnBase.loaded_source_integer (hd (#sources plain)))
    val (corrupt_artifact, _) = hhLearnCache.convert
      {key = #key source_locator,
       evidence = map corrupt_source
         (hhLearnBase.artifact_evidence canonical_artifact)}
    val corrupt_artifact_bytes = hhLearnCache.encode corrupt_artifact
    val _ = write_file integer_path
      (Byte.bytesToString corrupt_artifact_bytes)
    val semantic_first = assemble cache plain 7 14
      "task15-semantic-source-rejection"
    val semantic_second = assemble cache plain 7 15
      "task15-semantic-source-reuse"
    fun rejected_path path (seen, reason) = path = seen andalso
      case reason of hhLearnCache.Rejected _ => true | _ => false
    val semantic_source_rebuilt =
      hhLearn.nb_integer_model_counts (#model semantic_first) =
        hhLearn.nb_integer_model_counts
          (hhLearn.train_nb_from_views hhLearn.default_constants
            (#views semantic_first)) andalso
      #conversions (#source_metrics (#diagnostics semantic_first)) > 0 andalso
      List.exists (rejected_path integer_path)
        (#rebuilds (#source_metrics (#diagnostics semantic_first))) andalso
      #bytes_read (#source_metrics (#diagnostics semantic_first)) =
        IntInf.fromInt (Word8Vector.length corrupt_artifact_bytes) andalso
      #conversions (#source_metrics (#diagnostics semantic_second)) = 0 andalso
      #cache_hits (#source_metrics (#diagnostics semantic_second)) = 1 andalso
      List.exists (rejected_path integer_path)
        (#rebuilds (#source_metrics (#diagnostics semantic_second)))
    val semantic_user_path = #1 (valOf (List.find
      (fn (path, _) => path <> integer_path)
      (#rebuilds (#source_metrics (#diagnostics semantic_first)))))
    val _ = remove_tree semantic_user_path
    val _ = OS.FileSys.mkDir semantic_user_path
    val semantic_failure_metrics =
      ((ignore (assemble cache plain 7 16
          "task15-semantic-source-failure"); NONE)
       handle hhLearnCache.CacheFailure {metrics, ...} => SOME metrics)
    val semantic_failure_preserved = case semantic_failure_metrics of
        SOME metrics => #bytes_read metrics >=
          IntInf.fromInt (Word8Vector.length corrupt_artifact_bytes) andalso
          List.exists (rejected_path integer_path) (#rebuilds metrics)
      | NONE => false
    val _ = OS.FileSys.rmDir semantic_user_path
    val _ = write_file integer_path original_integer_bytes
    val _ = remove_tree state_root
    val _ = OS.FileSys.remove integer_path
    val removed_loaded = hhLearnBase.load
      {context = context, theories = [theory], base_root = base_root,
       delta = [repeated_delta, active_orphan, inactive]}
    val rebuilt_removed = assemble cache removed_loaded 7 11 "task15-view"
    val removed_correct = model_agrees (#model rebuilt_removed) andalso
      #reextractions removed_loaded = 0 andalso
      #conversions (#source_metrics (#diagnostics rebuilt_removed)) > 0 andalso
      hhPosixFS.read_text canonical_path = canonical_bytes
    val restored_integer = hhLearnBase.generate
      {context = context, theories = [theory], output_root = base_root}
    val readonly_user_root = OS.FileSys.tmpName () ^ "-task15-user-readonly"
    val _ = remove_tree readonly_user_root
    val readonly_user_writable = hhLearnAssemble.cache_handle
      {state_root = readonly_user_root,
       access = hhLearnAssemble.CacheReadWrite}
    val readonly_user_cache = hhLearnAssemble.cache_handle
      {state_root = readonly_user_root,
       access = hhLearnAssemble.CacheReadOnly}
    val restored_integer_bytes = hhPosixFS.read_text integer_path
    val _ = OS.FileSys.remove integer_path
    val user_populated = hhLearnAssemble.assemble_loaded
      {cache = readonly_user_writable, loaded = plain,
       delta_source = "task15-readonly-user", epoch = 0, generation = 0,
       view = "task15-user-populate", allowed = allowed,
       constants = hhLearn.default_constants}
    val user_readonly = hhLearnAssemble.assemble_loaded
      {cache = readonly_user_cache, loaded = plain,
       delta_source = "task15-readonly-user", epoch = 0, generation = 0,
       view = "task15-user-unseen", allowed = allowed,
       constants = hhLearn.default_constants}
    val readonly_user_ok =
      #conversions (#source_metrics (#diagnostics user_populated)) > 0 andalso
      #conversions (#source_metrics (#diagnostics user_readonly)) = 0 andalso
      #cache_hits (#source_metrics (#diagnostics user_readonly)) = 1 andalso
      #bytes_read (#source_metrics (#diagnostics user_readonly)) > 0 andalso
      #bytes_written (#source_metrics (#diagnostics user_readonly)) = 0 andalso
      (case #status (#diagnostics user_readonly) of
          hhLearnAssemble.AssembledMemoryOnly hhLearnCache.Missing => true
        | _ => false) andalso
      not (OS.FileSys.access (#cache_path (#diagnostics user_readonly), [])
        handle OS.SysErr _ => false) andalso
      hhLearn.nb_integer_model_counts (#model user_populated) =
        hhLearn.nb_integer_model_counts (#model user_readonly)
    val _ = write_file integer_path restored_integer_bytes
    val _ = ignore (OS.Process.system
      ("/bin/cp -R " ^ base_root ^ " " ^ relocated_root))
    val _ = ignore (OS.Process.system
      ("/bin/chmod -R a-w " ^ relocated_root))
    val relocated_loaded = hhLearnBase.load
      {context = context, theories = [theory], base_root = relocated_root,
       delta = [repeated_delta, active_orphan, inactive]}
    val readonly_cache = hhLearnAssemble.cache_handle
      {state_root = readonly_state,
       access = hhLearnAssemble.CacheReadWrite}
    val readonly_result = assemble readonly_cache relocated_loaded 7 11
      "task15-readonly-install"
    val readonly_ok = model_agrees (#model readonly_result) andalso
      OS.FileSys.access (#cache_path (#diagnostics readonly_result), []) andalso
      #reextractions relocated_loaded = 0 andalso
      #canonical_extractions restored_integer = 0 andalso
      #cache_hits (#source_metrics (#diagnostics readonly_result)) > 0 andalso
      hhPosixFS.read_text canonical_path = canonical_bytes
    val _ = ignore (OS.Process.system
      ("/bin/chmod -R u+w " ^ relocated_root))
    val memory_path = #cache_path (#diagnostics readonly_result)
    val _ = OS.FileSys.remove memory_path
    val memory_cache = hhLearnAssemble.cache_handle
      {state_root = readonly_state,
       access = hhLearnAssemble.CacheReadOnly}
    val memory_result = assemble memory_cache relocated_loaded 7 11
      "task15-readonly-install"
    val memory_only = case #status (#diagnostics memory_result) of
        hhLearnAssemble.AssembledMemoryOnly hhLearnCache.Missing =>
          not (OS.FileSys.access (memory_path, []) handle OS.SysErr _ => false)
      | _ => false
    val failure_root = OS.FileSys.tmpName () ^ "-task15-failure"
    val _ = remove_tree failure_root
    val failure_readonly = hhLearnAssemble.cache_handle
      {state_root = failure_root,
       access = hhLearnAssemble.CacheReadOnly}
    val failure_preview = assemble failure_readonly loaded 7 11
      "task15-publication-failure"
    val failure_path = #cache_path (#diagnostics failure_preview)
    val _ = mkdirs (OS.Path.dir failure_path)
    val _ = OS.FileSys.mkDir failure_path
    val failure_writable = hhLearnAssemble.cache_handle
      {state_root = failure_root,
       access = hhLearnAssemble.CacheReadWrite}
    val publication_failure =
      ((ignore (assemble failure_writable loaded 7 11
          "task15-publication-failure"); false)
       handle hhLearnCache.CacheFailure _ => true
       | _ => false)
    fun directory_names path =
      let
        val stream = OS.FileSys.openDir path
        fun loop names = case OS.FileSys.readDir stream of
            NONE => (OS.FileSys.closeDir stream; names)
          | SOME name => loop (name :: names)
      in loop [] end
    val no_temporary = not (List.exists (String.isSubstring ".tmp.")
      (directory_names (OS.Path.dir failure_path)))
    val _ = OS.FileSys.rmDir failure_path
    val publication_retry = assemble failure_writable loaded 7 11
      "task15-publication-failure"
    val publication_retry_valid = model_agrees (#model publication_retry)
      andalso (hhLearnCache.validate_assembled_file failure_path; true)
    val direct_root = OS.FileSys.tmpName () ^ "-task15-direct-publish"
    val direct_target = join direct_root "target"
    val _ = remove_tree direct_root
    val _ = mkdirs direct_target
    val direct_temporary = hhPosixFS.write_validated_temp
      {target = direct_target, contents = "task15-direct",
       validate = fn _ => ()}
    val direct_failure =
      ((hhPosixFS.atomic_publish
          {temporary = direct_temporary, target = direct_target}; false)
       handle error => not (Exn.is_interrupt error))
    val direct_cleanup = not
      (OS.FileSys.access (direct_temporary, []) handle OS.SysErr _ => false)
    val interrupted_temporary = ref ""
    val direct_interrupt =
      ((ignore (hhPosixFS.write_validated_temp
          {target = join direct_root "interrupted", contents = "task15",
           validate = fn path =>
             (interrupted_temporary := path; raise Interrupt)}); false)
       handle error => Exn.is_interrupt error)
    val direct_interrupt_cleanup = !interrupted_temporary <> "" andalso
      not (OS.FileSys.access (!interrupted_temporary, [])
        handle OS.SysErr _ => false)
    val store_root = OS.FileSys.tmpName () ^ "-task15-store"
    val _ = remove_tree store_root
    val empty_store = hhLearnAssemble.read_committed
      (hhLearnAssemble.store_handle
        {state_root = store_root, store_id = "task15-store"})
    val store_ok = #epoch empty_store = 0 andalso
      #generation empty_store = 0 andalso null (#evidence empty_store) andalso
      not (OS.FileSys.access (store_root, []) handle OS.SysErr _ => false)
    val store_result = hhLearnAssemble.assemble_store
      {cache = cache,
       store = hhLearnAssemble.store_handle
         {state_root = store_root, store_id = "task15-store"},
       context = context, theories = [theory], base_root = base_root,
       view = "task15-explicit-store", allowed = allowed,
       constants = hhLearn.default_constants}
    val store_canonical = hhLearn.train_nb_from_views
      hhLearn.default_constants (#views store_result)
    val explicit_store_ok = hhLearn.nb_integer_model_counts
      (#model store_result) = hhLearn.nb_integer_model_counts store_canonical
      andalso
      not (OS.FileSys.access (store_root, []) handle OS.SysErr _ => false)
    val framed_sets = [base_set, repeated_delta]
    val legacy_frames = String.concat (map (fn evidence =>
      let val encoded = hhLearnData.encode_evidence evidence
      in Int.toString (String.size encoded) ^ ":" ^ encoded end) framed_sets)
    fun legacy_frame_cursor () : hhCanonicalStream.cursor =
      let val offset = ref 0
      in {next = fn () =>
            if !offset = String.size legacy_frames then NONE else
              let val n = Int.min (63, String.size legacy_frames - !offset)
                  val piece = String.substring (legacy_frames, !offset, n)
                  val _ = offset := !offset + n
              in SOME piece end,
          close = fn () => offset := String.size legacy_frames} end
    fun legacy_frame_read (offset, wanted) =
      let val n = Int.min (wanted, String.size legacy_frames - offset)
      in (Byte.stringToBytes (String.substring (legacy_frames, offset, n)),
          offset + n) end
    val frame_proof = hhCanonicalStream.same_digest_with_checkpoint
      (fn () => ())
      {current = fn () => hhLearnAssemble.evidence_cursor_with_checkpoint
         (fn () => ()) framed_sets, expected = legacy_frame_cursor}
    val _ = expect "canonical stream preserves each legacy frame and digest"
      (case frame_proof of SOME proof =>
         #bytes proof = IntInf.fromInt (String.size legacy_frames) andalso
         #digest proof = SHA1.sha1String legacy_frame_read 0
       | NONE => false)
    val initial_prepared = hhLearnAssemble.prepare_sources (#sources plain)
    val initial = hhLearnAssemble.prepare_initial_canonical_with_checkpoint
      (fn () => ())
      {prepared = initial_prepared, activation = #activation plain,
       expected = #evidence plain}
    fun initial_store store epoch =
      hhLearnAssemble.assemble_initial_with_timing (fn () => ()) (fn _ => ())
        {cache = cache, initial = initial, store = store, epoch = epoch,
         view = "task15-explicit-store", allowed = allowed,
         constants = hhLearn.default_constants}
    val initial_result = initial_store (hhLearnAssemble.store_handle
      {state_root = store_root, store_id = "task15-store"}) 0
    val _ = expect
      "initial canonical proof preserves fresh store/model identity"
      (full_parity store_result initial_result)
    val other_initial = initial_store (hhLearnAssemble.store_handle
      {state_root = store_root ^ "-other", store_id = "task15-other"}) 0
    val _ = expect "initial proof keeps independent consumer view/store keys"
      (hhLearnCache.key_canonical (#key (#diagnostics initial_result)) <>
       hhLearnCache.key_canonical (#key (#diagnostics other_initial)) andalso
       hhLearn.nb_integer_model_counts (#model initial_result) =
       hhLearn.nb_integer_model_counts (#model other_initial))
    val wrong_initial = Exn.capture (fn () =>
      hhLearnAssemble.prepare_initial_canonical_with_checkpoint (fn () => ())
        {prepared = initial_prepared, activation = #activation plain,
         expected = hhLearnData.evidence_set
           {compatibility = hhLearnData.evidence_compatibility
              (#evidence plain), facts = [], documents = [],
            source_proofs = [], observations = []}}) ()
    val initial_compatibility = hhLearnData.evidence_compatibility
      (#evidence plain)
    val wrong_activation = hhLearnData.activation
      {scope = hhLearnData.empty_revision_scope,
       extractor = hhLearnData.compatibility_extractor initial_compatibility,
       mode = hhLearnData.compatibility_mode initial_compatibility,
       witness = hhLearnData.compatibility_witness initial_compatibility}
    val initial_activation_failure = Exn.capture (fn () =>
      hhLearnAssemble.prepare_initial_canonical_with_checkpoint (fn () => ())
        {prepared = initial_prepared, activation = wrong_activation,
         expected = #evidence plain}) ()
    val initial_callback_failure = Exn.capture (fn () =>
      hhLearnAssemble.prepare_initial_canonical_with_checkpoint
        (fn () => raise AssemblyObserverStop "initial proof callback")
        {prepared = initial_prepared, activation = #activation plain,
         expected = #evidence plain}) ()
    val _ = expect "initial proof binds activation and keeps callback payload"
      ((case initial_activation_failure of Exn.Exn _ => true | _ => false)
       andalso (case initial_callback_failure of
          Exn.Exn (AssemblyObserverStop "initial proof callback") => true
        | _ => false))
    val wrong_initial_epoch = Exn.capture (fn () =>
      initial_store (hhLearnAssemble.store_handle
        {state_root = store_root, store_id = "task15-store"}) 1) ()
    val _ = expect "initial proof rejects different evidence and actual epoch"
      ((case wrong_initial of Exn.Exn _ => true | _ => false) andalso
       (case wrong_initial_epoch of Exn.Exn _ => true | _ => false))
    val nonempty_store_root = OS.FileSys.tmpName () ^ "-task15-store-nonempty"
    val _ = remove_tree nonempty_store_root
    val nonempty_store = hhLearnAssemble.store_handle
      {state_root = nonempty_store_root, store_id = "task15-nonempty"}
    val store_writer = hhLearnStore.open_writer
      {state_dir = nonempty_store_root, store_id = "task15-nonempty",
       reset_epoch = 0, snapshot_generation = 0}
    val store_insert = hhLearnStore.insert_observation
      {compatibility = hhLearnData.evidence_compatibility base_set,
       document = hhLearnData.document_record
         (hhLearnData.observation_document repeated),
       observation = repeated}
    val store_commit = hhLearnStore.commit store_writer
      {epoch = 0, operations = [store_insert], cancelled = fn () => false,
       attempts = 1, backoff = Time.zeroTime}
    val initial_nonempty = Exn.capture (fn () =>
      initial_store nonempty_store 0) ()
    val _ = expect "initial proof refuses a freshly committed nonempty store"
      (case initial_nonempty of Exn.Exn _ => true | _ => false)
    val store_digest = case store_commit of
        hhLearnStore.Durable {digest, ...} => digest
      | _ => raise Fail "task15 initial store commit failed"
    val incomplete_transaction = hhLearnStore.transaction_bytes
      (hhLearnStore.encode_transaction
        {epoch = 0, sequence = 2, previous_digest = store_digest,
         operations = [hhLearnStore.reset]})
    val nonempty_state = join nonempty_store_root "state"
    val committed_bytes = hhPosixFS.read_text nonempty_state
    val _ = write_file nonempty_state (committed_bytes ^
      String.substring (incomplete_transaction, 0, 12))
    val committed_prefix = hhLearnAssemble.read_committed nonempty_store
    val prefix_result = hhLearnAssemble.assemble_store
      {cache = cache, store = nonempty_store, context = context,
       theories = [parent_theory, theory], base_root = base_root,
       view = "task15-committed-prefix", allowed = combination_allowed,
       constants = hhLearn.default_constants}
    val prefix_reload = hhLearnAssemble.assemble_store
      {cache = cache, store = nonempty_store, context = context,
       theories = [parent_theory, theory], base_root = base_root,
       view = "task15-committed-prefix", allowed = combination_allowed,
       constants = hhLearn.default_constants}
    val store_reset = hhLearnStore.commit store_writer
      {epoch = 0, operations = [hhLearnStore.reset],
       cancelled = fn () => false, attempts = 1,
       backoff = Time.zeroTime}
    val after_reset = hhLearnAssemble.read_committed nonempty_store
    val initial_reset = Exn.capture (fn () =>
      initial_store nonempty_store 1) ()
    val _ = expect
      "initial proof refuses recovered empty evidence at later generation"
      (case initial_reset of Exn.Exn _ => true | _ => false)
    val historical_store = hhLearnAssemble.read_committed_at_generation
      {store = nonempty_store, generation = 1}
    val wrong_historical_identity = Exn.capture (fn () =>
      hhLearnAssemble.read_committed_at_generation
        {store = hhLearnAssemble.store_handle
          {state_root = nonempty_store_root, store_id = "wrong-store"},
         generation = 1}) ()
    val reset_result = hhLearnAssemble.assemble_store
      {cache = cache, store = nonempty_store, context = context,
       theories = [parent_theory, theory], base_root = base_root,
       view = "task15-after-reset", allowed = combination_allowed,
       constants = hhLearn.default_constants}
    val nonempty_store_ok =
      (case store_commit of hhLearnStore.Durable _ => true | _ => false)
      andalso #epoch committed_prefix = 0 andalso
      #generation committed_prefix = 1 andalso
      not (null (#evidence committed_prefix)) andalso
      #epoch (#diagnostics prefix_result) = 0 andalso
      #generation (#diagnostics prefix_result) = 1 andalso
      hhLearn.nb_integer_model_counts (#model prefix_result) =
        hhLearn.nb_integer_model_counts (#model prefix_reload) andalso
      (case #status (#diagnostics prefix_reload) of
          hhLearnAssemble.AssembledHit => true | _ => false) andalso
      (case store_reset of hhLearnStore.Durable _ => true | _ => false)
      andalso #epoch after_reset = 1 andalso #generation after_reset = 2
      andalso null (#evidence after_reset) andalso
      #generation (#latest historical_store) = 2 andalso
      #epoch (#prefix historical_store) = 0 andalso
      #source (#prefix historical_store) = #source committed_prefix andalso
      map hhLearnData.encode_evidence (#evidence (#prefix historical_store)) =
        map hhLearnData.encode_evidence (#evidence committed_prefix) andalso
      (case wrong_historical_identity of Exn.Exn _ => true | _ => false)
      andalso
      #epoch (#diagnostics reset_result) = 1 andalso
      #generation (#diagnostics reset_result) = 2 andalso
      #cache_path (#diagnostics reset_result) <>
        #cache_path (#diagnostics prefix_result)
    val published_valid =
      (hhLearnCache.validate_assembled_file
         (#cache_path (#diagnostics rebuilt_removed)); true)
    val _ = expect "prepared assembly preserves full models and dynamic seals"
      (full_parity first reused andalso
       #conversions (#source_metrics (#diagnostics reused)) = 0 andalso
       null (#rebuilds (#source_metrics (#diagnostics reused))) andalso
       dynamic_parity andalso plain_parity
       andalso allowed_discriminator andalso source_discriminator andalso
       activation_discriminator andalso
       (case bad_expected of Exn.Exn _ => true | _ => false))
    val _ = expect "indexed activation matches exact list membership"
      indexed_ok
    val _ = remove_tree base_root
    val _ = remove_tree relocated_root
    val _ = remove_tree state_root
    val _ = remove_tree readonly_state
    val _ = remove_tree failure_root
    val _ = remove_tree readonly_user_root
    val _ = remove_tree direct_root
    val _ = remove_tree nonempty_store_root
    val _ = remove_tree accumulation_root
    val _ = remove_tree delta_failure_root
  in
    expect "hhLearnAssemble canonical composition and reload agree exactly"
      (#complete generated andalso first_status andalso second_status andalso
       canonical_counts = first_counts andalso first_counts = second_counts andalso
       model_agrees (#model first) andalso model_agrees (#model second) andalso
       incremental_restore andalso contribution_reuse andalso
       stable_model_identity);
    expect "hhLearnAssemble composes ordered base and delta aliases once"
      alias_union_ok;
    expect "hhLearnAssemble globally deduplicates shared C D O and priors"
      (duplicate_observation_count andalso single_priors andalso separate_v
       andalso combination_ok);
    expect "hhLearnAssemble retains inactive incomplete history outside IDF"
      (inactive_retained andalso inactive_excluded andalso
       owner_outside_c andalso
       #documents (#diagnostics first) =
         hhLearn.training_document_count canonical_views);
    expect "hhLearnAssemble rejects all model cache identity mismatches"
      (mismatches andalso semantic_rebuild);
    expect "hhLearnAssemble epoch generation and view identities invalidate"
      (distinct_keys andalso missing_rebuild epoch_result andalso
       missing_rebuild generation_result andalso missing_rebuild view_result
       andalso distinct_model_identities);
    expect "hhLearnAssemble rebuilds attributed semantic source rejection"
      (semantic_source_rebuilt andalso semantic_failure_preserved);
    expect "hhLearnAssemble rebuilds removed derived data from canonical strings"
      removed_correct;
    expect "hhLearnAssemble reads installation data but writes only user caches"
      (readonly_ok andalso memory_only);
    expect "hhLearnAssemble readonly access reuses valid user source caches"
      readonly_user_ok;
    expect "hhLearnAssemble failure retains earlier conversion and publication"
      earlier_write_accumulated;
    expect "hhLearnAssemble failure retains earlier source hit and reads"
      earlier_hit_accumulated;
    expect "hhLearnAssemble delta failure retains completed source metrics"
      delta_work_accumulated;
    expect "hhLearnAssemble missing store handles are read-only and isolated"
      store_ok;
    expect "hhLearnAssemble explicit store composition agrees with rebuild"
      explicit_store_ok;
    expect "hhLearnAssemble uses committed prefixes generations and resets"
      nonempty_store_ok;
    expect "hhLearnAssemble publishes decodable assembled artifacts"
      published_valid;
    expect "hhLearnAssemble publication failure is atomic and retryable"
      publication_failure;
    expect "hhLearnAssemble publication failure removes its temporary"
      no_temporary;
    expect "hhLearnAssemble retries failed atomic publication"
      publication_retry_valid;
    expect "hhPosixFS direct rename failure removes its validated temporary"
      (direct_failure andalso direct_cleanup);
    expect "hhPosixFS direct validation interrupt propagates after cleanup"
      (direct_interrupt andalso direct_interrupt_cleanup)
  end

val _ = run_extended_phase4 test_hhLearnAssemble

fun test_hhLearnAssemble_active_counts () =
  let
    val context = Context.snapshot ()
    fun goal name = ([], boolSyntax.mk_eq
      (Term.mk_var (name, Type.bool), Term.mk_var (name, Type.bool)))
    fun saved name statement = hhLearnData.saved_fact_id_in context
      {owner = "bool", name = name, statement = statement}
    val a = saved "task15_active_a" (goal "task15_a")
    val b = saved "task15_active_b" (goal "task15_b")
    val pure = saved "task15_active_pure" (goal "task15_pure")
    val missing = saved "task15_active_alias" (goal "task15_a")
    val owner = hhLearnData.local_fact_id_in context (goal "task15_owner")
    val active_scope = hhLearnData.revision_scope_of_revisions
      [hhLearnData.theory_revision_in context "bool"]
    val {extractor, ...} = mlFeature.feature_variant_input true
      ([], boolSyntax.T)
    fun document subject input features = hhLearnData.document_id
      {variant = hhLearnData.feature_variant
         {subject = subject, extractor = extractor, mode = true,
          input = input, witness = []},
       features = features}
    val a_document = document (hhLearnData.fact_subject a)
      "task15-a" ["task15-a", "task15-shared"]
    val b_document = document (hhLearnData.fact_subject b)
      "task15-b" ["task15-b", "task15-shared"]
    val pure_document = document (hhLearnData.fact_subject pure)
      "task15-pure" ["task15-pure"]
    val missing_document = document (hhLearnData.fact_subject missing)
      "task15-missing" ["task15-missing"]
    val proof_document = document (hhLearnData.fact_subject owner)
      "task15-proof" ["task15-proof", "task15-shared"]
    val inactive_variant = hhLearnData.feature_variant
      {subject = hhLearnData.fact_subject owner,
       extractor = "task15-inactive-extractor", mode = true,
       input = "task15-inactive", witness = []}
    val inactive_document = hhLearnData.document_id
      {variant = inactive_variant, features = ["task15-inactive"]}
    fun record id document ordinal pure_logic aliases order =
      hhLearnData.fact_record
        {id = id, aliases = aliases,
         variant = hhLearnData.document_variant document,
         db_class = hhLearnData.TheoremClass, definition = false,
         pure_logic = pure_logic, inventory_ordinal = ordinal,
         human_dependency_order = order}
    val a_record = record a a_document 0 false ["task15-base-a"]
      [("human", 2), ("human", 1)]
    val b_record = record b b_document 1 false [] []
    val pure_record = record pure pure_document 2 true [] []
    val missing_record = record missing missing_document 3 false [] []
    fun dependency premises = hhLearnData.dependency_evidence
      {source = hhLearnData.SuppliedPremises, raw_ids = [],
       original_count = length premises, intact = true,
       resolved = premises, unresolved = []}
    fun witness source premises = hhLearnData.source_witness
      {source = source, evidence = dependency premises,
       db_class = hhLearnData.TheoremClass, definition = false,
       pure_logic = false, admitted = true, eligible = true,
       provenance = hhLearnData.HumanProof, audit = [source]}
    val equal_witness = witness "task15-equal-retry" [a]
    val source_proof = hhLearnData.source_proof
      {owner = owner, document = proof_document, witness = equal_witness}
    val first_observation = valOf
      (hhLearnData.source_proof_projection source_proof)
    val second_observation = hhLearnData.proof_observation
      {document = proof_document, premises = [a, b],
       witnesses = [witness "task15-distinct-proof" [a, b]]}
    val missing_observation = hhLearnData.proof_observation
      {document = proof_document, premises = [pure, missing],
       witnesses = [witness "task15-complete-missing" [pure, missing]]}
    val broad_compatibility = hhLearnData.compatibility
      {scope = active_scope, extractor = extractor,
       mode = true, witness = [("task15-irrelevant-bucket", false)]}
    val primary = hhLearnData.evidence_set
      {compatibility = broad_compatibility,
       facts = [a_record, b_record, pure_record, missing_record],
       documents = map hhLearnData.document_record
         [a_document, b_document, pure_document, missing_document,
          proof_document, inactive_document],
       source_proofs = [source_proof],
       observations = [first_observation, second_observation,
         missing_observation]}
    val retry = hhLearnData.evidence_set
      {compatibility = broad_compatibility, facts = [],
       documents = [hhLearnData.document_record proof_document],
       source_proofs = [], observations = [first_observation]}
    val activation = hhLearnData.activation
      {scope = active_scope, extractor = extractor,
       mode = true, witness = []}
    val merged = hhLearnData.merge_evidence activation
      {base = [], delta = [primary, retry]}
    val active = hhLearnData.merged_active merged
    val loaded : hhLearnBase.load_result =
      {evidence = active, resolver = [], sources = [],
       delta = [primary, retry], activation = activation,
       hits = 0, misses = [], reextractions = 0}
    val a_name = valOf (hhLearnData.fact_id_name a)
    val b_name = valOf (hhLearnData.fact_id_name b)
    val pure_name = valOf (hhLearnData.fact_id_name pure)
    val allowed : hhLearn.training_allowed list =
      [{id = a, name = a_name}, {id = b, name = b_name},
       {id = pure, name = pure_name}]
    val state_root = OS.FileSys.tmpName () ^ "-task15-active-counts"
    val _ = remove_tree state_root
    val cache = hhLearnAssemble.cache_handle
      {state_root = state_root, access = hhLearnAssemble.CacheReadWrite}
    fun assemble view allowed = hhLearnAssemble.assemble_loaded
      {cache = cache, loaded = loaded, delta_source = "task15-active-delta",
       epoch = 2, generation = 5, view = view, allowed = allowed,
       constants = hhLearn.default_constants}
    val first = assemble "task15-active" allowed
    val reload = assemble "task15-active" allowed
    val canonical = hhLearn.train_nb_from_views hhLearn.default_constants
      (#views first)
    val counts = hhLearn.nb_integer_model_counts (#model reload)
    val delta_path = #1 (hd
      (#rebuilds (#source_metrics (#diagnostics first))))
    val delta_artifact = #1 (hhLearnCache.read delta_path)
    val corrupt_observation = hhLearnData.proof_observation
      {document = proof_document, premises = [a],
       witnesses = [witness "task15-corrupt-observation" [a]]}
    val first_id = hhLearnData.observation_id_canonical
      (hhLearnData.observation_id first_observation)
    val corrupt_active = hhLearnData.evidence_set
      {compatibility = hhLearnData.evidence_compatibility active,
       facts = hhLearnData.evidence_facts active,
       documents = hhLearnData.evidence_documents active,
       source_proofs = hhLearnData.evidence_source_proofs active,
       observations = map (fn observation =>
         if hhLearnData.observation_id_canonical
           (hhLearnData.observation_id observation) = first_id
         then corrupt_observation else observation)
         (hhLearnData.evidence_observations active)}
    val (corrupt_delta, _) = hhLearnCache.convert
      {key = hhLearnCache.artifact_key delta_artifact,
       evidence = [corrupt_active]}
    val _ = write_file delta_path
      (Byte.bytesToString (hhLearnCache.encode corrupt_delta))
    val delta_rebuilt = assemble "task15-semantic-delta" allowed
    val delta_reused = assemble "task15-semantic-delta-reuse" allowed
    fun rejected_delta (path, reason) = path = delta_path andalso
      case reason of hhLearnCache.Rejected _ => true | _ => false
    val semantic_delta_rebuilt =
      hhLearn.nb_integer_model_counts (#model delta_rebuilt) = counts andalso
      List.exists rejected_delta
        (#rebuilds (#source_metrics (#diagnostics delta_rebuilt))) andalso
      #conversions (#source_metrics (#diagnostics delta_rebuilt)) > 0 andalso
      hhLearn.nb_integer_model_counts (#model delta_reused) = counts andalso
      #conversions (#source_metrics (#diagnostics delta_reused)) = 0 andalso
      #cache_hits (#source_metrics (#diagnostics delta_reused)) = 1
    val a_hash = aiLib.hash_string "task15-a"
    val b_hash = aiLib.hash_string "task15-b"
    val pure_hash = aiLib.hash_string "task15-pure"
    val proof_hash = aiLib.hash_string "task15-proof"
    val shared_hash = aiLib.hash_string "task15-shared"
    val proof_id = hhLearnData.document_canonical proof_document
    fun reference document = List.find (fn (id, _) => id = document)
      (#references counts)
    val exact_references =
      reference (hhLearnData.document_canonical a_document) = SOME
        (hhLearnData.document_canonical a_document, 1) andalso
      reference (hhLearnData.document_canonical b_document) = SOME
        (hhLearnData.document_canonical b_document, 1) andalso
      reference (hhLearnData.document_canonical pure_document) = SOME
        (hhLearnData.document_canonical pure_document, 1) andalso
      reference proof_id = SOME (proof_id, 4) andalso
      length (#references counts) = 4
    val exact_counts = hhLearn.nb_document_count (#model reload) = 5 andalso
      hhLearn.nb_document_frequency (#model reload) shared_hash = SOME 3 andalso
      hhLearn.nb_document_frequency (#model reload) proof_hash = SOME 1 andalso
      hhLearn.nb_tfreq (#model reload) a_name = SOME 1002 andalso
      hhLearn.nb_tfreq (#model reload) b_name = SOME 1001 andalso
      hhLearn.nb_tfreq (#model reload) pure_name = SOME 1000 andalso
      hhLearn.nb_sfreq (#model reload) a_name a_hash = SOME 1000 andalso
      hhLearn.nb_sfreq (#model reload) a_name shared_hash = SOME 1002 andalso
      hhLearn.nb_sfreq (#model reload) a_name proof_hash = SOME 2 andalso
      hhLearn.nb_sfreq (#model reload) b_name b_hash = SOME 1000 andalso
      hhLearn.nb_sfreq (#model reload) b_name shared_hash = SOME 1001 andalso
      hhLearn.nb_sfreq (#model reload) b_name proof_hash = SOME 1 andalso
      hhLearn.nb_sfreq (#model reload) pure_name pure_hash = SOME 1000
    fun idf_is feature expected = case hhLearn.nb_idf (#model reload) feature of
        SOME value => task15_real_close value expected
      | NONE => false
    val exact_idf = idf_is shared_hash (Math.ln (5.0 / 3.0)) andalso
      idf_is proof_hash (Math.ln 5.0)
    val query = [(proof_hash, 1.0), (shared_hash, 0.5)]
    val scores = hhLearn.nb_scores (#model reload)
      {pool = [a_name, b_name, pure_name], goal_features = query}
    val ranking = hhLearn.nb_rank_allowed (#model reload)
      {goal_features = query, n = 3}
    val canonical_ranking = hhLearn.nb_rank_allowed canonical
      {goal_features = query, n = 3}
    val score_and_ranking = not (null scores) andalso not (null ranking) andalso
      ranking = canonical_ranking
    val missing_id = hhLearnData.observation_id_canonical
      (hhLearnData.observation_id missing_observation)
    val missing_state = valOf (List.find
      (fn row => #observation row = missing_id) (#observations counts))
    val projection_ok = not (#active missing_state) andalso
      null (#effective missing_state) andalso
      length (List.filter #active (#observations counts)) = 2
    val retracted = hhLearn.apply_delta (hhLearn.model_delta
      {source = "task15-active-retract", schema = "task15-schema",
       policy = hhLearn.training_policy_schema}
      [hhLearn.RemoveObservation
        (hhLearnData.observation_id second_observation)]) (#model reload)
    val reinstated = hhLearn.apply_delta (hhLearn.model_delta
      {source = "task15-active-reinsert", schema = "task15-schema",
       policy = hhLearn.training_policy_schema}
      [hhLearn.AddObservation second_observation]) retracted
    val nonzero_retraction =
      hhLearn.nb_tfreq retracted a_name = SOME 1001 andalso
      hhLearn.nb_tfreq retracted b_name = SOME 1000 andalso
      hhLearn.nb_sfreq retracted a_name proof_hash = SOME 1 andalso
      hhLearn.nb_sfreq retracted b_name proof_hash = NONE andalso
      hhLearn.nb_integer_model_counts reinstated = counts
    fun parts_equal (left : hhLearn.score_parts)
                    (right : hhLearn.score_parts) =
      ListPair.allEq (fn (a, b) => task15_real_close a b)
        ([#prior left, #positive left, #absent left, #negative left,
          #total left],
         [#prior right, #positive right, #absent right, #negative right,
          #total right])
    fun same_parts model name =
      case (hhLearn.nb_score_parts canonical query name,
            hhLearn.nb_score_parts model query name) of
          (SOME left, SOME right) => parts_equal left right
        | _ => false
    val numeric_scores = List.all (fn model =>
      List.all (same_parts model) [a_name, b_name, pure_name])
      [#model first, #model reload, reinstated]
    val restored_rankings = List.all (fn model =>
      hhLearn.nb_rank_allowed model {goal_features = query, n = 3} =
        canonical_ranking) [#model first, #model reload, reinstated]
    val restricted_allowed : hhLearn.training_allowed list =
      [{id = b, name = b_name}]
    val restricted = assemble "task15-active-restricted" restricted_allowed
    val restricted_v = hhLearn.nb_allowed_thmids (#model restricted) = [b_name]
      andalso hhLearn.nb_rank_allowed (#model restricted)
        {goal_features = query, n = 3} = [b_name] andalso
      hhLearn.nb_document_count (#model restricted) = 5 andalso
      #cache_path (#diagnostics restricted) <>
        #cache_path (#diagnostics reload)
    val assembled_path = #cache_path (#diagnostics reload)
    val assembled = #1 (hhLearnCache.read_assembled assembled_path)
    val first_active = valOf (List.find #active (#observations counts))
    val damaged_state : hhLearn.integer_observation_state =
      {observation = #observation first_active, active = false,
       effective = [], features = #features first_active}
    val damaged_counts : hhLearn.integer_model_counts =
      {documents = #documents counts, references = #references counts,
       candidates = #candidates counts,
       observations = map (fn row => if #observation row =
         #observation first_active then damaged_state else row)
         (#observations counts)}
    val _ = hhLearnCache.publish_assembled assembled_path
      (hhLearnCache.assembled_artifact
        {key = hhLearnCache.assembled_key assembled, counts = damaged_counts})
    val repaired = assemble "task15-active" allowed
    val active_corruption_rejected =
      (case #status (#diagnostics repaired) of
          hhLearnAssemble.AssembledRebuilt (hhLearnCache.Rejected _) => true
        | _ => false) andalso
      hhLearn.nb_integer_model_counts (#model repaired) = counts
    val first_candidate = hd (#candidates counts)
    val invalid_sparse_row : hhLearn.integer_candidate_counts =
      {fact = #fact first_candidate, name = #name first_candidate,
       total = #total first_candidate, frequencies = [(proof_hash, 0)]}
    val invalid_sparse_counts : hhLearn.integer_model_counts =
      {documents = #documents counts, references = #references counts,
       candidates = invalid_sparse_row :: tl (#candidates counts),
       observations = #observations counts}
    val invalid_sparse_rejected =
      ((ignore (hhLearnCache.assembled_artifact
          {key = hhLearnCache.assembled_key assembled,
           counts = invalid_sparse_counts}); false)
       handle Feedback.HOL_ERR _ => true | _ => false)
    val invalid_references : hhLearn.integer_model_counts =
      {documents = #documents counts,
       references = map (fn (document, count) =>
         if document = proof_id then (document, count + 1)
         else (document, count)) (#references counts),
       candidates = #candidates counts, observations = #observations counts}
    val invalid_references_rejected =
      ((ignore (hhLearn.restore_nb_from_integer_counts
          hhLearn.default_constants
          {source = "task15-invalid-reference", schema = "task15-schema",
           policy = hhLearn.training_policy_schema}
          (#views first) invalid_references); false)
       handle Feedback.HOL_ERR _ => true | _ => false)
    val active_history = List.exists (fn evidence =>
      List.exists (fn record => hhLearnData.document_equal
        (hhLearnData.document_record_id record, inactive_document))
        (hhLearnData.evidence_documents evidence)) (#history first)
    val inactive_excluded = not (List.exists (fn record =>
      hhLearnData.document_equal
        (hhLearnData.document_record_id record, inactive_document))
      (hhLearnData.evidence_documents (#evidence first)))
    val owner_outside_c = List.exists (fn proof =>
      hhLearnData.fact_id_equal
        (hhLearnData.source_proof_owner proof, owner))
      (hhLearnData.evidence_source_proofs (#evidence first)) andalso
      not (List.exists (fn fact => hhLearnData.fact_id_equal
        (hhLearnData.fact_record_id fact, owner))
        (hhLearnData.evidence_facts (#evidence first)))
    val human_order = hhLearn.training_human_dependency_order (#views reload)
    fun order_of name = Option.map #2
      (List.find (fn (candidate, _) => candidate = name) human_order)
    val _ = remove_tree state_root
  in
    expect "hhLearnAssemble active distinct proofs have exact N df T S and refs"
      (exact_counts andalso exact_references andalso exact_idf andalso
       hhLearn.nb_integer_model_counts canonical = counts);
    expect "hhLearnAssemble active reload preserves scores and restricted V"
      ((case #status (#diagnostics reload) of
          hhLearnAssemble.AssembledHit => true | _ => false) andalso
       score_and_ranking andalso restricted_v andalso
       numeric_scores andalso restored_rankings andalso
       hhLearn.nb_model_identity (#model first) =
         hhLearn.nb_model_identity (#model reload));
    expect "hhLearnAssemble equal retries count once and distinct proofs twice"
      (projection_ok andalso nonzero_retraction andalso
       length human_order = 3 andalso
       order_of a_name = SOME [("human", 2), ("human", 1)] andalso
       order_of b_name = SOME [] andalso order_of pure_name = SOME []);
    expect "hhLearnAssemble mixed buckets project records and retain history"
      (active_history andalso inactive_excluded andalso owner_outside_c);
    expect "hhLearnAssemble rejects active-state sparse and reference corruption"
      (active_corruption_rejected andalso invalid_sparse_rejected andalso
       invalid_references_rejected andalso semantic_delta_rebuilt)
  end

val _ = run_extended_phase4 test_hhLearnAssemble_active_counts

fun test_hhLearnData_identities () =
  let
    val context = Context.snapshot ()
    val true_goal = ([], boolSyntax.T)
    val assumed_true = ([boolSyntax.T], boolSyntax.T)
    val repeated_true = ([boolSyntax.T, boolSyntax.T], boolSyntax.T)
    val bool_variable = Term.mk_var ("x", Type.bool)
    val num_variable = Term.mk_var ("x", numSyntax.num)
    val bool_typed_goal =
      ([], boolSyntax.mk_eq (bool_variable, bool_variable))
    val num_typed_goal =
      ([], boolSyntax.mk_eq (num_variable, num_variable))
    val alpha_x = Term.mk_abs (bool_variable, bool_variable)
    val alpha_y_variable = Term.mk_var ("y", Type.bool)
    val alpha_y = Term.mk_abs (alpha_y_variable, alpha_y_variable)
    val alpha_x_goal = ([], boolSyntax.mk_eq (alpha_x, alpha_x))
    val alpha_y_goal = ([], boolSyntax.mk_eq (alpha_y, alpha_y))
    val true_id = hhLearnData.goal_id_in context true_goal
    val assumed_id = hhLearnData.goal_id_in context assumed_true
    val repeated_id = hhLearnData.goal_id_in context repeated_true
    val alpha_x_id = hhLearnData.goal_id_in context alpha_x_goal
    val alpha_y_id = hhLearnData.goal_id_in context alpha_y_goal
    val alpha_x_capture =
      mlFeature.sfea_of_goal_in context true alpha_x_goal
    val alpha_y_capture =
      mlFeature.sfea_of_goal_in context true alpha_y_goal
    val alpha_x_document = hhLearnData.document_of_captured
      (hhLearnData.goal_subject alpha_x_id) alpha_x_capture
    val alpha_y_document = hhLearnData.document_of_captured
      (hhLearnData.goal_subject alpha_y_id) alpha_y_capture
    val list_fact = hhLearnData.saved_fact_id_in context
      {owner = "list", name = "same", statement = true_goal}
    val arithmetic_fact = hhLearnData.saved_fact_id_in context
      {owner = "arithmetic", name = "same", statement = true_goal}
    val rebound_fact = hhLearnData.saved_fact_id_in context
      {owner = "list", name = "same", statement = assumed_true}
    val local_fact = hhLearnData.local_fact_id_in context true_goal
    val list_revision = hhLearnData.theory_revision_in context "list"
    val arithmetic_revision =
      hhLearnData.theory_revision_in context "arithmetic"
    val shared_scope = hhLearnData.revision_scope_of_revisions
      [list_revision, arithmetic_revision]
    val shared_entries = hhLearnData.revision_scope_entries shared_scope
    val bool_scope = hhLearnData.revision_scope_of_revisions
      [hhLearnData.theory_revision_in context "bool"]
    val unused_num_binder = Term.mk_var ("unused", numSyntax.num)
    val unused_num_abs = Term.mk_abs (unused_num_binder, boolSyntax.T)
    val unused_num_goal =
      ([], boolSyntax.mk_eq (unused_num_abs, unused_num_abs))
    val revision_v1 = hhLearnData.theory_revision
      {owner = "owner",
       closure =
         [{name = "min", hash = "", parents = []},
          {name = "parent", hash = "parent-1", parents = ["min"]},
          {name = "owner", hash = "owner-1", parents = ["parent"]}]}
    val revision_v2 = hhLearnData.theory_revision
      {owner = "owner",
       closure =
         [{name = "min", hash = "", parents = []},
          {name = "parent", hash = "parent-2", parents = ["min"]},
          {name = "owner", hash = "owner-1", parents = ["parent"]}]}
    val revised_owner = hhLearnData.theory_revision
      {owner = "owner",
       closure =
         [{name = "min", hash = "", parents = []},
          {name = "parent", hash = "parent-1", parents = ["min"]},
          {name = "owner", hash = "owner-2", parents = ["parent"]}]}
    val mixed_revision_rejected =
      ((ignore (hhLearnData.revision_scope_of_revisions
          [revision_v1, revised_owner]); false)
       handle Feedback.HOL_ERR _ => true | _ => false)
    val base_context = Context.snapshot ()
    val _ = Feedback.quiet_messages Theory.new_theory
      "hhLearnDataConstOwnerA"
    val _ = Theory.new_constant ("same_owner_fixture", Type.bool)
    val constant_a = Term.prim_mk_const
      {Thy = "hhLearnDataConstOwnerA", Name = "same_owner_fixture"}
    val _ = Context.restore base_context
    val _ = Feedback.quiet_messages Theory.new_theory
      "hhLearnDataConstOwnerB"
    val _ = Theory.new_constant ("same_owner_fixture", Type.bool)
    val constant_b = Term.prim_mk_const
      {Thy = "hhLearnDataConstOwnerB", Name = "same_owner_fixture"}
    val _ = Context.restore base_context
    val constant_a_goal = ([], boolSyntax.mk_eq (constant_a, constant_a))
    val constant_b_goal = ([], boolSyntax.mk_eq (constant_b, constant_b))
    val raw_variant = hhLearnData.feature_variant
      {subject = hhLearnData.goal_subject true_id,
       extractor = "fixture", mode = true, input = "exact", witness = []}
    val raw_document = hhLearnData.document_id
      {variant = raw_variant, features = ["b", "a", "a"]}
    val changed_document = hhLearnData.document_id
      {variant = raw_variant, features = ["a", "c"]}
    val index_fixture =
      {digest = hhLearnData.document_index raw_document,
       canonical = hhLearnData.document_canonical raw_document}
    val conflicting_witness_rejected =
      ((ignore (hhLearnData.feature_variant
          {subject = hhLearnData.goal_subject true_id,
           extractor = "fixture", mode = true, input = "exact",
           witness = [("x", true), ("x", false)]}); false)
       handle Feedback.HOL_ERR _ => true | _ => false)
  in
    expect "legacy structural empty-goal digest remains pinned"
      (hhLearn.structural_goal_sha1 true_goal =
       "d00937cbe86ec82104c734461a4e78348fc28618");
    expect "legacy structural assumed-goal digest remains pinned"
      (hhLearn.structural_goal_sha1 assumed_true =
       "a87a691123875bec300d782e4a29c918efcb3a2f");
    expect "assumption identity is a duplicate-free ordered set"
      (hhLearnData.goal_id_equal (assumed_id, repeated_id));
    expect "hypothesis changes alter local goal identity"
      (not (hhLearnData.goal_id_equal (true_id, assumed_id)));
    expect "term types alter local goal identity"
      (not (hhLearnData.goal_id_equal
        (hhLearnData.goal_id_in context bool_typed_goal,
         hhLearnData.goal_id_in context num_typed_goal)));
    expect "alpha-equivalent goals share structural scoped identity"
      (hhLearnData.goal_id_equal (alpha_x_id, alpha_y_id));
    expect "binder-preserving feature inputs retain distinct documents"
      (not (hhLearnData.document_equal
        (alpha_x_document, alpha_y_document)));
    expect "qualified owner revisions distinguish equal saved base names"
      (not (hhLearnData.fact_id_equal (list_fact, arithmetic_fact)));
    expect "same-base constants from different owners remain distinct"
      (hhLearnData.structural_goal_text constant_a_goal <>
       hhLearnData.structural_goal_text constant_b_goal);
    expect "parent-only revision changes alter canonical revision identity"
      (not (hhLearnData.theory_revision_equal
        (revision_v1, revision_v2)));
    expect "mixed hashes for one theory are rejected"
      mixed_revision_rejected;
    expect "shared revision ancestry is represented once"
      (List.all (fn (name, _) =>
         length (List.filter (fn (other, _) => name = other)
           shared_entries) = 1) shared_entries);
    expect "saved and local namespaces are disjoint"
      (not (hhLearnData.fact_id_equal (list_fact, local_fact)));
    expect "same saved identity rejects inconsistent statement metadata"
      (hhLearnData.fact_id_equal (list_fact, rebound_fact) andalso
       not (hhLearnData.fact_id_consistent (list_fact, rebound_fact)));
    expect "feature result is canonicalized and remains in document identity"
      (hhLearnData.document_features raw_document = ["a", "b"] andalso
       not (hhLearnData.document_equal
         (raw_document, changed_document)));
    expect "matching digest buckets still require exact canonical equality"
      (hhLearnData.indexed_exact_match (index_fixture, index_fixture) andalso
       not (hhLearnData.indexed_exact_match
         (index_fixture,
          {digest = #digest index_fixture, canonical = "collision"})));
    expect "identity indexes validate against canonical data"
      (hhLearnData.valid_index hhLearnData.SHA1_V1 index_fixture andalso
       not (hhLearnData.valid_index hhLearnData.SHA1_V1
         {digest = #digest index_fixture, canonical = "inconsistent"}));
    expect "inconsistent extraction witnesses are rejected"
      conflicting_witness_rejected;
    expect "local scope excludes unrelated ambient revisions"
      (hhLearnData.revision_scope_equal
        (hhLearnData.goal_id_scope true_id, bool_scope));
    expect "unused binder types contribute their owner revision"
      (List.exists (fn (name, _) => name = "num")
        (hhLearnData.revision_scope_entries
          (hhLearnData.goal_id_scope
            (hhLearnData.goal_id_in context unused_num_goal))))
  end

val _ = case OS.Process.getEnv "HHCONFIG_TEST_ROOT" of
    NONE => test_hhLearnData_identities ()
  | SOME _ => ()

(* Shared owner preparation is immutable; no callback crosses invocations. *)
fun test_hhLearnData_prepared_owner () =
  let
    val original = Context.snapshot ()
    fun check () =
      let
        val owner = "hhLearnDataPreparedOwner"
        val hash = "prepared-owner-revision"
        val _ = Theory.link_parents (owner, hash) [("min", "")]
        val context = Context.snapshot ()
        val truth = ([], boolSyntax.T)
        val preparation_calls = ref 0
        val prepared =
          hhLearnData.prepare_saved_fact_owner_in_with_checkpoint
            (fn () => preparation_calls := !preparation_calls + 1)
            context owner
        val preparation_count = !preparation_calls
        val revision = hhLearnData.theory_revision
          {owner = owner, closure =
            [{name = "min", hash = "", parents = []},
             {name = owner, hash = hash, parents = ["min"]}]}
        val expected_scope = hhLearnData.revision_scope_of_revisions [revision]
        fun frame text = Int.toString (String.size text) ^ ":" ^ text
        fun expected name = "19:hh-saved-fact-id-v11:2" ^
          frame (owner ^ "Theory." ^ name) ^
          frame (hhLearnData.theory_revision_canonical revision)
        val expected_statement = hhLearnData.goal_id_statement
          (hhLearnData.goal_id_in context truth)
        fun agrees name id =
          hhLearnData.fact_id_canonical id = expected name andalso
          hhLearnData.fact_id_name id = SOME (owner ^ "Theory." ^ name) andalso
          hhLearnData.fact_id_statement id = expected_statement andalso
          hhLearnData.fact_id_kind id = hhLearnData.SavedSubject andalso
          hhLearnData.revision_scope_equal
            (hhLearnData.fact_id_scope id, expected_scope)
        exception PreparedCancelled of int ref
        val token = ref 0
        val wrapped = IO.Io
          {name = "prepared-owner", function = "checkpoint",
           cause = PreparedCancelled token}
        (* First-owner preparation must propagate the caller's exact cause,
           just as the existing prepared-value construction probes do. *)
        val preparation_boundary = Int.max (1, preparation_count div 2)
        fun cancel_preparation error =
          let
            val calls = ref 0
            val result = Exn.capture (fn () =>
              hhLearnData.prepare_saved_fact_owner_in_with_checkpoint
                (fn () => (calls := !calls + 1;
                  if !calls = preparation_boundary then
                    Exn.reraise error else ())) context owner) ()
          in (result, !calls) end
        val (first_cancelled, first_calls) =
          cancel_preparation (PreparedCancelled token)
        val (first_interrupt, interrupt_first_calls) =
          cancel_preparation Interrupt
        val first_exact = case first_cancelled of
            Exn.Exn (PreparedCancelled found) => found = token
          | _ => false
        val first_interrupt_exact = case first_interrupt of
            Exn.Exn Interrupt => true
          | _ => false
        val construction_calls = ref 0
        fun construct checkpoint name =
          hhLearnData.saved_fact_id_from_prepared_with_checkpoint checkpoint
            prepared {name = name, statement = truth}
        val calibration = construct
          (fn () => construction_calls := !construction_calls + 1) "prepared"
        val boundary = Int.max (1, !construction_calls div 2)
        fun cancel error =
          let
            val calls = ref 0
            val result = Exn.capture (fn () => construct (fn () =>
              (calls := !calls + 1;
               if !calls = boundary then Exn.reraise error else ()))
              "prepared") ()
          in (result, !calls) end
        val _ = Context.restore original
        val ambient = Context.snapshot ()
        val absent_owner =
          ((ignore (hhLearnData.theory_revision_in ambient owner); false)
           handle Feedback.HOL_ERR _ => true)
        val ambient_id = construct (fn () => ()) "prepared"
        val alias_id = construct (fn () => ()) "prepared_alias"
        val (ordinary, ordinary_calls) = cancel (PreparedCancelled token)
        val (interrupt, interrupt_calls) = cancel Interrupt
        val (io_error, io_calls) = cancel wrapped
        val ordinary_exact = case ordinary of
            Exn.Exn (PreparedCancelled found) => found = token
          | _ => false
        val interrupt_exact = case interrupt of
            Exn.Exn Interrupt => true
          | _ => false
        val io_exact = case io_error of
            Exn.Exn (IO.Io {name, function,
              cause = PreparedCancelled found}) =>
                name = "prepared-owner" andalso function = "checkpoint"
                andalso found = token
          | _ => false
        val successor = construct (fn () => ()) "prepared"
      in
        expect "memory first preparation preserves causes"
          (first_exact andalso first_interrupt_exact andalso
           first_calls = preparation_boundary andalso
           interrupt_first_calls = preparation_boundary);
        expect "prepared saved owner retains captured context and bytes"
          (absent_owner andalso agrees "prepared" calibration andalso
           agrees "prepared" ambient_id andalso
           agrees "prepared_alias" alias_id andalso
           not (hhLearnData.fact_id_equal (ambient_id, alias_id)));
        expect "prepared saved owner checkpoints belong to each caller"
          (preparation_count > 0 andalso !construction_calls > 0 andalso
           !preparation_calls = preparation_count andalso ordinary_exact
           andalso interrupt_exact andalso io_exact andalso
           ordinary_calls = boundary andalso interrupt_calls = boundary
           andalso io_calls = boundary andalso agrees "prepared" successor)
      end
    val result = Exn.capture check ()
    val restored = Exn.capture Context.restore original
    val _ = case result of
        Exn.Exn error => Exn.reraise error
      | Exn.Res () => Exn.release restored
  in () end

val _ = case OS.Process.getEnv "HHCONFIG_TEST_ROOT" of
    NONE => test_hhLearnData_prepared_owner ()
  | SOME _ => ()

(* COST-1 additive regressions; the complete preceding fixtures stay exact. *)
fun test_hhLearnData_ordered_accumulator () =
  let
    val context = Context.snapshot ()
    val truth = ([], boolSyntax.T)
    val owner = hhLearnData.saved_fact_id_in context
      {owner = "bool", name = "ordered_merge_owner", statement = truth}
    val scope = hhLearnData.fact_id_scope owner
    val descriptor = hhLearnData.compatibility
      {scope = scope, extractor = "ordered-merge", mode = true, witness = []}
    val activation = hhLearnData.activation
      {scope = scope, extractor = "ordered-merge", mode = true, witness = []}
    val ids = List.tabulate (4, fn index => hhLearnData.saved_fact_id_in
      context {owner = "bool", name = "ordered_fact_" ^ Int.toString index,
               statement = truth})
    fun variant id extractor = hhLearnData.feature_variant
      {subject = hhLearnData.fact_subject id, extractor = extractor,
       mode = true, input = "ordered-input", witness = []}
    fun fact index inactive aliases = hhLearnData.fact_record
      {id = List.nth (ids, index mod 4), aliases = aliases,
       variant = variant (List.nth (ids, index mod 4))
         (if inactive then "inactive-merge" else "ordered-merge"),
       db_class = if index mod 3 = 0 then hhLearnData.DefinitionClass
         else hhLearnData.TheoremClass,
       definition = index mod 3 = 0, pure_logic = index mod 5 = 0,
       inventory_ordinal = index,
       human_dependency_order = [("bool", index), ("bool", index + 1)]}
    fun row index = hhLearnData.evidence_set
      {compatibility = descriptor,
       facts = [fact index false ["source-" ^ Int.toString index, "shared"],
                fact index true ["inactive-" ^ Int.toString index]],
       documents = [], source_proofs = [], observations = []}
    val rows = List.tabulate (24, row)
    val empty = hhLearnData.evidence_set
      {compatibility = descriptor, facts = [], documents = [],
       source_proofs = [], observations = []}
    fun interleave items = List.concat (map (fn item => [empty, item]) items)
    val fields = {base = interleave (List.take (rows, 12)),
                  delta = interleave (List.drop (rows, 12))}
    fun merge checkpoint = hhLearnData.merge_evidence_with_checkpoint
      checkpoint activation fields
    val merged = merge (fn () => ())
    val reversed = hhLearnData.merge_evidence activation
      {base = interleave (rev (List.drop (rows, 12))),
       delta = interleave (rev (List.take (rows, 12)))}
    (* Expectations are selected directly by source position, then passed
       once through the public constructor; no merge/fold builds the oracle. *)
    fun positions index reverse =
      let val values = List.tabulate (6, fn n => index + 4 * n)
      in if reverse then rev values else values end
    fun aliases index reverse = case positions index reverse of
        [] => raise Fail "ordered fixture has no sources"
      | first :: rest => ("source-" ^ Int.toString first) :: "shared" ::
          map (fn n => "source-" ^ Int.toString n) rest
    fun expected reverse = hhLearnData.evidence_set
      {compatibility = descriptor,
       facts = List.tabulate (4, fn index =>
         fact (if reverse then index else 20 + index) false
           (aliases index reverse)),
       documents = [], source_proofs = [], observations = []}
    val canonical = hhLearnData.encode_evidence
    val expected_forward = expected false
    val expected_reverse = expected true
    val _ = expect "ordered accumulator keeps canonical directional fields"
      (canonical (hhLearnData.merged_active merged) =
         canonical expected_forward andalso
       canonical (hhLearnData.merged_active reversed) =
         canonical expected_reverse andalso
       canonical expected_forward <> canonical expected_reverse)
    val _ = expect "ordered accumulator keeps empty inputs and history order"
      (map canonical (hhLearnData.merged_history merged) = map canonical rows
       andalso map canonical (hhLearnData.merged_history reversed) =
         map canonical (rev rows) andalso
       canonical (hhLearnData.merged_active (hhLearnData.merge_evidence
         activation {base = [empty, empty], delta = [empty]})) =
         canonical empty)
    val retained = foldl (fn (item, acc) =>
      hhLearnData.merge_retained acc item) [] rows
    val retained_expected = hhLearnData.evidence_set
      {compatibility = descriptor,
       facts = hhLearnData.evidence_facts expected_forward @
         List.tabulate (4, fn index => fact (20 + index) true
           (map (fn n => "inactive-" ^ Int.toString n)
             (positions index false))),
       documents = [], source_proofs = [], observations = []}
    val _ = expect
      "ordered accumulator preserves legacy retained normalization"
      (case retained of [value] => canonical value =
         canonical retained_expected | _ => false)
    val document = hhLearnData.document_id
      {variant = variant owner "ordered-merge",
       features = ["document", "escaped\000\"\\"]}
    val foreign = hhLearnData.saved_fact_id_in context
      {owner = "list", name = "ordered_foreign", statement = truth}
    fun dependency complete premises = hhLearnData.dependency_evidence
      {source = hhLearnData.KernelDependencies, raw_ids = [("bool", 900)],
       original_count = 1, intact = complete, resolved = premises,
       unresolved = []}
    fun witness name complete premises = hhLearnData.source_witness
      {source = name, evidence = dependency complete premises,
       db_class = hhLearnData.TheoremClass, definition = false,
       pure_logic = false, admitted = true, eligible = complete,
       provenance = hhLearnData.HumanProof, audit = [name]}
    val first_witness = witness "z-first" true [hd ids]
    val second_witness = witness "a-second" true [hd ids]
    fun proof item = hhLearnData.source_proof
      {owner = owner, document = document, witness = item}
    val first_proof = proof first_witness
    val second_proof = proof second_witness
    fun observation items = hhLearnData.proof_observation
      {document = document, premises = [hd ids], witnesses = items}
    fun proofs item observed = hhLearnData.evidence_set
      {compatibility = descriptor, facts = [],
       documents = [hhLearnData.document_record document],
       source_proofs = [item], observations = observed}
    val first_set = proofs first_proof [observation [first_witness]]
    val second_set = proofs second_proof [observation [second_witness]]
    val proof_rows = List.tabulate (16, fn index =>
      if index mod 2 = 0 then first_set else second_set)
    val proof_merge = hhLearnData.merged_active
      (hhLearnData.merge_evidence activation
        {base = interleave (List.take (proof_rows, 8)),
         delta = interleave (List.drop (proof_rows, 8))})
    val merged_proof = hd (hhLearnData.evidence_source_proofs proof_merge)
    val first_text = hhLearnData.source_witness_canonical first_witness
    val second_text = hhLearnData.source_witness_canonical second_witness
    val expected_witnesses = if String.compare (first_text, second_text) = LESS
      then [first_text, second_text] else [second_text, first_text]
    val expected_observation = observation [first_witness, second_witness]
    val observations_expected = hhLearnData.evidence_set
      {compatibility = descriptor, facts = [],
       documents = [hhLearnData.document_record document], source_proofs = [],
       observations = [expected_observation]}
    val observed_only = hhLearnData.evidence_set
      {compatibility = descriptor, facts = [],
       documents = hhLearnData.evidence_documents proof_merge,
       source_proofs = [],
       observations = hhLearnData.evidence_observations proof_merge}
    val _ = expect
      "ordered accumulator retains opaque proof keys and witnesses"
      (length (hhLearnData.evidence_source_proofs proof_merge) = 1 andalso
       map hhLearnData.source_witness_canonical
         (hhLearnData.source_proof_witnesses merged_proof) =
         expected_witnesses andalso
       hhLearnData.source_proof_compare (merged_proof, first_proof) = EQUAL
       andalso task28_legacy_source_proof_key merged_proof =
         task28_legacy_source_proof_key first_proof andalso
       hhLearnData.source_proof_complete merged_proof andalso
       canonical observed_only = canonical observations_expected andalso
       canonical (hhLearnData.decode_evidence (canonical proof_merge)) =
         canonical proof_merge)
    val foreign_proof = proof (witness "foreign" false [foreign])
    val foreign_set = proofs foreign_proof []
    val projected = hhLearnData.merge_evidence activation
      {base = [first_set], delta = [foreign_set]}
    val mixed = hhLearnData.replace_source_proof first_proof foreign_proof
    val mixed_set = proofs mixed []
    val mixed_projected = hhLearnData.merge_evidence activation
      {base = [mixed_set], delta = []}
    val wide_scope = hhLearnData.revision_scope_of_revisions
      [hhLearnData.theory_revision_in context "bool",
       hhLearnData.theory_revision_in context "list"]
    val wide = hhLearnData.activation
      {scope = wide_scope, extractor = "ordered-merge", mode = true,
       witness = []}
    val widened = hhLearnData.merged_active (hhLearnData.merge_evidence wide
      {base = [first_set], delta = [foreign_set]})
    val _ = expect
      "ordered accumulator projects every source before proof union"
      (canonical (hhLearnData.merged_active projected) = canonical first_set
       andalso map canonical (hhLearnData.merged_history projected) =
         [canonical foreign_set] andalso
       null (hhLearnData.evidence_source_proofs
         (hhLearnData.merged_active mixed_projected)) andalso
       map canonical (hhLearnData.merged_history mixed_projected) =
         [canonical mixed_set] andalso
       length (hhLearnData.source_proof_witnesses
         (hd (hhLearnData.evidence_source_proofs widened))) = 2)
    fun rejection function message action = case Exn.capture action () of
        Exn.Exn (Feedback.HOL_ERR error) =>
          Feedback.top_structure_of error = "hhLearnData" andalso
          Feedback.top_function_of error = function andalso
          Feedback.message_of error = message
      | _ => false
    val contradictory = proofs
      (proof (witness "contradictory" true [List.nth (ids, 1)])) []
    val conflict_fields = {base = [first_set, contradictory],
                           delta = [second_set]}
    val conflict_calls = ref 0
    val conflict = rejection "replace_source_proof"
      "complete proof changed premises" (fn () => ignore
        (hhLearnData.merge_evidence_with_checkpoint
          (fn () => conflict_calls := !conflict_calls + 1)
          activation conflict_fields))
    exception OrderedStop of unit ref
    exception OrderedCancelled of unit ref
    val token = ref ()
    val later_reached = ref false
    val conflict_again = rejection "replace_source_proof"
      "complete proof changed premises" (fn () =>
        let val calls = ref 0
            fun checkpoint () =
              (calls := !calls + 1;
               if !calls > !conflict_calls then
                 (later_reached := true; raise OrderedStop token) else ())
        in ignore (hhLearnData.merge_evidence_with_checkpoint checkpoint
          activation conflict_fields) end)
    val rebound = hhLearnData.saved_fact_id_in context
      {owner = "bool", name = "ordered_merge_owner",
       statement = ([boolSyntax.T], boolSyntax.T)}
    fun inactive_document id = hhLearnData.document_id
      {variant = variant id "inactive-merge", features = ["metadata"]}
    fun documents id = hhLearnData.evidence_set
      {compatibility = descriptor, facts = [],
       documents = [hhLearnData.document_record (inactive_document id)],
       source_proofs = [], observations = []}
    val global_rejection = rejection "merge_evidence"
      "inconsistent saved fact metadata" (fn () => ignore
        (hhLearnData.merge_evidence activation
          {base = [first_set, contradictory, documents owner],
           delta = [documents rebound]}))
    val foreign_rebound = hhLearnData.saved_fact_id_in context
      {owner = "list", name = "ordered_foreign",
       statement = ([boolSyntax.T], boolSyntax.T)}
    val nested_metadata = rejection "merge_evidence"
      "inconsistent saved fact metadata" (fn () => ignore
        (hhLearnData.merge_evidence activation
          {base = [proofs (proof (witness "nested" false [foreign])) []],
           delta = [proofs
             (proof (witness "nested" false [foreign_rebound])) []]}))
    val missing_observation = rejection "evidence_set"
      "record references a missing document" (fn () => ignore
        (hhLearnData.evidence_set {compatibility = descriptor, facts = [],
          documents = [], source_proofs = [],
          observations = [expected_observation]}))
    val missing_document = rejection "evidence_set"
      "record references a missing document" (fn () => ignore
        (hhLearnData.evidence_set {compatibility = descriptor, facts = [],
          documents = [], source_proofs = [first_proof], observations = []}))
    val duplicate = rejection "evidence_set" "duplicate fact"
      (fn () => ignore (hhLearnData.evidence_set
        {compatibility = descriptor,
         facts = [fact 0 false [], fact 0 false []], documents = [],
         source_proofs = [], observations = []}))
    val _ = expect "ordered accumulator retains preflight and first conflicts"
      (conflict andalso !conflict_calls > 0 andalso conflict_again
       andalso not (!later_reached) andalso global_rejection
       andalso nested_metadata andalso missing_document
       andalso missing_observation andalso duplicate andalso
       rejection "replace_source_proof" "complete proof changed premises"
         (fn () => ignore (hhLearnData.merge_retained
           [first_set] contradictory)))
    val calls = ref 0
    val measured = merge (fn () => calls := !calls + 1)
    val boundaries = [1, !calls div 2, !calls]
    fun stopped at error =
      let val count = ref 0
          fun checkpoint () =
            (count := !count + 1; if !count = at then raise error else ())
      in Exn.capture (fn () => merge checkpoint) () end
    fun exact error = case error of OrderedStop actual => actual = token
      | _ => false
    val _ = expect "ordered accumulator preserves derived callback boundaries"
      (!calls > 2 andalso
       canonical (hhLearnData.merged_active measured) =
         canonical expected_forward andalso
       List.all (fn at =>
         (case stopped at (OrderedStop token) of
            Exn.Exn error => exact error | _ => false) andalso
         (case stopped at Interrupt of Exn.Exn Interrupt => true | _ => false)
         andalso (case stopped at (OrderedCancelled token) of
            Exn.Exn (OrderedCancelled actual) => actual = token
          | _ => false)
         andalso (case stopped at (IO.Io {name = "ordered boundary",
           function = "checkpoint", cause = Interrupt}) of
             Exn.Exn (IO.Io {name, function, cause = Interrupt}) =>
               name = "ordered boundary" andalso function = "checkpoint"
           | _ => false))
         boundaries andalso
       canonical (hhLearnData.merged_active (merge (fn () => ()))) =
         canonical expected_forward)
  in () end
val _ = run_primary test_hhLearnData_ordered_accumulator
(* End COST-1 additive regressions. *)

fun test_hhLearnData_records_and_codecs () =
  let
    val context = Context.snapshot ()
    val goal = ([], boolSyntax.T)
    val owner = hhLearnData.saved_fact_id_in context
      {owner = "list", name = "codec_owner", statement = goal}
    val premise = hhLearnData.saved_fact_id_in context
      {owner = "bool", name = "codec_premise", statement = goal}
    val capture = mlFeature.sfea_of_goal_in context true goal
    val document = hhLearnData.document_of_captured
      (hhLearnData.fact_subject owner) capture
    val raw = [("list\"\\\n", 7), ("bool", 9)]
    val broken = hhLearnData.dependency_evidence
      {source = hhLearnData.KernelDependencies, raw_ids = raw,
       original_count = 2, intact = false, resolved = [owner],
       unresolved = [("bool", 9)]}
    val complete = hhLearnData.dependency_evidence
      {source = hhLearnData.KernelDependencies, raw_ids = raw,
       original_count = 2, intact = true, resolved = [owner, premise],
       unresolved = []}
    val empty = hhLearnData.dependency_evidence
      {source = hhLearnData.KernelDependencies, raw_ids = [],
       original_count = 0, intact = true, resolved = [], unresolved = []}
    val broken_witness = hhLearnData.source_witness
      {source = "first\nsource", evidence = broken,
       db_class = hhLearnData.TheoremClass, definition = false,
       pure_logic = false, admitted = false, eligible = false,
       provenance = hhLearnData.HumanProof, audit = ["broken", ""]}
    val ineligible = hhLearnData.source_witness
      {source = "first\nsource", evidence = complete,
       db_class = hhLearnData.TheoremClass, definition = false,
       pure_logic = false, admitted = true, eligible = false,
       provenance = hhLearnData.HumanProof, audit = ["seen"]}
    val eligible = hhLearnData.source_witness
      {source = "retry", evidence = complete,
       db_class = hhLearnData.TheoremClass, definition = false,
       pure_logic = false, admitted = true, eligible = true,
       provenance = hhLearnData.HumanProof, audit = ["eligible"]}
    val partial = hhLearnData.source_proof
      {owner = owner, document = document, witness = broken_witness}
    val completed_once = hhLearnData.replace_source_proof partial
      (hhLearnData.source_proof
        {owner = owner, document = document, witness = ineligible})
    val completed = hhLearnData.replace_source_proof completed_once
      (hhLearnData.source_proof
        {owner = owner, document = document, witness = eligible})
    val observation = valOf (hhLearnData.source_proof_projection completed)
    val aliases = ["alias-z", "alias-a", "alias-z"]
    val owner_record = hhLearnData.fact_record
      {id = owner, aliases = aliases,
       variant = hhLearnData.document_variant document,
       db_class = hhLearnData.TheoremClass, definition = true,
       pure_logic = false, inventory_ordinal = 7,
       human_dependency_order = raw}
    val premise_variant = hhLearnData.feature_variant
      {subject = hhLearnData.fact_subject premise, extractor = "fixture",
       mode = true, input = "premise", witness = []}
    val premise_record = hhLearnData.fact_record
      {id = premise, aliases = [], variant = premise_variant,
       db_class = hhLearnData.AxiomClass, definition = false,
       pure_logic = true, inventory_ordinal = 3,
       human_dependency_order = []}
    val scope = hhLearnData.revision_scope_of_revisions
      [hhLearnData.theory_revision_in context "list"]
    val descriptor = hhLearnData.compatibility
      {scope = scope, extractor = "extractor\"\\\n", mode = true,
       witness = [("", false), ("quoted\"", true)]}
    val records = hhLearnData.evidence_set
      {compatibility = descriptor,
       facts = [owner_record, premise_record],
       documents = [hhLearnData.document_record document],
       source_proofs = [completed], observations = [observation]}
    val encoded = hhLearnData.encode_evidence records
    val decoded = hhLearnData.decode_evidence encoded
    exception DecoderStop
    val decode_calls = ref 0
    val decode_limit = ref (NONE : int option)
    fun decode_checkpoint () =
      (decode_calls := !decode_calls + 1;
       case !decode_limit of
           SOME limit => if !decode_calls = limit then raise DecoderStop
             else ()
         | NONE => ())
    val reused = hhLearnData.prepare_evidence_decoder_with_checkpoint
      decode_checkpoint
    val _ = reused encoded
    val _ = decode_calls := 0
    val reused_roundtrip = hhLearnData.encode_evidence (reused encoded)
    val warm_calls = !decode_calls
    val _ = decode_calls := 0
    val _ = decode_limit := SOME (Int.max (1, warm_calls div 2))
    val warm_cancelled = case Exn.capture reused encoded of
        Exn.Exn DecoderStop => true | _ => false
    val _ = decode_limit := NONE
    val recovered_roundtrip = hhLearnData.encode_evidence (reused encoded)
    fun has key fields = List.exists (fn (name, _) => name = key) fields
    fun change_field key change fields = map (fn (name, value) =>
      (name, if name = key then change value else value)) fields
    fun corrupt accepts change =
      let
        val changed = ref false
        fun walk (JSON.OBJECT fields) =
              if not (!changed) andalso accepts fields then
                (changed := true; JSON.OBJECT (change fields))
              else JSON.OBJECT (map (fn (name, value) =>
                (name, walk value)) fields)
          | walk (JSON.ARRAY values) = JSON.ARRAY (map walk values)
          | walk value = value
        val value = walk (JSONParser.parse (JSONParser.openString encoded))
        val _ = if !changed then () else raise Fail "codec mutation missing"
      in JSONPrinter.valueToString value end
    fun fact fields = has "kind" fields andalso has "statement" fields
    fun variant fields = has "subject" fields andalso has "extractor" fields
    fun document fields = has "features" fields andalso has "variant" fields
    fun bad_scope (JSON.ARRAY (JSON.OBJECT first :: rest)) =
          JSON.ARRAY (JSON.OBJECT (change_field "hash"
            (fn _ => JSON.STRING "changed") first) :: rest)
      | bad_scope _ = raise Fail "codec scope mutation missing"
    fun bad_witness (JSON.ARRAY (JSON.OBJECT first :: rest)) =
          JSON.ARRAY (JSON.OBJECT (change_field "answer"
            (fn JSON.BOOL value => JSON.BOOL (not value)
              | _ => raise Fail "codec answer missing") first) :: rest)
      | bad_witness (JSON.ARRAY []) = JSON.ARRAY
          [JSON.OBJECT [("name", JSON.STRING "added-witness"),
                        ("answer", JSON.BOOL true)]]
      | bad_witness _ = raise Fail "codec witness mutation missing"
    fun bad_features (JSON.ARRAY values) =
          JSON.ARRAY (JSON.STRING "changed-feature" :: values)
      | bad_features _ = raise Fail "codec features missing"
    val mutations =
      [corrupt fact (change_field "statement"
         (fn _ => JSON.STRING "invalid structural statement")),
       corrupt fact (change_field "scope" bad_scope),
       corrupt fact (change_field "index" (fn _ => JSON.STRING "changed")),
       corrupt variant (change_field "witness" bad_witness),
       corrupt document (change_field "features" bad_features),
       corrupt fact (fn fields => hd fields :: fields)]
    val warm_rejections = List.all (fn bytes =>
      ((ignore (reused bytes); false)
       handle Feedback.HOL_ERR _ => true | _ => false)) mutations
    fun replace_once old new text =
      let
        val old_size = String.size old
        fun seek index =
          if index + old_size > String.size text then NONE
          else if String.substring (text, index, old_size) = old then
            SOME (String.substring (text, 0, index) ^ new ^
              String.extract (text, index + old_size, NONE))
          else seek (index + 1)
      in valOf (seek 0) end
    val empty_records = hhLearnData.evidence_set
      {compatibility = descriptor, facts = [], documents = [],
       source_proofs = [], observations = []}
    val empty_encoded = hhLearnData.encode_evidence empty_records
    val malformed_rejected =
      ((ignore (hhLearnData.decode_evidence (encoded ^ " ")); false)
       handle Feedback.HOL_ERR _ => true | _ => false)
    val version_rejected =
      ((ignore (hhLearnData.decode_evidence
          (replace_once "\"version\":1" "\"version\":2" encoded)); false)
       handle Feedback.HOL_ERR _ => true | _ => false)
    val bad_count_rejected =
      ((ignore (hhLearnData.dependency_evidence
          {source = hhLearnData.KernelDependencies, raw_ids = raw,
           original_count = 2, intact = true, resolved = [owner],
           unresolved = []}); false)
       handle Feedback.HOL_ERR _ => true | _ => false)
    val over_limit = hhLearnData.dependency_evidence
      {source = hhLearnData.KernelDependencies,
       raw_ids = List.tabulate (21, fn index => ("raw", index)),
       original_count = 21, intact = false, resolved = [],
       unresolved = List.tabulate (21, fn index => ("raw", index))}
    val merge_variant = hhLearnData.feature_variant
      {subject = hhLearnData.fact_subject owner, extractor = "merge",
       mode = false, input = "base", witness = []}
    val other_variant = hhLearnData.feature_variant
      {subject = hhLearnData.fact_subject owner, extractor = "other",
       mode = false, input = "inactive", witness = []}
    fun merge_record variant aliases class = hhLearnData.fact_record
      {id = owner, aliases = aliases, variant = variant, db_class = class,
       definition = false, pure_logic = false,
       inventory_ordinal = 0,
       human_dependency_order = []}
    val packaging = hhLearnData.compatibility
      {scope = hhLearnData.empty_revision_scope, extractor = "unrelated",
       mode = true, witness = []}
    val merge_base = hhLearnData.evidence_set
      {compatibility = packaging,
       facts = [merge_record merge_variant ["base"]
          hhLearnData.TheoremClass,
        merge_record other_variant ["inactive"] hhLearnData.AxiomClass],
       documents = [], source_proofs = [], observations = []}
    val merge_delta = hhLearnData.evidence_set
      {compatibility = packaging,
       facts = [merge_record merge_variant ["delta"]
          hhLearnData.DefinitionClass],
       documents = [], source_proofs = [], observations = []}
    val merged = hhLearnData.merge_evidence
      (hhLearnData.activation
        {scope = scope, extractor = "merge", mode = false, witness = []})
      {base = [merge_base], delta = [merge_delta]}
    val merged_facts = hhLearnData.evidence_facts
      (hhLearnData.merged_active merged)
  in
    expect "incomplete source proofs never project partial observations"
      (not (hhLearnData.source_proof_complete partial) andalso
       not (Option.isSome (hhLearnData.source_proof_projection partial)));
    expect "later resolution atomically retains distinct eligibility witnesses"
      (hhLearnData.source_proof_complete completed andalso
       length (hhLearnData.observation_premises observation) = 2 andalso
       length (hhLearnData.observation_witnesses observation) = 2);
    expect "broken, genuinely empty, and over-limit evidence remain distinct"
      (not (hhLearnData.dependency_intact broken) andalso
       hhLearnData.dependency_intact empty andalso
       hhLearnData.dependency_original_count empty = 0 andalso
       hhLearnData.dependency_original_count over_limit = 21);
    expect "fact aliases retain resolver source order and independent def flag"
      (hhLearnData.fact_record_aliases owner_record =
         ["alias-z", "alias-a"] andalso
       hhLearnData.fact_record_definition owner_record);
    expect "artifact decoder reuse preserves canonical rows and interruption"
      (reused_roundtrip = encoded andalso recovered_roundtrip = encoded andalso
       warm_calls > 20 andalso warm_cancelled);
    expect "warmed artifact decoder rejects changed component fields"
      warm_rejections;
    expect "versioned evidence codec round-trips all exact escaped metadata"
      (hhLearnData.encode_evidence decoded = encoded andalso
       length (hhLearnData.evidence_source_proofs decoded) = 1 andalso
       length (hhLearnData.evidence_observations decoded) = 1 andalso
       String.isSubstring "extractor" encoded);
    expect "versioned codec round-trips empty evidence"
      (hhLearnData.encode_evidence
         (hhLearnData.decode_evidence empty_encoded) = empty_encoded);
    expect "per-variant delta precedence ignores container packaging"
      (case merged_facts of [fact] =>
         hhLearnData.fact_record_aliases fact = ["base", "delta"] andalso
         hhLearnData.fact_record_db_class fact =
           hhLearnData.DefinitionClass andalso
         length (hhLearnData.merged_history merged) = 1
       | _ => false);
    expect "codec and evidence constructors reject malformed shape/version"
      (malformed_rejected andalso version_rejected andalso
       bad_count_rejected)
  end

val _ = case OS.Process.getEnv "HHCONFIG_TEST_ROOT" of
    NONE => test_hhLearnData_records_and_codecs ()
  | SOME _ => ()

fun test_hhLearnData_record_regressions () =
  let
    val context = Context.snapshot ()
    val truth = ([], boolSyntax.T)
    val assumed_truth = ([boolSyntax.T], boolSyntax.T)
    val owner = hhLearnData.local_fact_id_in context truth
    val foreign = hhLearnData.saved_fact_id_in context
      {owner = "list", name = "foreign_premise", statement = truth}
    val bool_scope = hhLearnData.fact_id_scope owner
    val variant = hhLearnData.feature_variant
      {subject = hhLearnData.fact_subject owner, extractor = "active",
       mode = true, input = "truth", witness = []}
    val document = hhLearnData.document_id
      {variant = variant, features = ["truth"]}
    val incomplete_evidence = hhLearnData.dependency_evidence
      {source = hhLearnData.KernelDependencies, raw_ids = [("list", 1)],
       original_count = 1, intact = false, resolved = [],
       unresolved = [("list", 1)]}
    val foreign_evidence = hhLearnData.dependency_evidence
      {source = hhLearnData.KernelDependencies, raw_ids = [("list", 1)],
       original_count = 1, intact = true, resolved = [foreign],
       unresolved = []}
    val kernel_empty = hhLearnData.dependency_evidence
      {source = hhLearnData.KernelDependencies, raw_ids = [],
       original_count = 0, intact = true, resolved = [], unresolved = []}
    val supplied_empty = hhLearnData.dependency_evidence
      {source = hhLearnData.SuppliedPremises, raw_ids = [],
       original_count = 0, intact = true, resolved = [], unresolved = []}
    fun witness source evidence = hhLearnData.source_witness
      {source = source, evidence = evidence,
       db_class = hhLearnData.TheoremClass, definition = false,
       pure_logic = false, admitted = true,
       eligible = hhLearnData.dependency_intact evidence,
       provenance = hhLearnData.HumanProof, audit = []}
    val incomplete = hhLearnData.source_proof
      {owner = owner, document = document,
       witness = witness "revision-source" incomplete_evidence}
    val foreign_complete = hhLearnData.source_proof
      {owner = owner, document = document,
       witness = witness "revision-source" foreign_evidence}
    val foreign_observation = valOf
      (hhLearnData.source_proof_projection foreign_complete)
    val descriptor = hhLearnData.compatibility
      {scope = bool_scope, extractor = "active", mode = true, witness = []}
    val activation = hhLearnData.activation
      {scope = bool_scope, extractor = "active", mode = true, witness = []}
    fun records proofs observations = hhLearnData.evidence_set
      {compatibility = descriptor, facts = [],
       documents = [hhLearnData.document_record document],
       source_proofs = proofs, observations = observations}
    val direct_filtered = hhLearnData.merge_evidence activation
      {base = [records [foreign_complete] [foreign_observation]], delta = []}
    val source_only_filtered = hhLearnData.merge_evidence activation
      {base = [records [foreign_complete] []], delta = []}
    val across_merge = hhLearnData.merge_evidence activation
      {base = [records [incomplete] []],
       delta = [records [foreign_complete] []]}
    val kernel_witness = witness "same-source" kernel_empty
    val supplied_witness = witness "same-source" supplied_empty
    fun empty_observation witnesses = hhLearnData.proof_observation
      {document = document, premises = [], witnesses = witnesses}
    val both_forward = hhLearnData.merge_observation
      (empty_observation [kernel_witness])
      (empty_observation [supplied_witness])
    val both_reverse = hhLearnData.merge_observation
      (empty_observation [supplied_witness])
      (empty_observation [kernel_witness])
    val witness_set = records [] [both_forward]
    val witness_roundtrip = hhLearnData.decode_evidence
      (hhLearnData.encode_evidence witness_set)

    val first = hhLearnData.saved_fact_id_in context
      {owner = "bool", name = "z_seen", statement = truth}
    val second = hhLearnData.saved_fact_id_in context
      {owner = "bool", name = "a_seen", statement = truth}
    fun fact id ordinal =
      let
        val fact_variant = hhLearnData.feature_variant
          {subject = hhLearnData.fact_subject id, extractor = "order",
           mode = true, input = "same", witness = []}
      in hhLearnData.fact_record
        {id = id, aliases = [], variant = fact_variant,
         db_class = hhLearnData.TheoremClass, definition = false,
         pure_logic = false, inventory_ordinal = ordinal,
         human_dependency_order = []}
      end
    val first_record = fact first 0
    val second_record = fact second 1

    val rebound = hhLearnData.saved_fact_id_in context
      {owner = "bool", name = "z_seen", statement = assumed_truth}
    fun same_document id = hhLearnData.document_id
      {variant = hhLearnData.feature_variant
         {subject = hhLearnData.fact_subject id, extractor = "same",
          mode = true, input = "same", witness = []},
       features = ["same"]}
    val first_document = same_document first
    val rebound_document = same_document rebound
    val missing_document = hhLearnData.document_id
      {variant = hhLearnData.document_variant first_document,
       features = ["missing"]}
    val neutral = witness "metadata" kernel_empty
    fun document_only id = hhLearnData.evidence_set
      {compatibility = descriptor, facts = [],
       documents = [hhLearnData.document_record id],
       source_proofs = [], observations = []}
    fun observation_only id = hhLearnData.evidence_set
      {compatibility = descriptor, facts = [],
       documents = [hhLearnData.document_record id], source_proofs = [],
       observations = [hhLearnData.proof_observation
         {document = id, premises = [], witnesses = [neutral]}]}
    fun rejected thunk =
      ((thunk (); false) handle Feedback.HOL_ERR _ => true | _ => false)
    val documents_conflict = rejected (fn () => ignore
      (hhLearnData.merge_evidence activation
        {base = [document_only first_document],
         delta = [document_only rebound_document]}))
    val observations_conflict = rejected (fn () => ignore
      (hhLearnData.merge_evidence activation
        {base = [observation_only first_document],
         delta = [observation_only rebound_document]}))
    val direct_observation_conflict = rejected (fn () => ignore
      (hhLearnData.merge_observation
        (hd (hhLearnData.evidence_observations
          (observation_only first_document)))
        (hd (hhLearnData.evidence_observations
          (observation_only rebound_document)))))
    val source_conflict = rejected (fn () => ignore
      (hhLearnData.replace_source_proof
        (hhLearnData.source_proof
          {owner = first, document = first_document, witness = neutral})
        (hhLearnData.source_proof
          {owner = rebound, document = rebound_document, witness = neutral})))
    val missing_source_document = rejected (fn () => ignore
      (hhLearnData.evidence_set
        {compatibility = descriptor, facts = [],
         documents = [hhLearnData.document_record first_document],
         source_proofs = [hhLearnData.source_proof
           {owner = first, document = missing_document, witness = neutral}],
         observations = []}))
    val missing_observation_document = rejected (fn () => ignore
      (hhLearnData.evidence_set
        {compatibility = descriptor, facts = [],
         documents = [hhLearnData.document_record first_document],
         source_proofs = [],
         observations = [hhLearnData.proof_observation
           {document = missing_document, premises = [],
            witnesses = [neutral]}]}))

    fun replace_once old new text =
      let
        val old_size = String.size old
        fun seek index =
          if index + old_size > String.size text then NONE
          else if String.substring (text, index, old_size) = old then
            SOME (String.substring (text, 0, index) ^ new ^
              String.extract (text, index + old_size, NONE))
          else seek (index + 1)
      in valOf (seek 0) end
    fun frame text = Int.toString (String.size text) ^ ":" ^ text
    fun sequence tag fields = frame tag ^ frame (Int.toString
      (length fields)) ^ String.concat (map frame fields)
    val bool_type = sequence "type-operator" ["min", "bool"]
    val truth_term = sequence "constant" ["bool", "T", bool_type]
    val duplicate_statement = sequence "hh-goal-struct-v1"
      [sequence "assumption-set" [truth_term, truth_term],
       sequence "conclusion" [truth_term]]
    val bound_term = sequence "abstraction" [bool_type,
      sequence "bound-variable" ["1", bool_type]]
    val bad_bound_statement = sequence "hh-goal-struct-v1"
      [sequence "assumption-set" [], sequence "conclusion" [bound_term]]
    val order_set = hhLearnData.evidence_set
      {compatibility = descriptor, facts = [first_record, second_record],
       documents = [], source_proofs = [], observations = []}
    val statement_set = hhLearnData.evidence_set
      {compatibility = descriptor, facts = [],
       documents = [hhLearnData.document_record first_document],
       source_proofs = [], observations = []}
    val saved_text = hhLearnData.encode_evidence statement_set
    val reused = hhLearnData.prepare_evidence_decoder_with_checkpoint
      (fn () => ())
    val _ = reused saved_text
    val statement = hhLearnData.fact_id_statement first
    fun json_body value =
      let val encoded = JSONPrinter.valueToString (JSON.STRING value)
      in String.substring (encoded, 1, String.size encoded - 2) end
    fun corrupt_statement replacement = replace_once
      (json_body statement) (json_body replacement) saved_text
    val bad_count = replace_once "1:2" "2:2x" statement
    val leading_zero = replace_once "17:hh-goal-struct-v1"
      "017:hh-goal-struct-v1" statement
    val structural_rejected = List.all (fn bad => rejected (fn () =>
      ignore (reused (corrupt_statement bad))))
      [bad_count, leading_zero, duplicate_statement, bad_bound_statement]
    val valid_statement_control = not (rejected (fn () => ignore
      (reused (corrupt_statement
        (hhLearnData.structural_goal_text assumed_truth)))))
    val ordered_roundtrip = Listsort.sort
      hhLearnData.fact_record_inventory_compare
      (hhLearnData.evidence_facts (hhLearnData.decode_evidence
        (hhLearnData.encode_evidence order_set)))
  in
    expect "dependency source remains in exact witness identity"
      (length (hhLearnData.observation_witnesses both_forward) = 2 andalso
       hhLearnData.encode_evidence (records [] [both_forward]) =
         hhLearnData.encode_evidence (records [] [both_reverse]) andalso
       length (hhLearnData.observation_witnesses
         (hd (hhLearnData.evidence_observations witness_roundtrip))) = 2 andalso
       List.exists (fn item => item = hhLearnData.KernelDependencies)
         (map (hhLearnData.dependency_source o
           hhLearnData.source_witness_evidence)
           (hhLearnData.observation_witnesses both_forward)) andalso
       List.exists (fn item => item = hhLearnData.SuppliedPremises)
         (map (hhLearnData.dependency_source o
           hhLearnData.source_witness_evidence)
           (hhLearnData.observation_witnesses both_forward)));
    expect "source and direct observations share revision activation"
      (null (hhLearnData.evidence_source_proofs
         (hhLearnData.merged_active direct_filtered)) andalso
       null (hhLearnData.evidence_observations
         (hhLearnData.merged_active direct_filtered)) andalso
       null (hhLearnData.evidence_source_proofs
         (hhLearnData.merged_active source_only_filtered)) andalso
       length (hhLearnData.merged_history direct_filtered) = 1 andalso
       length (hhLearnData.merged_history source_only_filtered) = 1);
    expect "incomplete source remains replaceable across inactive completion"
      (length (hhLearnData.evidence_source_proofs
         (hhLearnData.merged_active across_merge)) = 1 andalso
       not (hhLearnData.source_proof_complete
         (hd (hhLearnData.evidence_source_proofs
           (hhLearnData.merged_active across_merge)))) andalso
       length (hhLearnData.merged_history across_merge) = 1);
    expect "cross-boundary saved metadata conflicts are rejected"
      (documents_conflict andalso observations_conflict andalso
       direct_observation_conflict andalso source_conflict);
    expect "source proofs reject missing document references"
      missing_source_document;
    expect "direct observations reject missing document references"
      missing_observation_document;
    expect "inventory ordinal recovers captured first-seen representative"
      (hhLearnData.fact_record_inventory_compare
         (first_record, second_record) = LESS andalso
       hhLearnData.fact_id_compare (first, second) = GREATER andalso
       hhLearnData.fact_record_inventory_ordinal
         (hd ordered_roundtrip) = 0 andalso
       map (hhLearnData.fact_id_name o hhLearnData.fact_record_id)
         ordered_roundtrip = [SOME "boolTheory.z_seen", SOME "boolTheory.a_seen"]);
    expect "saved statements reject noncanonical internal structures"
      (valid_statement_control andalso structural_rejected)
  end

val _ = case OS.Process.getEnv "HHCONFIG_TEST_ROOT" of
    NONE => test_hhLearnData_record_regressions ()
  | SOME _ => ()

fun test_hhLearnStore_replay () =
  let
    fun sha1 text =
      let
        val bytes = Byte.stringToBytes text
        val size = Word8Vector.length bytes
        fun read (offset, wanted) =
          let
            val count = Int.min (wanted, size - offset)
            val chunk = Word8Vector.tabulate
              (count, fn index => Word8Vector.sub (bytes, offset + index))
          in (chunk, offset + count) end
      in SHA1.sha1String read 0 end
    fun replace text offset count value =
      String.substring (text, 0, offset) ^ value ^
      String.extract (text, offset + count, NONE)
    fun hex width value =
      let
        val digits = String.map Char.toUpper
          (IntInf.fmt StringCvt.HEX value)
      in
        String.implode (List.tabulate
          (width - String.size digits, fn _ => #"0")) ^ digits
      end
    fun locate needle text =
      let
        val wanted = String.size needle
        fun seek offset =
          if offset + wanted > String.size text then
            raise Fail "hhLearnStore encoded fixture bytes not found"
          else if String.substring (text, offset, wanted) = needle then offset
          else seek (offset + 1)
      in seek 0 end
    val context = Context.snapshot ()
    val goal = ([], boolSyntax.T)
    val owner = hhLearnData.saved_fact_id_in context
      {owner = "bool", name = "journal-owner", statement = goal}
    val captured = mlFeature.sfea_of_goal_in context true goal
    val document = hhLearnData.document_of_captured
      (hhLearnData.fact_subject owner) captured
    val document_record = hhLearnData.document_record document
    val dependency = hhLearnData.dependency_evidence
      {source = hhLearnData.SuppliedPremises, raw_ids = [],
       original_count = 0, intact = true, resolved = [], unresolved = []}
    fun witness source provenance = hhLearnData.source_witness
      {source = source, evidence = dependency,
       db_class = hhLearnData.TheoremClass, definition = false,
       pure_logic = false, admitted = true, eligible = true,
       provenance = provenance, audit = ["quoted\"", "line\n"]}
    val human = witness "human-\206\187" hhLearnData.HumanProof
    val hammer = witness "hammer-\226\152\131" hhLearnData.HammerSuccess
    val source_proof = hhLearnData.source_proof
      {owner = owner, document = document, witness = human}
    val human_observation = valOf
      (hhLearnData.source_proof_projection source_proof)
    val hammer_observation = hhLearnData.proof_observation
      {document = document, premises = [], witnesses = [hammer]}
    val fact = hhLearnData.fact_record
      {id = owner, aliases = ["escaped-\\\"-\206\187"],
       variant = hhLearnData.document_variant document,
       db_class = hhLearnData.TheoremClass, definition = false,
       pure_logic = false, inventory_ordinal = 0,
       human_dependency_order = []}
    val descriptor = hhLearnData.compatibility
      {scope = hhLearnData.fact_id_scope owner,
       extractor = hhLearnData.feature_variant_extractor
         (hhLearnData.document_variant document),
       mode = hhLearnData.feature_variant_mode
         (hhLearnData.document_variant document),
       witness = hhLearnData.feature_variant_witness
         (hhLearnData.document_variant document)}
    val fact_op = hhLearnStore.upsert_fact_variant
      {compatibility = descriptor, fact = fact, document = document_record,
       source_proof = SOME source_proof}
    val insert_op = hhLearnStore.insert_observation
      {compatibility = descriptor, document = document_record,
       observation = human_observation}
    val provenance_op = hhLearnStore.merge_provenance
      {compatibility = descriptor, document = document_record,
       observation = hammer_observation}
    val header = hhLearnStore.header
      {store_id = "store-\206\187", reset_epoch = 3,
       snapshot_generation = 7}
    val header_bytes = hhLearnStore.encode_header header
    val first = hhLearnStore.encode_transaction
      {epoch = 3, sequence = 8,
       previous_digest = hhLearnStore.initial_digest,
       operations = [fact_op]}
    val first_bytes = hhLearnStore.transaction_bytes first
    val second = hhLearnStore.encode_transaction
      {epoch = 3, sequence = 9,
       previous_digest = hhLearnStore.transaction_digest first,
       operations = [provenance_op, insert_op]}
    val second_bytes = hhLearnStore.transaction_bytes second
    val complete = header_bytes ^ first_bytes ^ second_bytes
    val reset = hhLearnStore.encode_transaction
      {epoch = 3, sequence = 10,
       previous_digest = hhLearnStore.transaction_digest second,
       operations = [hhLearnStore.reset]}
    val after_reset = hhLearnStore.encode_transaction
      {epoch = 4, sequence = 11,
       previous_digest = hhLearnStore.transaction_digest reset,
       operations = [fact_op]}
    val reset_complete = complete ^ hhLearnStore.transaction_bytes reset ^
      hhLearnStore.transaction_bytes after_reset
    val replayed = hhLearnStore.replay_bytes complete
    val through_reset = hhLearnStore.replay_bytes
      (complete ^ hhLearnStore.transaction_bytes reset)
    val replayed_reset = hhLearnStore.replay_bytes reset_complete
    val fact_fragment = hhLearnData.evidence_set
      {compatibility = descriptor, facts = [fact],
       documents = [document_record], source_proofs = [source_proof],
       observations = []}
    fun observation_fragment observation = hhLearnData.evidence_set
      {compatibility = descriptor, facts = [],
       documents = [document_record], source_proofs = [],
       observations = [observation]}
    val expected_retained = hhLearnData.merge_retained
      (hhLearnData.merge_retained
        (hhLearnData.merge_retained [] fact_fragment)
        (observation_fragment hammer_observation))
      (observation_fragment human_observation)
    fun incomplete result = case #status result of
        hhLearnStore.IncompleteTail _ => true | _ => false
    fun corrupt result = case #status result of
        hhLearnStore.Corrupt _ => true | _ => false
    fun every_header_cut cut =
      cut = String.size header_bytes orelse
      (incomplete (hhLearnStore.replay_bytes
         (String.substring (header_bytes, 0, cut))) andalso
       every_header_cut (cut + 1))
    val boundary = hhLearnStore.encode_transaction
      {epoch = 3, sequence = 8,
       previous_digest = hhLearnStore.initial_digest,
       operations = [hhLearnStore.reset]}
    val boundary_bytes = hhLearnStore.transaction_bytes boundary
    fun every_first_cut cut =
      cut = String.size boundary_bytes orelse
      let
        val result = hhLearnStore.replay_bytes
          (header_bytes ^ String.substring (boundary_bytes, 0, cut))
      in
        (if cut = 0 then #status result = hhLearnStore.Clean
         else incomplete result) andalso #sequence result = 7 andalso
        every_first_cut (cut + 1)
      end
    val empty_after_first = hhLearnStore.encode_transaction
      {epoch = 4, sequence = 9,
       previous_digest = hhLearnStore.transaction_digest boundary,
       operations = []}
    val empty_after_first_bytes =
      hhLearnStore.transaction_bytes empty_after_first
    val complete_empty = hhLearnStore.encode_transaction
      {epoch = 3, sequence = 9,
       previous_digest = hhLearnStore.transaction_digest first,
       operations = []}
    val replayed_empty = hhLearnStore.replay_bytes
      (header_bytes ^ first_bytes ^
       hhLearnStore.transaction_bytes complete_empty)
    fun every_frame_cut cut =
      cut = String.size empty_after_first_bytes orelse
      let
        val result = hhLearnStore.replay_bytes
          (header_bytes ^ boundary_bytes ^
           String.substring (empty_after_first_bytes, 0, cut))
      in
        (if cut = 0 then #status result = hhLearnStore.Clean
         else incomplete result) andalso #sequence result = 8 andalso
        #committed_bytes result =
          String.size header_bytes + String.size boundary_bytes andalso
        every_frame_cut (cut + 1)
      end
    fun full_first_cut cut =
      let val result = hhLearnStore.replay_bytes
        (header_bytes ^ String.substring (first_bytes, 0, cut))
      in
        incomplete result andalso #sequence result = 7 andalso
        #committed_digest result = hhLearnStore.initial_digest andalso
        #committed_bytes result = String.size header_bytes andalso
        null (#evidence result)
      end
    fun full_second_cut cut =
      let val result = hhLearnStore.replay_bytes
        (header_bytes ^ first_bytes ^
         String.substring (second_bytes, 0, cut))
      in
        incomplete result andalso #sequence result = 8 andalso
        #committed_digest result = hhLearnStore.transaction_digest first
          andalso #committed_bytes result =
            String.size header_bytes + String.size first_bytes andalso
        map hhLearnData.encode_evidence (#evidence result) =
          map hhLearnData.encode_evidence
            (hhLearnData.merge_retained [] fact_fragment)
      end
    val full_first_cuts =
      [locate "human-\206\187" first_bytes + String.size "human-" + 1,
       String.size first_bytes - 80, String.size first_bytes - 1]
    val full_second_cuts =
      [locate "hammer-\226\152\131" second_bytes + String.size "hammer-" + 1,
       String.size second_bytes - 80, String.size second_bytes - 1]
    val frame_at = String.size header_bytes
    val payload_length_at = frame_at + 84
    val payload_length = String.size first_bytes - 260
    val too_small = replace complete payload_length_at 16
      (hex 16 (IntInf.fromInt (payload_length - 1)))
    val too_large = replace (complete ^ String.substring
      (second_bytes, 0, 20)) payload_length_at 16
      (hex 16 (IntInf.fromInt (payload_length + String.size second_bytes)))
    val wrong_sequence_tx = hhLearnStore.encode_transaction
      {epoch = 3, sequence = 19,
       previous_digest = hhLearnStore.initial_digest,
       operations = [fact_op]}
    val wrong_sequence = header_bytes ^
      hhLearnStore.transaction_bytes wrong_sequence_tx
    val wrong_previous_tx = hhLearnStore.encode_transaction
      {epoch = 3, sequence = 8,
       previous_digest = "F" ^ String.extract
         (hhLearnStore.initial_digest, 1, NONE),
       operations = [fact_op]}
    val wrong_previous = header_bytes ^
      hhLearnStore.transaction_bytes wrong_previous_tx
    fun resign_prefix bytes =
      let val fixed = String.substring (bytes, frame_at, 140)
      in replace bytes (frame_at + 140) 40 (sha1 fixed) end
    fun resign_first_commit bytes =
      let
        val digest_at = frame_at + 180 + payload_length + 36
        val committed = String.substring
          (bytes, frame_at, 180 + payload_length + 36)
      in replace bytes digest_at 40 (sha1 committed) end
    fun resign_transaction_prefix bytes =
      replace bytes 140 40 (sha1 (String.substring (bytes, 0, 140)))
    fun resign_transaction_commit bytes =
      let
        val body_length = String.size bytes - 260
        val digest_at = 180 + body_length + 36
        val committed = String.substring (bytes, 0, digest_at)
      in replace bytes digest_at 40 (sha1 committed) end
    val wrong_count = resign_first_commit (resign_prefix
      (replace complete (frame_at + 76) 8 (hex 8 4)))
    val wrong_count_result = hhLearnStore.replay_bytes wrong_count
    val bad_payload_tx = resign_transaction_commit
      (resign_transaction_prefix (replace first_bytes 100 1 "F"))
    val wrong_payload_digest = header_bytes ^ bad_payload_tx
    val wrong_payload_result =
      hhLearnStore.replay_bytes wrong_payload_digest
    val bad_commit_tx = replace first_bytes
      (String.size first_bytes - 44) 1 "F"
    val wrong_commit_result = hhLearnStore.replay_bytes
      (header_bytes ^ bad_commit_tx)
    val corrupt_after_prefix_bytes = header_bytes ^ first_bytes ^
       resign_transaction_commit
         (resign_transaction_prefix (replace second_bytes 100 1 "F")) ^
       hhLearnStore.transaction_bytes reset ^
       String.substring (first_bytes, 0, 17)
    val corrupt_after_prefix =
      hhLearnStore.replay_bytes corrupt_after_prefix_bytes
    val retry_fact = hhLearnStore.encode_transaction
      {epoch = 3, sequence = 10,
       previous_digest = hhLearnStore.transaction_digest second,
       operations = [fact_op]}
    val retry_observations = hhLearnStore.encode_transaction
      {epoch = 3, sequence = 11,
       previous_digest = hhLearnStore.transaction_digest retry_fact,
       operations = [provenance_op, insert_op]}
    val replayed_retries = hhLearnStore.replay_bytes
      (complete ^ hhLearnStore.transaction_bytes retry_fact ^
       hhLearnStore.transaction_bytes retry_observations)
    val duplicate = hhLearnStore.replay_bytes
      (header_bytes ^ first_bytes ^ first_bytes)
    val short_bad_magic = map (fn suffix =>
      hhLearnStore.replay_bytes (header_bytes ^ suffix)) ["X", "TY", "TXC"]
    val newer = "HOL4HHJ1" ^
      hex 8 (IntInf.fromInt (hhLearnStore.schema_version + 1))
    val older = "HOL4HHJ1" ^ hex 8 0
    val malformed_header = replace header_bytes 0 1 "X"
    val absent_provenance = hhLearnStore.encode_transaction
      {epoch = 3, sequence = 8,
       previous_digest = hhLearnStore.initial_digest,
       operations = [provenance_op]}
    val absent_result = hhLearnStore.replay_bytes
      (header_bytes ^ hhLearnStore.transaction_bytes absent_provenance)
    val fact_without_source = hhLearnStore.upsert_fact_variant
      {compatibility = descriptor, fact = fact, document = document_record,
       source_proof = NONE}
    val atomic_bad = hhLearnStore.encode_transaction
      {epoch = 3, sequence = 8,
       previous_digest = hhLearnStore.initial_digest,
       operations = [fact_without_source, provenance_op]}
    val atomic_result = hhLearnStore.replay_bytes
      (header_bytes ^ hhLearnStore.transaction_bytes atomic_bad)
    val observations = List.concat
      (map hhLearnData.evidence_observations (#evidence replayed))
    val witnesses = hhLearnData.observation_witnesses (hd observations)
    val retry_observation_rows = List.concat
      (map hhLearnData.evidence_observations (#evidence replayed_retries))
    val retry_witnesses = hhLearnData.observation_witnesses
      (hd retry_observation_rows)
    val reads = ref 0
    val supplied = ref complete
    val injected = hhLearnStore.replay_file_with
      {read_bytes = fn path =>
        (reads := !reads + 1;
         if path = "virtual-state" then !supplied else raise Fail "path")}
      "virtual-state"
    val path = OS.FileSys.tmpName ()
    val _ = write_file path complete
    val _ = Posix.FileSys.chmod
      (path, Posix.FileSys.S.flags [Posix.FileSys.S.irusr])
    val from_readonly = hhLearnStore.replay_file path
    val historical = hhLearnStore.replay_file_at_sequence 8 path
    val reset_history = hhLearnStore.replay_bytes_at_sequence 10 reset_complete
    val torn_history = hhLearnStore.replay_bytes_at_sequence 8
      (header_bytes ^ first_bytes ^ String.substring (second_bytes, 0, 17))
    fun rejects_history sequence bytes =
      case Exn.capture (hhLearnStore.replay_bytes_at_sequence sequence) bytes of
          Exn.Exn _ => true | _ => false
    exception HistoryCancelled
    val history_cancelled = Exn.capture
      (hhLearnStore.replay_bytes_at_sequence_with_checkpoint
        (fn () => raise HistoryCancelled) 8) complete
    val readonly_unchanged = hhPosixFS.read_text path = complete
    fun pending outcome = case outcome of
        hhLearnStore.NotDurable {pending, ...} => SOME pending
      | _ => NONE
    fun durable outcome = case outcome of
        hhLearnStore.Durable _ => true
      | _ => false
    val no_cancel = fn () => false
    fun wait_until deadline predicate =
      if predicate () then true
      else if Time.> (Time.now (), deadline) then false
      else (OS.Process.sleep (Time.fromMilliseconds 10);
            wait_until deadline predicate)
    fun fresh_root suffix =
      let val root = OS.FileSys.tmpName () ^ suffix
          val _ = remove_tree root
      in root end
    val short_root = fresh_root "-hhstore-short"
    val sync_failures = ref 2
    val actual_ops = hhLearnStore.default_writer_ops
    fun short_write (fd, bytes) =
      let
        val count = Int.min (7, Word8VectorSlice.length bytes)
      in
        #write_vec actual_ops
          (fd, Word8VectorSlice.subslice (bytes, 0, SOME count))
      end
    fun failing_sync fd =
      if !sync_failures > 0 then
        (sync_failures := !sync_failures - 1;
         raise OS.SysErr ("injected synchronization failure", NONE))
      else #sync actual_ops fd
    val short_ops : hhLearnStore.writer_ops =
      {try_lock = #try_lock actual_ops, unlock = #unlock actual_ops,
       write_vec = short_write, sync = failing_sync,
       truncate = #truncate actual_ops, rename = #rename actual_ops,
       sync_directory = #sync_directory actual_ops}
    val short_writer = hhLearnStore.open_writer_with short_ops
      {state_dir = short_root, store_id = "short-store", reset_epoch = 3,
       snapshot_generation = 7}
    val short_first = hhLearnStore.commit short_writer
      {epoch = 3, operations = [fact_op], cancelled = no_cancel,
       attempts = 1, backoff = Time.zeroTime}
    val short_second = hhLearnStore.retry short_writer
      {pending = valOf (pending short_first), cancelled = no_cancel,
       attempts = 1, backoff = Time.zeroTime}
    val short_third = hhLearnStore.retry short_writer
      {pending = valOf (pending short_second), cancelled = no_cancel,
       attempts = 1, backoff = Time.zeroTime}
    val short_replay = hhLearnStore.replay_file (join short_root "state")
    val short_evidence = map hhLearnData.encode_evidence
      (#evidence short_replay)
    val repair_root = fresh_root "-hhstore-repair"
    val repair_writer = hhLearnStore.open_writer
      {state_dir = repair_root, store_id = "repair-store", reset_epoch = 3,
       snapshot_generation = 7}
    val repair_first = hhLearnStore.commit repair_writer
      {epoch = 3, operations = [fact_op], cancelled = no_cancel,
       attempts = 2, backoff = Time.fromMilliseconds 1}
    val repair_state = join repair_root "state"
    val tail_one = String.substring (second_bytes, 0, 23)
    val _ = write_file repair_state
      (hhPosixFS.read_text repair_state ^ tail_one)
    val repair_second = hhLearnStore.commit repair_writer
      {epoch = 3, operations = [insert_op], cancelled = no_cancel,
       attempts = 2, backoff = Time.fromMilliseconds 1}
    val tail_two = String.substring
      (hhLearnStore.transaction_bytes reset, 0, 31)
    val _ = write_file repair_state
      (hhPosixFS.read_text repair_state ^ tail_two)
    val repair_third = hhLearnStore.commit repair_writer
      {epoch = 3, operations = [provenance_op], cancelled = no_cancel,
       attempts = 2, backoff = Time.fromMilliseconds 1}
    val recovery_dir = join repair_root "learning-recovery"
    val recovery_stream = OS.FileSys.openDir recovery_dir
    fun read_names result = case OS.FileSys.readDir recovery_stream of
        NONE => rev result
      | SOME name => read_names (name :: result)
    val recovery_names = read_names []
    val _ = OS.FileSys.closeDir recovery_stream
    val recovery_bytes = map
      (hhPosixFS.read_text o join recovery_dir) recovery_names
    val repair_replay = hhLearnStore.replay_file repair_state
    val failed_repair_root = fresh_root "-hhstore-failed-repair"
    val failed_repair_writer = hhLearnStore.open_writer
      {state_dir = failed_repair_root, store_id = "failed-repair",
       reset_epoch = 3, snapshot_generation = 7}
    val _ = hhLearnStore.commit failed_repair_writer
      {epoch = 3, operations = [fact_op], cancelled = no_cancel,
       attempts = 1, backoff = Time.zeroTime}
    val failed_repair_state = join failed_repair_root "state"
    val failed_tail = String.substring (second_bytes, 0, 27)
    val _ = write_file failed_repair_state
      (hhPosixFS.read_text failed_repair_state ^ failed_tail)
    val failed_recovery = join failed_repair_root "learning-recovery"
    val _ = hhPosixFS.ensure_directory failed_recovery
    val _ = Posix.FileSys.chmod (failed_recovery,
      Posix.FileSys.S.flags
        [Posix.FileSys.S.irusr, Posix.FileSys.S.ixusr])
    val before_failed_repair = hhPosixFS.read_text failed_repair_state
    val failed_repair = hhLearnStore.commit failed_repair_writer
      {epoch = 3, operations = [insert_op], cancelled = no_cancel,
       attempts = 1, backoff = Time.zeroTime}
    val failed_tail_unchanged =
      hhPosixFS.read_text failed_repair_state = before_failed_repair
    val _ = Posix.FileSys.chmod (failed_recovery,
      Posix.FileSys.S.flags
        [Posix.FileSys.S.irusr, Posix.FileSys.S.iwusr,
         Posix.FileSys.S.ixusr])
    val repaired_after_failure = case pending failed_repair of
        SOME request => hhLearnStore.retry failed_repair_writer
          {pending = request, cancelled = no_cancel, attempts = 2,
           backoff = Time.fromMilliseconds 1}
      | NONE => failed_repair
    val partial_root = fresh_root "-hhstore-partial-header"
    val partial_state = join partial_root "state"
    val _ = hhPosixFS.ensure_directory partial_root
    val partial_header = String.substring (header_bytes, 0, 29)
    val _ = write_file partial_state partial_header
    val partial_writer = hhLearnStore.open_writer
      {state_dir = partial_root, store_id = "store-\206\187",
       reset_epoch = 3, snapshot_generation = 7}
    val partial_result = hhLearnStore.commit partial_writer
      {epoch = 3, operations = [fact_op], cancelled = no_cancel,
       attempts = 2, backoff = Time.fromMilliseconds 1}
    val partial_replay = hhLearnStore.replay_file partial_state
    val partial_recovery = join partial_root "learning-recovery"
    val partial_stream = OS.FileSys.openDir partial_recovery
    val partial_name = valOf (OS.FileSys.readDir partial_stream)
    val _ = OS.FileSys.closeDir partial_stream
    val partial_preserved =
      hhPosixFS.read_text (join partial_recovery partial_name)
    val unavailable_root = fresh_root "-hhstore-unavailable"
    val unavailable_ops : hhLearnStore.writer_ops =
      {try_lock = fn _ => false, unlock = #unlock actual_ops,
       write_vec = #write_vec actual_ops, sync = #sync actual_ops,
       truncate = #truncate actual_ops, rename = #rename actual_ops,
       sync_directory = #sync_directory actual_ops}
    val unavailable_writer = hhLearnStore.open_writer_with unavailable_ops
      {state_dir = unavailable_root, store_id = "unavailable",
       reset_epoch = 0, snapshot_generation = 0}
    val unavailable = hhLearnStore.commit unavailable_writer
      {epoch = 0, operations = [hhLearnStore.reset], cancelled = no_cancel,
       attempts = 2, backoff = Time.fromMilliseconds 1}
    val cancelled = hhLearnStore.commit unavailable_writer
      {epoch = 0, operations = [hhLearnStore.reset],
       cancelled = fn () => true,
       attempts = 2, backoff = Time.fromMilliseconds 1}
    val prewrite_root = fresh_root "-hhstore-prewrite-cancel"
    val prewrite_cancel = ref false
    val prewrite_writes = ref 0
    fun prewrite_lock descriptor =
      let val acquired = #try_lock actual_ops descriptor
      in if acquired then prewrite_cancel := true else (); acquired end
    fun prewrite_write argument =
      (prewrite_writes := !prewrite_writes + 1;
       #write_vec actual_ops argument)
    val prewrite_writer = hhLearnStore.open_writer_with
      {try_lock = prewrite_lock, unlock = #unlock actual_ops,
       write_vec = prewrite_write, sync = #sync actual_ops,
       truncate = #truncate actual_ops, rename = #rename actual_ops,
       sync_directory = #sync_directory actual_ops}
      {state_dir = prewrite_root, store_id = "prewrite-cancel",
       reset_epoch = 0, snapshot_generation = 0}
    val prewrite_result = hhLearnStore.commit prewrite_writer
      {epoch = 0, operations = [hhLearnStore.reset],
       cancelled = fn () => !prewrite_cancel,
       attempts = 1, backoff = Time.zeroTime}
    val prewrite_retry = case prewrite_result of
        hhLearnStore.NotDurable {pending, error = hhLearnStore.Cancelled} =>
          (prewrite_cancel := false;
           SOME (hhLearnStore.retry prewrite_writer
             {pending = pending, cancelled = no_cancel, attempts = 1,
              backoff = Time.zeroTime}))
      | _ => NONE
    val prewrite_replay = hhLearnStore.replay_file
      (join prewrite_root "state")
    val postwrite_root = fresh_root "-hhstore-postwrite-cancel"
    val postwrite_cancel = ref false
    val postwrite_checks = ref 0
    val postwrite_checks_at_write = ref 0
    fun postwrite_poll () =
      (postwrite_checks := !postwrite_checks + 1; !postwrite_cancel)
    fun postwrite_write argument =
      let
        val written = #write_vec actual_ops argument
        val _ = postwrite_cancel := true
        val _ = postwrite_checks_at_write := !postwrite_checks
      in written end
    val postwrite_writer = hhLearnStore.open_writer_with
      {try_lock = #try_lock actual_ops, unlock = #unlock actual_ops,
       write_vec = postwrite_write, sync = #sync actual_ops,
       truncate = #truncate actual_ops, rename = #rename actual_ops,
       sync_directory = #sync_directory actual_ops}
      {state_dir = postwrite_root, store_id = "postwrite-cancel",
       reset_epoch = 0, snapshot_generation = 0}
    val postwrite_result = hhLearnStore.commit postwrite_writer
      {epoch = 0, operations = [hhLearnStore.reset],
       cancelled = postwrite_poll,
       attempts = 1, backoff = Time.zeroTime}
    val postwrite_replay = hhLearnStore.replay_file
      (join postwrite_root "state")
    val lock_error_root = fresh_root "-hhstore-lock-error"
    val lock_error_once = ref true
    fun error_then_lock fd =
      if !lock_error_once then
        (lock_error_once := false;
         raise OS.SysErr ("injected unsupported locking", NONE))
      else #try_lock actual_ops fd
    val lock_error_ops : hhLearnStore.writer_ops =
      {try_lock = error_then_lock, unlock = #unlock actual_ops,
       write_vec = #write_vec actual_ops, sync = #sync actual_ops,
       truncate = #truncate actual_ops, rename = #rename actual_ops,
       sync_directory = #sync_directory actual_ops}
    val lock_error_writer = hhLearnStore.open_writer_with lock_error_ops
      {state_dir = lock_error_root, store_id = "lock-error",
       reset_epoch = 0, snapshot_generation = 0}
    val lock_error = hhLearnStore.commit lock_error_writer
      {epoch = 0, operations = [], cancelled = no_cancel,
       attempts = 1, backoff = Time.zeroTime}
    val lock_recovered = hhLearnStore.commit lock_error_writer
      {epoch = 0, operations = [], cancelled = no_cancel,
       attempts = 1, backoff = Time.zeroTime}
    val local_spelling = fresh_root "-hhstore-local-cancel"
    val local_real = join local_spelling "real"
    val local_sub = join local_real "sub"
    val local_link = join local_spelling "link"
    val _ = hhPosixFS.ensure_directory local_sub
    val _ = Posix.FileSys.symlink {old = local_sub, new = local_link}
    val local_root = join local_real "wanted"
    val local_alias = join local_link "../wanted"
    val lock_entered = ref false
    val release_lock = ref false
    val first_local = ref (NONE : hhLearnStore.commit_outcome option)
    val cancel_local = ref false
    val cancel_checks = ref 0
    val local_cancelled = ref (NONE : hhLearnStore.commit_outcome option)
    fun gated_try_lock fd =
      let
        val _ = lock_entered := true
        val deadline = Time.+ (Time.now (), Time.fromSeconds 10)
        val released = wait_until deadline (fn () => !release_lock)
      in
        if released then #try_lock actual_ops fd
        else raise Fail "local lock test barrier timed out"
      end
    val local_ops : hhLearnStore.writer_ops =
      {try_lock = gated_try_lock, unlock = #unlock actual_ops,
       write_vec = #write_vec actual_ops, sync = #sync actual_ops,
       truncate = #truncate actual_ops, rename = #rename actual_ops,
       sync_directory = #sync_directory actual_ops}
    val local_writer = hhLearnStore.open_writer_with local_ops
      {state_dir = local_root, store_id = "local-store", reset_epoch = 0,
       snapshot_generation = 0}
    val local_alias_writer = hhLearnStore.open_writer
      {state_dir = local_alias, store_id = "local-store", reset_epoch = 0,
       snapshot_generation = 0}
    val _ = Thread.fork (fn () => first_local := SOME
      (hhLearnStore.commit local_alias_writer
        {epoch = 0, operations = [], cancelled = no_cancel,
         attempts = 2, backoff = Time.fromMilliseconds 1}), [])
    val entered = wait_until
      (Time.+ (Time.now (), Time.fromSeconds 10)) (fn () => !lock_entered)
    fun local_cancel_check () =
      (cancel_checks := !cancel_checks + 1; !cancel_local)
    val _ = Thread.fork (fn () => local_cancelled := SOME
      (hhLearnStore.commit local_writer
        {epoch = 0, operations = [], cancelled = local_cancel_check,
         attempts = 200, backoff = Time.fromMilliseconds 1}), [])
    val local_waiting = wait_until
      (Time.+ (Time.now (), Time.fromSeconds 10))
      (fn () => !cancel_checks >= 2)
    val _ = cancel_local := true
    val cancelled_before_release = wait_until
      (Time.+ (Time.now (), Time.fromSeconds 10))
      (fn () => isSome (!local_cancelled))
    val _ = release_lock := true
    val local_finished = wait_until
      (Time.+ (Time.now (), Time.fromSeconds 10)) (fn () => isSome (!first_local))
    val corrupt_root = fresh_root "-hhstore-corrupt"
    val _ = hhPosixFS.ensure_directory corrupt_root
    val corrupt_state = join corrupt_root "state"
    val corrupt_bytes = replace complete
      (String.size header_bytes + 100) 1 "F"
    val _ = write_file corrupt_state corrupt_bytes
    val corrupt_writer = hhLearnStore.open_writer
      {state_dir = corrupt_root, store_id = "ignored-on-adopt",
       reset_epoch = 0, snapshot_generation = 0}
    val corrupt_commit = hhLearnStore.commit corrupt_writer
      {epoch = 3, operations = [fact_op], cancelled = no_cancel,
       attempts = 1, backoff = Time.zeroTime}
    val corrupt_preserved = hhPosixFS.read_text corrupt_state = corrupt_bytes
    val _ = write_file corrupt_state newer
    val unsupported_commit = hhLearnStore.commit corrupt_writer
      {epoch = 3, operations = [fact_op], cancelled = no_cancel,
       attempts = 1, backoff = Time.zeroTime}
    val unsupported_preserved = hhPosixFS.read_text corrupt_state = newer
    val reset_root = fresh_root "-hhstore-reset"
    val reset_write_calls = ref 0
    fun reset_write args =
      (reset_write_calls := !reset_write_calls + 1;
       #write_vec actual_ops args)
    val reset_ops : hhLearnStore.writer_ops =
      {try_lock = #try_lock actual_ops, unlock = #unlock actual_ops,
       write_vec = reset_write, sync = #sync actual_ops,
       truncate = #truncate actual_ops, rename = #rename actual_ops,
       sync_directory = #sync_directory actual_ops}
    val reset_writer = hhLearnStore.open_writer_with reset_ops
      {state_dir = reset_root, store_id = "reset-store", reset_epoch = 0,
       snapshot_generation = 4}
    val reset_outcome = hhLearnStore.commit reset_writer
      {epoch = 0, operations = [hhLearnStore.reset], cancelled = no_cancel,
       attempts = 2, backoff = Time.fromMilliseconds 1}
    val reset_replay = hhLearnStore.replay_file (join reset_root "state")
    val invariant_root = fresh_root "-hhstore-invariants"
    val invariant_locks = ref 0
    val invariant_writes = ref 0
    fun invariant_try_lock fd =
      (invariant_locks := !invariant_locks + 1;
       #try_lock actual_ops fd)
    fun invariant_write args =
      (invariant_writes := !invariant_writes + 1;
       #write_vec actual_ops args)
    val invariant_ops : hhLearnStore.writer_ops =
      {try_lock = invariant_try_lock, unlock = #unlock actual_ops,
       write_vec = invariant_write, sync = #sync actual_ops,
       truncate = #truncate actual_ops, rename = #rename actual_ops,
       sync_directory = #sync_directory actual_ops}
    val invariant_writer = hhLearnStore.open_writer_with invariant_ops
      {state_dir = invariant_root, store_id = "original", reset_epoch = 0,
       snapshot_generation = 0}
    val invariant_alias = invariant_root ^ "-link"
    val _ = Posix.FileSys.symlink
      {old = invariant_root, new = invariant_alias}
    val invariant_alias_writer = hhLearnStore.open_writer
      {state_dir = invariant_alias ^ "/../" ^ OS.Path.file invariant_alias,
       store_id = "ignored", reset_epoch = 99, snapshot_generation = 99}
    val invariant_lock_path = join invariant_root "state.lock"
    val invariant_inode =
      Posix.FileSys.ST.ino (Posix.FileSys.stat invariant_lock_path)
    val invariant_initial = hhLearnStore.commit invariant_alias_writer
      {epoch = 0, operations = [], cancelled = no_cancel,
       attempts = 1, backoff = Time.zeroTime}
    val alias_service_shared =
      hhLearnStore.writer_root invariant_writer =
        hhLearnStore.writer_root invariant_alias_writer andalso
      durable invariant_initial andalso !invariant_locks = 1
    val inode_after_commit =
      Posix.FileSys.ST.ino (Posix.FileSys.stat invariant_lock_path) =
        invariant_inode
    val invariant_state = join invariant_root "state"
    val invariant_output = TextIO.openAppend invariant_state
    val _ = TextIO.output (invariant_output, "T")
    val _ = TextIO.closeOut invariant_output
    val invariant_reset = hhLearnStore.commit invariant_writer
      {epoch = 0, operations = [hhLearnStore.reset], cancelled = no_cancel,
       attempts = 1, backoff = Time.zeroTime}
    val inode_after_repair_reset =
      durable invariant_reset andalso
      Posix.FileSys.ST.ino (Posix.FileSys.stat invariant_lock_path) =
        invariant_inode
    val post_reset_bytes = hhPosixFS.read_text invariant_state
    val post_reset_writes = !invariant_writes
    val stale_epoch = hhLearnStore.commit invariant_writer
      {epoch = 0, operations = [hhLearnStore.reset], cancelled = no_cancel,
       attempts = 1, backoff = Time.zeroTime}
    val stale_epoch_unchanged =
      !invariant_writes = post_reset_writes andalso
      hhPosixFS.read_text invariant_state = post_reset_bytes
    val replacement_bytes = hhLearnStore.encode_header (hhLearnStore.header
      {store_id = "replacement", reset_epoch = 1, snapshot_generation = 1})
    val _ = write_file invariant_state replacement_bytes
    val changed_identity = hhLearnStore.commit invariant_writer
      {epoch = 1, operations = [hhLearnStore.reset], cancelled = no_cancel,
       attempts = 1, backoff = Time.zeroTime}
    val changed_identity_unchanged =
      !invariant_writes = post_reset_writes andalso
      hhPosixFS.read_text invariant_state = replacement_bytes
    val process_spelling = fresh_root "-hhstore-process"
    val process_real = join process_spelling "real"
    val process_sub = join process_real "sub"
    val process_link = join process_spelling "link"
    val _ = hhPosixFS.ensure_directory process_sub
    val _ = Posix.FileSys.symlink {old = process_sub, new = process_link}
    val process_root = join process_real "wanted"
    val process_alias = join process_link "../wanted"
    val process_control = fresh_root "-hhstore-process-control"
    val _ = hhPosixFS.ensure_directory process_control
    val process_writer = hhLearnStore.open_writer
      {state_dir = process_root, store_id = "process-store", reset_epoch = 3,
       snapshot_generation = 7}
    val process_initial = hhLearnStore.commit process_writer
      {epoch = 3, operations = [fact_op], cancelled = no_cancel,
       attempts = 2, backoff = Time.fromMilliseconds 1}
    val process_executable =
      join hhSelftestDirectory.repository_directory "store-process.exe"
    fun spawn_process root source =
      case Posix.Process.fork () of
          NONE =>
            (OS.FileSys.chDir hhSelftestDirectory.repository_directory;
             Posix.Process.exece
            (process_executable, [process_executable],
             ["HHSTORE_ROOT=" ^ root,
              "HHSTORE_CONTROL=" ^ process_control,
              "HHSTORE_SOURCE=" ^ source,
              "HOLDIR=" ^ Globals.HOLDIR,
              "PATH=" ^ valOf (OS.Process.getEnv "PATH")]))
        | SOME pid => pid
    fun bounded_wait pid =
      let
        val deadline = Time.+ (Time.now (), Time.fromSeconds 30)
        fun poll () =
          case Posix.Process.waitpid_nh
            (Posix.Process.W_CHILD pid, []) of
              SOME (_, status) => status
            | NONE => if Time.> (Time.now (), deadline) then
                (Posix.Process.kill
                   (Posix.Process.K_PROC pid, Posix.Signal.kill);
                 #2 (Posix.Process.waitpid
                   (Posix.Process.W_CHILD pid, [])))
              else (OS.Process.sleep (Time.fromMilliseconds 10); poll ())
      in poll () end
    fun exited Posix.Process.W_EXITED = true
      | exited _ = false
    val process_sources = ["process-a", "process-b", "process-c"]
    val process_pids =
      [spawn_process process_root "process-a",
       spawn_process process_alias "process-b",
       spawn_process process_root "process-c"]
    val process_ready = wait_until
      (Time.+ (Time.now (), Time.fromSeconds 10))
      (fn () => List.all (fn source =>
        OS.FileSys.access (join process_control ("ready-" ^ source),
          [OS.FileSys.A_READ]) handle OS.SysErr _ => false) process_sources)
    val _ = if process_ready then
      write_file (join process_control "go") "go" else ()
    val process_statuses = map bounded_wait process_pids
    val process_replay = hhLearnStore.replay_file (join process_root "state")
    val process_observations = List.concat
      (map hhLearnData.evidence_observations (#evidence process_replay))
    val process_witnesses = hhLearnData.observation_witnesses
      (hd process_observations)
    val _ = OS.FileSys.remove (join process_control "go")
    val hold_pid = spawn_process process_alias "HOLD-process"
    val hold_ready = wait_until
      (Time.+ (Time.now (), Time.fromSeconds 10))
      (fn () => OS.FileSys.access
        (join process_control "ready-HOLD-process", [OS.FileSys.A_READ])
        handle OS.SysErr _ => false)
    val _ = if hold_ready then
      write_file (join process_control "go") "go" else ()
    val hold_locked = wait_until
      (Time.+ (Time.now (), Time.fromSeconds 10))
      (fn () => OS.FileSys.access
        (join process_control "locked-HOLD", [OS.FileSys.A_READ])
        handle OS.SysErr _ => false)
    val cancel_process = ref false
    val process_cancel_checks = ref 0
    val process_cancelled =
      ref (NONE : hhLearnStore.commit_outcome option)
    fun process_cancel_check () =
      (process_cancel_checks := !process_cancel_checks + 1; !cancel_process)
    val _ = Thread.fork (fn () => process_cancelled := SOME
      (hhLearnStore.commit process_writer
        {epoch = 3, operations = [provenance_op],
         cancelled = process_cancel_check, attempts = 200,
         backoff = Time.fromMilliseconds 1}), [])
    val process_waiting = wait_until
      (Time.+ (Time.now (), Time.fromSeconds 10))
      (fn () => !process_cancel_checks >= 3)
    val _ = cancel_process := true
    val process_cancelled_before_release = wait_until
      (Time.+ (Time.now (), Time.fromSeconds 10))
      (fn () => isSome (!process_cancelled))
    val _ = write_file (join process_control "release-HOLD") "release"
    val hold_status = bounded_wait hold_pid
    val _ = OS.FileSys.remove (join process_control "go")
    val crash_pid = spawn_process process_alias "CRASH-process"
    val crash_ready = wait_until
      (Time.+ (Time.now (), Time.fromSeconds 10))
      (fn () => OS.FileSys.access
        (join process_control "ready-CRASH-process", [OS.FileSys.A_READ])
        handle OS.SysErr _ => false)
    val _ = if crash_ready then
      write_file (join process_control "go") "go" else ()
    val crash_status = bounded_wait crash_pid
    val crash_replay = hhLearnStore.replay_file (join process_root "state")
    val crash_incomplete = case #status crash_replay of
        hhLearnStore.IncompleteTail _ => true
      | _ => false
    val after_crash = hhLearnStore.commit process_writer
      {epoch = 3, operations = [provenance_op], cancelled = no_cancel,
       attempts = 3, backoff = Time.fromMilliseconds 2}
    val recovered_process =
      hhLearnStore.replay_file (join process_root "state")
    val _ = OS.FileSys.remove (join process_control "go")
    val init_spelling = fresh_root "-hhstore-init-race"
    val init_real = join init_spelling "real"
    val init_sub = join init_real "sub"
    val init_link = join init_spelling "link"
    val _ = hhPosixFS.ensure_directory init_sub
    val _ = Posix.FileSys.symlink {old = init_sub, new = init_link}
    val init_root = join init_real "wanted"
    val init_alias = join init_link "../wanted"
    val init_pids =
      [spawn_process init_root "INIT-a", spawn_process init_alias "INIT-b"]
    val init_sources = ["INIT-a", "INIT-b"]
    val init_ready = wait_until
      (Time.+ (Time.now (), Time.fromSeconds 10))
      (fn () => List.all (fn source => OS.FileSys.access
        (join process_control ("ready-" ^ source), [OS.FileSys.A_READ])
        handle OS.SysErr _ => false) init_sources)
    val _ = if init_ready then
      write_file (join process_control "go") "go" else ()
    val init_statuses = map bounded_wait init_pids
    val _ = OS.FileSys.remove (join process_control "go")
    val retry_pid = spawn_process init_alias "INIT-a"
    val _ = write_file (join process_control "go") "go"
    val retry_status = bounded_wait retry_pid
    val init_replay = hhLearnStore.replay_file (join init_root "state")
    val init_observations = List.concat
      (map hhLearnData.evidence_observations (#evidence init_replay))
    val init_witnesses = hhLearnData.observation_witnesses
      (hd init_observations)
    val _ = Posix.FileSys.chmod (path, Posix.FileSys.S.flags
      [Posix.FileSys.S.irusr, Posix.FileSys.S.iwusr])
    val _ = OS.FileSys.remove path
  in
    expect "hhLearnStore replays exact typed byte-counted operations"
      (#status replayed = hhLearnStore.Clean andalso #sequence replayed = 9
       andalso #current_epoch replayed = 3 andalso
       length (#evidence replayed) = 1 andalso length observations = 1
       andalso length witnesses = 2 andalso
       map hhLearnData.encode_evidence (#evidence replayed) =
         map hhLearnData.encode_evidence expected_retained);
    expect "historical store replay binds a verified frame from one capture"
      (#sequence (#latest historical) = 9 andalso
       #sequence (#prefix historical) = 8 andalso
       #current_epoch (#prefix historical) = 3 andalso
       #committed_digest (#prefix historical) =
         hhLearnStore.transaction_digest first andalso
       #committed_bytes (#prefix historical) =
         String.size header_bytes + String.size first_bytes andalso
       hhLearnStore.header_store_id (valOf (#header (#prefix historical))) =
         "store-\206\187" andalso
       map hhLearnData.encode_evidence (#evidence (#prefix historical)) =
         [hhLearnData.encode_evidence fact_fragment] andalso
       #sequence (#latest reset_history) = 11 andalso
       #sequence (#prefix reset_history) = 10 andalso
       #current_epoch (#prefix reset_history) = 4 andalso
       null (#evidence (#prefix reset_history)) andalso
       incomplete (#latest torn_history) andalso
       #committed_digest (#prefix torn_history) =
         hhLearnStore.transaction_digest first);
    expect "historical replay rejects unavailable frames and later corruption"
      (rejects_history 12 complete andalso
       rejects_history 8 corrupt_after_prefix_bytes andalso
       rejects_history 8 newer andalso rejects_history ~1 complete andalso
       (case history_cancelled of Exn.Exn HistoryCancelled => true
          | _ => false));
    expect "hhLearnStore starts at snapshot generation and increments reset"
      (#status through_reset = hhLearnStore.Clean andalso
       #sequence through_reset = 10 andalso
       #current_epoch through_reset = 4 andalso
       null (#evidence through_reset) andalso
       #status replayed_reset = hhLearnStore.Clean andalso
       #sequence replayed_reset = 11 andalso
       #current_epoch replayed_reset = 4 andalso
       map hhLearnData.encode_evidence (#evidence replayed_reset) =
         [hhLearnData.encode_evidence fact_fragment] andalso
       hhLearnStore.header_snapshot_generation
         (valOf (#header replayed_reset)) = 7 andalso
       hhLearnStore.header_reset_epoch (valOf (#header replayed_reset)) = 3);
    expect "hhLearnStore returns committed state at every framing byte cut"
      (every_header_cut 0 andalso every_first_cut 0 andalso
       every_frame_cut 0);
    expect "hhLearnStore accepts complete empty transactions and exact retries"
      (#status replayed_empty = hhLearnStore.Clean andalso
       #sequence replayed_empty = 9 andalso
       #committed_digest replayed_empty =
         hhLearnStore.transaction_digest complete_empty andalso
       #committed_bytes replayed_empty = String.size header_bytes +
         String.size first_bytes +
         String.size (hhLearnStore.transaction_bytes complete_empty) andalso
       map hhLearnData.encode_evidence (#evidence replayed_empty) =
         [hhLearnData.encode_evidence fact_fragment] andalso
       #status replayed_retries = hhLearnStore.Clean andalso
       #sequence replayed_retries = 11 andalso
       #committed_digest replayed_retries =
         hhLearnStore.transaction_digest retry_observations andalso
       map hhLearnData.encode_evidence (#evidence replayed_retries) =
         map hhLearnData.encode_evidence expected_retained andalso
       length retry_observation_rows = 1 andalso
       length retry_witnesses = 2);
    expect "hhLearnStore truncates real F/O/P payloads and trailers atomically"
      (List.all full_first_cut full_first_cuts andalso
       List.all full_second_cut full_second_cuts);
    expect "hhLearnStore rejects protected lengths, chain fields, and retries"
      (List.all (corrupt o hhLearnStore.replay_bytes)
         [too_small, too_large, wrong_sequence, wrong_previous] andalso
       (case #status wrong_payload_result of
            hhLearnStore.Corrupt {reason, ...} =>
              String.isSubstring "payload digest mismatch" reason
          | _ => false) andalso
       (case #status wrong_commit_result of
            hhLearnStore.Corrupt {reason, ...} =>
              String.isSubstring "commit digest mismatch" reason
          | _ => false) andalso
       corrupt duplicate andalso
       #sequence duplicate = 8 andalso
       (case #status wrong_count_result of
            hhLearnStore.Corrupt {reason, ...} =>
              String.isSubstring "operation count mismatch" reason
          | _ => false) andalso
       (case #status corrupt_after_prefix of
            hhLearnStore.Corrupt {reason, ...} =>
              String.isSubstring "payload digest mismatch" reason
          | _ => false) andalso
       #sequence corrupt_after_prefix = 8 andalso
       #committed_digest corrupt_after_prefix =
         hhLearnStore.transaction_digest first andalso
       #committed_bytes corrupt_after_prefix =
         String.size header_bytes + String.size first_bytes andalso
       map hhLearnData.encode_evidence (#evidence corrupt_after_prefix) =
         [hhLearnData.encode_evidence fact_fragment]);
    expect "hhLearnStore rejects recognizable short transaction corruption"
      (List.all corrupt short_bad_magic);
    expect "hhLearnStore provenance requires an existing exact observation"
      (corrupt absent_result andalso #sequence absent_result = 7 andalso
       corrupt atomic_result andalso #sequence atomic_result = 7 andalso
       null (#evidence atomic_result));
    expect "hhLearnStore reports unknown schemas and malformed headers"
      ((case #status (hhLearnStore.replay_bytes newer) of
           hhLearnStore.UnsupportedSchema _ => true | _ => false) andalso
       (case #status (hhLearnStore.replay_bytes older) of
           hhLearnStore.UnsupportedSchema 0 => true | _ => false) andalso
       (case #status (hhLearnStore.replay_bytes malformed_header) of
           hhLearnStore.MalformedHeader _ => true | _ => false));
    expect "hhLearnStore injected replay reads once and never mutates input"
      (!reads = 1 andalso !supplied = complete andalso
       #status injected = hhLearnStore.Clean andalso readonly_unchanged andalso
       #status from_readonly = hhLearnStore.Clean);
    expect "hhLearnStore retries short writes and uncertain synchronization"
      (isSome (pending short_first) andalso isSome (pending short_second) andalso
       durable short_third andalso !sync_failures = 0 andalso
       #status short_replay = hhLearnStore.Clean andalso
       #sequence short_replay = 8 andalso
       short_evidence = [hhLearnData.encode_evidence fact_fragment]);
    expect "hhLearnStore preserves and repairs distinct incomplete tails"
      (durable repair_first andalso durable repair_second andalso
       durable repair_third andalso #status repair_replay = hhLearnStore.Clean
       andalso length recovery_names = 2 andalso
       List.exists (fn bytes => bytes = tail_one) recovery_bytes andalso
       List.exists (fn bytes => bytes = tail_two) recovery_bytes);
    expect "hhLearnStore never truncates before tail preservation succeeds"
      (isSome (pending failed_repair) andalso failed_tail_unchanged andalso
       durable repaired_after_failure);
    expect "hhLearnStore repairs an initial partial header after preservation"
      (durable partial_result andalso partial_preserved = partial_header andalso
       #status partial_replay = hhLearnStore.Clean andalso
       #sequence partial_replay = 8);
    expect "hhLearnStore polls after lock and returns exact cancelled pending"
      (!prewrite_writes = 1 andalso
       (case prewrite_result of
            hhLearnStore.NotDurable
              {error = hhLearnStore.Cancelled, ...} => true
          | _ => false) andalso
       (case prewrite_retry of
            SOME (hhLearnStore.Durable {epoch = 1, ...}) => true
          | _ => false) andalso #current_epoch prewrite_replay = 1);
    expect "hhLearnStore stops polling after the first irreversible write"
      ((case postwrite_result of
            hhLearnStore.Durable {epoch = 1, ...} => true
          | _ => false) andalso !postwrite_cancel andalso
       !postwrite_checks = !postwrite_checks_at_write andalso
       #status postwrite_replay = hhLearnStore.Clean andalso
       #current_epoch postwrite_replay = 1);
    expect "hhLearnStore reports cancellation and unavailable locking"
      ((case unavailable of
            hhLearnStore.NotDurable
              {error = hhLearnStore.LockUnavailable, ...} => true
          | _ => false) andalso
       (case cancelled of
            hhLearnStore.NotDurable {error = hhLearnStore.Cancelled, ...} =>
              true
          | _ => false) andalso
       (case lock_error of
            hhLearnStore.NotDurable
              {error = hhLearnStore.PersistenceIO _, ...} => true
          | _ => false) andalso durable lock_recovered andalso
       entered andalso local_finished andalso
       local_waiting andalso cancelled_before_release andalso
       (case valOf (!local_cancelled) of
            hhLearnStore.NotDurable {error = hhLearnStore.Cancelled, ...} =>
              true
          | _ => false));
    expect "hhLearnStore preserves corruption and rejects further writes"
      (corrupt_preserved andalso
       (case corrupt_commit of
            hhLearnStore.NotDurable
              {error = hhLearnStore.JournalRejected
                 (hhLearnStore.Corrupt _), ...} => true
          | _ => false));
    expect "hhLearnStore leaves unsupported journal schemas untouched"
      (unsupported_preserved andalso
       (case unsupported_commit of
            hhLearnStore.NotDurable
              {error = hhLearnStore.JournalRejected
                 (hhLearnStore.UnsupportedSchema _), ...} => true
          | _ => false));
    expect "hhLearnStore acknowledges the post-reset epoch and generation"
      ((case reset_outcome of
            hhLearnStore.Durable {epoch = 1, sequence = 5, ...} => true
          | _ => false) andalso #current_epoch reset_replay = 1 andalso
       #sequence reset_replay = 5);
    expect "hhLearnStore aliases share one canonical writer service and ops"
      alias_service_shared;
    expect "hhLearnStore retains the lock inode through commit repair and reset"
      (inode_after_commit andalso inode_after_repair_reset);
    expect "hhLearnStore rejects a stale epoch without journal writes"
      ((case stale_epoch of
            hhLearnStore.NotDurable
              {error = hhLearnStore.EpochChanged
                 {expected = 0, actual = 1}, ...} => true
          | _ => false) andalso stale_epoch_unchanged);
    expect "hhLearnStore rejects a changed adopted identity without writes"
      ((case changed_identity of
            hhLearnStore.NotDurable
              {error = hhLearnStore.StoreIdentityChanged
                 {expected = "original", actual = "replacement"}, ...} => true
          | _ => false) andalso changed_identity_unchanged);
    expect "hhLearnStore serializes real writers across canonical aliases"
      (durable process_initial andalso process_ready andalso
       List.all exited process_statuses andalso
       #status process_replay = hhLearnStore.Clean andalso
       #sequence process_replay = 11 andalso
       length process_observations = 1 andalso
       length process_witnesses = 3);
    expect "hhLearnStore cancels while waiting for an interprocess lock"
      (hold_ready andalso hold_locked andalso process_waiting andalso
       process_cancelled_before_release andalso exited hold_status andalso
       (case valOf (!process_cancelled) of
            hhLearnStore.NotDurable {error = hhLearnStore.Cancelled, ...} =>
              true
          | _ => false));
    expect "hhLearnStore recovers a real abrupt writer exit"
      (crash_ready andalso not (exited crash_status) andalso
       crash_incomplete andalso durable after_crash andalso
       #status recovered_process = hhLearnStore.Clean);
    expect "hhLearnStore adopts identity in a racing first creation"
      (init_ready andalso List.all exited init_statuses andalso
       exited retry_status andalso #status init_replay = hhLearnStore.Clean
       andalso #sequence init_replay = 2 andalso
       length init_observations = 1 andalso length init_witnesses = 2);
    List.app remove_tree
      [short_root, repair_root, failed_repair_root, partial_root,
       unavailable_root, prewrite_root, postwrite_root,
       lock_error_root, local_spelling,
       corrupt_root, reset_root, invariant_root, invariant_alias,
       process_spelling, init_spelling, process_control]
  end

fun test_hhLearnStore_maintenance () =
  let
    fun sha1 text =
      let
        val bytes = Byte.stringToBytes text
        val size = Word8Vector.length bytes
        fun read (offset, wanted) =
          let
            val count = Int.min (wanted, size - offset)
            val chunk = Word8Vector.tabulate
              (count, fn index => Word8Vector.sub (bytes, offset + index))
          in (chunk, offset + count) end
      in SHA1.sha1String read 0 end
    fun hex width value =
      let
        val digits = String.map Char.toUpper
          (IntInf.fmt StringCvt.HEX value)
      in
        String.implode (List.tabulate
          (width - String.size digits, fn _ => #"0")) ^ digits
      end
    fun replace text offset count value =
      String.substring (text, 0, offset) ^ value ^
      String.extract (text, offset + count, NONE)
    fun legacy_header fields =
      let
        val current = hhLearnStore.encode_header (hhLearnStore.header fields)
        val fixed = replace (String.substring (current, 0, 56)) 8 8
          (hex 8 1)
        val prefix = fixed ^ sha1 fixed
        val body = prefix ^ #store_id fields
      in body ^ sha1 body ^ "HJEND001" end
    fun occurrences needle text =
      let
        fun loop offset count =
          if offset + String.size needle > String.size text then count
          else if String.substring (text, offset, String.size needle) =
            needle then loop (offset + String.size needle) (count + 1)
          else loop (offset + 1) count
      in loop 0 0 end
    fun evidence_text replayed =
      map hhLearnData.encode_evidence (#evidence replayed)
    fun entries path =
      let
        val stream = OS.FileSys.openDir path
        fun loop result = case OS.FileSys.readDir stream of
            NONE => rev result | SOME item => loop (item :: result)
        val result = loop []
        val _ = OS.FileSys.closeDir stream
      in result end
    fun read_fd fd =
      let
        val _ = Posix.IO.lseek (fd, 0, Posix.IO.SEEK_SET)
        fun loop chunks =
          let val bytes = Posix.IO.readVec (fd, 4096) in
            if Word8Vector.length bytes = 0 then
              String.concat (rev chunks)
            else loop (Byte.bytesToString bytes :: chunks)
          end
      in loop [] end
    fun wait_until deadline predicate =
      if predicate () then true
      else if Time.> (Time.now (), deadline) then false
      else (OS.Process.sleep (Time.fromMilliseconds 10);
            wait_until deadline predicate)
    fun bounded_wait pid =
      let
        val deadline = Time.+ (Time.now (), Time.fromSeconds 30)
        fun poll () =
          case Posix.Process.waitpid_nh (Posix.Process.W_CHILD pid, []) of
              SOME (_, status) => status
            | NONE => if Time.> (Time.now (), deadline) then
                (Posix.Process.kill
                   (Posix.Process.K_PROC pid, Posix.Signal.kill);
                 #2 (Posix.Process.waitpid
                   (Posix.Process.W_CHILD pid, [])))
              else (OS.Process.sleep (Time.fromMilliseconds 10); poll ())
      in poll () end
    fun exit_code Posix.Process.W_EXITED = SOME 0
      | exit_code (Posix.Process.W_EXITSTATUS code) =
          SOME (Word8.toInt code)
      | exit_code _ = NONE
    fun fresh_root suffix =
      let val root = OS.FileSys.tmpName () ^ suffix
          val _ = remove_tree root
      in root end
    val context = Context.snapshot ()
    val goal = ([], boolSyntax.T)
    val owner = hhLearnData.saved_fact_id_in context
      {owner = "bool", name = "journal-owner", statement = goal}
    val captured = mlFeature.sfea_of_goal_in context true goal
    val document = hhLearnData.document_of_captured
      (hhLearnData.fact_subject owner) captured
    val document_record = hhLearnData.document_record document
    val dependency = hhLearnData.dependency_evidence
      {source = hhLearnData.SuppliedPremises, raw_ids = [],
       original_count = 0, intact = true, resolved = [], unresolved = []}
    fun witness source = hhLearnData.source_witness
      {source = source, evidence = dependency,
       db_class = hhLearnData.TheoremClass, definition = false,
       pure_logic = false, admitted = true, eligible = true,
       provenance = hhLearnData.HumanProof, audit = ["retained"]}
    fun observation source = hhLearnData.proof_observation
      {document = document, premises = [], witnesses = [witness source]}
    val source_proof = hhLearnData.source_proof
      {owner = owner, document = document,
       witness = witness "retained-source-proof"}
    val fact = hhLearnData.fact_record
      {id = owner, aliases = ["maintenance"],
       variant = hhLearnData.document_variant document,
       db_class = hhLearnData.TheoremClass, definition = false,
       pure_logic = false, inventory_ordinal = 0,
       human_dependency_order = []}
    val descriptor = hhLearnData.compatibility
      {scope = hhLearnData.fact_id_scope owner,
       extractor = hhLearnData.feature_variant_extractor
         (hhLearnData.document_variant document),
       mode = hhLearnData.feature_variant_mode
         (hhLearnData.document_variant document),
       witness = hhLearnData.feature_variant_witness
         (hhLearnData.document_variant document)}
    val shared_descriptor = hhLearnData.compatibility
      {scope = hhLearnData.fact_id_scope owner,
       extractor = "historical-extractor",
       mode = false, witness = [("incompatible-revision", false)]}
    fun canonical_frame text = Int.toString (String.size text) ^ ":" ^ text
    fun canonical_sequence tag fields = canonical_frame tag ^
      canonical_frame (Int.toString (length fields)) ^
      String.concat (map canonical_frame fields)
    val revision_descriptors = hhLearnData.theory_revision_descriptors
      (hhLearnData.theory_revision_in context "bool")
    val historical_descriptors = map (fn revision =>
      if #name revision = "bool" then
        {name = #name revision,
         hash = String.implode (List.tabulate
           (String.size (#hash revision), fn _ => #"1")),
         parents = #parents revision}
      else revision) revision_descriptors
    val historical_revision = hhLearnData.theory_revision
      {owner = "bool", closure = historical_descriptors}
    val historical_canonical = canonical_sequence "hh-saved-fact-id-v1"
      [valOf (hhLearnData.fact_id_name owner),
       hhLearnData.theory_revision_canonical historical_revision]
    fun scope_json descriptors = JSON.ARRAY (map (fn revision =>
      JSON.OBJECT
        [("name", JSON.STRING (#name revision)),
         ("hash", JSON.STRING (#hash revision)),
         ("parents", JSON.ARRAY (map JSON.STRING (#parents revision)))])
      descriptors)
    fun revise_fact value =
      case value of
          JSON.OBJECT fields =>
            let
              fun string_field key = case List.find
                    (fn (name, _) => name = key) fields of
                  SOME (_, JSON.STRING text) => SOME text
                | _ => NONE
              val target = string_field "kind" = SOME "saved" andalso
                string_field "name" = hhLearnData.fact_id_name owner
              fun revise (name, field_value) =
                if target andalso name = "scope" then
                  (name, scope_json historical_descriptors)
                else if target andalso name = "canonical" then
                  (name, JSON.STRING historical_canonical)
                else if target andalso name = "index" then
                  (name, JSON.STRING (sha1 historical_canonical))
                else (name, revise_fact field_value)
            in JSON.OBJECT (map revise fields) end
        | JSON.ARRAY values => JSON.ARRAY (map revise_fact values)
        | _ => value
    val carrier = hhLearnData.local_fact_id_in context
      ([boolSyntax.T], boolSyntax.T)
    val carrier_variant = hhLearnData.feature_variant
      {subject = hhLearnData.fact_subject carrier, extractor = "carrier",
       mode = false, input = "revision-carrier", witness = []}
    val carrier_document = hhLearnData.document_id
      {variant = carrier_variant, features = ["revision-carrier"]}
    val carrier_dependency = hhLearnData.dependency_evidence
      {source = hhLearnData.KernelDependencies,
       raw_ids = [("bool", 1)], original_count = 1, intact = true,
       resolved = [owner], unresolved = []}
    val carrier_witness = hhLearnData.source_witness
      {source = "revision-carrier", evidence = carrier_dependency,
       db_class = hhLearnData.TheoremClass, definition = false,
       pure_logic = false, admitted = true, eligible = true,
       provenance = hhLearnData.HumanProof, audit = []}
    val carrier_evidence = hhLearnData.evidence_set
      {compatibility = descriptor, facts = [],
       documents = [hhLearnData.document_record carrier_document],
       source_proofs = [hhLearnData.source_proof
         {owner = carrier, document = carrier_document,
          witness = carrier_witness}], observations = []}
    val carrier_source = JSONParser.openString
      (hhLearnData.encode_evidence carrier_evidence)
    val carrier_json = JSONParser.parse carrier_source
    val _ = JSONParser.close carrier_source
    val revised_carrier = hhLearnData.decode_evidence
      (JSONPrinter.valueToString (revise_fact carrier_json))
    val historical_owner = hd (hhLearnData.dependency_resolved
      (hhLearnData.source_witness_evidence
        (hd (hhLearnData.source_proof_witnesses
          (hd (hhLearnData.evidence_source_proofs revised_carrier))))))
    val historical_variant = hhLearnData.feature_variant
      {subject = hhLearnData.fact_subject historical_owner,
       extractor = "maintenance-history", mode = false,
       input = "historical-revision", witness = [("historical", true)]}
    val historical_document = hhLearnData.document_id
      {variant = historical_variant,
       features = ["historical-document", "shared-feature"]}
    val historical_document_record =
      hhLearnData.document_record historical_document
    val historical_fact = hhLearnData.fact_record
      {id = historical_owner, aliases = ["maintenance-history"],
       variant = historical_variant,
       db_class = hhLearnData.TheoremClass, definition = false,
       pure_logic = false, inventory_ordinal = 1,
       human_dependency_order = [("bool", 1)]}
    val historical_incomplete = hhLearnData.dependency_evidence
      {source = hhLearnData.KernelDependencies,
       raw_ids = [("bool", 1)], original_count = 1, intact = false,
       resolved = [], unresolved = [("bool", 1)]}
    val historical_complete = hhLearnData.dependency_evidence
      {source = hhLearnData.KernelDependencies,
       raw_ids = [("bool", 1)], original_count = 1, intact = true,
       resolved = [owner], unresolved = []}
    fun historical_witness evidence admitted eligible audit =
      hhLearnData.source_witness
        {source = "historical-source-proof", evidence = evidence,
         db_class = hhLearnData.TheoremClass, definition = false,
         pure_logic = false, admitted = admitted, eligible = eligible,
         provenance = hhLearnData.HumanProof, audit = [audit]}
    val historical_source_proof =
      hhLearnData.replace_source_proof
        (hhLearnData.replace_source_proof
          (hhLearnData.source_proof
            {owner = historical_owner, document = historical_document,
             witness = historical_witness historical_incomplete false false
               "incomplete"})
          (hhLearnData.source_proof
            {owner = historical_owner, document = historical_document,
             witness = historical_witness historical_complete true false
               "complete-ineligible"}))
        (hhLearnData.source_proof
          {owner = historical_owner, document = historical_document,
           witness = historical_witness historical_complete true true
             "complete-eligible"})
    val historical_observation = valOf
      (hhLearnData.source_proof_projection historical_source_proof)
    val historical_descriptor = hhLearnData.compatibility
      {scope = hhLearnData.fact_id_scope historical_owner,
       extractor = hhLearnData.feature_variant_extractor historical_variant,
       mode = hhLearnData.feature_variant_mode historical_variant,
       witness = hhLearnData.feature_variant_witness historical_variant}
    val fact_op = hhLearnStore.upsert_fact_variant
      {compatibility = descriptor, fact = fact, document = document_record,
       source_proof = SOME source_proof}
    val observation_op = hhLearnStore.insert_observation
      {compatibility = descriptor, document = document_record,
       observation = observation "current-proof"}
    val shared_op = hhLearnStore.insert_observation
      {compatibility = shared_descriptor, document = document_record,
       observation = observation "historical-proof"}
    val historical_fact_op = hhLearnStore.upsert_fact_variant
      {compatibility = historical_descriptor, fact = historical_fact,
       document = historical_document_record,
       source_proof = SOME historical_source_proof}
    val historical_observation_op = hhLearnStore.insert_observation
      {compatibility = historical_descriptor,
       document = historical_document_record,
       observation = historical_observation}
    val history_operations =
      [fact_op, observation_op, shared_op, historical_fact_op,
       historical_observation_op]
    val limits = hhLearnStore.maintenance_thresholds
      {max_journal_bytes = 0, size_factor = 0}
    val root = fresh_root "-hhstore-maintenance"
    val writer = hhLearnStore.open_writer
      {state_dir = root, store_id = "maintenance-store", reset_epoch = 0,
       snapshot_generation = 0}
    val initial = hhLearnStore.commit writer
      {epoch = 0, operations = history_operations,
       cancelled = fn () => false, attempts = 2,
       backoff = Time.fromMilliseconds 1}
    val state = join root "state"
    val clean_bytes = hhPosixFS.read_text state
    val clean_replay = hhLearnStore.replay_bytes clean_bytes
    val retained = evidence_text clean_replay
    val snapshot = hhLearnData.encode_retained_snapshot
      (#evidence clean_replay)
    val snapshot_roundtrip = hhLearnData.decode_retained_snapshot snapshot
    fun snapshot_operation evidence =
      let val body = hhLearnData.encode_retained_snapshot evidence
      in "S" ^ hex 16 (IntInf.fromInt (String.size body)) ^ body end
    fun raw_transaction epoch sequence previous operations =
      let
        val body = String.concat operations
        val fixed = "TXBG" ^ hex 16 sequence ^ previous ^ hex 16 epoch ^
          hex 8 (IntInf.fromInt (length operations)) ^
          hex 16 (IntInf.fromInt (String.size body)) ^ sha1 body
        val committed = fixed ^ sha1 fixed ^ body ^ "CMIT" ^
          hex 16 sequence ^ hex 16 (IntInf.fromInt (String.size body))
      in committed ^ sha1 committed ^ "TEND" end
    val snapshot_header = hhLearnStore.encode_header (hhLearnStore.header
      {store_id = "snapshot-rules", reset_epoch = 0,
       snapshot_generation = 2})
    val initial_snapshot_frame = raw_transaction 0 2
      hhLearnStore.initial_digest
      [snapshot_operation (#evidence clean_replay)]
    val valid_initial_snapshot = hhLearnStore.replay_bytes
      (snapshot_header ^ initial_snapshot_frame)
    val historical_snapshot = hhLearnStore.replay_bytes_at_sequence 2
      (snapshot_header ^ initial_snapshot_frame)
    val compacted_away = Exn.capture
      (hhLearnStore.replay_bytes_at_sequence 1)
      (snapshot_header ^ initial_snapshot_frame)
    val incomplete_snapshot_history = Exn.capture
      (hhLearnStore.replay_bytes_at_sequence 2)
      (snapshot_header ^ String.substring (initial_snapshot_frame, 0, 17))
    val wrong_snapshot_sequence = hhLearnStore.replay_bytes
      (snapshot_header ^ raw_transaction 0 1 hhLearnStore.initial_digest
        [snapshot_operation (#evidence clean_replay)])
    val late_snapshot = hhLearnStore.replay_bytes
      (clean_bytes ^ raw_transaction 0 (#sequence clean_replay + 1)
        (#committed_digest clean_replay)
        [snapshot_operation (#evidence clean_replay)])
    val mixed_snapshots = hhLearnStore.replay_bytes
      (clean_bytes ^ raw_transaction 0 (#sequence clean_replay + 1)
        (#committed_digest clean_replay)
        [snapshot_operation [], snapshot_operation []])
    val mixed_snapshot_reset = hhLearnStore.replay_bytes
      (clean_bytes ^ raw_transaction 0 (#sequence clean_replay + 1)
        (#committed_digest clean_replay)
        [snapshot_operation [], "R" ^ hex 16 0])
    val schema1_snapshot = hhLearnStore.replay_bytes
      (legacy_header
         {store_id = "schema1-snapshot", reset_epoch = 0,
          snapshot_generation = 2} ^
       raw_transaction 0 2 hhLearnStore.initial_digest
         [snapshot_operation (#evidence clean_replay)])
    fun corrupt result = case #status result of
        hhLearnStore.Corrupt _ => true | _ => false
    fun preserves_clean_prefix result = corrupt result andalso
      #sequence result = #sequence clean_replay andalso
      #committed_digest result = #committed_digest clean_replay andalso
      evidence_text result = retained
    fun conflict_bucket extractor statement =
      let
        val conflict_id = hhLearnData.saved_fact_id_in context
          {owner = "bool", name = "snapshot-conflict",
           statement = statement}
        val variant = hhLearnData.feature_variant
          {subject = hhLearnData.fact_subject conflict_id,
           extractor = extractor, mode = true, input = extractor,
           witness = []}
        val record = hhLearnData.fact_record
          {id = conflict_id, aliases = [], variant = variant,
           db_class = hhLearnData.TheoremClass, definition = false,
           pure_logic = false, inventory_ordinal = 0,
           human_dependency_order = []}
      in
        hhLearnData.evidence_set
          {compatibility = hhLearnData.compatibility
             {scope = hhLearnData.fact_id_scope conflict_id,
              extractor = extractor, mode = true, witness = []},
           facts = [record], documents = [], source_proofs = [],
           observations = []}
      end
    val conflicting_snapshot_rejected =
      ((ignore (hhLearnData.decode_retained_snapshot
          (hhLearnData.encode_retained_snapshot
            [conflict_bucket "conflict-a" ([], boolSyntax.T),
             conflict_bucket "conflict-b"
               ([boolSyntax.T], boolSyntax.T)])); false)
       handle Feedback.HOL_ERR _ => true | _ => false)
    val roundtrip_proofs = List.concat
      (map hhLearnData.evidence_source_proofs snapshot_roundtrip)
    val historical_roundtrip_proof = valOf (List.find (fn proof =>
      hhLearnData.fact_id_equal
        (hhLearnData.source_proof_owner proof, historical_owner))
      roundtrip_proofs)
    val generated_dir = join root "learning-base"
    val generated = join generated_dir "generated-base"
    val _ = hhPosixFS.ensure_directory generated_dir
    val _ = write_file generated "base-survives-reset"
    val lock_path = join root "state.lock"
    val lock_inode = Posix.FileSys.ST.ino (Posix.FileSys.stat lock_path)
    val old_output = TextIO.openAppend state
    val _ = TextIO.output (old_output, "TX")
    val _ = TextIO.closeOut old_output
    val old_bytes = hhPosixFS.read_text state
    val old_fd = Posix.FileSys.openf
      (state, Posix.FileSys.O_RDONLY, Posix.FileSys.O.flags [])
    val prepared = hhLearnStore.prepare_compaction writer limits
    val compacted = case prepared of
        hhLearnStore.MaintenancePrepared pending =>
          hhLearnStore.publish_maintenance writer
            {pending = pending, cancelled = fn () => false, attempts = 2,
             backoff = Time.fromMilliseconds 1}
      | _ => raise Fail "maintenance compaction was not prepared"
    val old_inode_bytes = read_fd old_fd
    val _ = Posix.IO.close old_fd
    val compact_replay = hhLearnStore.replay_file state
    val recovery = join root "learning-recovery"
    val recovery_bytes = map (hhPosixFS.read_text o join recovery)
      (entries recovery)
    val lock_after_compaction =
      Posix.FileSys.ST.ino (Posix.FileSys.stat lock_path) = lock_inode
    val reset_result = hhLearnStore.commit writer
      {epoch = 0, operations = [hhLearnStore.reset],
       cancelled = fn () => false, attempts = 2,
       backoff = Time.fromMilliseconds 1}
    val after_reset = hhLearnStore.replay_file state
    val after_reset_bytes = hhPosixFS.read_text state
    val stale_writer = hhLearnStore.commit writer
      {epoch = 0, operations = [observation_op],
       cancelled = fn () => false, attempts = 1,
       backoff = Time.zeroTime}
    val reset_preserved = hhPosixFS.read_text state = after_reset_bytes
    val base_preserved = hhPosixFS.read_text generated =
      "base-survives-reset"
    val lock_after_reset =
      Posix.FileSys.ST.ino (Posix.FileSys.stat lock_path) = lock_inode

    datatype failure_stage = SyncFailure | RenameFailure | DirectoryFailure
      | RecoveryParentFailure
    fun failure_case (suffix, stage) =
      let
        val case_root = fresh_root suffix
        val _ = hhPosixFS.ensure_directory case_root
        val case_state = join case_root "state"
        val initial_bytes = case stage of
            RecoveryParentFailure => clean_bytes ^ "TX"
          | _ => clean_bytes
        val _ = write_file case_state initial_bytes
        val actual = hhLearnStore.default_writer_ops
        val failed = ref false
        fun fail_once message action argument =
          if !failed then action argument
          else (failed := true; raise OS.SysErr (message, NONE))
        fun sync fd = case stage of
            SyncFailure => fail_once "injected temp sync failure"
              (#sync actual) fd
          | _ => #sync actual fd
        fun rename paths = case stage of
            RenameFailure => fail_once "injected rename failure"
              (#rename actual) paths
          | _ => #rename actual paths
        fun sync_directory directory = case stage of
            DirectoryFailure => fail_once "injected directory sync failure"
              (#sync_directory actual) directory
          | RecoveryParentFailure =>
              if directory = case_root then
                fail_once "injected recovery parent sync failure"
                  (#sync_directory actual) directory
              else #sync_directory actual directory
          | _ => #sync_directory actual directory
        val ops : hhLearnStore.writer_ops =
          {try_lock = #try_lock actual, unlock = #unlock actual,
           write_vec = #write_vec actual, sync = sync,
           truncate = #truncate actual, rename = rename,
           sync_directory = sync_directory}
        val case_writer = hhLearnStore.open_writer_with ops
          {state_dir = case_root, store_id = "ignored", reset_epoch = 0,
           snapshot_generation = 0}
        val pending = case hhLearnStore.prepare_compaction case_writer limits of
            hhLearnStore.MaintenancePrepared value => value
          | _ => raise Fail "failpoint compaction was not prepared"
        val first = hhLearnStore.publish_maintenance case_writer
          {pending = pending, cancelled = fn () => false, attempts = 1,
           backoff = Time.zeroTime}
        val state_after_failure = hhPosixFS.read_text case_state
        val retry = case first of
            hhLearnStore.MaintenanceNotDurable
              {pending = retained_pending,
               error = hhLearnStore.PersistenceIO _} =>
                hhLearnStore.retry_maintenance case_writer
                  {pending = retained_pending, cancelled = fn () => false,
                   attempts = 2, backoff = Time.fromMilliseconds 1}
          | _ => raise Fail "maintenance failpoint was acknowledged"
        val replayed = hhLearnStore.replay_file case_state
        val expected_unchanged = case stage of DirectoryFailure => false
          | _ => true
        val unchanged = (state_after_failure = initial_bytes) =
          expected_unchanged
        val result = unchanged andalso
          (case retry of hhLearnStore.MaintenanceDurable _ => true | _ => false)
          andalso #status replayed = hhLearnStore.Clean andalso
          evidence_text replayed = retained
        val _ = remove_tree case_root
      in result end

    val legacy_root = fresh_root "-hhstore-schema1"
    val _ = hhPosixFS.ensure_directory legacy_root
    val legacy_state = join legacy_root "state"
    val legacy_head = legacy_header
      {store_id = "legacy-store", reset_epoch = 2,
       snapshot_generation = 3}
    val legacy_tx = hhLearnStore.encode_transaction
      {epoch = 2, sequence = 4,
       previous_digest = hhLearnStore.initial_digest,
       operations = history_operations}
    val legacy_bytes = legacy_head ^
      hhLearnStore.transaction_bytes legacy_tx
    val _ = write_file legacy_state legacy_bytes
    val legacy_replay = hhLearnStore.replay_file legacy_state
    val legacy_retained = evidence_text legacy_replay
    val legacy_actual = hhLearnStore.default_writer_ops
    val legacy_parent_synced = ref false
    val legacy_replaced_before_parent_sync = ref false
    fun legacy_sync_directory directory =
      (#sync_directory legacy_actual directory;
       if directory = legacy_root then legacy_parent_synced := true else ())
    fun legacy_rename paths =
      ((if #new paths = legacy_state then
          legacy_replaced_before_parent_sync := not (!legacy_parent_synced)
        else ());
       #rename legacy_actual paths)
    val legacy_ops : hhLearnStore.writer_ops =
      {try_lock = #try_lock legacy_actual, unlock = #unlock legacy_actual,
       write_vec = #write_vec legacy_actual, sync = #sync legacy_actual,
       truncate = #truncate legacy_actual, rename = legacy_rename,
       sync_directory = legacy_sync_directory}
    val legacy_writer = hhLearnStore.open_writer_with legacy_ops
      {state_dir = legacy_root, store_id = "legacy-store", reset_epoch = 2,
       snapshot_generation = 3}
    val legacy_inode = Posix.FileSys.ST.ino
      (Posix.FileSys.stat (join legacy_root "state.lock"))
    val legacy_append = hhLearnStore.commit legacy_writer
      {epoch = 2, operations = [observation_op],
       cancelled = fn () => false, attempts = 1,
       backoff = Time.zeroTime}
    val legacy_append_unchanged = hhPosixFS.read_text legacy_state =
      legacy_bytes
    val migration = hhLearnStore.migrate legacy_writer
      {cancelled = fn () => false, attempts = 2,
       backoff = Time.fromMilliseconds 1}
    val migrated = hhLearnStore.replay_file legacy_state
    val migration_artifacts = map
      (hhPosixFS.read_text o join (join legacy_root "learning-recovery"))
      (entries (join legacy_root "learning-recovery"))
    val migration_lock_stable = Posix.FileSys.ST.ino
      (Posix.FileSys.stat (join legacy_root "state.lock")) = legacy_inode
    val unknown_root = fresh_root "-hhstore-unknown-schema"
    val _ = hhPosixFS.ensure_directory unknown_root
    val unknown_state = join unknown_root "state"
    val unknown_bytes = replace legacy_bytes 8 8 (hex 8 3)
    val _ = write_file unknown_state unknown_bytes
    val unknown_writer = hhLearnStore.open_writer
      {state_dir = unknown_root, store_id = "unknown", reset_epoch = 0,
       snapshot_generation = 0}
    val unknown_prepare = hhLearnStore.prepare_migration unknown_writer
    val unknown_commit = hhLearnStore.commit unknown_writer
      {epoch = 0, operations = [hhLearnStore.reset],
       cancelled = fn () => false, attempts = 1,
       backoff = Time.zeroTime}
    val unknown_unchanged = hhPosixFS.read_text unknown_state = unknown_bytes

    val process_executable =
      join hhSelftestDirectory.repository_directory "store-process.exe"
    val process_control = fresh_root "-hhstore-maintenance-control"
    val _ = hhPosixFS.ensure_directory process_control
    fun spawn_process process_root source action =
      case Posix.Process.fork () of
          NONE =>
            (OS.FileSys.chDir hhSelftestDirectory.repository_directory;
             Posix.Process.exece
            (process_executable, [process_executable],
             ["HHSTORE_ROOT=" ^ process_root,
              "HHSTORE_CONTROL=" ^ process_control,
              "HHSTORE_SOURCE=" ^ source,
              "HHSTORE_ACTION=" ^ action,
              "HOLDIR=" ^ Globals.HOLDIR,
              "PATH=" ^ valOf (OS.Process.getEnv "PATH")]))
        | SOME pid => pid
    fun ready source = wait_until
      (Time.+ (Time.now (), Time.fromSeconds 10))
      (fn () => OS.FileSys.access
        (join process_control ("ready-" ^ source), [OS.FileSys.A_READ])
        handle OS.SysErr _ => false)
    fun release source =
      write_file (join process_control ("go-" ^ source)) "go"

    fun empty_frames 0 _ _ chunks = String.concat (rev chunks)
      | empty_frames remaining sequence previous chunks =
          let
            val transaction = hhLearnStore.encode_transaction
              {epoch = 0, sequence = sequence,
               previous_digest = previous, operations = []}
          in
            empty_frames (remaining - 1) (sequence + 1)
              (hhLearnStore.transaction_digest transaction)
              (hhLearnStore.transaction_bytes transaction :: chunks)
          end
    fun empty_journal count =
      hhLearnStore.encode_header (hhLearnStore.header
        {store_id = "maintenance-store", reset_epoch = 0,
         snapshot_generation = 0}) ^
      empty_frames count 1 hhLearnStore.initial_digest []
    fun empty_header identity =
      hhLearnStore.encode_header (hhLearnStore.header
        {store_id = identity, reset_epoch = 0,
         snapshot_generation = 0})
    fun prepared_compaction item =
      case hhLearnStore.prepare_compaction item limits of
          hhLearnStore.MaintenancePrepared pending => pending
        | _ => raise Fail "identity compaction was not prepared"
    fun publish_once item pending =
      hhLearnStore.publish_maintenance item
        {pending = pending, cancelled = fn () => false, attempts = 1,
         backoff = Time.zeroTime}
    fun identity_changed expected actual outcome =
      case outcome of
          hhLearnStore.MaintenanceNotDurable
            {error = hhLearnStore.StoreIdentityChanged identities, ...} =>
              #expected identities = expected andalso
              #actual identities = actual
        | _ => false
    fun commit_identity_changed expected actual outcome =
      case outcome of
          hhLearnStore.NotDurable
            {error = hhLearnStore.StoreIdentityChanged identities, ...} =>
              #expected identities = expected andalso
              #actual identities = actual
        | _ => false
    fun append_transaction bytes operations =
      let
        val replayed = hhLearnStore.replay_bytes bytes
        val transaction = hhLearnStore.encode_transaction
          {epoch = #current_epoch replayed,
           sequence = #sequence replayed + 1,
           previous_digest = #committed_digest replayed,
           operations = operations}
      in (bytes ^ hhLearnStore.transaction_bytes transaction, transaction) end

    val identity_root = fresh_root "-hhstore-maintenance-identity"
    val _ = hhPosixFS.ensure_directory identity_root
    val identity_state = join identity_root "state"
    val identity_writer = hhLearnStore.open_writer
      {state_dir = identity_root, store_id = "adopted-store",
       reset_epoch = 0, snapshot_generation = 0}
    val identity_initial = hhLearnStore.commit identity_writer
      {epoch = 0, operations = [], cancelled = fn () => false,
       attempts = 1, backoff = Time.zeroTime}
    val _ = write_file identity_state (empty_header "foreign-store")
    val foreign_pending = prepared_compaction identity_writer
    val target_root = fresh_root "-hhstore-maintenance-target"
    val _ = hhPosixFS.ensure_directory target_root
    val target_state = join target_root "state"
    val _ = write_file target_state (empty_header "foreign-store")
    val target_writer = hhLearnStore.open_writer
      {state_dir = target_root, store_id = "foreign-store",
       reset_epoch = 0, snapshot_generation = 0}
    val target_built = publish_once target_writer
      (prepared_compaction target_writer)
    val foreign_target = hhPosixFS.read_text target_state
    val _ = write_file identity_state foreign_target
    val exact_identity_mismatch = publish_once identity_writer foreign_pending
    val exact_identity_unchanged =
      hhPosixFS.read_text identity_state = foreign_target
    val adopted_header = empty_header "adopted-store"
    val _ = write_file identity_state adopted_header
    val pending_identity_mismatch =
      publish_once identity_writer foreign_pending
    val pending_identity_unchanged =
      hhPosixFS.read_text identity_state = adopted_header

    val uncertain_root = fresh_root "-hhstore-maintenance-uncertain"
    val _ = hhPosixFS.ensure_directory uncertain_root
    val uncertain_state = join uncertain_root "state"
    val _ = write_file uncertain_state (empty_header "uncertain-store")
    val uncertain_actual = hhLearnStore.default_writer_ops
    val uncertain_directory_calls = ref 0
    fun uncertain_sync_directory directory =
      (uncertain_directory_calls := !uncertain_directory_calls + 1;
       if !uncertain_directory_calls = 1 then
         raise OS.SysErr ("injected uncertain directory sync", NONE)
       else #sync_directory uncertain_actual directory)
    val uncertain_ops : hhLearnStore.writer_ops =
      {try_lock = #try_lock uncertain_actual,
       unlock = #unlock uncertain_actual,
       write_vec = #write_vec uncertain_actual,
       sync = #sync uncertain_actual,
       truncate = #truncate uncertain_actual,
       rename = #rename uncertain_actual,
       sync_directory = uncertain_sync_directory}
    val uncertain_writer = hhLearnStore.open_writer_with uncertain_ops
      {state_dir = uncertain_root, store_id = "unused-hint",
       reset_epoch = 0, snapshot_generation = 0}
    val uncertain_first = publish_once uncertain_writer
      (prepared_compaction uncertain_writer)
    val uncertain_retry = case uncertain_first of
        hhLearnStore.MaintenanceNotDurable
          {pending, error = hhLearnStore.PersistenceIO _} =>
            publish_once uncertain_writer pending
      | _ => raise Fail "uncertain publication was acknowledged"
    val _ = write_file uncertain_state (empty_header "replacement-store")
    val uncertain_changed = hhLearnStore.commit uncertain_writer
      {epoch = 0, operations = [], cancelled = fn () => false,
       attempts = 1, backoff = Time.zeroTime}
    val uncertain_changed_unchanged =
      hhPosixFS.read_text uncertain_state = empty_header "replacement-store"

    val prefix_root = fresh_root "-hhstore-maintenance-prefix-adoption"
    val _ = hhPosixFS.ensure_directory prefix_root
    val prefix_state = join prefix_root "state"
    val _ = write_file prefix_state (empty_header "foreign-store")
    val prefix_writer = hhLearnStore.open_writer
      {state_dir = prefix_root, store_id = "unused-prefix-hint",
       reset_epoch = 0, snapshot_generation = 0}
    val prefix_pending = prepared_compaction prefix_writer
    val (prefix_after_empty, _) = append_transaction foreign_target []
    val (prefix_current, prefix_reset) =
      append_transaction prefix_after_empty [hhLearnStore.reset]
    val _ = write_file prefix_state prefix_current
    val prefix_recognized = publish_once prefix_writer prefix_pending
    val prefix_replay = hhLearnStore.replay_file prefix_state
    val prefix_preserved = hhPosixFS.read_text prefix_state = prefix_current
    val _ = write_file prefix_state (empty_header "prefix-replacement")
    val prefix_changed = hhLearnStore.commit prefix_writer
      {epoch = 0, operations = [], cancelled = fn () => false,
       attempts = 1, backoff = Time.zeroTime}
    val prefix_changed_unchanged =
      hhPosixFS.read_text prefix_state = empty_header "prefix-replacement"

    val pending_root = fresh_root "-hhstore-pending-prefix"
    val _ = hhPosixFS.ensure_directory pending_root
    val pending_state = join pending_root "state"
    val _ = write_file pending_state (empty_journal 400)
    val pending_actual = hhLearnStore.default_writer_ops
    val append_before_retry = ref false
    val pending_directory_calls = ref 0
    val pending_child_ready = ref false
    val pending_child_status = ref (NONE : int option)
    fun append_after_replacement () =
      let
        val source = "INIT-pending-append"
        val pid = spawn_process pending_root source "commit"
        val is_ready = ready source
        val _ = pending_child_ready := is_ready
        val _ = if is_ready then
          write_file (join process_control "go") "go" else ()
        val status = bounded_wait pid
      in pending_child_status := exit_code status end
    fun pending_try_lock fd =
      ((if !append_before_retry then
          (append_before_retry := false; append_after_replacement ())
        else ());
       #try_lock pending_actual fd)
    fun pending_sync_directory directory =
      (pending_directory_calls := !pending_directory_calls + 1;
       if !pending_directory_calls = 1 then
         (append_before_retry := true;
          raise OS.SysErr
            ("injected post-replacement directory sync failure", NONE))
       else #sync_directory pending_actual directory)
    val pending_ops : hhLearnStore.writer_ops =
      {try_lock = pending_try_lock, unlock = #unlock pending_actual,
       write_vec = #write_vec pending_actual, sync = #sync pending_actual,
       truncate = #truncate pending_actual, rename = #rename pending_actual,
       sync_directory = pending_sync_directory}
    val pending_writer = hhLearnStore.open_writer_with pending_ops
      {state_dir = pending_root, store_id = "maintenance-store",
       reset_epoch = 0, snapshot_generation = 0}
    val pending_outcome = hhLearnStore.compact pending_writer
      {thresholds = hhLearnStore.maintenance_thresholds
         {max_journal_bytes = 50000, size_factor = 0},
       cancelled = fn () => false, attempts = 2,
       backoff = Time.zeroTime}
    val pending_replay = hhLearnStore.replay_file pending_state
    val pending_sources = List.concat (map
      (List.concat o map hhLearnData.observation_witnesses o
       hhLearnData.evidence_observations) (#evidence pending_replay))

    val advanced_build_root = fresh_root "-hhstore-advanced-build"
    val _ = hhPosixFS.ensure_directory advanced_build_root
    val _ = write_file (join advanced_build_root "state")
      (empty_journal 401)
    val advanced_build_writer = hhLearnStore.open_writer
      {state_dir = advanced_build_root, store_id = "maintenance-store",
       reset_epoch = 0, snapshot_generation = 0}
    val advanced_build = hhLearnStore.compact advanced_build_writer
      {thresholds = limits, cancelled = fn () => false, attempts = 2,
       backoff = Time.fromMilliseconds 1}
    val advanced_bytes = hhPosixFS.read_text
      (join advanced_build_root "state")
    val threshold_root = fresh_root "-hhstore-changed-threshold"
    val _ = hhPosixFS.ensure_directory threshold_root
    val threshold_state = join threshold_root "state"
    val _ = write_file threshold_state (empty_journal 400)
    val threshold_actual = hhLearnStore.default_writer_ops
    val advance_on_lock = ref true
    fun threshold_try_lock fd =
      ((if !advance_on_lock then
          (advance_on_lock := false;
           write_file threshold_state advanced_bytes)
        else ());
       #try_lock threshold_actual fd)
    val threshold_ops : hhLearnStore.writer_ops =
      {try_lock = threshold_try_lock, unlock = #unlock threshold_actual,
       write_vec = #write_vec threshold_actual, sync = #sync threshold_actual,
       truncate = #truncate threshold_actual, rename = #rename threshold_actual,
       sync_directory = #sync_directory threshold_actual}
    val threshold_writer = hhLearnStore.open_writer_with threshold_ops
      {state_dir = threshold_root, store_id = "maintenance-store",
       reset_epoch = 0, snapshot_generation = 0}
    val threshold_outcome = hhLearnStore.compact threshold_writer
      {thresholds = hhLearnStore.maintenance_thresholds
         {max_journal_bytes = 50000, size_factor = 0},
       cancelled = fn () => false, attempts = 2,
       backoff = Time.zeroTime}

    val migration_advanced_root = fresh_root "-hhstore-migration-advanced"
    val _ = hhPosixFS.ensure_directory migration_advanced_root
    val migration_advanced_state = join migration_advanced_root "state"
    val migration_extra = hhLearnStore.encode_transaction
      {epoch = 2, sequence = 5,
       previous_digest = hhLearnStore.transaction_digest legacy_tx,
       operations = []}
    val _ = write_file migration_advanced_state
      (legacy_bytes ^ hhLearnStore.transaction_bytes migration_extra)
    val migration_advanced_writer = hhLearnStore.open_writer
      {state_dir = migration_advanced_root, store_id = "legacy-store",
       reset_epoch = 2, snapshot_generation = 3}
    val migration_advanced = hhLearnStore.migrate migration_advanced_writer
      {cancelled = fn () => false, attempts = 2,
       backoff = Time.fromMilliseconds 1}
    val migration_advanced_bytes =
      hhPosixFS.read_text migration_advanced_state
    val migration_pending_root = fresh_root "-hhstore-migration-pending"
    val _ = hhPosixFS.ensure_directory migration_pending_root
    val migration_pending_state = join migration_pending_root "state"
    val _ = write_file migration_pending_state legacy_bytes
    val migration_pending_actual = hhLearnStore.default_writer_ops
    val migrate_advance_on_lock = ref true
    fun migration_pending_try_lock fd =
      ((if !migrate_advance_on_lock then
          (migrate_advance_on_lock := false;
           write_file migration_pending_state migration_advanced_bytes)
        else ());
       #try_lock migration_pending_actual fd)
    val migration_pending_ops : hhLearnStore.writer_ops =
      {try_lock = migration_pending_try_lock,
       unlock = #unlock migration_pending_actual,
       write_vec = #write_vec migration_pending_actual,
       sync = #sync migration_pending_actual,
       truncate = #truncate migration_pending_actual,
       rename = #rename migration_pending_actual,
       sync_directory = #sync_directory migration_pending_actual}
    val migration_pending_writer = hhLearnStore.open_writer_with
      migration_pending_ops
      {state_dir = migration_pending_root, store_id = "legacy-store",
       reset_epoch = 2, snapshot_generation = 3}
    val migration_pending_outcome = hhLearnStore.migrate
      migration_pending_writer
      {cancelled = fn () => false, attempts = 2,
       backoff = Time.zeroTime}

    val race_root = fresh_root "-hhstore-compact-race"
    val _ = hhPosixFS.ensure_directory race_root
    val _ = write_file (join race_root "state") clean_bytes
    val race_writer = hhLearnStore.open_writer
      {state_dir = race_root, store_id = "maintenance-store",
       reset_epoch = 0, snapshot_generation = 0}
    val race_pid = spawn_process race_root "compact-race" "compact-race"
    val race_ready = ready "compact-race"
    val race_observation = observation "racing-append"
    val race_append = hhLearnStore.commit race_writer
      {epoch = 0,
       operations = [hhLearnStore.insert_observation
         {compatibility = descriptor, document = document_record,
          observation = race_observation}],
       cancelled = fn () => false, attempts = 2,
       backoff = Time.fromMilliseconds 1}
    val _ = if race_ready then release "compact-race" else ()
    val race_status = bounded_wait race_pid
    val race_replay = hhLearnStore.replay_file (join race_root "state")
    val race_witnesses = List.concat (map
      (List.concat o map hhLearnData.observation_witnesses o
       hhLearnData.evidence_observations) (#evidence race_replay))

    val reset_race_root = fresh_root "-hhstore-reset-race"
    val _ = hhPosixFS.ensure_directory reset_race_root
    val _ = write_file (join reset_race_root "state") clean_bytes
    val reset_base_dir = join reset_race_root "learning-base"
    val reset_base = join reset_base_dir "generated"
    val _ = hhPosixFS.ensure_directory reset_base_dir
    val _ = write_file reset_base "generated"
    val reset_race_writer = hhLearnStore.open_writer
      {state_dir = reset_race_root, store_id = "maintenance-store",
       reset_epoch = 0, snapshot_generation = 0}
    val old_pid = spawn_process reset_race_root "old-writer" "old-writer"
    val old_ready = ready "old-writer"
    val raced_reset = hhLearnStore.commit reset_race_writer
      {epoch = 0, operations = [hhLearnStore.reset],
       cancelled = fn () => false, attempts = 2,
       backoff = Time.fromMilliseconds 1}
    val reset_committed_bytes = hhPosixFS.read_text
      (join reset_race_root "state")
    val _ = if old_ready then release "old-writer" else ()
    val old_status = bounded_wait old_pid
    val reset_race_replay = hhLearnStore.replay_file
      (join reset_race_root "state")
    val old_writer_unchanged = hhPosixFS.read_text
      (join reset_race_root "state") = reset_committed_bytes

    fun crash_case (source, action, expected_code) =
      let
        val crash_root = fresh_root ("-" ^ source)
        val _ = hhPosixFS.ensure_directory crash_root
        val crash_state = join crash_root "state"
        val _ = write_file crash_state clean_bytes
        val pid = spawn_process crash_root source action
        val is_ready = ready source
        val _ = if is_ready then release source else ()
        val status = bounded_wait pid
        val replayed = hhLearnStore.replay_file crash_state
        val recovery_writer = hhLearnStore.open_writer
          {state_dir = crash_root, store_id = "maintenance-store",
           reset_epoch = 0, snapshot_generation = 0}
        val recovered = hhLearnStore.compact recovery_writer
          {thresholds = limits, cancelled = fn () => false, attempts = 2,
           backoff = Time.fromMilliseconds 1}
        val final_replay = hhLearnStore.replay_file crash_state
        val result = is_ready andalso exit_code status = SOME expected_code
          andalso #status replayed = hhLearnStore.Clean andalso
          evidence_text replayed = retained andalso
          (case recovered of
               SOME (hhLearnStore.MaintenanceDurable _) => true | _ => false)
          andalso #status final_replay = hhLearnStore.Clean andalso
          evidence_text final_replay = retained
        val _ = remove_tree crash_root
      in result end
    val crashes =
      [crash_case ("crash-before-sync", "crash-before-sync", 91),
       crash_case ("crash-after-sync", "crash-after-sync", 92),
       crash_case ("crash-before-rename", "crash-before-rename", 93),
       crash_case ("crash-after-rename", "crash-after-rename", 94)]
  in
    expect "historical replay cannot invent a compacted-away snapshot prefix"
      (#sequence (#prefix historical_snapshot) = 2 andalso
       evidence_text (#prefix historical_snapshot) = retained andalso
       (case compacted_away of Exn.Exn _ => true | _ => false) andalso
       (case incomplete_snapshot_history of Exn.Exn _ => true | _ => false));
    expect "hhLearnStore rejects every invalid snapshot placement before apply"
      (#status valid_initial_snapshot = hhLearnStore.Clean andalso
       evidence_text valid_initial_snapshot = retained andalso
       corrupt wrong_snapshot_sequence andalso
       null (#evidence wrong_snapshot_sequence) andalso
       preserves_clean_prefix late_snapshot andalso
       preserves_clean_prefix mixed_snapshots andalso
       preserves_clean_prefix mixed_snapshot_reset andalso
       corrupt schema1_snapshot andalso null (#evidence schema1_snapshot));
    expect "hhLearnData snapshot reuses whole-history metadata validation"
      conflicting_snapshot_rejected;
    expect "hhLearnData snapshot preserves revised facts and proof witnesses"
      (hhLearnData.fact_id_name owner =
         hhLearnData.fact_id_name historical_owner andalso
       not (hhLearnData.fact_id_equal (owner, historical_owner)) andalso
       not (hhLearnData.revision_scope_equal
         (hhLearnData.fact_id_scope owner,
          hhLearnData.fact_id_scope historical_owner)) andalso
       length (hhLearnData.source_proof_witnesses
         historical_roundtrip_proof) = 3 andalso
       List.exists (not o hhLearnData.dependency_intact o
         hhLearnData.source_witness_evidence)
         (hhLearnData.source_proof_witnesses
           historical_roundtrip_proof) andalso
       List.exists hhLearnData.source_witness_eligible
         (hhLearnData.source_proof_witnesses
           historical_roundtrip_proof));
    expect "hhLearnData snapshot stores canonical buckets and documents once"
      (length (#evidence clean_replay) = 3 andalso
       length (List.concat (map hhLearnData.evidence_facts
         (#evidence clean_replay))) = 2 andalso
       length (List.concat (map hhLearnData.evidence_documents
         (#evidence clean_replay))) = 3 andalso
       evidence_text
         {header = NONE, evidence = snapshot_roundtrip, current_epoch = 0,
          sequence = 0, committed_digest = "", committed_bytes = 0,
          status = hhLearnStore.Clean} = retained andalso
       occurrences "\"features\":" snapshot = 2);
    expect "hhLearnStore enforces strict configurable compaction thresholds"
      (not (hhLearnStore.should_compact
         hhLearnStore.default_maintenance_thresholds
         {journal_bytes = 64 * 1024 * 1024, snapshot_bytes = 1}) andalso
       not (hhLearnStore.should_compact
         hhLearnStore.default_maintenance_thresholds
         {journal_bytes = 64 * 1024 * 1024 + 4, snapshot_bytes =
            16 * 1024 * 1024 + 1}) andalso
       hhLearnStore.should_compact
         hhLearnStore.default_maintenance_thresholds
         {journal_bytes = 64 * 1024 * 1024 + 5, snapshot_bytes =
            16 * 1024 * 1024 + 1} andalso
       not (hhLearnStore.should_compact
         (hhLearnStore.maintenance_thresholds
           {max_journal_bytes = 10, size_factor = 4})
         {journal_bytes = 11, snapshot_bytes = 3}) andalso
       hhLearnStore.should_compact
         (hhLearnStore.maintenance_thresholds
           {max_journal_bytes = 10, size_factor = 4})
         {journal_bytes = 13, snapshot_bytes = 3});
    expect "hhLearnStore compaction publishes a validated canonical snapshot"
      ((case initial of hhLearnStore.Durable _ => true | _ => false) andalso
       (case compacted of
            hhLearnStore.MaintenanceDurable
              {kind = hhLearnStore.Compaction, epoch = 0,
               sequence = 2, ...} => true
          | _ => false) andalso
       #status compact_replay = hhLearnStore.Clean andalso
       #sequence compact_replay = 2 andalso
       hhLearnStore.header_schema_version
         (valOf (#header compact_replay)) = 2 andalso
       evidence_text compact_replay = retained andalso
       length (List.concat (map hhLearnData.evidence_source_proofs
         (#evidence compact_replay))) = 2 andalso
       List.exists (fn bytes => bytes = "TX") recovery_bytes);
    expect "hhLearnStore replacement keeps old readers coherent and lock stable"
      (old_inode_bytes = old_bytes andalso lock_after_compaction andalso
       lock_after_reset);
    expect "hhLearnStore durable reset preserves base and rejects old epochs"
      ((case reset_result of
            hhLearnStore.Durable {epoch = 1, sequence = 3, ...} => true
          | _ => false) andalso #current_epoch after_reset = 1 andalso
       #sequence after_reset = 3 andalso null (#evidence after_reset) andalso
       base_preserved andalso
       (case stale_writer of
            hhLearnStore.NotDurable
              {error = hhLearnStore.EpochChanged
                 {expected = 0, actual = 1}, ...} => true
          | _ => false) andalso reset_preserved);
    expect "hhLearnStore retains pending maintenance across publication failures"
      (failure_case ("-hhstore-sync-failure", SyncFailure) andalso
       failure_case ("-hhstore-rename-failure", RenameFailure) andalso
       failure_case ("-hhstore-directory-failure", DirectoryFailure) andalso
       failure_case
         ("-hhstore-recovery-parent-failure", RecoveryParentFailure));
    expect "hhLearnStore explicitly migrates authentic schema1 losslessly"
      (#status legacy_replay = hhLearnStore.Clean andalso
       hhLearnStore.header_schema_version
         (valOf (#header legacy_replay)) = 1 andalso
       (case legacy_append of
            hhLearnStore.NotDurable
              {error = hhLearnStore.MigrationRequired 1, ...} => true
          | _ => false) andalso legacy_append_unchanged andalso
       (case migration of
            SOME (hhLearnStore.MaintenanceDurable
              {kind = hhLearnStore.Migration, epoch = 2,
               sequence = 5, ...}) => true
          | _ => false) andalso #status migrated = hhLearnStore.Clean andalso
       hhLearnStore.header_schema_version
         (valOf (#header migrated)) = 2 andalso
       #current_epoch migrated = 2 andalso #sequence migrated = 5 andalso
       legacy_retained = retained andalso
       evidence_text migrated = legacy_retained andalso
       List.exists (fn bytes => bytes = legacy_bytes) migration_artifacts andalso
       not (!legacy_replaced_before_parent_sync) andalso
       migration_lock_stable);
    expect "hhLearnStore leaves unknown schemas byte-for-byte untouched"
      ((case unknown_prepare of
            hhLearnStore.MaintenancePreparationFailed
              (hhLearnStore.JournalRejected
                (hhLearnStore.UnsupportedSchema 3)) => true
          | _ => false) andalso
       (case unknown_commit of
            hhLearnStore.NotDurable
              {error = hhLearnStore.JournalRejected
                 (hhLearnStore.UnsupportedSchema 3), ...} => true
          | _ => false) andalso unknown_unchanged);
    expect "hhLearnStore maintenance enforces service and pending identities"
      ((case identity_initial of hhLearnStore.Durable _ => true | _ => false)
       andalso
       (case target_built of
            hhLearnStore.MaintenanceDurable _ => true
          | _ => false) andalso
       identity_changed "adopted-store" "foreign-store"
         exact_identity_mismatch andalso
       exact_identity_unchanged andalso
       identity_changed "foreign-store" "adopted-store"
         pending_identity_mismatch andalso
       pending_identity_unchanged);
    expect "hhLearnStore uncertain target retry adopts its validated identity"
      ((case uncertain_first of
            hhLearnStore.MaintenanceNotDurable
              {error = hhLearnStore.PersistenceIO _, ...} => true
          | _ => false) andalso
       (case uncertain_retry of
            hhLearnStore.MaintenanceDurable
              {kind = hhLearnStore.Compaction, epoch = 0,
               sequence = 1, ...} => true
          | _ => false) andalso
       !uncertain_directory_calls = 2 andalso
       commit_identity_changed "uncertain-store" "replacement-store"
         uncertain_changed andalso
       uncertain_changed_unchanged);
    expect "hhLearnStore prefix recognition adopts and preserves later frames"
      ((case prefix_recognized of
            hhLearnStore.MaintenanceDurable
              {kind = hhLearnStore.Compaction, epoch = 1,
               sequence = 3, digest, committed_bytes} =>
                digest = hhLearnStore.transaction_digest prefix_reset andalso
                committed_bytes = String.size prefix_current
          | _ => false) andalso
       prefix_preserved andalso
       #status prefix_replay = hhLearnStore.Clean andalso
       #current_epoch prefix_replay = 1 andalso
       #sequence prefix_replay = 3 andalso
       #committed_digest prefix_replay =
         hhLearnStore.transaction_digest prefix_reset andalso
       hhLearnStore.header_snapshot_generation
         (valOf (#header prefix_replay)) = 1 andalso
       commit_identity_changed "foreign-store" "prefix-replacement"
         prefix_changed andalso
       prefix_changed_unchanged);
    expect "hhLearnStore syncs a published prefix with a real later append"
      (!pending_child_ready andalso !pending_child_status = SOME 0 andalso
       !pending_directory_calls = 2 andalso
       (case pending_outcome of
            SOME (hhLearnStore.MaintenanceDurable
              {kind = hhLearnStore.Compaction, epoch = 0,
               sequence = 402, ...}) => true
          | _ => false) andalso
       #status pending_replay = hhLearnStore.Clean andalso
       #sequence pending_replay = 402 andalso
       List.exists (fn item =>
         hhLearnData.source_witness_source item = "INIT-pending-append")
         pending_sources);
    expect "hhLearnStore keeps pending work when advancement changes threshold"
      ((case advanced_build of
            SOME (hhLearnStore.MaintenanceDurable _) => true | _ => false)
       andalso
       (case threshold_outcome of
            SOME (hhLearnStore.MaintenanceNotDurable
              {error = hhLearnStore.SourceAdvanced _, ...}) => true
          | _ => false) andalso
       hhPosixFS.read_text threshold_state = advanced_bytes);
    expect "hhLearnStore migration convenience retains advanced pending work"
      ((case migration_advanced of
            SOME (hhLearnStore.MaintenanceDurable _) => true | _ => false)
       andalso
       (case migration_pending_outcome of
            SOME (hhLearnStore.MaintenanceNotDurable
              {error = hhLearnStore.SourceAdvanced _, ...}) => true
          | _ => false) andalso
       hhPosixFS.read_text migration_pending_state =
         migration_advanced_bytes);
    expect "hhLearnStore retries compaction after a real racing append"
      (race_ready andalso
       (case race_append of hhLearnStore.Durable _ => true | _ => false)
       andalso exit_code race_status = SOME 0 andalso
       #status race_replay = hhLearnStore.Clean andalso
       #sequence race_replay = 3 andalso
       length (#evidence race_replay) = 3 andalso
       List.all (fn source => List.exists (fn item =>
         hhLearnData.source_witness_source item = source) race_witnesses)
         ["current-proof", "historical-proof", "racing-append"]);
    expect "hhLearnStore reset rejects a real old writer and keeps generated base"
      (old_ready andalso
       (case raced_reset of hhLearnStore.Durable _ => true | _ => false)
       andalso exit_code old_status = SOME 0 andalso old_writer_unchanged andalso
       #current_epoch reset_race_replay = 1 andalso
       null (#evidence reset_race_replay) andalso
       hhPosixFS.read_text reset_base = "generated");
    expect "hhLearnStore recovers actual abrupt sync and rename exits"
      (List.all (fn result => result) crashes);
    List.app remove_tree
      [root, legacy_root, unknown_root, identity_root, target_root,
       uncertain_root, prefix_root, pending_root, advanced_build_root,
       threshold_root, migration_advanced_root, migration_pending_root,
       race_root, reset_race_root, process_control]
  end

fun test_hhLearnStore_interrupts () =
  let
    fun wait predicate =
      let val deadline = Time.+ (Time.now (), Time.fromSeconds 5)
          fun loop () = if predicate () then true
            else if Time.> (Time.now (), deadline) then false
            else (OS.Process.sleep (Time.fromMilliseconds 1); loop ())
      in loop () end
    fun cancelled outcome = case outcome of
        hhLearnStore.NotDurable {error = hhLearnStore.Cancelled, ...} => true
      | _ => false
    fun exact_empty_cancel outcome = case outcome of
        hhLearnStore.NotDurable
          {pending = hhLearnStore.PendingRequest {epoch, operations},
           error = hhLearnStore.Cancelled} =>
            epoch = 0 andalso null operations
      | _ => false
    fun fifo_has_no_reader path =
      let
        val fd = Posix.FileSys.openf
          (path, Posix.FileSys.O_WRONLY,
           Posix.FileSys.O.flags [Posix.FileSys.O.nonblock])
        val _ = Posix.IO.close fd
      in false end
      handle OS.SysErr (_, SOME code) => OS.errorName code = "ENXIO"
           | OS.SysErr _ => false
    val root = OS.FileSys.tmpName () ^ "-hhstore-interrupt"
    val actual = hhLearnStore.default_writer_ops
    val read_attempts = Synchronized.var "hhstore-read-attempts" 0
    val retry_release = Synchronized.var "hhstore-retry-release" false
    val cancel_read = Synchronized.var "hhstore-cancel-read" false
    val read_result = Synchronized.var "hhstore-read-result"
      (NONE : hhLearnStore.commit_outcome option)
    val read_write_calls = Synchronized.var "hhstore-read-writes" 0
    val read_sync_calls = Synchronized.var "hhstore-read-syncs" 0
    val read_try_calls = Synchronized.var "hhstore-read-tries" 0
    val read_unlock_calls = Synchronized.var "hhstore-read-unlocks" 0
    fun observed_read_retry () =
      (Synchronized.change read_attempts (fn count => count + 1);
       ignore (Synchronized.guarded_access retry_release
         (fn ready => if ready then SOME ((), ready) else NONE)))
    fun observed_try_lock fd =
      (Synchronized.change read_try_calls (fn count => count + 1);
       #try_lock actual fd)
    fun observed_unlock fd =
      (#unlock actual fd;
       Synchronized.change read_unlock_calls (fn count => count + 1))
    fun observed_write args =
      (Synchronized.change read_write_calls (fn count => count + 1);
       #write_vec actual args)
    fun observed_sync fd =
      (Synchronized.change read_sync_calls (fn count => count + 1);
       #sync actual fd)
    val writer = hhLearnStore.open_writer_with_read_retry_observer
      observed_read_retry
      {try_lock = observed_try_lock, unlock = observed_unlock,
       write_vec = observed_write, sync = observed_sync,
       truncate = #truncate actual, rename = #rename actual,
       sync_directory = #sync_directory actual}
      {state_dir = root, store_id = "interrupt", reset_epoch = 0,
       snapshot_generation = 0}
    val state = join root "state"
    val _ = Posix.FileSys.mkfifo (state, Posix.FileSys.S.flags
      [Posix.FileSys.S.irusr, Posix.FileSys.S.iwusr])
    val _ = Thread.fork (fn () =>
      let
        val outcome = hhLearnStore.commit writer
          {epoch = 0, operations = [],
           cancelled = fn () => Synchronized.value cancel_read,
           attempts = 2, backoff = Time.zeroTime}
      in Synchronized.change read_result (fn _ => SOME outcome) end, [])
    (* This barrier is entered only after the production [readVec] syscall has
       returned EAGAIN/EWOULDBLOCK. Cancellation is requested while the reader
       is held there, so no scheduler timing or descriptor count is evidence. *)
    val _ = ignore (Synchronized.guarded_access read_attempts
      (fn count => if count > 0 then SOME ((), count) else NONE))
    val attempt_acknowledged = Synchronized.value read_attempts = 1 andalso
      not (isSome (Synchronized.value read_result))
    val _ = Synchronized.change cancel_read (fn _ => true)
    val _ = Synchronized.change retry_release (fn _ => true)
    val read_outcome = Synchronized.guarded_access read_result
      (fn result => case result of
           SOME outcome => SOME (outcome, result)
         | NONE => NONE)
    (* A nonblocking write-only FIFO open returns ENXIO exactly when no read
       descriptor remains. This checks lifetime without counting descriptors. *)
    val descriptor_released = fifo_has_no_reader state
    val writes_before_reuse = Synchronized.value read_write_calls
    val syncs_before_reuse = Synchronized.value read_sync_calls
    val tries_before_reuse = Synchronized.value read_try_calls
    val unlocks_before_reuse = Synchronized.value read_unlock_calls
    val _ = OS.FileSys.remove state
    val reused = hhLearnStore.commit writer
      {epoch = 0, operations = [], cancelled = fn () => false,
       attempts = 1, backoff = Time.zeroTime}
    val regular_after_reuse = Posix.FileSys.ST.isReg
      (Posix.FileSys.stat state)
    val reuse_replay = hhLearnStore.replay_file state
    val actual = hhLearnStore.default_writer_ops
    val sync_entered = ref false
    val sync_calls = ref 0
    fun blocking_sync fd =
      (sync_calls := !sync_calls + 1; sync_entered := true;
       if wait (fn () => false) then #sync actual fd
       else raise Fail "interrupt not delivered")
    val sync_writer = hhLearnStore.open_writer_with
      {try_lock = #try_lock actual, unlock = #unlock actual,
       write_vec = #write_vec actual, sync = blocking_sync,
       truncate = #truncate actual, rename = #rename actual,
       sync_directory = #sync_directory actual}
      {state_dir = root ^ "-sync", store_id = "sync", reset_epoch = 0,
       snapshot_generation = 0}
    val sync_result = ref (NONE : hhLearnStore.commit_outcome option)
    val sync_worker = Thread.fork (fn () => sync_result := SOME
      (hhLearnStore.commit sync_writer {epoch = 0, operations = [],
        cancelled = fn () => false, attempts = 2,
        backoff = Time.zeroTime}),
      [Thread.InterruptState Thread.InterruptAsynchOnce])
    val at_sync = wait (fn () => !sync_entered)
    val _ = Thread.interrupt sync_worker
    val sync_finished = wait (fn () => isSome (!sync_result))
    val unlock_sync_entered = ref false
    val unlock_sync_calls = ref 0
    val unlock_calls = ref 0
    fun unlock_blocking_sync fd =
      (unlock_sync_calls := !unlock_sync_calls + 1;
       unlock_sync_entered := true;
       if wait (fn () => false) then #sync actual fd
       else raise Fail "interrupt not delivered")
    fun failing_unlock fd =
      (#unlock actual fd;
       unlock_calls := !unlock_calls + 1;
       if !unlock_calls = 1 then
         raise OS.SysErr ("injected unlock failure", NONE)
       else ())
    val unlock_writer = hhLearnStore.open_writer_with
      {try_lock = #try_lock actual, unlock = failing_unlock,
       write_vec = #write_vec actual, sync = unlock_blocking_sync,
       truncate = #truncate actual, rename = #rename actual,
       sync_directory = #sync_directory actual}
      {state_dir = root ^ "-unlock", store_id = "unlock",
       reset_epoch = 0, snapshot_generation = 0}
    val unlock_result = ref (NONE : hhLearnStore.commit_outcome option)
    val unlock_worker = Thread.fork (fn () => unlock_result := SOME
      (hhLearnStore.commit unlock_writer
        {epoch = 0, operations = [], cancelled = fn () => false,
         attempts = 2, backoff = Time.zeroTime}),
      [Thread.InterruptState Thread.InterruptAsynchOnce])
    val at_unlock_sync = wait (fn () => !unlock_sync_entered)
    val _ = Thread.interrupt unlock_worker
    val unlock_finished = wait (fn () => isSome (!unlock_result))
    val holder_entered = ref false
    val holder_release = ref false
    val local_try_calls = ref 0
    val local_write_calls = ref 0
    fun hold_lock fd =
      (local_try_calls := !local_try_calls + 1;
       holder_entered := true;
       if wait (fn () => !holder_release) then #try_lock actual fd
       else raise Fail "holder barrier expired")
    fun local_write args =
      (local_write_calls := !local_write_calls + 1;
       #write_vec actual args)
    val local_root = root ^ "-local"
    val local_writer = hhLearnStore.open_writer_with
      {try_lock = hold_lock, unlock = #unlock actual,
       write_vec = local_write, sync = #sync actual,
       truncate = #truncate actual, rename = #rename actual,
       sync_directory = #sync_directory actual}
      {state_dir = local_root, store_id = "local", reset_epoch = 0,
       snapshot_generation = 0}
    val local_alias = local_root ^ "-link"
    val _ = Posix.FileSys.symlink {old = local_root, new = local_alias}
    val local_alias_writer = hhLearnStore.open_writer
      {state_dir = local_alias ^ "/../" ^ OS.Path.file local_alias,
       store_id = "ignored", reset_epoch = 99, snapshot_generation = 99}
    val local_alias_shared =
      hhLearnStore.writer_root local_writer =
        hhLearnStore.writer_root local_alias_writer
    val holder_result = ref (NONE : hhLearnStore.commit_outcome option)
    val _ = Thread.fork (fn () => holder_result := SOME
      (hhLearnStore.commit local_writer {epoch = 0, operations = [],
        cancelled = fn () => false, attempts = 1,
        backoff = Time.zeroTime}), [])
    val holder_ready = wait (fn () => !holder_entered)
    val local_checks = ref 0
    fun local_check () = (local_checks := !local_checks + 1; false)
    val local_result = ref (NONE : hhLearnStore.commit_outcome option)
    val local_worker = Thread.fork (fn () => local_result := SOME
      (hhLearnStore.commit local_alias_writer
        {epoch = 0, operations = [hhLearnStore.reset],
        cancelled = local_check, attempts = 20,
        backoff = Time.fromMilliseconds 1}),
      [Thread.InterruptState Thread.InterruptAsynchOnce])
    val local_waiting = wait (fn () => !local_checks >= 2)
    val _ = Thread.interrupt local_worker
    val local_finished = wait (fn () => isSome (!local_result))
    val cancelled_before_release = local_finished andalso not (!holder_release)
    val no_write_before_release = not (OS.FileSys.access
      (join local_root "state", []) handle OS.SysErr _ => false)
    val _ = holder_release := true
    val holder_finished = wait (fn () => isSome (!holder_result))
    val local_replay = hhLearnStore.replay_file (join local_root "state")
  in
    expect "hhLearnStore cancels only after an acknowledged FIFO read attempt"
      (attempt_acknowledged andalso exact_empty_cancel read_outcome andalso
       descriptor_released andalso writes_before_reuse = 0 andalso
       syncs_before_reuse = 0 andalso tries_before_reuse = 1 andalso
       unlocks_before_reuse = 1);
    expect "hhLearnStore releases both locks and reuses the regular journal"
      ((case reused of
           hhLearnStore.Durable
             {epoch = 0, sequence = 0, wrote_frame = false, ...} => true
         | _ => false) andalso
       regular_after_reuse andalso #status reuse_replay = hhLearnStore.Clean
       andalso #current_epoch reuse_replay = 0 andalso
       #sequence reuse_replay = 0 andalso
       Synchronized.value read_try_calls = 2 andalso
       Synchronized.value read_unlock_calls = 2);
    expect "hhLearnStore never retries an interrupt during I/O"
      (at_sync andalso sync_finished andalso !sync_calls = 1 andalso
       cancelled (valOf (!sync_result)));
    expect "hhLearnStore preserves cancellation through unlock failure"
      (at_unlock_sync andalso unlock_finished andalso
       !unlock_sync_calls = 1 andalso !unlock_calls = 1 andalso
       cancelled (valOf (!unlock_result)));
    expect "hhLearnStore cancels an actually interrupted local waiter"
      (local_alias_shared andalso holder_ready andalso local_waiting andalso
       local_finished andalso cancelled_before_release andalso
       cancelled (valOf (!local_result)) andalso !local_try_calls = 1 andalso
       no_write_before_release andalso holder_finished andalso
       !local_write_calls = 1 andalso #current_epoch local_replay = 0);
    remove_tree root;
    remove_tree (root ^ "-sync");
    remove_tree (root ^ "-unlock");
    remove_tree local_root;
    remove_tree local_alias
  end

val _ = run_extended_phase4 (fn () =>
  (test_hhLearnStore_replay (); test_hhLearnStore_maintenance ();
   test_hhLearnStore_interrupts ()))

fun is_some expected actual = actual = SOME expected

fun has_parameter key value source =
  List.exists (fn (key', value', source') =>
    key = key' andalso value = value' andalso source = source')
    (hhConfig.hh_params ())

fun option_error fragments thunk =
  ((thunk (); false)
   handle Feedback.HOL_ERR error =>
     let val message = Feedback.message_of error
     in List.all (fn fragment => String.isSubstring fragment message) fragments
     end
        | _ => false)

fun with_hh_options settings action =
  let
    val previous = List.mapPartial (fn (key, value, source) =>
      if source = "set" andalso
         List.exists (fn (name, _) => key = name) settings
      then SOME (key, value) else NONE) (hhConfig.hh_params ())
    fun restore () =
      (List.app (hhConfig.hh_unset o #1) settings;
       List.app hhConfig.hh_set previous)
    val _ = List.app hhConfig.hh_set settings
  in
    (action () before restore ())
    handle exn => (restore (); raise exn)
  end

val learning_keys =
  ["learning.automatic", "learning.base_dir", "learning.commit_interval",
   "learning.compaction_journal_bytes",
   "learning.compaction_snapshot_factor", "learning.derived_cache"]

fun test_child root =
  let
    val home = join root "home"
    val holdir = join root "holdir"
    val hammer = join (join home ".hol4") "hammer"
    val config = join hammer "config"
    val config_exec = join root "config-exec"
    val env_exec = join root "env-exec"
    val path_dir = join root "path"
    val path_exec = join path_dir "path-exec"
    val platform = hhConfig.platform ()
    val system_provers = join (join (join holdir "src") "holyhammer")
                              "provers"
    val user_provers = join hammer "provers"
    val state_provers = join (hhConfig.state_dir ()) "provers"
    fun install root version =
      let
        val dir = join (join root ("installprover-" ^ version)) platform
        val _ = mkdirs dir
        val file = join dir "install-exec"
      in
        make_executable file; file
      end
    val system_old = install system_provers "1.0"
    val system_new = install system_provers "2.0"
    val user_new = install user_provers "9.0"
    val state_exec =
      let
        val dir = join (join state_provers "stateprover-3.0") platform
        val _ = mkdirs dir
        val file = join dir "state-exec"
      in
        make_executable file; file
      end
    (* Pre-download-provers installations put the binary straight into
       provers/, with no version or platform directory. *)
    val flat_exec =
      let val file = join system_provers "flat-exec" in
        mkdirs system_provers; make_executable file; file
      end
    val _ = make_executable config_exec
    val _ = make_executable env_exec
    val _ = mkdirs path_dir
    val _ = make_executable path_exec
    val config_contents =
      ("# user configuration\n\
       \priority = user # comments are ignored\n\
       \integer = 42\n\
       \enabled = YeS\n\
       \path.value = ~/.fixture\n\
       \plain = key = value\n\
       \timeout = 21\n\
       \cores = 3\n\
       \learning.automatic = false\n\
       \learning.base_dir = ~/.config-base\n\
       \learning.commit_interval = 17\n\
       \learning.compaction_journal_bytes = 12345\n\
       \learning.compaction_snapshot_factor = 7\n\
       \learning.derived_cache = false\n\
       \prover.e.executable = " ^ config_exec ^ "\n")
    val _ = write_file config config_contents
    val _ = expect "state directory" (OS.FileSys.isDir (hhConfig.state_dir ()))
    val _ = expect "comment and assignment parsing"
      (is_some "key = value" (hhConfig.get "plain"))
    val _ = expect "user config overrides system config and environment"
      (is_some "user" (hhConfig.get "priority"))
    val _ = expect "environment key mangling"
      (is_some "environment" (hhConfig.get "mangled.key"))
    val expected_eval =
      case OS.Process.getEnv "HHEVAL_INTEGRATION_TEST" of
          SOME path =>
            (case OS.Process.getEnv "HOL4_HAMMER_EVAL_DIR" of
                 SOME directory => directory
               | NONE => path)
        | NONE => join (join (join holdir "src") "holyhammer") "eval"
    val _ = expect "built-in default"
      (is_some expected_eval (hhConfig.get "eval.dir"))
    val _ = expect "system configuration"
      (is_some "system only" (hhConfig.get "system.only"))
    val _ = expect "integer configuration"
      (hhConfig.get_int "integer" = SOME 42)
    val _ = expect "Boolean configuration"
      (hhConfig.get_bool "enabled" = SOME true)
    val _ = expect "path configuration"
      (is_some (join home ".fixture") (hhConfig.get_path "path.value"))
    val journal = join (hhConfig.state_dir ()) "state"
    val configured_learning : hhConfig.learning_options =
      hhConfig.learning_snapshot ()
    val _ = expect "learning configuration paths and overrides"
      (not (#automatic configured_learning) andalso
       #state_dir configured_learning = join root "state" andalso
       #base_dir configured_learning = join home ".config-base" andalso
       Time.toSeconds (#commit_interval configured_learning) = 17 andalso
       #compaction_journal_bytes configured_learning = 12345 andalso
       #compaction_snapshot_factor configured_learning = 7 andalso
       not (#derived_cache configured_learning))
    val _ = expect "learning snapshot opens no user journal"
      (not (OS.FileSys.access (journal, [])) handle OS.SysErr _ => true)
    val _ = expect "option config overrides option environment"
      (hhConfig.hh_get "timeout" = "21" andalso
       is_some "21" (hhConfig.get "timeout"))
    val _ = hhConfig.hh_set ("timeout", "23")
    val _ = expect "runtime option overrides config"
      (hhConfig.hh_get "timeout" = "23" andalso
       is_some "23" (hhConfig.get "timeout"))
    val _ = expect "unknown option is a descriptive HOL_ERR"
      (option_error ["unknown", "valid keys", "timeout"]
        (fn () => hhConfig.hh_set ("not_an_option", "1")))
    val _ = expect "unparsable option is a descriptive HOL_ERR"
      (option_error ["timeout", "positive integer", "valid keys"]
        (fn () => hhConfig.hh_set ("timeout", "not-an-integer")))
    val _ = expect "integer overflow is a descriptive HOL_ERR"
      (option_error ["timeout", "positive integer", "valid keys"]
        (fn () => hhConfig.hh_set
          ("timeout", "999999999999999999999999999999999999999999999999")))
    val _ = expect "failed validation preserves the runtime value"
      (hhConfig.hh_get "timeout" = "23")
    val _ = expect "provers are registry-validated at set time"
      (option_error ["provers", "registered prover names"]
        (fn () => hhConfig.hh_set
          ("provers", "not-a-holyhammer-prover")))
    val _ = expect "unknown unset option is a HOL_ERR"
      (option_error ["unknown", "valid keys"]
        (fn () => hhConfig.hh_unset "not_an_option"))
    val _ = expect "malformed learning Booleans are rejected"
      (option_error ["learning.automatic", "Boolean"]
         (fn () => hhConfig.hh_set ("learning.automatic", "sometimes"))
       andalso
       option_error ["learning.derived_cache", "Boolean"]
         (fn () => hhConfig.hh_set ("learning.derived_cache", "cached")))
    val _ = expect "malformed and range-invalid commit intervals are rejected"
      (option_error ["learning.commit_interval", "seconds"]
         (fn () => hhConfig.hh_set ("learning.commit_interval", "soon"))
       andalso
       option_error ["learning.commit_interval", "positive"]
         (fn () => hhConfig.hh_set ("learning.commit_interval", "0")))
    val _ = expect "malformed and range-invalid compaction values are rejected"
      (option_error ["learning.compaction_journal_bytes", "bytes"]
         (fn () => hhConfig.hh_set
           ("learning.compaction_journal_bytes", "many"))
       andalso
       option_error ["learning.compaction_journal_bytes", "bytes"]
         (fn () => hhConfig.hh_set
           ("learning.compaction_journal_bytes", "12MiB"))
       andalso
       option_error ["learning.compaction_journal_bytes", "positive"]
         (fn () => hhConfig.hh_set
           ("learning.compaction_journal_bytes", "0"))
       andalso
       option_error ["learning.compaction_snapshot_factor", "positive"]
         (fn () => hhConfig.hh_set
           ("learning.compaction_snapshot_factor", "~1")))
    val schedule_before : hhConfig.hh_options = hhConfig.snapshot ()
    val _ = List.app hhConfig.hh_set
      [("learning.automatic", "true"),
       ("learning.base_dir", join root "runtime-base"),
       ("learning.commit_interval", "9"),
       ("learning.compaction_journal_bytes", "9876543210"),
       ("learning.compaction_snapshot_factor", "11"),
       ("learning.derived_cache", "true")]
    val captured_learning : hhConfig.learning_options =
      hhConfig.learning_snapshot ()
    val _ = hhConfig.hh_set ("learning.automatic", "false")
    val _ = hhConfig.hh_set ("learning.base_dir", join root "changed-base")
    val changed_learning : hhConfig.learning_options =
      hhConfig.learning_snapshot ()
    val schedule_after : hhConfig.hh_options = hhConfig.snapshot ()
    val _ = expect "learning snapshots are immutable captures"
      (#automatic captured_learning andalso
       #base_dir captured_learning = join root "runtime-base" andalso
       Time.toSeconds (#commit_interval captured_learning) = 9 andalso
       #compaction_journal_bytes captured_learning = 9876543210 andalso
       #compaction_snapshot_factor captured_learning = 11 andalso
       #derived_cache captured_learning andalso
       not (#automatic changed_learning) andalso
       #base_dir changed_learning = join root "changed-base")
    val _ = expect "learning settings do not change schedule options"
      (#timeout schedule_before = #timeout schedule_after andalso
       #max_proofs schedule_before = #max_proofs schedule_after andalso
       #provers schedule_before = #provers schedule_after andalso
       #slices schedule_before = #slices schedule_after andalso
       #cores schedule_before = #cores schedule_after andalso
       #filter schedule_before = #filter schedule_after andalso
       #format schedule_before = #format schedule_after andalso
       #type_enc schedule_before = #type_enc schedule_after andalso
       #lam_trans schedule_before = #lam_trans schedule_after andalso
       #mono_iters schedule_before = #mono_iters schedule_after)
    val _ = expect "evaluation hammer settings exclude interactive learning"
      (List.all (fn (key, _, _) =>
         not (String.isPrefix "learning." key)) (hhConfig.hh_params ()))
    val _ = List.app hhConfig.hh_unset learning_keys
    val _ = hhConfig.hh_set ("preplay_timeout", "2.5")
    val _ = hhConfig.hh_set ("minimize_timeout", "3.5")
    val _ = hhConfig.hh_set ("max_facts", "17")
    val _ = List.app
      (fn filter =>
        (hhConfig.hh_set ("filter", filter);
         expect ("filter vocabulary accepts '" ^ filter ^ "'")
           (#filter (hhConfig.snapshot ()) = filter)))
      ["", "knn", "mepo", "mash", "mesh", "none"]
    val _ = expect "filter vocabulary rejects unknown names"
      (option_error ["filter", "knn", "mepo", "mash", "mesh", "none"]
        (fn () => hhConfig.hh_set ("filter", "not-a-filter")))
    val _ = hhConfig.hh_unset "filter"
    val _ = expect "format vocabulary is validated at set time"
      (option_error ["format", "supported TPTP format"]
        (fn () => hhConfig.hh_set ("format", "bad-format")))
    val _ = expect "type encoding vocabulary is validated at set time"
      (option_error ["type_enc", "supported type encoding"]
        (fn () => hhConfig.hh_set ("type_enc", "bad-encoding")))
    val _ = expect "lambda vocabulary is validated at set time"
      (option_error ["lam_trans", "supported lambda translation"]
        (fn () => hhConfig.hh_set ("lam_trans", "bad-lambda")))
    val _ = hhConfig.hh_set ("format", "tf0")
    val _ = hhConfig.hh_set ("type_enc", "mono_native")
    val _ = hhConfig.hh_set ("lam_trans", "lifting")
    val _ = hhConfig.hh_set ("mono_iters", "4")
    val _ = hhConfig.hh_set ("mono_instances", "77")
    val _ = hhConfig.hh_set ("minimize", "off")
    val _ = hhConfig.hh_set ("cache", "yes")
    val _ = hhConfig.hh_set ("debug_dir", join root "debug")
    val options : hhConfig.hh_options = hhConfig.snapshot ()
    val _ = expect "snapshot parses values and computes slices"
      (#timeout options = 23 andalso #max_proofs options = 4 andalso
       #provers options = ["e", "vampire", "zipperposition"] andalso
       #cores options = 3 andalso #slices options = 72 andalso
       #filter options = "none" andalso #max_facts options = SOME 17 andalso
       #format options = "tf0" andalso #type_enc options = "mono_native" andalso
       #lam_trans options = "lifting" andalso #mono_iters options = 4 andalso
       #mono_instances options = SOME 77 andalso not (#minimize options) andalso
       #cache options andalso
       #cache_dir options = join (hhConfig.state_dir ()) "cache" andalso
       #cache_max_entries options = 100000 andalso
       #debug_dir options = SOME (join root "debug"))
    val _ = expect "snapshot assigns reconstruction timeouts"
      (Real.abs (!hhReconstruct.reconstruction_timeout - 2.5) < 0.000001
       andalso
       Real.abs (!hhReconstruct.minimization_timeout - 3.5) < 0.000001)
    val _ = expect "hh_params reports all four provenance layers"
      (has_parameter "timeout" "23" "set" andalso
       has_parameter "cores" "3" "config" andalso
       has_parameter "filter" "none" "env" andalso
       has_parameter "format" "tf0" "set" andalso
       has_parameter "type_enc" "mono_native" "set" andalso
       has_parameter "lam_trans" "lifting" "set" andalso
       has_parameter "mono_iters" "4" "set" andalso
       has_parameter "mono_instances" "77" "set" andalso
       has_parameter "max_proofs" "4" "default")
    val _ = hhConfig.print_params ()
    val _ = holyHammer.set_timeout 19
    val _ = expect "set_timeout updates the runtime option"
      (hhConfig.hh_get "timeout" = "19")
    val _ = hhConfig.hh_unset "timeout"
    val _ = expect "hh_unset restores config precedence"
      (hhConfig.hh_get "timeout" = "21")
    val _ = write_file config
      ("provers = not-a-holyhammer-prover\n" ^ config_contents)
    val _ = expect "provers are registry-validated at snapshot time"
      (option_error ["provers", "registered prover names"]
        (fn () => ignore (hhConfig.snapshot ())))
    val _ = expect "learning validation is independent of schedule validation"
      (#base_dir (hhConfig.learning_snapshot ()) = join home ".config-base")
    val _ = write_file config config_contents
    val _ = write_file config
      ("learning.automatic = perhaps\n" ^ config_contents)
    val _ = expect "schedule validation is independent of learning validation"
      (#timeout (hhConfig.snapshot ()) = 21 andalso
       option_error ["learning.automatic", "Boolean"]
         (fn () => ignore (hhConfig.learning_snapshot ())))
    val _ = write_file config config_contents
    val _ = hhConfig.hh_set ("provers", "e vampire")
    val _ = expect "registered prover lists round-trip"
      (#provers (hhConfig.snapshot ()) = ["e", "vampire"])
    val _ = hhConfig.hh_unset "provers"
    val _ = List.app hhConfig.hh_unset
      ["format", "type_enc", "lam_trans", "mono_iters", "mono_instances"]
    val default_options : hhConfig.hh_options = hhConfig.snapshot ()
    val _ = expect "new option defaults preserve per-slice values"
      (#filter default_options = "none" andalso
       #format default_options = "" andalso
       #type_enc default_options = "" andalso
       #lam_trans default_options = "" andalso
       #mono_iters default_options = 3 andalso
       #mono_instances default_options = NONE andalso
       hhConfig.hh_get "mono_instances" = "100")
    val _ = expect "configuration executable discovery"
      (is_some config_exec (hhConfig.find_exec "e" ["path-exec"]))
    val _ = write_file config
      ("priority = user # comments are ignored\n\
       \integer = 42\n\
       \enabled = YeS\n\
       \path.value = ~/.fixture\n\
       \plain = key = value\n\
       \eval.dir = config-eval\n")
    val _ = expect "configuration overrides the built-in default"
      (is_some "config-eval" (hhConfig.get "eval.dir"))
    val _ = expect "environment is effective after config removal"
      (hhConfig.hh_get "timeout" = "22" andalso
       has_parameter "timeout" "22" "env")
    val environment_learning : hhConfig.learning_options =
      hhConfig.learning_snapshot ()
    val _ = expect "learning environment overrides are independent"
      (#automatic environment_learning andalso
       #base_dir environment_learning = join root "environment-base" andalso
       Time.toSeconds (#commit_interval environment_learning) = 13 andalso
       #compaction_journal_bytes environment_learning = 76543210 andalso
       #compaction_snapshot_factor environment_learning = 5 andalso
       #derived_cache environment_learning)
    val _ = expect "prover environment executable discovery"
      (is_some env_exec (hhConfig.find_exec "e" ["path-exec"]))
    val _ = expect "PATH executable discovery"
      (is_some path_exec (hhConfig.find_exec "pathprover" ["path-exec"]))
    val _ = expect "state-directory installation discovery"
      (is_some state_exec
       (hhConfig.find_exec "stateprover" ["state-exec"]))
    val _ = expect "newest system installation is preferred"
      (is_some system_new
       (hhConfig.find_exec "installprover" ["install-exec"]))
    val _ = expect "install search precedes user installation"
      (hhConfig.find_exec "installprover" ["install-exec"] <> SOME user_new)
    val _ = expect "older installation is not selected"
      (hhConfig.find_exec "installprover" ["install-exec"] <> SOME system_old)
    val _ = expect "legacy flat installation discovery"
      (is_some flat_exec (hhConfig.find_exec "flatprover" ["flat-exec"]))
    val _ = expect "versioned installation precedes the legacy layout"
      (is_some system_new
       (hhConfig.find_exec "installprover" ["install-exec"]))
    val _ = expect "dump reports provenance"
      (List.exists (fn (key, value) =>
         key = "priority" andalso String.isPrefix "config: " value)
       (hhConfig.dump ()))
  in
    ()
  end

fun make_fixture root =
  let
    val home = join root "home"
    val holdir = join root "holdir"
    val hammer = join (join home ".hol4") "hammer"
    val _ = mkdirs hammer
    val _ = mkdirs (join holdir "etc")
    val _ = write_file (join (join holdir "etc") "hammer-config")
      "priority = system\nplain = system value\nsystem.only = system only\n"
  in
    (home, holdir, join root "path", join root "env-exec")
  end

fun run_parent () =
  let
    val root = OS.FileSys.tmpName ()
    val _ = OS.FileSys.remove root handle OS.SysErr _ => ()
    val _ = OS.FileSys.mkDir root
    val (home, holdir, path, env_exec) = make_fixture root
    val inventory_path = join root "inventory.json"
    fun fake_entry (name, directory) : hhTheoryInventory.entry =
      {name = name, source = SOME (join directory (name ^ "Theory")),
       object_stem = join directory (name ^ "Theory"),
       data = join directory (name ^ "Theory.dat"), hash = "fixture",
       parents = [], parent_closure = [],
       loadability = hhTheoryInventory.Unverified}
    val fake_manifest : hhTheoryInventory.manifest =
      {entries =
         [fake_entry ("list", join (join holdir "src") "one"),
          fake_entry ("arithmetic", join (join holdir "src") "two"),
          fake_entry ("missing", join (join holdir "src") "two")],
       coverage =
         {srcfiles = ["arithmetic", "list"],
          dat_theories = ["arithmetic", "list", "missing"],
          certified = [], excluded = [], partial = true}}
    val _ = hhTheoryInventory.write_manifest inventory_path fake_manifest
    fun shell_quote text = "'" ^ String.translate
      (fn #"'" => "'\"'\"'" | ch => str ch) text ^ "'"
    val child_directory = "cd " ^
      shell_quote hhSelftestDirectory.repository_directory ^ " && "
    val command =
      child_directory ^ "/usr/bin/env HOL4_HAMMER_PRIORITY=environment" ^
      " HOL4_HAMMER_MANGLED_KEY=environment" ^
      " HOL4_HAMMER_TIMEOUT=22" ^
      " HOL4_HAMMER_FILTER=none" ^
      " HOL4_HAMMER_LEARNING_AUTOMATIC=true" ^
      " HOL4_HAMMER_LEARNING_BASE_DIR=" ^ join root "environment-base" ^
      " HOL4_HAMMER_LEARNING_COMMIT_INTERVAL=13" ^
      " HOL4_HAMMER_LEARNING_COMPACTION_JOURNAL_BYTES=76543210" ^
      " HOL4_HAMMER_LEARNING_COMPACTION_SNAPSHOT_FACTOR=5" ^
      " HOL4_HAMMER_LEARNING_DERIVED_CACHE=true" ^
      " HOL4_EPROVER_EXECUTABLE=" ^ env_exec ^
      " HOL4_HAMMER_DIR=" ^ join root "state" ^
      " HHCONFIG_TEST_ROOT=" ^ root ^
      " HOL4_THEORY_INVENTORY=" ^ inventory_path ^
      " HOLDIR=" ^ holdir ^
      " PATH=" ^ path ^
      " ./selftest.exe"
    val default_child_env =
      "/usr/bin/env -u HOL4_HAMMER_DIR" ^
      " -u HOL4_HAMMER_LEARNING_AUTOMATIC" ^
      " -u HOL4_HAMMER_LEARNING_BASE_DIR" ^
      " -u HOL4_HAMMER_LEARNING_COMMIT_INTERVAL" ^
      " -u HOL4_HAMMER_LEARNING_COMPACTION_JOURNAL_BYTES" ^
      " -u HOL4_HAMMER_LEARNING_COMPACTION_SNAPSHOT_FACTOR" ^
      " -u HOL4_HAMMER_LEARNING_DERIVED_CACHE"
    val env_command =
      child_directory ^ default_child_env ^
      " HOL4_HAMMER_EVAL_DIR=environment-eval" ^
      " HHCONFIG_ENV_DEFAULT_TEST=environment-eval" ^
      " HHCONFIG_TEST_ROOT=" ^ root ^
      " HOL4_THEORY_INVENTORY=" ^ inventory_path ^
      " HOLDIR=" ^ holdir ^
      " PATH=" ^ path ^
      " ./selftest.exe"
    val no_holdir_command =
      child_directory ^ default_child_env ^
      " HOL4_HAMMER_EVAL_DIR=environment-eval" ^
      " HHCONFIG_ENV_DEFAULT_TEST=environment-eval" ^
      " HHCONFIG_TEST_NO_HOLDIR=1" ^
      " HHCONFIG_TEST_ROOT=" ^ root ^
      " HOL4_THEORY_INVENTORY=" ^ inventory_path ^
      " HOL4_SCRATCH=" ^ join root "no-holdir-scratch" ^
      " HOLDIR=" ^ holdir ^
      " PATH=" ^ path ^
      " ./selftest.exe"
    val unset_holdir_command =
      child_directory ^ default_child_env ^
      " -u HOLDIR" ^
      " HOL4_HAMMER_EVAL_DIR=environment-eval" ^
      " HHCONFIG_ENV_DEFAULT_TEST=environment-eval" ^
      " HHCONFIG_TEST_UNSET_OS_HOLDIR=1" ^
      " HHCONFIG_TEST_ROOT=" ^ root ^
      " HOL4_THEORY_INVENTORY=" ^ inventory_path ^
      " HOL4_SCRATCH=" ^ join root "unset-holdir-scratch" ^
      " PATH=" ^ path ^
      " ./selftest.exe"
    val _ = tprint "hhConfig hermetic selftests"
    val first = OS.Process.system command
    val _ = write_file (join (join (join home ".hol4") "hammer")
                            "config") "# no eval.dir here\n"
    val second = OS.Process.system env_command
    val third = OS.Process.system no_holdir_command
    val fourth = OS.Process.system unset_holdir_command
    val _ = remove_tree root
  in
    if OS.Process.isSuccess first andalso OS.Process.isSuccess second andalso
       OS.Process.isSuccess third andalso OS.Process.isSuccess fourth then OK ()
    else die "FAILED: hhConfig child selftest"
  end

fun test_environment_default value =
  let
    val options : hhConfig.hh_options = hhConfig.snapshot ()
    val learning : hhConfig.learning_options = hhConfig.learning_snapshot ()
    val _ = expect "environment overrides the built-in default"
      (is_some value (hhConfig.get "eval.dir"))
    val _ = expect "effective timeout default is 30"
      (#timeout options = 30 andalso hhConfig.hh_get "timeout" = "30" andalso
       has_parameter "timeout" "30" "default")
    val _ = expect "default cores and slices are computed"
      (#cores options > 0 andalso #slices options = 24 * #cores options)
    val _ = expect "empty option defaults map to NONE"
      (#max_facts options = NONE andalso #debug_dir options = NONE)
    val _ = expect "empty filter default keeps per-slice filters"
      (#filter options = "")
    val expected_state =
      join (join (join (valOf (OS.Process.getEnv "HHCONFIG_TEST_ROOT"))
                        "home") ".hol4") "hammer"
    val expected_base =
      if OS.Process.getEnv "HHCONFIG_TEST_NO_HOLDIR" = SOME "1" then
        join expected_state "basedata"
      else
        let
          val root = valOf (OS.Process.getEnv "HHCONFIG_TEST_ROOT")
        in
          join (join (join (join root "holdir") "src") "holyhammer")
               "basedata"
        end
    val _ = expect "learning defaults and state/base paths"
      (#automatic learning andalso #derived_cache learning andalso
       #state_dir learning = expected_state andalso
       #base_dir learning = expected_base andalso
       Time.toSeconds (#commit_interval learning) = 30 andalso
       #compaction_journal_bytes learning = 64 * 1024 * 1024 andalso
       #compaction_snapshot_factor learning = 4)
    val _ =
      if OS.Process.getEnv "HHCONFIG_TEST_UNSET_OS_HOLDIR" = SOME "1" then
        let
          val _ = expect "child has no HOLDIR environment variable"
            (OS.Process.getEnv "HOLDIR" = NONE)
          val coverage = hhEval.stdlib_coverage ()
        in
          expect "evaluation coverage uses the compiled HOL root"
            (List.exists (fn theory => theory = "list") (#srcfiles coverage))
        end
      else ()
    val _ = expect "default learning snapshot opens no journal"
      (not (OS.FileSys.access (join expected_state "state", []))
       handle OS.SysErr _ => true)
  in
    ()
  end

val _ =
  case OS.Process.getEnv "HHCONFIG_TEST_ROOT" of
      NONE => run_extended_phase4 run_parent
    | SOME root =>
      (case OS.Process.getEnv "HHCONFIG_ENV_DEFAULT_TEST" of
           SOME value => test_environment_default value
         | NONE => test_child root)

fun read_lines path =
  let
    val input = TextIO.openIn path
    fun loop lines =
      case TextIO.inputLine input of
          NONE => List.rev lines
        | SOME line => loop (line :: lines)
    val lines = loop []
    val _ = TextIO.closeIn input
  in
    lines
  end

fun process_is_gone pid =
  let
    val signal_zero = Posix.Signal.fromWord 0w0
  in
    ((Posix.Process.kill (Posix.Process.K_PROC pid, signal_zero); false)
     handle OS.SysErr (_, SOME error) => OS.errorName error = "ESRCH")
  end

(* A killed descendant can remain a zombie until an external subreaper waits
   for it.  /proc is optional; unreadable or malformed data never counts as
   proof that a process has stopped. *)
fun proc_stat_zombie text =
  let
    fun find i =
      if i < 0 then false
      else if String.sub (text, i) = #")" then
        i + 3 < size text andalso String.sub (text, i + 1) = #" " andalso
        String.sub (text, i + 2) = #"Z" andalso
        String.sub (text, i + 3) = #" "
      else find (i - 1)
  in
    find (size text - 1)
  end

fun process_not_running pid =
  process_is_gone pid orelse
  ((case read_lines ("/proc/" ^
       SysWord.fmt StringCvt.DEC (Posix.Process.pidToWord pid) ^ "/stat") of
        line :: _ => proc_stat_zombie line
      | [] => false)
   handle IO.Io _ => false | OS.SysErr _ => false)

val args = CommandLine.arguments ();
fun pid s = Posix.Process.wordToPid (SysWord.fromInt (valOf (Int.fromString s)));
val zombie = pid (List.nth (args, 0));
val live = pid (List.nth (args, 1));
val _ = if process_not_running zombie andalso not (process_is_gone zombie)
        andalso not (process_not_running live)
        andalso proc_stat_zombie "123 (a ) name) Z 1 2"
        andalso not (proc_stat_zombie "123 (name) S 1 2")
        andalso not (proc_stat_zombie "malformed")
        then print "PASS: zombie stopped; live process retained\n"
        else raise Fail "process state";
