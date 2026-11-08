(* Exact selected-diagnostics function plus stdout-only converse diagnostics.
   Same short-circuit case and conjunct order; stop on the original assertion.
   No new thread-attribute context is introduced. *)
open testutils
open hhLearnBaseFixtureParentTheory
fun join a b = OS.Path.concat (a, b)

fun write_file path contents =
  let
    val output = TextIO.openOut path
    val _ = TextIO.output (output, contents)
  in
    TextIO.closeOut output
  end

fun is_dir path = OS.FileSys.isDir path handle OS.SysErr _ => false

val mkdir = hhConfig.ensure_dir
val mkdirs = hhConfig.ensure_dir

fun remove_tree path =
  (if OS.FileSys.isLink path then OS.FileSys.remove path
  else if OS.FileSys.isDir path then
    let
      val stream = OS.FileSys.openDir path
      fun loop () =
        case OS.FileSys.readDir stream of
            NONE => ()
          | SOME name => (remove_tree (join path name); loop ())
      val result = Exn.capture loop ()
      val closed = Exn.capture OS.FileSys.closeDir stream
      val _ = case (result, closed) of
          (Exn.Res (), Exn.Res ()) => ()
        | (Exn.Exn error, _) => Exn.reraise error
        | (_, Exn.Exn error) => Exn.reraise error
    in
      OS.FileSys.rmDir path
    end
  else OS.FileSys.remove path)
  handle (error as OS.SysErr (_, SOME code)) =>
    if OS.errorName code = "ENOENT" then () else raise error

fun directory_entries path =
  let
    val stream = OS.FileSys.openDir path
    fun loop entries = case OS.FileSys.readDir stream of
        NONE => rev entries
      | SOME entry => loop (entry :: entries)
    val result = Exn.capture loop []
    val closed = Exn.capture OS.FileSys.closeDir stream
  in
    case (result, closed) of
        (Exn.Res entries, Exn.Res ()) => entries
      | (Exn.Exn error, _) => Exn.reraise error
      | (_, Exn.Exn error) => Exn.reraise error
  end

fun expect message truth =
  (tprint message; if truth then OK () else die ("FAILED: " ^ message))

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

