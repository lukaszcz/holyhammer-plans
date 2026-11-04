structure eval_restart_process =
struct

(* Both required installed theories are loaded in the exported worker.
   Every transported revision and theorem identity is checked afterwards. *)
val installed_list_fixture = listTheory.APPEND

fun required name = case OS.Process.getEnv name of
    SOME value => value
  | NONE => raise Fail ("missing " ^ name)

fun intinf name = valOf (IntInf.fromString (required name))
  handle Option => raise Fail ("invalid " ^ name)

fun write path text =
  let
    val output = TextIO.openOut path
    val result = Exn.capture (fn () => TextIO.output (output, text)) ()
    val closed = Exn.capture TextIO.closeOut output
  in
    case (result, closed) of
        (Exn.Res (), Exn.Res ()) => ()
      | (Exn.Exn error, _) => Exn.reraise error
      | (_, Exn.Exn error) => Exn.reraise error
  end

fun checkpoint root journal =
  let
    val prefix = if OS.FileSys.access (journal, []) then
        hhPosixFS.read_text journal
      else ""
    val repeated = fn character =>
      String.implode (List.tabulate (40, fn _ => character))
    val prepared = hhEvalCheckpoint.prepare
      {episode = required "HHEVAL_EPISODE", ordinal = 0,
       goal = required "HHEVAL_GOAL", measured = true, previous = NONE,
       reset_epoch = intinf "HHEVAL_EPOCH", model_generation = 1,
       committed_generation = 1, committed_digest = repeated #"a",
       manifest_digest = repeated #"b", stream_digest = repeated #"c",
       measured_digest = repeated #"d",
       source_order_digest = repeated #"e",
       canonical_digest = repeated #"1", model_digest = repeated #"2",
       ranking_digest = repeated #"3", storage_id = "process-store",
       counts = {candidates = 1, documents = 1, observations = 1,
         source_proofs = 0, witnesses = 1},
       identities = [("schema", "process-v1")],
       journal_prefix_bytes = String.size prefix,
       journal_prefix_digest = hhEvalCheckpoint.digest_text prefix}
  in
    hhEvalCheckpoint.seal prepared ["process-static", "process-incremental"]
  end

fun lowlevel_main () =
  let
    val root = required "HHEVAL_CHECKPOINT_ROOT"
    val journal = required "HHEVAL_JOURNAL"
    val output = required "HHEVAL_OUTPUT"
    val action = required "HHEVAL_ACTION"
    val item = checkpoint root journal
  in
    if action = "prepare" then
      (hhEvalCheckpoint.publish_prepared {root = root, checkpoint = item};
       write output "prepared\n";
       Posix.Process.exit 0w28)
    else if action = "journal" then
      (hhEvalCheckpoint.publish_prepared {root = root, checkpoint = item};
       hhEvalCheckpoint.publish_journal
         {root = root, path = journal, checkpoint = item};
       write output "journal\n";
       Posix.Process.exit 0w29)
    else if action = "resume" then
      (case hhEvalCheckpoint.recover {root = root, journal = journal} of
           hhEvalCheckpoint.Pending {pending, ...} =>
             (hhEvalCheckpoint.publish_journal
                {root = root, path = journal, checkpoint = pending};
              hhEvalCheckpoint.publish_complete
                {root = root, journal = journal, checkpoint = pending};
              write output (hhEvalCheckpoint.summary pending ^ "\n"))
         | hhEvalCheckpoint.Complete completed =>
             write output (hhEvalCheckpoint.summary completed ^ "\n")
         | hhEvalCheckpoint.Empty => raise Fail "no checkpoint to resume")
    else raise Fail ("unknown HHEVAL_ACTION " ^ action)
  end

fun failed status error =
  (TextIO.output (TextIO.stdErr,
     "TASK28 worker: " ^ Feedback.exn_to_string error ^ "\n");
   TextIO.flushOut TextIO.stdErr;
   Posix.Process.exit status)

fun main () = case OS.Process.getEnv "HHEVAL_PRODUCTION_REQUEST" of
    NONE => (lowlevel_main () handle error => failed 0w1 error)
  | SOME path =>
      (hhEvalRestartFixture.run_request
        {path = path, digest = required "HHEVAL_PRODUCTION_DIGEST"}
       handle error => failed 0w98 error)

end
