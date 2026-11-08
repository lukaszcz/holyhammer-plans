(* Private POSIX boundary. Caller serializes all access to a trusted path in
   an existing, durably established local directory. No discovery or mkdir.
   A returned byte string is not a decoded/authorized learned delta. *)
signature hhDeltaIO =
sig
  datatype cause = Io of string | Format of string | Unsupported of string
                 | Limit of string | Interrupted
  type error = {stage : string, cause : cause,
                owned_temporary : string option, cleanup_error : cause option}
  datatype save_result = Saved of {bytes : int}
                       | NotPublished of error
                       | PublishedUncertain of error
  datatype load_result = Missing | Loaded of string | LoadError of error

  val wire_limit : int
  (* max_bytes must be in [0,wire_limit]. Reads are regular-file-only and
     bounded even if a file grows after fstat. Only ENOENT means Missing.
     A final symlink is followed; caller trusts the entire path. *)
  val load : {path : string, max_bytes : int} -> load_result
  (* bytes is an immutable, completely encoded snapshot. validate checks the
     bounded read-back's framing AND structure; NONE means valid. A validator
     exception is a transactional Format failure (interrupts stay distinct).
     Saved requires file fsync, rename, parent fsync AND successful closes.
     PublishedUncertain never rolls back. Cleanup removes only our own temp;
     its path is returned iff removal failed; cleanup_error reports the first
     failed cleanup action, including descriptor close. Async interruption is
     masked
     through rename, phase tracking, directory sync and classification. A
     pending interrupt can prevent receipt even after durable success. Save
     rejects a final symlink, even when it points to a regular file. *)
  (* Completion executes masked, after classification, including on failure.
     The outcome is retained even if completion raises, with its exception in
     completion_error. Callers must mask around the whole call and handoff if
     they need to consume the returned result before a pending async
     interrupt. *)
  val save_with_completion :
    {path : string, bytes : string, validate : string -> cause option} ->
    (save_result -> unit) ->
    {outcome : save_result, completion_error : exn option}
  val save : {path : string, bytes : string,
              validate : string -> cause option} -> save_result
end

(* Test-only seam; production has no mutable injection controls. Checkpoints
   name the operation about to run, except after-rename and complete, which
   follow successful rename and directory close respectively. Writes must
   obey POSIX write semantics; a test can force partial/zero/error writes.
   Stages: input, target.stat, create, write, close-write,
   file-sync.open/.sync/.close,
   read-back.open/.stat/.read/.close, validate, before-rename, rename,
   after-rename, directory.open/.sync/.close, complete, cleanup;
   load uses read.open/.stat/.read/.close. *)
(* hhDeltaIOFn's argument has:
     val checkpoint : string -> unit
     val write : Posix.IO.file_desc * Word8VectorSlice.slice -> int *)