fun test_hhReadiness_selected_diagnostics () =
  let
    exception Diagnostic of unit ref
    exception ObserverFailure
    exception CloseFailure
    exception LaterWork
    val token = ref ()
    val later_token = ref ()
    val first = Diagnostic token
    fun exact error = case error of Diagnostic actual => actual = token
      | _ => false
    fun same expected actual = case (expected, actual) of
        (Interrupt, Interrupt) => true
      | (hhReadinessMetrics.Cancelled, hhReadinessMetrics.Cancelled) => true
      | (IO.Io {name, function, cause = Interrupt},
         IO.Io {name = other, function = operation, cause = Interrupt}) =>
          name = other andalso function = operation
      | _ => false
    fun capture clock action = hhReadinessMetrics.capture
      {clock = clock, cancelled = fn () => false} action
    fun io_calls (report : hhReadinessMetrics.report) =
      #calls (valOf (List.find (fn item => #phase item =
        hhReadinessMetrics.IO) (#timings report)))
    fun no_work report =
      hhReadinessMetrics.counter report "conversions" = 0 andalso
      hhReadinessMetrics.counter report "bytes_written" = 0 andalso
      List.all (fn phase => #calls (valOf (List.find (fn item =>
        #phase item = phase) (#timings (report :
          hhReadinessMetrics.report)))) = 0)
        [hhReadinessMetrics.Conversion, hhReadinessMetrics.Sparse]
    val original = Thread_Attributes.convert_attributes
      (Thread_Attributes.get_attributes ())
    val _ = (TextIO.output (TextIO.stdOut,
      "SELECTED_ENTRY attributes=" ^ PolyML.makestring original ^ "\n");
      TextIO.flushOut TextIO.stdOut)
    fun restored () = Thread_Attributes.convert_attributes
      (Thread_Attributes.get_attributes ()) = original
    val root = OS.FileSys.tmpName () ^ "-selected-diagnostics"
    val _ = remove_tree root
    val _ = hhPosixFS.ensure_directory root
    val artifact = hhLearnBase.capture_theory (Context.snapshot ())
      "hhLearnBaseFixtureParent"
    val key = hhLearnBase.integer_key artifact
    val evidence = hhLearnBase.artifact_evidence artifact
    val good = join root "canonical.bin"
    val _ = hhLearnCache.ensure {path = good, key = key, evidence = evidence,
      reader = hhLearnCache.default_reader}
    val good_contents = hhPosixFS.read_text good
    val good_id = OS.FileSys.fileId good
    fun successor () =
      let val (result, report) = capture Time.now (fn () =>
        hhLearnCache.ensure {path = good, key = key, evidence = evidence,
          reader = hhLearnCache.default_reader})
      in (case result of Exn.Res (_, fields) => #cache_hits fields = 1
          andalso #conversions fields = 0 andalso #bytes_written fields = 0
          andalso null (#rebuilds fields) | _ => false) andalso
        hhReadinessMetrics.valid_report report andalso
        cache_same_file good good_id good_contents andalso restored () end
    val path = join root "actual-70000.bin"
    val contents = String.implode (List.tabulate (70000, fn _ => #"x"))
    val _ = write_file path contents
    val identity = OS.FileSys.fileId path
    val inventory = directory_entries root
    fun unchanged () = cache_same_file path identity contents andalso
      directory_entries root = inventory
    (* Actual returned POSIX bytes arm the ending read clock. Acquisition
       completion is armed only after the descriptor has really opened. *)
    fun resource limit kind deferred close_error =
      let
        fun diagnostic label value =
          (TextIO.output (TextIO.stdOut, "RESOURCE " ^ label ^ "=" ^
             Bool.toString value ^ "\n");
           TextIO.flushOut TextIO.stdOut; value)
        val opens = ref 0
        val reads = ref 0
        val returned = ref 0
        val closes = ref 0
        val retired = ref false
        val fired = ref false
        val late = ref 0
        val receipt = ref (NONE : (exn * IntInf.int) option)
        val public_attributes = ref false
        val public_pending = ref false
        val close_protected = ref false
        fun reader name =
          let val fd = Posix.FileSys.openf
            (name, Posix.FileSys.O_RDONLY, Posix.FileSys.O.flags [])
              val _ = opens := !opens + 1
          in {read = fn count =>
               let val part = Posix.IO.readVec (fd, Int.min (count, limit))
                   val _ = reads := !reads + 1
                   val _ = returned := !returned + Word8Vector.length part
               in part end,
              close = fn () =>
                (closes := !closes + 1; Posix.IO.close fd;
                 retired := ((ignore (Posix.IO.readVec (fd, 1)); false)
                   handle OS.SysErr (_, SOME code) =>
                     OS.errorName code = "EBADF" | _ => false);
                 close_protected := Thread_Attributes.convert_attributes
                   (Thread_Attributes.get_attributes ()) =
                   Thread_Attributes.convert_attributes
                     Thread_Attributes.no_interrupts;
                 if deferred then
                   Thread.interrupt (Thread.self ()) else ();
                 raise close_error)} end
        fun clock () =
          if !fired then (late := !late + 1; raise LaterWork)
          else if (limit = 0 andalso !opens = 1) orelse !returned > 0 then
            (fired := true; raise first) else Time.now ()
        fun callback () = if !fired then
          (late := !late + 1; raise LaterWork) else ()
        val (result, report, caller_ok, pending_ok, subsequent) =
          Thread_Attributes.with_attributes Thread_Attributes.public_interrupts
            (fn _ =>
              let
                val caller = Thread_Attributes.convert_attributes
                  (Thread_Attributes.get_attributes ())
                val (result, report) = capture clock (fn () =>
                  let
                    val value = Exn.capture (fn () =>
                      if kind = 0 then
                        (case hhLearnCache.probe_with reader path of
                           hhLearnCache.ArtifactReadFailure fields =>
                             receipt := SOME fields
                         | _ => raise Fail "selected source probe succeeded")
                      else if kind = 1 then
                        (case hhLearnCache.probe_assembled_with reader path of
                           hhLearnCache.AssembledReadFailure fields =>
                             receipt := SOME fields
                         | _ => raise Fail "selected model probe succeeded")
                      else ignore (hhLearnCache.ensure_with_checkpoint callback
                        {path = path, key = key, evidence = evidence,
                         reader = reader})) ()
                    (* The public reader itself must restore and consume its
                       deferred delivery before capture cleans its scope. *)
                    val _ = public_attributes :=
                      Thread_Attributes.convert_attributes
                        (Thread_Attributes.get_attributes ()) = caller
                    val _ = public_pending := (case Exn.capture
                      Thread.testInterrupt () of
                        Exn.Res () => true | _ => false)
                  in Exn.release value end)
                val caller_ok = Thread_Attributes.convert_attributes
                  (Thread_Attributes.get_attributes ()) = caller
                val pending_ok = case Exn.capture
                  Thread.testInterrupt () of
                    Exn.Res () => true | _ => false
                val next = Exn.capture (fn () =>
                  (Thread.interrupt (Thread.self ());
                   Thread.testInterrupt ())) ()
              in (result, report, caller_ok, pending_ok,
                  case next of Exn.Exn Interrupt => true | _ => false) end)
        val selected = if kind < 2 then
          (case (result, !receipt) of
             (Exn.Res (), SOME (error, count)) => exact error andalso
               count = IntInf.fromInt limit | _ => false)
          else (case result of Exn.Exn error => exact error | _ => false)
        val _ = (TextIO.output (TextIO.stdOut,
          "RESOURCE CASE limit=" ^ Int.toString limit ^
          " kind=" ^ Int.toString kind ^
          " deferred=" ^ Bool.toString deferred ^
          " close=" ^ General.exnMessage close_error ^
          " attrs=" ^ PolyML.makestring
            (Thread_Attributes.convert_attributes
              (Thread_Attributes.get_attributes ())) ^
          " result=" ^ (case result of Exn.Res () => "Res" |
            Exn.Exn error => General.exnMessage error) ^
          " receipt=" ^ (case !receipt of NONE => "NONE" |
            SOME (error, count) => General.exnMessage error ^ "/" ^
              IntInf.toString count) ^
          " opens=" ^ Int.toString (!opens) ^
          " closes=" ^ Int.toString (!closes) ^
          " returned=" ^ Int.toString (!returned) ^
          " bytes_read=" ^ IntInf.toString
            (hhReadinessMetrics.counter report "bytes_read") ^
          " io_calls=" ^ Int.toString (io_calls report) ^ "\n");
          TextIO.flushOut TextIO.stdOut)
      in diagnostic "selected" selected
        andalso diagnostic "fired" (!fired)
        andalso diagnostic "opens" (!opens = 1)
        andalso diagnostic "closes" (!closes = 1)
        andalso diagnostic "retired" (!retired)
        andalso diagnostic "close_protected" (!close_protected)
        andalso diagnostic "late" (!late = 0)
        andalso diagnostic "reads" (!reads = (if limit = 0 then 0 else 1))
        andalso diagnostic "returned" (!returned = limit)
        andalso diagnostic "no_work" (no_work report)
        andalso diagnostic "bytes_read"
          (hhReadinessMetrics.counter report "bytes_read" =
            IntInf.fromInt limit)
        andalso diagnostic "io_calls"
          (io_calls report = (if limit = 0 then 0 else 1))
        andalso diagnostic "invalid"
          (not (hhReadinessMetrics.valid_report report))
        andalso diagnostic "public_attributes" (!public_attributes)
        andalso diagnostic "public_pending" (!public_pending)
        andalso diagnostic "caller_ok" caller_ok
        andalso diagnostic "pending_ok" pending_ok
        andalso diagnostic "subsequent" subsequent
        andalso diagnostic "unchanged" (unchanged ())
        andalso diagnostic "successor" (successor ()) end
    val close_errors = [CloseFailure, Interrupt, hhReadinessMetrics.Cancelled,
      IO.Io {name = "selected retirement", function = "real close",
             cause = Interrupt}]
    val resource_ok = List.all (fn limit => List.all (fn kind =>
      List.all (fn deferred => List.all (resource limit kind deferred)
        close_errors) [false, true]) [0, 1, 2]) [0, 17, 65536]
    val _ = expect "selected diagnostics keep actual 0 17 65536 first cause"
      resource_ok
    (* A same-constructor operation error has no selected-diagnostic origin.
       Secondary ending faults or earlier invalid intervals cannot grant it. *)
    fun converse prior_invalid read_failure deferred close_error =
      let
        val entry_attributes = PolyML.makestring
          (Thread_Attributes.convert_attributes
            (Thread_Attributes.get_attributes ()))
        fun diagnostic label value =
          (TextIO.output (TextIO.stdOut, "CONVERSE " ^ label ^ "=" ^
             Bool.toString value ^ "\n");
           TextIO.flushOut TextIO.stdOut; value)
        val opens = ref 0
        val returned = ref 0
        val reads = ref 0
        val closes = ref 0
        val retired = ref false
        val body_failed = ref false
        val secondary = ref false
        val old_clock = ref false
        fun clock () = if !old_clock then
            (old_clock := false; raise first)
          else if !body_failed andalso not (!secondary) then
            (secondary := true; raise Diagnostic later_token)
          else Time.now ()
        fun reader name =
          let val fd = Posix.FileSys.openf
            (name, Posix.FileSys.O_RDONLY, Posix.FileSys.O.flags [])
              val _ = opens := !opens + 1
          in {read = fn count =>
               if read_failure andalso !reads > 0 then
                 (body_failed := true; raise first)
               else let val part = Posix.IO.readVec
                      (fd, if read_failure then Int.min (count, 17) else count)
                        val _ = reads := !reads + 1
                        val _ = returned := !returned + Word8Vector.length part
                    in part end,
              close = fn () =>
                (closes := !closes + 1; Posix.IO.close fd;
                 retired := ((ignore (Posix.IO.readVec (fd, 1)); false)
                   handle OS.SysErr (_, SOME code) =>
                     OS.errorName code = "EBADF" | _ => false);
                 if deferred then
                   Thread.interrupt (Thread.self ()) else ();
                 if deferred then () else raise close_error)} end
        val (result, report) = capture clock (fn () =>
          (if prior_invalid then ignore (Exn.capture (fn () =>
             hhReadinessMetrics.measure hhReadinessMetrics.IO
               (fn () => old_clock := true)) ()) else ();
           hhLearnCache.ensure {path = path, key = key, evidence = evidence,
             reader = reader}))
        val expected = if deferred then Interrupt else close_error
        val _ = TextIO.output (TextIO.stdOut,
          "CONVERSE CASE prior_invalid=" ^ Bool.toString prior_invalid ^
          " read_failure=" ^ Bool.toString read_failure ^
          " deferred=" ^ Bool.toString deferred ^
          " close=" ^ General.exnMessage close_error ^
          " entry_attributes=" ^ entry_attributes ^
          " after_attributes=" ^ PolyML.makestring
            (Thread_Attributes.convert_attributes
              (Thread_Attributes.get_attributes ())) ^
          " result=" ^ (case result of Exn.Res _ => "Res" |
            Exn.Exn error => if exact error then "original Diagnostic" else
              case error of Diagnostic actual =>
                if actual = later_token then "later Diagnostic" else
                  "other Diagnostic" | _ => General.exnMessage error) ^
          " opens=" ^ Int.toString (!opens) ^
          " closes=" ^ Int.toString (!closes) ^
          " retired=" ^ Bool.toString (!retired) ^
          " returned=" ^ Int.toString (!returned) ^
          " secondary=" ^ Bool.toString (!secondary) ^
          " bytes_read=" ^ IntInf.toString
            (hhReadinessMetrics.counter report "bytes_read") ^
          " conversions=" ^ IntInf.toString
            (hhReadinessMetrics.counter report "conversions") ^
          " bytes_written=" ^ IntInf.toString
            (hhReadinessMetrics.counter report "bytes_written") ^ "\n")
        val _ = TextIO.flushOut TextIO.stdOut
      in diagnostic "exception"
          (case result of Exn.Exn error => same expected error | _ => false)
        andalso diagnostic "opens" (!opens = 1)
        andalso diagnostic "closes" (!closes = 1)
        andalso diagnostic "retired" (!retired)
        andalso diagnostic "returned"
          (!returned = (if read_failure then 17 else 70000))
        andalso diagnostic "secondary"
          (not read_failure orelse !secondary)
        andalso diagnostic "no_work" (no_work report)
        andalso diagnostic "bytes_read"
          (hhReadinessMetrics.counter report "bytes_read" =
            IntInf.fromInt (!returned))
        andalso diagnostic "unchanged" (unchanged ())
        andalso diagnostic "restored" (restored ())
        andalso diagnostic "successor" (successor ()) end
    val converse_ok = List.all (fn prior => List.all (fn failed =>
      converse prior failed true Interrupt andalso
      List.all (converse prior failed false) (tl close_errors))
      [false, true]) [false, true]
    val _ = expect "selected origin excludes corrupt body and invalid scope"
      converse_ok
    fun observer_control initial body_failure active =
      let
        val observed = ref 0
        val protected = ref false
        val acted = ref false
        val armed = ref initial
        fun observe error =
          (observed := !observed + 1;
           protected := (exact error andalso
             Thread_Attributes.convert_attributes
               (Thread_Attributes.get_attributes ()) =
             Thread_Attributes.convert_attributes
               Thread_Attributes.no_interrupts);
           raise ObserverFailure)
        fun clock () = if !armed then raise first else Time.now ()
        fun action () = (acted := true; armed := true;
          if body_failure then raise Diagnostic later_token else ())
        fun measured () = hhReadinessMetrics.measure_observing observe
          hhReadinessMetrics.IO action
        val result = if active then #1 (capture clock measured)
          else Exn.capture measured ()
        val exact_body = case result of
            Exn.Exn (Diagnostic value) => value = later_token | _ => false
      in if not active then !acted andalso !observed = 0 andalso
          (if body_failure then exact_body
           else case result of Exn.Res () => true | _ => false)
        else if body_failure andalso not initial then
          exact_body andalso !observed = 0 andalso !acted
        else (case result of Exn.Exn error => exact error | _ => false)
          andalso !observed = 1 andalso !protected andalso
          !acted = not initial end
    val observer_ok = List.all (fn initial => List.all (fn failed =>
      List.all (observer_control initial failed) [false, true]) [false, true])
      [false, true]
    val _ = expect "selected observer preserves primary and protected origin"
      (observer_ok andalso restored () andalso successor ())
    fun public_capture clock action =
      Thread_Attributes.with_attributes Thread_Attributes.public_interrupts
        (fn _ =>
          let
            val caller = Thread_Attributes.convert_attributes
              (Thread_Attributes.get_attributes ())
            val immediate = ref false
            val pending = ref false
            val (result, report) = capture clock (fn () =>
              let val value = Exn.capture action ()
                  val _ = immediate := Thread_Attributes.convert_attributes
                    (Thread_Attributes.get_attributes ()) = caller
                  val _ = pending := (case Exn.capture
                    Thread.testInterrupt () of
                      Exn.Res () => true | _ => false)
              in Exn.release value end)
            val after = Thread_Attributes.convert_attributes
              (Thread_Attributes.get_attributes ()) = caller
            val clear = case Exn.capture Thread.testInterrupt () of
                Exn.Res () => true | _ => false
            val next = Exn.capture (fn () =>
              (Thread.interrupt (Thread.self ());
               Thread.testInterrupt ())) ()
          in (result, report, !immediate andalso !pending andalso after
              andalso clear andalso
              (case next of Exn.Exn Interrupt => true | _ => false)) end)
    (* These production APIs use their real default reader. A diagnostic after
       actual descriptor progress aborts their corruption-result channel. *)
    fun production_probe assembled =
      let
        val fired = ref false
        val held = ref (0 : IntInf.int)
        fun clock () =
          if not (!fired) andalso
            cache_descriptor_progress (fn name => name = path) andalso
            hhReadinessMetrics.current_counter "bytes_read" > 0 then
            (fired := true;
             held := hhReadinessMetrics.current_counter "bytes_read";
             raise first) else Time.now ()
        val (result, report, boundary) = public_capture clock (fn () =>
          if assembled then ignore
            (hhLearnCache.probe_assembled_with_checkpoint (fn () => ()) path)
          else ignore (hhLearnCache.probe_with_checkpoint (fn () => ()) path))
      in (case result of Exn.Exn error => exact error | _ => false)
        andalso boundary andalso !fired andalso !held = 65536
        andalso no_work report
        andalso not (hhReadinessMetrics.valid_report report)
        andalso hhReadinessMetrics.counter report "bytes_read" = !held
        andalso unchanged () andalso restored () andalso successor () end
    val _ = expect "selected production probes abort corruption recovery"
      (production_probe false andalso production_probe true)
    val loaded = hhLearnBase.load
      {context = Context.snapshot (), theories = ["hhLearnBaseFixtureParent"],
       base_root = join root "absent-base", delta = []}
    val allowed = map (fn ({id, name, ...} : hhLearnBase.resolver_binding) =>
      {id = id, name = name} : hhLearn.training_allowed) (#resolver loaded)
    val cache_root = join root "assembly"
    val writable = hhLearnAssemble.cache_handle
      {state_root = cache_root, access = hhLearnAssemble.CacheReadWrite}
    val readonly = hhLearnAssemble.cache_handle
      {state_root = cache_root, access = hhLearnAssemble.CacheReadOnly}
    val prepared = hhLearnAssemble.prepare_sources (#sources loaded)
    fun assemble cache view = hhLearnAssemble.assemble_prepared
      {cache = cache, prepared = prepared, activation = #activation loaded,
       delta = #delta loaded, expected = #evidence loaded,
       delta_source = "selected-diagnostic", epoch = 0, generation = 0,
       view = view, allowed = allowed, constants = hhLearn.default_constants}
    val warm = assemble writable "selected-warm"
    val source_path = #1 (valOf (List.find (fn (name, _) =>
      String.isPrefix "source-" (OS.Path.file name))
      (#rebuilds (#source_metrics (#diagnostics warm)))))
    val model_path = #cache_path (#diagnostics warm)
    val source_text = hhPosixFS.read_text source_path
    val model_text = hhPosixFS.read_text model_path
    val source_id = OS.FileSys.fileId source_path
    val model_id = OS.FileSys.fileId model_path
    val entries = directory_entries (OS.Path.dir source_path)
    fun assembly_same () =
      cache_same_file source_path source_id source_text andalso
      cache_same_file model_path model_id model_text andalso
      directory_entries (OS.Path.dir source_path) = entries
    fun assembly_boundary model =
      let
        val target = if model then model_path else source_path
        val fired = ref false
        val actual = ref (0 : IntInf.int)
        fun clock () = if not (!fired) andalso
            cache_descriptor_progress (fn name => name = target) andalso
            hhReadinessMetrics.current_counter "bytes_read" > 0 then
          (fired := true;
           actual := hhReadinessMetrics.current_counter "bytes_read";
           raise first) else Time.now ()
        val view = if model then "selected-warm" else "selected-source"
        val (result, report, boundary) = public_capture clock
          (fn () => assemble readonly view)
        val (next, next_report) = capture Time.now
          (fn () => assemble readonly view)
      in (case result of Exn.Exn error => exact error | _ => false)
        andalso boundary andalso !fired andalso !actual > 0 andalso
        hhReadinessMetrics.counter report "bytes_read" = !actual
        andalso no_work report andalso
        not (hhReadinessMetrics.valid_report report) andalso
        assembly_same () andalso restored () andalso
        (case next of Exn.Res value =>
           hhLearn.nb_integer_model_counts (#model value) =
             hhLearn.nb_integer_model_counts (#model warm) andalso
           #conversions (#source_metrics (#diagnostics value)) = 0 andalso
           #assembled_bytes_written (#diagnostics value) = 0 andalso
           (if model then case #status (#diagnostics value) of
              hhLearnAssemble.AssembledHit => true | _ => false
            else #cache_hits (#source_metrics (#diagnostics value)) = 1
              andalso (case #status (#diagnostics value) of
                hhLearnAssemble.AssembledMemoryOnly
                  hhLearnCache.Missing => true
              | _ => false))
         | _ => false) andalso hhReadinessMetrics.valid_report next_report
      end
    val _ = expect "selected readonly assembly keeps source and model aborts"
      (length (#sources loaded) = 1 andalso List.all
        (not o Option.isSome o hhLearnBase.loaded_source_integer)
        (#sources loaded) andalso assembly_boundary false andalso
        assembly_boundary true)
    (* No diagnostic/fatal abort: corruption remains an actual recoverable
       cache miss, and the resulting canonical artifact then becomes a hit. *)
    val corrupt = join root "recoverable.bin"
    val _ = write_file corrupt "abc"
    val corrupt_id = OS.FileSys.fileId corrupt
    val (recovered, recovered_report) = capture Time.now (fn () =>
      hhLearnCache.ensure {path = corrupt, key = key, evidence = evidence,
        reader = hhLearnCache.default_reader})
    val (hit, hit_report) = capture Time.now (fn () =>
      hhLearnCache.ensure {path = corrupt, key = key, evidence = evidence,
        reader = hhLearnCache.default_reader})
    val _ = expect "selected diagnostic controls retain canonical recovery"
      ((case recovered of Exn.Res (_, fields) => #conversions fields > 0
          andalso #bytes_written fields > 0 andalso #cache_hits fields = 0
          andalso #bytes_read fields = 3 andalso not (null (#rebuilds fields))
        | _ => false) andalso
       OS.FileSys.compare (OS.FileSys.fileId corrupt, corrupt_id) <> EQUAL
       andalso (case hit of Exn.Res (_, fields) => #cache_hits fields = 1
          andalso #conversions fields = 0 andalso #bytes_written fields = 0
        | _ => false) andalso hhReadinessMetrics.valid_report recovered_report
       andalso hhReadinessMetrics.valid_report hit_report andalso successor ())
    val _ = remove_tree root
  in () end

val _ = test_hhReadiness_selected_diagnostics ()
