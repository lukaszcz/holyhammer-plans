(* Exercise restored process state in isolation: the callback runs with the
   same PID, simulating PID reuse by a saved heap. *)
structure Task18RedirectSelftest =
struct
open testutils
val root = valOf (OS.Process.getEnv "HH18_REPL_TEST_DIR")
val file = OS.Path.concat (root,"redirect-output")
val marker = OS.Path.concat (root,"redirect-marker")
val original = Posix.IO.dup Posix.FileSys.stdout
val _ = smlRedirect.push_output_file {name=file,append=false}
val sentinel = Posix.FileSys.createf
  (marker,Posix.FileSys.O_WRONLY,Posix.FileSys.O.trunc,
   Posix.FileSys.S.flags [Posix.FileSys.S.irusr,Posix.FileSys.S.iwusr])
val _ = MLHeapLifecycle.load (fn () => ())
val empty = not (smlRedirect.pop_output_file ())
val wrote = ((ignore (Posix.IO.writeVec
  (sentinel,Word8VectorSlice.full (Byte.stringToBytes "ok"))); true)
  handle _ => false)
val _ = Posix.IO.dup2 {old=original,new=Posix.FileSys.stdout}
(* Return the simulated heap load to the process stdout before testing fork. *)
val _ = MLHeapLifecycle.load (fn () => ())
val _ = Posix.IO.close sentinel
val _ = Posix.IO.close original
val _ = tprint "redirect clears inherited heap descriptors even with same PID"
val _ = if empty andalso wrote then OK () else die "redirect process state"

(* Unlike a heap, fork inherits live descriptors.  Its child must retain the
   redirection stack and restore stdout when popping the active entry. *)
val _ = smlRedirect.push_output_file {name=file,append=false}
val {infd,outfd}=Posix.IO.pipe ()
val pid = case Posix.Process.fork () of SOME pid => pid
  | NONE => (Posix.IO.close infd;
      let val empty = not (smlRedirect.pop_output_file ())
          val bytes = Byte.stringToBytes (if empty then "ok" else "bad")
          val _ = Posix.IO.writeVec (outfd,Word8VectorSlice.full bytes)
          val _ = Posix.IO.close outfd
      in Posix.Process.exece ("/bin/true",["/bin/true"],[]) end)
val _ = Posix.IO.close outfd
val result = Byte.bytesToString (Posix.IO.readVec (infd,3))
val _ = Posix.IO.close infd
val (_,status)=Posix.Process.waitpid (Posix.Process.W_CHILD pid,[])
val _ = ignore (smlRedirect.pop_output_file ())
val _ = tprint "fork retains active redirection stack"
val _ = if result="ok" andalso status=Posix.Process.W_EXITED then OK ()
        else die "redirect process state"
end
