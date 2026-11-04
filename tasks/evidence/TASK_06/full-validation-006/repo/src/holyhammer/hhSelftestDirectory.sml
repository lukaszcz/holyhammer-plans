structure hhSelftestDirectory :> hhSelftestDirectory =
struct
  val repository_directory = "/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/tasks/evidence/TASK_06/full-validation-006/repo/src/holyhammer"

  fun absent (OS.SysErr (_, SOME code)) = OS.errorName code = "ENOENT"
    | absent _ = false

  fun remove_tree path =
    ((if OS.FileSys.isLink path orelse not (OS.FileSys.isDir path) then
        OS.FileSys.remove path
      else
        let
          val directory = OS.FileSys.openDir path
          fun children () = case OS.FileSys.readDir directory of
              NONE => ()
            | SOME name =>
                (remove_tree (OS.Path.concat (path, name)); children ())
          val result = Exn.capture children ()
          val closed = Exn.capture OS.FileSys.closeDir directory
          val _ = Exn.release result
          val _ = Exn.release closed
        in OS.FileSys.rmDir path end)
     handle error => if absent error then () else Exn.reraise error)

  type registered_process =
    {pid : string, start_ticks : string option, pgid : string,
     action : string, control : string}
  type retirement =
    {status : Posix.Process.exit_status,
     term_survived : bool, escalated : bool}
  datatype group_owner = Group of
    {owner : Posix.Process.pid, live : Foreign.Memory.volatileRef,
     leader : Posix.Process.pid Unsynchronized.ref,
     launched : bool Unsynchronized.ref,
     handed : bool Unsynchronized.ref,
     descriptor : Posix.FileSys.file_desc Unsynchronized.ref,
     descriptor_owned : bool Unsynchronized.ref,
     complete : bool Unsynchronized.ref,
     close_error : exn Unsynchronized.ref,
     close_failed : bool Unsynchronized.ref,
     result : retirement option Unsynchronized.ref}
  datatype child_output = Child of
    {owner : Posix.Process.pid, path : string, registry : string option,
     process : registered_process option Unsynchronized.ref,
     group : group_owner option Unsynchronized.ref,
     retired : bool Unsynchronized.ref,
     remove_path : bool Unsynchronized.ref,
     siblings : child_output list Unsynchronized.ref}


  val active_output = Unsynchronized.ref
    ([] : (Posix.Process.pid * string *
      child_output list Unsynchronized.ref) list)

  fun start_at owned output =
    let
      val original_directory = OS.FileSys.getDir ()
      val original_context = Context.snapshot ()
      val owner = Posix.ProcEnv.getpid ()
      val previous = !active_output
      val children = Unsynchronized.ref ([] : child_output list)
      val _ = if owned then () else
        if OS.FileSys.isDir output andalso not (OS.FileSys.isLink output)
        then () else raise Fail "invalid parent-owned child output"
      val finished = Unsynchronized.ref false
      fun finish () =
        if !finished orelse Posix.ProcEnv.getpid () <> owner then ()
        else
          let
            val directory = Exn.capture OS.FileSys.chDir original_directory
            val context = Exn.capture Context.restore original_context
            val removed = Exn.capture (fn () =>
              if owned then
                if null (!children) then remove_tree output
                else raise Fail
                  "parent output finish precedes helper retirement"
              else ()) ()
            val _ = active_output := previous
            val _ = finished :=
              (case (directory, context, removed) of
                 (Exn.Res (), Exn.Res (), Exn.Res ()) => true
               | _ => false)
            val _ = Exn.release directory
            val _ = Exn.release context
          in Exn.release removed end
      val entered = Exn.capture (fn () =>
        (OS.Process.atExit (fn () =>
        (finish () handle error => TextIO.output (TextIO.stdErr,
          "HolyHammer selftest cleanup failed: " ^
          General.exnMessage error ^ "\n")));
         if owned then OS.FileSys.mkDir output else ();
         OS.FileSys.chDir output;
         active_output := (owner, output, children) :: previous)) ()
    in
      case entered of
          Exn.Res () => finish
        | Exn.Exn error => (finish (); Exn.reraise error)
    end

  fun start () = start_at true
    (OS.FileSys.tmpName () ^ "-hh-selftest-output")

  fun run_in finish action =
    let
      val result = Exn.capture action ()
      val cleanup = Exn.capture finish ()
    in
      case result of
          Exn.Res value => (Exn.release cleanup; value)
        | Exn.Exn error =>
            (case cleanup of
                 Exn.Res () => ()
               | Exn.Exn failed => TextIO.output (TextIO.stdErr,
                   "HolyHammer selftest cleanup failed: " ^
                   General.exnMessage failed ^ "\n");
             Exn.reraise error)
    end

  fun with_directory action = run_in (start ()) action

  fun with_child_directory action =
    case OS.Process.getEnv "HHSELFTEST_OUTPUT" of
        SOME output => run_in (start_at false output) action
      | NONE => raise Fail "missing parent-owned child output"

  val child_counter = Unsynchronized.ref (0 : IntInf.int)

  fun child_directory (Child {path, ...}) = path
  fun decimal pid = SysWord.fmt StringCvt.DEC (Posix.Process.pidToWord pid)
  fun birth pid =
    let
      val input = TextIO.openIn ("/proc/" ^ decimal pid ^ "/stat")
      val result = Exn.capture TextIO.inputAll input
      val _ = TextIO.closeIn input
      val fields = String.tokens Char.isSpace
        (List.last (String.fields (fn ch => ch = #")")
          (Exn.release result)))
    in SOME (List.nth (fields, 19)) end
    handle IO.Io _ => NONE | OS.SysErr _ => NONE

  fun quote text = "\"" ^ String.translate
    (fn #"\"" => "\\\"" | #"\\" => "\\\\" | #"\n" => "\\n"
      | #"\r" => "\\r" | #"\t" => "\\t" | ch => str ch) text ^ "\""
  fun publish (Child {owner, path, registry, process, retired, ...}) =
    case registry of
        NONE => ()
      | SOME file =>
          let
            val child = case !process of
                NONE => "null"
              | SOME {pid, start_ticks, pgid, action, control} =>
                  "{\"pid\":" ^ pid ^ ",\"start_ticks\":" ^
                  Option.getOpt (start_ticks, "null") ^ ",\"pgid\":" ^
                  pgid ^ ",\"action\":" ^ quote action ^
                  ",\"control\":" ^ quote control ^ "}"
            val temporary = file ^ ".tmp"
            val output = TextIO.openOut temporary
            val written = Exn.capture (fn () => TextIO.output (output,
              "{\"owner\":" ^ decimal owner ^ ",\"owner_start_ticks\":" ^
              Option.getOpt (birth owner, "null") ^ ",\"output\":" ^
              quote path ^
              ",\"retired\":" ^ Bool.toString (!retired) ^
              ",\"process\":" ^ child ^ "}\n")) ()
            val closed = Exn.capture TextIO.closeOut output
            val _ = Exn.release written
            val _ = Exn.release closed
          in OS.FileSys.rename {old = temporary, new = file} end

  (* Only precomputed ownership stores belong here. Preserve an action's
     exception even if restoring asynchronous attributes delivers another. *)
  fun commit_ownership change =
    let
      val attributes = Thread_Attributes.get_attributes ()
      val result = Exn.capture (fn () =>
        (Thread_Attributes.set_attributes Thread_Attributes.no_interrupts;
         change ())) ()
      val restored = Exn.capture Thread_Attributes.set_attributes attributes
    in case result of
        Exn.Exn error => Exn.reraise error
      | Exn.Res value => (Exn.release restored; value)
    end

  (* Resolve foreign symbols when called, including after loading a saved
     heap or native executable. No foreign pointers are serialized in a heap.
     Linux 6.9+ interprets flag 4 as the stable process-group PID object. *)
  fun group_call fd signal =
    let
      val libc = Foreign.loadLibrary "libc.so.6"
      val send = Foreign.buildCall4
        (Foreign.getSymbol libc "pidfd_send_signal",
         (Foreign.cInt, Foreign.cInt, Foreign.cPointer, Foreign.cInt),
         Foreign.cInt)
      val result = send
        (SysWord.toInt (Posix.FileSys.fdToWord fd),
         SysWord.toInt (Posix.Signal.toWord signal), Foreign.Memory.null, 4)
      (* Capture errno immediately, before any further foreign calls. *)
      val error = if result = 0 then NONE
        else SOME (Foreign.Error.getLastError ())
    in case error of
        NONE => true
      | SOME number =>
          let val code = Posix.Error.fromWord number in
            if OS.errorName code = "ESRCH" then false
            else raise OS.SysErr ("stable owned group signal", SOME code)
          end
    end

  fun proc_descriptor pid = Posix.FileSys.openf
    ("/proc/" ^ decimal pid, Posix.FileSys.O_RDONLY,
     Posix.FileSys.O.flags [])

  fun group_preflight () = commit_ownership (fn () =>
    let
      val fd = proc_descriptor (Posix.ProcEnv.getpid ())
      val tested = Exn.capture (fn () =>
        ignore (group_call fd (Posix.Signal.fromWord 0w0))) ()
      val closed = Exn.capture Posix.IO.close fd
      val _ = Exn.release tested
    in Exn.release closed end)
    handle error => if Exn.is_interrupt error then Exn.reraise error
      else raise Fail
      ("HolyHammer group selftests require Linux 6.9+ pidfd group scope " ^
       "and libc pidfd_send_signal: " ^ General.exnMessage error)

  fun current_group (capability as Group {owner, live, ...}) =
    if owner = Posix.ProcEnv.getpid () andalso
       Foreign.Memory.getVolatileRef live = 0w1 then capability
    else raise Fail "stale saved process-group capability"

  fun group_of (Child {owner, group, ...}) =
    if owner <> Posix.ProcEnv.getpid () then
      raise Fail "fork child cannot operate parent's group capability"
    else case !group of SOME value => current_group value
      | NONE => raise Fail "missing stable owned group capability"

  fun acquire_group_descriptor capability =
    let
      val Group {leader, launched, handed, descriptor, descriptor_owned,
                 complete, ...} = current_group capability
    in
      if !complete orelse !descriptor_owned then ()
      else if not (!launched) orelse !handed then
        raise Fail "cannot reopen a handed-off group leader descriptor"
      else
        (* Before handoff this opaque token is the only holder of the raw
           child PID. No wait receipt has been consumed. Repeated acquisition
           failure keeps that exact unreaped child and its output retryable. *)
        commit_ownership (fn () =>
          let
            val fd = proc_descriptor (!leader)
            val _ = descriptor := fd
            val _ = descriptor_owned := true
          in Posix.IO.setfd
            (fd, Posix.IO.FD.flags [Posix.IO.FD.cloexec]) end)
    end

  fun group_signal token signal =
    let val Group {descriptor, descriptor_owned, complete, ...} =
          group_of token
    in
      if !complete then false
      else if !descriptor_owned then group_call (!descriptor) signal
      else raise Fail "owned group descriptor acquisition incomplete"
    end

  fun group_gone token =
    not (group_signal token (Posix.Signal.fromWord 0w0))

  fun complete_group token =
    let
      val Group {descriptor, descriptor_owned, complete,
                 close_error, close_failed, ...} = group_of token
      val _ = if !complete orelse group_gone token then ()
        else raise Fail "group descriptor release precedes full retirement"
    in
      (* close(2) may consume an FD even when it reports an error. Detach
         authority before close; no retry ever uses a potentially reused FD.
         Failures before this commit leave the capability available. *)
      commit_ownership (fn () =>
        let
          val fd = !descriptor
          val owned = !descriptor_owned
          val _ = complete := true
          val _ = descriptor_owned := false
        in
          if not owned then () else
            (Posix.IO.close fd handle error =>
              (close_error := error; close_failed := true;
               Exn.reraise error))
        end)
    end

  fun group_idle (Child {group, ...}) = case !group of
      NONE => true
    | SOME capability =>
        let val Group {launched, complete, ...} = current_group capability
        in not (!launched) orelse !complete end

  fun release_child
      (token as Child {owner, path, retired, remove_path, siblings, ...}) =
    if owner <> Posix.ProcEnv.getpid () then ()
    else
      let
        val _ = if group_idle token then () else
          raise Fail "child output release precedes stable group retirement"
        (* Filtering may allocate or be interrupted. Do it before deletion
           or retirement, so failure leaves the token available for retry. *)
        val remaining = List.filter
          (fn Child {path = candidate, ...} => candidate <> path) (!siblings)
        val _ = if !retired then () else
          (if !remove_path then remove_tree path else ();
           commit_ownership (fn () =>
             (siblings := remaining; retired := true)))
      (* Publication is interruptible I/O, outside the raw ownership commit.
         Retry it even for a retired token if a previous publication failed. *)
      in publish token end

  fun allocate_child_owned register =
    let
      val owner = Posix.ProcEnv.getpid ()
      val (parent, siblings) = case !active_output of
          (pid, path, children) :: _ => if pid = owner then (path, children)
            else raise Fail "fork child cannot allocate from parent's owner"
        | [] => raise Fail "child output requires an active parent owner"
      val serial = !child_counter
      val next_serial = serial + 1
      val path = OS.Path.concat (parent, "child-" ^ IntInf.toString serial)
      val registry = Option.map (fn directory =>
        OS.Path.concat (directory, decimal owner ^ "-" ^
          Option.getOpt (birth owner, OS.Path.file parent) ^ "-" ^
          IntInf.toString serial ^ ".json"))
        (OS.Process.getEnv "HHSELFTEST_REGISTRY")
      val remove_path = Unsynchronized.ref false
      val token = Child {owner = owner, path = path, registry = registry,
        process = Unsynchronized.ref NONE, group = Unsynchronized.ref NONE,
        retired = Unsynchronized.ref false,
        remove_path = remove_path, siblings = siblings}
      val registered = token :: !siblings
      val result = Exn.capture (fn () =>
        (commit_ownership (fn () =>
           (child_counter := next_serial; siblings := registered;
            register token));
         (* Check before arming deletion: cancellation before mkdir must not
            remove an existing child-name collision in the owner's output. *)
         if ((OS.FileSys.isLink path orelse OS.FileSys.access (path, []))
               handle error => if absent error then false
                 else Exn.reraise error)
         then raise OS.SysErr ("child output already exists",
           OS.syserror "EEXIST") else ();
         remove_path := true;
         OS.FileSys.mkDir path;
         publish token)) ()
    in case result of
        Exn.Res () => token
      | Exn.Exn error =>
          let
            (* EEXIST never gives us ownership of the colliding path. Other
               interrupted mkdir outcomes may have created our reserved path.
               Rollback failure retains the caller's token/owner ledger. *)
            val collision = case error of
                OS.SysErr (_, SOME code) => OS.errorName code = "EEXIST"
              | _ => false
            val _ = if collision then
                ignore (Exn.capture (fn () =>
                  commit_ownership (fn () => remove_path := false)) ())
              else ()
            val _ = Exn.capture release_child token
          in Exn.reraise error end
    end

  fun allocate_child () = allocate_child_owned (fn _ => ())

  fun child_environment token =
    ("HHSELFTEST_OUTPUT=" ^ child_directory token) ::
    (case OS.Process.getEnv "HHSELFTEST_REGISTRY" of
       NONE => [] | SOME path => ["HHSELFTEST_REGISTRY=" ^ path])

  (* Poly/ML's post-fork exit can wait on copied runtime threads. Replace
     the child with a native exit instead of invoking inherited ML hooks. *)
  fun child_failure () =
    Posix.Process.exece ("/bin/sh", ["/bin/sh", "-c", "exit 1"], [])
    handle _ =>
      (Posix.Process.kill
         (Posix.Process.K_PROC (Posix.ProcEnv.getpid ()), Posix.Signal.kill);
       raise Fail "native child exit unexpectedly returned")

  fun fork_child register child =
    let val attributes = Thread.getAttributes () in
      Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
        (fn _ => case Posix.Process.fork () of
             NONE =>
               ((Thread.setAttributes attributes; child (); child_failure ())
                handle _ => child_failure ())
           | SOME pid => (register pid; pid))
    end

  fun poll_child pid record =
    Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
      (fn _ => case Posix.Process.waitpid_nh (Posix.Process.W_CHILD pid, []) of
           NONE => NONE
         | SOME (_, status) => (record status; SOME status))

  fun drain_child pid record deadline =
    case poll_child pid record of
        SOME status => SOME status
      | NONE => if Time.<= (deadline, Time.now ()) then NONE
        else (OS.Process.sleep (Time.fromMilliseconds 10);
              drain_child pid record deadline)

  fun supervised_exec {command, timeout, label, started, cleanup} =
    let
      val original = Unsynchronized.ref NONE
      fun remember result = case (result, !original) of
          (Exn.Exn error, NONE) => original := SOME error | _ => ()
      fun supervise restore () =
        let
          val owned = Unsynchronized.ref NONE
          val reaped = Unsynchronized.ref NONE
          fun receipt status = reaped := SOME status
          fun launch () =
            let
              val _ = if Time.< (timeout, Time.zeroTime) then
                raise Fail "negative supervised worker timeout" else ()
              val deadline = Time.+ (Time.now (), timeout)
              (* Registration occurs before fork_child restores interrupt
                 attributes; receipt occurs before poll_child restores them. *)
              val pid = fork_child (fn pid => owned := SOME pid)
                (fn () => Posix.Process.exece command)
              val _ = started pid
            in
              case drain_child pid receipt deadline of
                  SOME _ => ()
                | NONE => raise Fail (label ^ ": worker timed out")
            end
          fun retire () = case (!owned, !reaped) of
              (SOME pid, NONE) =>
                (* A reap receipt rules out signalling a reused PID.  With
                   no receipt this helper still owns the unreaped child. *)
                (case poll_child pid receipt of
                    SOME _ => ()
                  | NONE =>
                      (Posix.Process.kill
                         (Posix.Process.K_PROC pid, Posix.Signal.kill)
                       handle OS.SysErr (_, SOME code) =>
                         if OS.errorName code = "ESRCH" then ()
                         else raise OS.SysErr ("owned leader kill", SOME code);
                       case drain_child pid receipt
                           (Time.+ (Time.now (), Time.fromSeconds 2)) of
                           SOME _ => ()
                         | NONE => raise Fail
                             (label ^ ": owned worker survived SIGKILL")))
            | _ => ()
          val result = Exn.capture (restore launch) ()
          val _ = remember result
          (* Exceptional retirement alone defers cancellation, for at most two
             seconds.  Filesystem cleanup is interruptible after receipt. *)
          val retired = Exn.capture retire ()
          val _ = remember retired
          val safe = case (!owned, !reaped) of
              (SOME _, NONE) => false | _ => true
          val cleaned = if safe then Exn.capture (restore cleanup) ()
            else Exn.Res ()
          val _ = remember cleaned
          fun report phase error =
            ignore (Exn.capture (fn () =>
              Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
                (fn _ =>
                  (TextIO.output (TextIO.stdErr, label ^
                     ": worker " ^ phase ^ " failed: " ^
                     General.exnMessage error ^
                     "\n");
                   TextIO.flushOut TextIO.stdErr))) ())
        in
          case result of
              Exn.Exn original =>
                (case retired of Exn.Exn error => report
                    (if safe then "retirement" else
                       "retirement (files retained)")
                    error | _ => ();
                 case cleaned of
                     Exn.Exn error => report "cleanup" error | _ => ();
                 Exn.reraise original)
            | Exn.Res () =>
                (Exn.release retired; Exn.release cleaned;
                 case !reaped of
                     SOME status => status
                   | NONE => raise Fail
                       (label ^ ": completed worker has no reap receipt"))
        end
      val outcome = Exn.capture (fn () =>
        Thread_Attributes.uninterruptible supervise ()) ()
    in
      (* Restoring the caller's attributes can deliver another interrupt;
         that must not replace the failure which triggered retirement. *)
      case !original of SOME error => Exn.reraise error
        | NONE => Exn.release outcome
    end

  fun retire_owned_group {token, status, poll_members} =
    let
      val capability = group_of token
      val _ = acquire_group_descriptor capability
      val Group {leader, launched, result, complete, ...} = capability
      val pid = if !launched then !leader
        else raise Fail "group leader was not launched"
      fun gone () = group_gone token
      fun signal value = group_signal token value
      fun run () =
        let
          fun poll () =
            (case !status of SOME _ => () | NONE =>
               ignore (poll_child pid (fn value => status := SOME value));
             poll_members ())
          fun await deadline =
            (poll ();
             if gone () then true else
             if Time.<= (deadline, Time.now ()) then false
             else (OS.Process.sleep (Time.fromMilliseconds 10);
                   await deadline))
          val _ = if gone () then
              (case !status of SOME _ => () | NONE =>
                 (case poll_child pid (fn value => status := SOME value) of
                      SOME _ => ()
                    | NONE =>
                        (Posix.Process.kill
                           (Posix.Process.K_PROC pid, Posix.Signal.kill)
                         handle OS.SysErr (_, SOME code) =>
                           if OS.errorName code = "ESRCH" then ()
                           else raise OS.SysErr
                             ("owned pre-group leader kill", SOME code))))
            else ignore (signal Posix.Signal.term)
          val quiet = await
            (Time.+ (Time.now (), Time.fromMilliseconds 100))
          val killed = not quiet andalso signal Posix.Signal.kill
          val _ = case !status of SOME _ => () | NONE =>
            (case drain_child pid (fn value => status := SOME value)
                (Time.+ (Time.now (), Time.fromSeconds 2)) of
                 SOME _ => ()
               | NONE => raise Fail "owned leader did not exit after SIGKILL")
          val gone = await (Time.+ (Time.now (), Time.fromSeconds 2))
          val _ = if gone then ()
            else raise Fail "owned group survived SIGKILL"
          val retired = {status = valOf (!status), term_survived = not quiet,
                         escalated = killed}
          val _ = result := SOME retired
          val _ = complete_group token
        in retired end
    in case !result of
        SOME retired =>
          (status := SOME (#status retired);
           if !complete then () else complete_group token; retired)
      | NONE => run ()
    end

  fun fork_group token register child =
    let
      val Child {owner, group, retired, ...} = token
      val _ = if owner = Posix.ProcEnv.getpid () then () else
        raise Fail "fork child cannot launch parent's group capability"
      val _ = if !retired then raise Fail "retired child token cannot fork"
        else ()
      val _ = if Option.isSome (!group) then
        raise Fail "child token already has a group capability" else ()
      val _ = group_preflight ()
      val leader = Unsynchronized.ref (Posix.ProcEnv.getpid ())
      val has_leader = Unsynchronized.ref false
      val handed = Unsynchronized.ref false
      val descriptor = Unsynchronized.ref (Posix.FileSys.wordToFD 0w0)
      val descriptor_owned = Unsynchronized.ref false
      val first_error = Unsynchronized.ref (Fail "unset group launch failure")
      val has_first_error = Unsynchronized.ref false
      val capability = Group {owner = Posix.ProcEnv.getpid (),
        live = Foreign.Memory.volatileRef 0w1, leader = leader,
        launched = has_leader, handed = handed, descriptor = descriptor,
        descriptor_owned = descriptor_owned,
        complete = Unsynchronized.ref false,
        close_error = Unsynchronized.ref (Fail "unset group close failure"),
        close_failed = Unsynchronized.ref false,
        result = Unsynchronized.ref NONE}
      val _ = group := SOME capability
      fun attached pid =
        (* No option/record/closure allocation precedes the raw PID stores.
           fork_child defers interruption until all authority is installed. *)
        (leader := pid; has_leader := true;
         (let
            val _ = acquire_group_descriptor capability
            val _ = handed := true
          in register pid end
          handle error =>
            (first_error := error; has_first_error := true;
             Exn.reraise error)))
      val launched = Exn.capture (fn () => fork_child attached child) ()
    in case launched of
        Exn.Res pid => pid
      | Exn.Exn restored_error =>
          let
            val error = if !has_first_error then !first_error
              else restored_error
            val retired = Exn.capture (fn () =>
              (ignore (current_group capability);
               if not (!has_leader) then () else
                 ignore (retire_owned_group
                   {token = token, status = Unsynchronized.ref NONE,
                    poll_members = fn () => ()}))) ()
            val _ = case retired of Exn.Res () => ()
              | Exn.Exn later => ignore (Exn.capture (fn () =>
                  TextIO.output (TextIO.stdErr,
                    "group launch retirement failed: " ^
                    General.exnMessage later ^ "\n")) ())
          in Exn.reraise error end
    end

  fun share_group {leader, member = Child {group, ...}} =
    if Option.isSome (!group) then
      raise Fail "member token already has a group capability"
    else group := SOME (group_of leader)


  (* Numeric IDs and externally supplied receipts do not prove ownership.
     Keep the old entry as an explicit refusal rather than unsafe fallback. *)
  fun retire_group _ = raise Fail
    "retire_group requires a stable capability; use retire_owned_group"

  fun register_child (token as Child {owner, process, ...})
      {pid, pgid, action, control} =
    if owner <> Posix.ProcEnv.getpid () then ()
    else
      (process := SOME {pid = decimal pid, start_ticks = birth pid,
         pgid = decimal pgid, action = action, control = control};
       publish token)

end
