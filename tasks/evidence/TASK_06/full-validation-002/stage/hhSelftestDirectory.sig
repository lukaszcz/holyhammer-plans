signature hhSelftestDirectory =
sig
  val repository_directory : string
  val start : unit -> unit -> unit
  val with_directory : (unit -> 'a) -> 'a

  (* Allocate before fork. The parent retains this token until its helper
     leader and complete process group are reaped, then releases it. *)
  type child_output
  val allocate_child : unit -> child_output
  (* Register the caller's token before allocation/publication I/O. This
     interruption-deferred callback only stamps raw refs; keep the token for
     cleanup/retry even if this call raises. Existing allocate_child callers
     retain the compatibility entry above. *)
  val allocate_child_owned : (child_output -> unit) -> child_output
  val child_directory : child_output -> string
  val child_environment : child_output -> string list
  (* Only raw resource registration belongs in this interruption-deferred
     fork callback; child loading, I/O and all waiting stay interruptible. *)
  val fork_child : (Posix.Process.pid -> unit) ->
    (unit -> unit) -> Posix.Process.pid
  (* The callback only stamps raw refs. Reaping and its receipt are one tiny
     nonblocking ownership mutation; draining/waits remain interruptible. *)
  val poll_child : Posix.Process.pid ->
    (Posix.Process.exit_status -> unit) -> Posix.Process.exit_status option
  val drain_child : Posix.Process.pid ->
    (Posix.Process.exit_status -> unit) -> Time.time ->
    Posix.Process.exit_status option
  (* Own exactly one exec'd leader.  [started] runs in the parent and must
     not reap it.  Normal waiting is interruptible; failures kill/drain that
     unreaped leader within two seconds before filesystem [cleanup].
     Cleanup errors are reported without replacing an original exception.
     This does not create or retire a process group. *)
  val supervised_exec :
    {command : string * string list * string list, timeout : Time.time,
     label : string, started : Posix.Process.pid -> unit,
     cleanup : unit -> unit} -> Posix.Process.exit_status
  (* The token owns a stable Linux process-group descriptor. Acquire before
     reaping, retain through all group operations, and close after full reap.
     Saved/exported capabilities fail closed even if creator IDs are reused.
     This test adapter requires Linux 6.9+ and libc pidfd_send_signal. *)
  val fork_group : child_output -> (Posix.Process.pid -> unit) ->
    (unit -> unit) -> Posix.Process.pid
  val share_group : {leader : child_output, member : child_output} -> unit
  val group_signal : child_output -> Posix.Signal.signal -> bool
  val group_gone : child_output -> bool
  val retire_owned_group :
    {token : child_output,
     status : Posix.Process.exit_status option Unsynchronized.ref,
     poll_members : unit -> unit} ->
    {status : Posix.Process.exit_status,
     term_survived : bool, escalated : bool}
  (* Compatibility entry fails closed: a numeric PID with an external wait
     receipt cannot establish a retained process-group identity. *)
  val retire_group :
    {pid : Posix.Process.pid,
     status : Posix.Process.exit_status option Unsynchronized.ref,
     poll_members : unit -> unit} ->
    {status : Posix.Process.exit_status,
     term_survived : bool, escalated : bool}
  val register_child : child_output ->
    {pid : Posix.Process.pid, pgid : Posix.Process.pid,
     action : string, control : string} -> unit
  val release_child : child_output -> unit

  (* Borrow the parent's declared output only after executable/module loading
     from the repository. This restores Context/cwd but never deletes the
     parent's tree, including nested tokens sharing the outer helper group. *)
  val with_child_directory : (unit -> 'a) -> 'a
end
