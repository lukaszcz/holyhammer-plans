(* Test the documented first-command startup and normal interactive replay in
   fresh public REPL processes. The parent is the HOL selftest harness; its
   children receive generated commands, not a piped source file. *)
structure Task18PublicReplSelftest =
struct
open testutils
val failures = ref ([] : string list)
fun check label passed =
  (tprint ("public REPL lifecycle: " ^ label); if passed then OK ()
   else (print "FAILED\n"; failures:=label :: !failures))
fun env name = case OS.Process.getEnv name of SOME value => value
  | NONE => raise Fail (name ^ " required")
val stage=env "HH18_REPL_TEST_DIR"
val launcher=env "HH18_REPL_LAUNCHER"
val heap=env "HH18_REPL_HEAP"
val source=env "HH18_REPL_MODULES"
val files=OS.Path.concat (stage,"files")
val state=OS.Path.concat (files,"state")
fun quote value = "\"" ^ String.translate (fn #"\\" => "\\\\"
    | #"\"" => "\\\"" | #"\n" => "\\n" | c => str c) value ^ "\""
fun write path value = let val file=TextIO.openOut path
  in TextIO.output (file,value); TextIO.closeOut file end
fun read path = let val file=TextIO.openIn path
  val text=TextIO.inputAll file val _=TextIO.closeIn file in text end
fun has text sub = String.isSubstring sub text
val proof_file=OS.Path.concat (stage,"proofs.sml")
val _ = write proof_file "val _ = Theory.save_thm (\"saved\", TRUTH);\n"
val bad_file=OS.Path.concat (stage,"bad-proof.sml")
val _ = write bad_file "val _ = raise Fail \"expected QUse failure\";\n"
val _ = write (state ^ ".bad") "not a valid learned delta\n"
val begin_command =
  "val _ = if holyHammer.hh_learning_start () then " ^
  "print \"HH18_OK:scheduled\\n\" else print \"HH18_FAIL:schedule\\n\";\n"
val recorder_command =
  "val _ = if Option.isSome (holyHammer.hh_learning_recorder ()) then " ^
  "print \"HH18_OK:startup\\n\" else " ^
  "print (\"HH18_FAIL:startup:\" ^ " ^
  "Option.getOpt (holyHammer.hh_learning_start_error (),\"unknown\") ^ " ^
  "\"\\n\");\n"
val theory_command = "val _ = Theory.new_theory \"Task18Public\";\n"
val proof_command = "val _ = QUse.use " ^ quote proof_file ^ ";\n"
val path_command = "val _ = loadPath := " ^ quote source ^ " :: !loadPath;\n"
val bridge_command = "val _ = load \"bridge\";\n"
val common = begin_command ^ recorder_command ^ theory_command ^ proof_command
val finish = "val _ = print \"HH18_END\\n\";\n"
fun control call =
  "val _ = if holyHammer.hh_learning_after_command (fn () => (" ^ call ^
  ") handle error => (print (\"HH18_ERROR:\" ^ General.exnMessage error ^ " ^
  "\"\\n\"); (case PolyML.Exception.exceptionLocation error of " ^
  "NONE => print \"HH18_DIAG:original-location:NONE\\n\" | " ^
  "SOME {file,startLine,...} => print (\"HH18_DIAG:original-location:\" ^ " ^
  "file ^ \":\" ^ FixedInt.toString startLine ^ \"\\n\")); " ^
  "raise error)) then () else print \"HH18_FAIL:control\\n\";\n"
fun public_call name = control ("Task18PublicBridge." ^ name ^ " ()")
fun write_all fd bytes = let
  val count=Word8Vector.length bytes
  fun go offset = if offset=count then () else let
    val slice=Word8VectorSlice.slice (bytes,offset,NONE)
    val written=Posix.IO.writeVec (fd,slice)
    val _ = if written>0 then () else raise Fail "zero write to REPL"
    in go (offset+written) end
  in go 0 end
(* Own every descriptor and child until it has been closed or reaped.  Mask
   interrupts during acquisition and cleanup; the command body remains
   interruptible and any failure kills and reaps the child. *)
fun with_repl program environment log action =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts (fn _ => let
    val descriptors = ref ([] : Posix.FileSys.file_desc list)
    val child = ref (NONE : Posix.Process.pid option)
    fun own fd = (descriptors := fd :: !descriptors; fd)
    fun close fd = (Posix.IO.close fd handle _ => ())
    fun cleanup () =
      (app close (!descriptors);
       case !child of NONE => () | SOME pid =>
         ((case Posix.Process.waitpid_nh (Posix.Process.W_CHILD pid,[]) of
             SOME _ => ()
           | NONE =>
               ((Posix.Process.kill
                   (Posix.Process.K_PROC pid,Posix.Signal.kill)
                 handle OS.SysErr _ => ());
                ignore (Posix.Process.waitpid (Posix.Process.W_CHILD pid,[]))))
          handle OS.SysErr _ => ()))
    fun run () = let
      val out=TextIO.openOut log
      val _=TextIO.closeOut out
      val output=own (Posix.FileSys.openf
        (log,Posix.FileSys.O_WRONLY,Posix.FileSys.O.flags []))
      val {infd,outfd}=Posix.IO.pipe ()
      val _=own infd
      val _=own outfd
      val pid=case Posix.Process.fork () of SOME id => (child:=SOME id; id)
        | NONE => ((Posix.IO.close outfd;
           Posix.IO.dup2 {old=infd,new=Posix.FileSys.stdin}; Posix.IO.close infd;
           Posix.IO.dup2 {old=output,new=Posix.FileSys.stdout};
           Posix.IO.dup2 {old=output,new=Posix.FileSys.stderr};
           Posix.IO.close output;
           Posix.Process.exece (program,[program,heap],environment))
           handle _ =>
             (Posix.Process.exece
                ("/bin/sh",["/bin/sh","-c","exit 127"],[])
              handle _ =>
                (Posix.Process.kill
                   (Posix.Process.K_PROC (Posix.ProcEnv.getpid ()),
                    Posix.Signal.kill);
                 raise Fail "child termination returned")))
      val _=close output
      val _=close infd
      (* Remove closed descriptors so cleanup cannot close a reused number. *)
      val _=descriptors := [outfd]
      fun close_output () =
        (Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
          (fn _ => (close outfd; descriptors := [])))
      val result=Thread_Attributes.with_attributes
        Thread_Attributes.private_interrupts
        (fn _ => action (pid,outfd,close_output))
      (* action reaps normally; on timeout it leaves the child to cleanup. *)
      in result end
    val result=Exn.capture run ()
    val _=cleanup ()
    in Exn.release result end)

fun wait_child pid seconds = let
  fun loop 0 = NONE
    | loop n = case Posix.Process.waitpid_nh (Posix.Process.W_CHILD pid,[]) of
        SOME (_,status) => SOME status
      | NONE => (OS.Process.sleep (Time.fromMilliseconds 100); loop (n-1))
  in loop (seconds * 10) end

val _ = let
  val seen = ref (NONE : Posix.Process.pid option)
  val log = OS.Path.concat (stage,"cleanup-check.log")
  val result = Exn.capture
    (fn () => with_repl (OS.Path.concat (stage,"linger.sh"))
       (Posix.ProcEnv.environ ()) log
       (fn (pid,_,_) => (seen := SOME pid; raise Fail "test cleanup"))) ()
  val reaped = case !seen of NONE => false | SOME pid =>
    ((ignore (Posix.Process.waitpid_nh (Posix.Process.W_CHILD pid,[])); false)
      handle OS.SysErr _ => true)
  in check "child is reaped on parent failure"
    (reaped andalso (case result of Exn.Exn _ => true | _ => false)) end

val _ = let
  val seen = ref (NONE : Posix.Process.pid option)
  val log = OS.Path.concat (stage,"exec-failure-check.log")
  val status = with_repl (OS.Path.concat (stage,"missing-executable"))
    (Posix.ProcEnv.environ ()) log (fn (pid,_,close_output) =>
      (seen := SOME pid; close_output (); wait_child pid 5))
  val reaped = case !seen of NONE => false | SOME pid =>
    ((ignore (Posix.Process.waitpid_nh (Posix.Process.W_CHILD pid,[])); false)
      handle OS.SysErr _ => true)
  in check "failed child exec exits and is reaped"
    (reaped andalso status=SOME (Posix.Process.W_EXITSTATUS 0w127)) end

fun run_with program name path commands expected =
  if Option.isSome (OS.Process.getEnv "HH18_REPL_ONLY") andalso
     OS.Process.getEnv "HH18_REPL_ONLY" <> SOME name andalso
     not (OS.Process.getEnv "HH18_REPL_ONLY" = SOME "prover" andalso
       (name = "real prover and checked learning" orelse
        name = "checked proof survives REPL restart")) andalso
     not (OS.Process.getEnv "HH18_REPL_ONLY" = SOME "import" andalso
       (name = "first-clean startup, observe and save" orelse
        name = "observed import revokes old authority")) andalso
     not (OS.Process.getEnv "HH18_REPL_ONLY" = SOME "inactive" andalso
       (name = "first-clean startup, observe and save" orelse
        name = "initially inactive evidence restores on exact context"))
     then () else let
  val log=OS.Path.concat (stage,name ^ ".log")
  val timeout = if name="independent methods never read state" then 20 else 120
  val variable="HH18_PUBLIC_STATE=" ^ path
  val environment=variable :: List.filter
    (fn entry => not (String.isPrefix "HH18_PUBLIC_STATE=" entry))
    (Posix.ProcEnv.environ ())
  val status = with_repl program environment log (fn (pid,output,close_output) => let
    val _=write_all output (Byte.stringToBytes (commands ^ finish))
    val _=close_output ()
    in wait_child pid timeout end)
  val text=read log
  val passed=(case status of SOME Posix.Process.W_EXITED => true | _ => false)
    andalso has text "HH18_END" andalso not (has text "HH18_FAIL:") andalso
    List.all (fn marker => has text ("HH18_OK:" ^ marker)) expected
  val _=if passed then () else print ("\n" ^ text ^ "\n")
  in check name passed end
fun run name path commands expected =
  run_with launcher name path commands expected
fun workflow prefix commands = common ^ prefix ^ path_command ^ bridge_command ^
  commands
fun kill_volatile () = if not (OS.FileSys.access (state,[])) then
  check "killed volatile reset preserves prior saved file" false else let
  val prior=read state
  val log=OS.Path.concat (stage,"killed.log")
  val environment=("HH18_PUBLIC_STATE=" ^ state) :: List.filter
    (fn entry => not (String.isPrefix "HH18_PUBLIC_STATE=" entry))
    (Posix.ProcEnv.environ ())
  val commands=workflow "" (public_call "read_writer" ^
                             public_call "wait_after_reset")
  val (ready,killed)=with_repl launcher environment log (fn (pid,output,close_output) => let
    val _=write_all output (Byte.stringToBytes commands)
    val _=close_output ()
    fun wait 0 = false
      | wait n = if has (read log) "HH18_READY:volatile-reset" then true
        else (OS.Process.sleep (Time.fromMilliseconds 100); wait (n-1))
    val ready=wait 300
    val _=(Posix.Process.kill (Posix.Process.K_PROC pid,Posix.Signal.kill)
           handle OS.SysErr _ => ())
    val killed=case wait_child pid 5 of
        SOME (Posix.Process.W_SIGNALED signal) => signal=Posix.Signal.kill
      | _ => false
    in (ready,killed) end)
  val _=if ready andalso killed then () else print ("\n" ^ read log ^ "\n")
  in check "killed volatile reset preserves prior saved file"
       (ready andalso killed andalso read state=prior) end
val skip = "val _ = let val n = hhNBData.capture_count () " ^
  "val p = valOf (OS.Process.getEnv \"HH18_PUBLIC_STATE\") " ^
  "val r = holyHammer.hh_learning_load {path=p,recorder=NONE," ^
  "methods=[\"knn\",\"mepo\"]} " ^
  "val s = holyHammer.select_current ([],boolSyntax.T) " ^
  "[(\"knn\",8),(\"mepo\",8)] " ^
  "val _ = holyHammer.selection_rankings s " ^
  "in if (case r of holyHammer.LearningSkipped => true | _ => false) " ^
  "andalso hhNBData.capture_count ()=n " ^
  "then print \"HH18_OK:skip-independent\\n\" " ^
  "else print \"HH18_FAIL:skip-independent\\n\" end;\n"
val _ = run "independent methods never read state"
  (OS.Path.concat (files,"unread")) skip ["skip-independent"]
val _ = run "first-clean startup, observe and save" state
  (workflow "" (public_call "seed" ^ public_call "record_writer"))
  ["scheduled","startup","accepted-is-memory-only","durable-save"]
val _ = run "fresh REPL restore and duplicate" state
  (workflow "" (public_call "read_writer" ^ public_call "duplicate" ^
                 public_call "reload" ^ public_call "malformed" ^
                 public_call "missing"))
  ["startup","load-counts","fresh-restart-parity",
   "duplicate-after-restart","serialized-reload-fences-prior-capture",
   "malformed-preserves-memory-and-file",
   "missing-preserves-memory"]
val _ = run "changed and restored context reprojects learning" state
  (workflow "" (public_call "read_writer" ^ public_call "remember_context" ^
     "val _ = Theory.new_constant (\"task18_change\", Type.bool);\n" ^
     public_call "inactive_context" ^
     "val _ = Task18PublicBridge.restore_context ();\n" ^
     public_call "restored_context"))
  ["fresh-restart-parity","context-remembered","changed-context-is-inactive",
   "exact-context-restores-learning"]
val _ = run "initially inactive evidence restores on exact context" state
  (workflow "" (public_call "remember_context" ^
     "val _ = Theory.new_constant (\"task18_initial_change\", Type.bool);\n" ^
     public_call "initial_inactive" ^ public_call "seed_alternate" ^
     "val _ = Task18PublicBridge.restore_context ();\n" ^
     public_call "initially_inactive_restored"))
  ["context-remembered","load-counts","alternate-group-authorized",
   "initially-inactive-restores","both-groups-retained"]
val _ = run "observed import revokes old authority" state
  (workflow "" (public_call "read_writer" ^ public_call "remember_witness" ^
     "val _ = load \"gcdTheory\";\n" ^ public_call "after_import" ^
     "val _ = Theory.delete_binding \"saved\";\n" ^
     "val _ = Theory.save_thm (\"saved\", arithmeticTheory.ADD1);\n" ^
     public_call "recreated_binding"))
  ["pre-import-authority","import-revokes-and-recaptures-authority",
   "recreated-binding-remains-inactive"]
val _ = run "changed replay retains inactive evidence" state
  (workflow "val _ = Theory.save_thm (\"changed\", TRUTH);\n"
    (public_call "changed")) ["load-counts","changed-lineage-inactive"]
val _ = if Option.isSome (OS.Process.getEnv "HH18_REPL_ONLY") then ()
        else kill_volatile ()
val _ = run "killed update restores prior save" state
  (workflow "" (public_call "read_writer")) ["fresh-restart-parity"]
val read_only = Posix.FileSys.S.flags
  [Posix.FileSys.S.irusr,Posix.FileSys.S.ixusr,Posix.FileSys.S.irgrp,
   Posix.FileSys.S.ixgrp,Posix.FileSys.S.iroth,Posix.FileSys.S.ixoth]
val writable = Posix.FileSys.S.flags
  [Posix.FileSys.S.irusr,Posix.FileSys.S.iwusr,Posix.FileSys.S.ixusr,
   Posix.FileSys.S.irgrp,Posix.FileSys.S.ixgrp,Posix.FileSys.S.iroth,
   Posix.FileSys.S.ixoth]
val _ = Posix.FileSys.chmod (files,read_only)
val _ = run "read-only owner cannot acknowledge save" state
  (workflow "" (public_call "read_writer" ^ public_call "readonly"))
  ["startup","fresh-restart-parity","read-only-save-rejected"]
val _ = Posix.FileSys.chmod (files,writable)
val _ = run "unsaved reset is volatile" state
  (workflow "" (public_call "read_writer" ^
    control "Task18PublicBridge.reset false"))
  ["fresh-restart-parity","volatile-reset-and-epoch-fence"]
val _ = run "unsaved reset restores prior save" state
  (workflow "" (public_call "read_writer")) ["fresh-restart-parity"]
val _ = run "explicit reset and save" state
  (workflow "" (public_call "read_writer" ^
    control "Task18PublicBridge.reset true"))
  ["volatile-reset-and-epoch-fence","durable-save"]
val _ = run "saved reset persists" state (workflow "" (public_call "empty"))
  ["durable-empty-restart"]
val prover_state=OS.Path.concat (files,"prover")
val prover_command="val _ = Task18PublicBridge.prover ();\n"
val _ = run "real prover and checked learning" prover_state
  (workflow "" (public_call "seed" ^ prover_command ^
                 public_call "learn_prover" ^ public_call "prover_save"))
  ["runtime-scratch","real-e-available","real-uncached-e-theorem",
   "kernel-replay-without-implicit-learning","explicit-checked-proof-learned",
   "durable-save"]
val _ = run "checked proof survives REPL restart" prover_state
  (workflow "" (prover_command ^ public_call "prover_read")) ["checked-proof-restart"]

(* A previous user command cannot be erased by rebinding or by attempting
   start later. A failed request must not publish a recorder. *)
val reject = "val _ = if holyHammer.hh_learning_start () then " ^
  "print \"HH18_FAIL:late-start\\n\" else " ^
  "print \"HH18_OK:late-start-rejected\\n\";\n" ^
  "val _ = if Option.isSome (holyHammer.hh_learning_recorder ()) then " ^
  "print \"HH18_FAIL:recorder\\n\" else print \"HH18_OK:no-recorder\\n\";\n"
val _ = run "pre-start namespace activity fails closed" state
  ("val task18_early = TRUTH;\nval task18_early = TRUTH;\n" ^ reject)
  ["late-start-rejected","no-recorder"]
val no_recorder =
  "val _ = if Option.isSome (holyHammer.hh_learning_recorder ()) orelse " ^
  "not (Option.isSome (holyHammer.hh_learning_start_error ())) then " ^
  "print \"HH18_FAIL:bad-bootstrap-accepted\\n\" else " ^
  "print \"HH18_OK:bad-bootstrap-rejected\\n\";\n"
val slot_mutation =
  "val _ = let val s = Context.Data.new {name=\"hh18-before-start\", " ^
  "empty=0, pp=Int.toString} val _ = Context.Data.write s 1 " ^
  "in ignore (holyHammer.hh_learning_start ()) end;\n"
val _ = run "pre-start Context slot mutation fails closed" state
  (slot_mutation ^ no_recorder) ["bad-bootstrap-rejected"]
val theory_mutation =
  "val _ = (Thm.setCT \"task18_untrusted\"; " ^
  "ignore (holyHammer.hh_learning_start ()));\n"
val _ = run "pre-start current-theory mutation fails closed" state
  (theory_mutation ^ no_recorder) ["bad-bootstrap-rejected"]
val _ = run_with (OS.Path.concat (stage,"untrusted-repl.sh"))
  "missing trusted prelude checkpoint fails closed" state
  (begin_command ^ no_recorder) ["scheduled","bad-bootstrap-rejected"]
val bad_control =
  "val task18_forbidden = (ignore (holyHammer.hh_learning_after_command " ^
  "(fn () => print \"HH18_FAIL:mutating-control-ran\\n\")); 1);\n" ^
  "val _ = if holyHammer.hh_learning_after_command " ^
  "(fn () => print \"HH18_FAIL:dirty-control-ran\\n\") then " ^
  "print \"HH18_FAIL:dirty-control-accepted\\n\" else " ^
  "print \"HH18_OK:dirty-control-rejected\\n\";\n"
val _ = run "control command with mutation revokes authority" state
  (workflow "" bad_control) ["startup","dirty-control-rejected"]
val failed_control =
  "val _ = if holyHammer.hh_learning_after_command " ^
  "(fn () => raise Fail \"expected-control-failure\") then () else " ^
  "print \"HH18_FAIL:failure-control-not-queued\\n\";\n" ^
  "val _ = if holyHammer.hh_learning_after_command (fn () => ()) then " ^
  "print \"HH18_FAIL:failed-control-accepted\\n\" else " ^
  "print \"HH18_OK:failed-control-rejected\\n\";\n"
val _ = run "failed control callback revokes authority" state
  (workflow "" failed_control) ["startup","failed-control-rejected"]
fun caught_file file =
  "val _ = (QUse.use " ^ quote file ^ " handle _ => ());\n" ^
  "val _ = if holyHammer.hh_learning_after_command (fn () => ()) then " ^
  "print \"HH18_FAIL:quse-not-revoked\\n\" else " ^
  "print \"HH18_OK:quse-revoked\\n\";\n"
val _ = run "caught QUse execution error revokes authority" state
  (workflow "" (caught_file bad_file)) ["startup","quse-revoked"]
val _ = run "caught QUse open error revokes authority" state
  (workflow "" (caught_file (OS.Path.concat (stage,"absent.sml"))))
  ["startup","quse-revoked"]
val _ = if null (!failures) then () else
  (print ("Public REPL failures: " ^ String.concatWith ", " (rev (!failures)) ^
          "\n"); OS.Process.exit OS.Process.failure)
end
