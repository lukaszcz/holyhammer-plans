structure hhEvalCheckpoint :> hhEvalCheckpoint =
struct

datatype boundary =
    AfterFirstOutcome
  | AfterSecondOutcome
  | AfterStoreCommit
  | AfterCheckpointSync
  | AfterJournalSync
  | AfterCompletionPublish

type counts =
  {candidates : int, documents : int, observations : int,
   source_proofs : int, witnesses : int}

type core =
  {episode : string, ordinal : int, goal : string, measured : bool,
   previous : string option, reset_epoch : IntInf.int,
   model_generation : IntInf.int, committed_generation : IntInf.int,
   committed_digest : string, manifest_digest : string,
   stream_digest : string, measured_digest : string,
   source_order_digest : string, canonical_digest : string,
   model_digest : string, ranking_digest : string,
   storage_id : string, counts : counts,
   identities : (string * string) list,
   journal_prefix_bytes : int, journal_prefix_digest : string}

datatype prepared = Prepared of {core : core, digest : string}
datatype checkpoint = Checkpoint of
  {core : core, digest : string, lines : string list,
   bundle_digest : string}

val schema = "hh-eval-checkpoint-v1"
fun sha1 text =
  let
    val bytes = Byte.stringToBytes text
    val length = Word8Vector.length bytes
    fun input (offset, wanted) =
      let
        val count = Int.min (wanted, length - offset)
        val result = Word8Vector.tabulate
          (count, fn index => Word8Vector.sub (bytes, offset + index))
      in
        (result, offset + count)
      end
  in
    SHA1.sha1String input 0
  end

val digest_text = sha1

fun frame text = Int.toString (String.size text) ^ ":" ^ text
fun encode_list values = String.concat (map frame values)

fun decode_list text =
  let
    val size = String.size text
    fun digits index =
      if index >= size then raise Fail "unterminated checkpoint frame"
      else if String.sub (text, index) = #":" then index
      else if Char.isDigit (String.sub (text, index)) then digits (index + 1)
      else raise Fail "invalid checkpoint frame length"
    fun loop offset result =
      if offset = size then rev result
      else
        let
          val colon = digits offset
          val width = valOf (Int.fromString
            (String.substring (text, offset, colon - offset)))
            handle Option => raise Fail "invalid checkpoint frame length"
          val start = colon + 1
          val stop = start + width
          val _ = if width >= 0 andalso stop <= size then ()
            else raise Fail "truncated checkpoint frame"
        in
          loop stop (String.substring (text, start, width) :: result)
        end
  in
    loop 0 []
  end

fun canonical_identities rows =
  let
    val sorted = Listsort.sort (fn ((left, _), (right, _)) =>
      String.compare (left, right)) rows
    fun check [] = []
      | check [item] = [item]
      | check ((first as (name, _)) ::
          (rest as ((next, _) :: _))) =
          if name = next then raise Fail
            "duplicate evaluation checkpoint identity"
          else first :: check rest
  in
    check sorted
  end

fun nonempty label value = if value = "" then
    raise Fail ("empty evaluation checkpoint " ^ label)
  else value

fun natural_int label (value : int) = if value < 0 then
    raise Fail ("negative evaluation checkpoint " ^ label)
  else value

fun natural_intinf label (value : IntInf.int) = if value < 0 then
    raise Fail ("negative evaluation checkpoint " ^ label)
  else value

fun bool_text true = "1" | bool_text false = "0"
fun parse_bool "1" = true
  | parse_bool "0" = false
  | parse_bool _ = raise Fail "invalid evaluation checkpoint boolean"

fun option_text NONE = [] | option_text (SOME value) = [value]
fun parse_option [] = NONE
  | parse_option [value] = SOME value
  | parse_option _ = raise Fail "invalid evaluation checkpoint option"

fun core_fields (fields : core) =
  let
    val counts = #counts fields
    val identities = canonical_identities (#identities fields)
    val _ = nonempty "episode" (#episode fields)
    val _ = nonempty "goal" (#goal fields)
    val _ = nonempty "committed digest" (#committed_digest fields)
    val _ = nonempty "manifest digest" (#manifest_digest fields)
    val _ = nonempty "stream digest" (#stream_digest fields)
    val _ = nonempty "measured digest" (#measured_digest fields)
    val _ = nonempty "source-order digest" (#source_order_digest fields)
    val _ = nonempty "canonical digest" (#canonical_digest fields)
    val _ = nonempty "model digest" (#model_digest fields)
    val _ = nonempty "ranking digest" (#ranking_digest fields)
    val _ = nonempty "storage identity" (#storage_id fields)
    val _ = nonempty "journal prefix digest"
      (#journal_prefix_digest fields)
    val _ = Option.app (fn value =>
      ignore (nonempty "previous digest" value)) (#previous fields)
    val _ = natural_int "ordinal" (#ordinal fields)
    val _ = natural_intinf "reset epoch" (#reset_epoch fields)
    val _ = natural_intinf "model generation" (#model_generation fields)
    val _ = natural_intinf "committed generation"
      (#committed_generation fields)
    val _ = natural_int "journal prefix" (#journal_prefix_bytes fields)
    val _ = List.app (fn (label, value) =>
      ignore (natural_int label value))
      [("candidate count", #candidates counts),
       ("document count", #documents counts),
       ("observation count", #observations counts),
       ("source-proof count", #source_proofs counts),
       ("witness count", #witnesses counts)]
    val _ = List.app (fn (name, value) =>
      (ignore (nonempty "identity name" name);
       ignore (nonempty "identity value" value))) identities
  in
    [schema, #episode fields, Int.toString (#ordinal fields),
     #goal fields, bool_text (#measured fields),
     encode_list (option_text (#previous fields)),
     IntInf.toString (#reset_epoch fields),
     IntInf.toString (#model_generation fields),
     IntInf.toString (#committed_generation fields),
     #committed_digest fields, #manifest_digest fields,
     #stream_digest fields, #measured_digest fields,
     #source_order_digest fields, #canonical_digest fields,
     #model_digest fields, #ranking_digest fields, #storage_id fields,
     Int.toString (#candidates counts), Int.toString (#documents counts),
     Int.toString (#observations counts), Int.toString (#source_proofs counts),
     Int.toString (#witnesses counts),
     encode_list (List.concat (map (fn (name, value) => [name, value])
       identities)),
     Int.toString (#journal_prefix_bytes fields),
     #journal_prefix_digest fields]
  end

fun prepare core =
  let val digest = sha1 (encode_list (core_fields core))
  in Prepared {core = core, digest = digest} end

fun prepared_digest (Prepared {digest, ...}) = digest

fun bundle_text lines = String.concat (map (fn line => line ^ "\n") lines)

fun seal (Prepared {core, digest = core_digest}) lines =
  let
    val _ = List.app (fn line =>
      if line <> "" andalso not (String.isSubstring "\n" line) andalso
         not (String.isSubstring "\r" line) then () else raise Fail
        "invalid evaluation checkpoint journal line") lines
    val bundle_digest = sha1 (bundle_text lines)
    val digest = sha1 (encode_list [schema, core_digest, bundle_digest])
  in Checkpoint {core = core, digest = digest, lines = lines,
                 bundle_digest = bundle_digest} end

fun checkpoint_core (Checkpoint {core, ...}) = core
fun checkpoint_digest (Checkpoint {digest, ...}) = digest
fun checkpoint_lines (Checkpoint {lines, ...}) = lines
fun checkpoint_bundle_digest (Checkpoint {bundle_digest, ...}) =
  bundle_digest

fun encode (Checkpoint {core, digest, lines, bundle_digest}) = encode_list
  [schema, digest, encode_list (core_fields core), bundle_digest,
   encode_list lines]

fun int_of label text = valOf (Int.fromString text)
  handle Option => raise Fail ("invalid evaluation checkpoint " ^ label)
fun intinf_of label text = valOf (IntInf.fromString text)
  handle Option => raise Fail ("invalid evaluation checkpoint " ^ label)

fun decode_core encoded =
  case decode_list encoded of
      [stored_schema, episode, ordinal, goal, measured, previous,
       reset_epoch, model_generation, committed_generation,
       committed_digest, manifest_digest, stream_digest, measured_digest,
       source_order_digest, canonical_digest, model_digest, ranking_digest,
       storage_id, candidates, documents, observations, source_proofs,
       witnesses, identities, journal_prefix_bytes, journal_prefix_digest] =>
        let
          val _ = if stored_schema = schema then () else raise Fail
            ("unsupported evaluation checkpoint schema " ^ stored_schema)
          fun pairs [] = []
            | pairs (name :: value :: rest) = (name, value) :: pairs rest
            | pairs _ = raise Fail "invalid evaluation checkpoint identities"
        in
          {episode = episode, ordinal = int_of "ordinal" ordinal,
           goal = goal, measured = parse_bool measured,
           previous = parse_option (decode_list previous),
           reset_epoch = intinf_of "reset epoch" reset_epoch,
           model_generation = intinf_of "model generation" model_generation,
           committed_generation = intinf_of "committed generation"
             committed_generation,
           committed_digest = committed_digest,
           manifest_digest = manifest_digest, stream_digest = stream_digest,
           measured_digest = measured_digest,
           source_order_digest = source_order_digest,
           canonical_digest = canonical_digest, model_digest = model_digest,
           ranking_digest = ranking_digest, storage_id = storage_id,
           counts = {candidates = int_of "candidate count" candidates,
             documents = int_of "document count" documents,
             observations = int_of "observation count" observations,
             source_proofs = int_of "source-proof count" source_proofs,
             witnesses = int_of "witness count" witnesses},
           identities = pairs (decode_list identities),
           journal_prefix_bytes = int_of "journal prefix"
             journal_prefix_bytes,
           journal_prefix_digest = journal_prefix_digest} : core
        end
    | _ => raise Fail "invalid evaluation checkpoint core"

fun decode text =
  case decode_list text of
      [stored_schema, digest, encoded_core, bundle_digest, encoded_lines] =>
        let
          val _ = if stored_schema = schema then () else raise Fail
            ("unsupported evaluation checkpoint schema " ^ stored_schema)
          val core = decode_core encoded_core
          val prepared = prepare core
          val checkpoint as Checkpoint fields = seal prepared
            (decode_list encoded_lines)
          val _ = if #bundle_digest fields = bundle_digest then () else
            raise Fail "evaluation checkpoint bundle digest mismatch"
          val _ = if #digest fields = digest then () else
            raise Fail "evaluation checkpoint digest mismatch"
        in checkpoint end
    | _ => raise Fail "invalid evaluation checkpoint encoding"

fun exists path = OS.FileSys.access (path, []) handle OS.SysErr _ => false
fun directory path = case OS.Path.dir path of "" => "." | value => value
fun join left right = OS.Path.concat (left, right)
fun checkpoint_dir root = join root "checkpoints"
fun checkpoint_path root digest = join (checkpoint_dir root)
  (digest ^ ".checkpoint")
fun pointer_path root name = join root name

fun ensure_durable_directory path =
  if exists path then
    if OS.FileSys.isDir path then () else raise Fail
      ("evaluation checkpoint path is not a directory: " ^ path)
  else
    let
      val parent = directory path
      val _ = ensure_durable_directory parent
      val _ = OS.FileSys.mkDir path
        handle error => if exists path andalso OS.FileSys.isDir path then ()
          else raise error
    in
      hhPosixFS.sync_path parent
    end

fun write_atomic target contents validate =
  let
    val _ = ensure_durable_directory (directory target)
    val temporary = hhPosixFS.write_validated_temp
      {target = target, contents = contents, validate = validate}
  in
    hhPosixFS.atomic_publish {temporary = temporary, target = target}
  end

fun read_pointer path =
  if exists path then
    let val values = decode_list (hhPosixFS.read_text path)
    in case values of [stored_schema, digest] =>
         if stored_schema = schema andalso digest <> "" then digest
         else raise Fail "invalid evaluation checkpoint pointer"
       | _ => raise Fail "invalid evaluation checkpoint pointer"
    end
  else raise Fail "missing evaluation checkpoint pointer"

fun publish_pointer root name digest = write_atomic (pointer_path root name)
  (encode_list [schema, digest]) (fn path =>
    if read_pointer path = digest then () else raise Fail
      "evaluation checkpoint pointer validation failed")

fun read_checkpoint root digest =
  let
    val result = decode (hhPosixFS.read_text (checkpoint_path root digest))
  in
    if checkpoint_digest result = digest then result else raise Fail
      "evaluation checkpoint filename mismatch"
  end

fun predecessor {root, checkpoint} =
  Option.map (read_checkpoint root) (#previous (checkpoint_core checkpoint))

fun with_root_lock root action =
  (ensure_durable_directory root;
   hhPosixFS.with_advisory_lock (join root "checkpoint.lock") action)

fun publish_prepared_unlocked {root, checkpoint} =
  let
    val digest = checkpoint_digest checkpoint
    val path = checkpoint_path root digest
    val core = checkpoint_core checkpoint
    val head = if exists (pointer_path root "HEAD") then
        SOME (read_pointer (pointer_path root "HEAD"))
      else NONE
    val pending = if exists (pointer_path root "PENDING") then
        SOME (read_pointer (pointer_path root "PENDING"))
      else NONE
    val _ = if #previous core = head then () else raise Fail
      "evaluation checkpoint does not extend completed head"
    val _ = case pending of
        NONE => ()
      | SOME prior =>
          if SOME prior = head orelse prior = digest then () else raise Fail
            "another evaluation checkpoint is already pending"
    val _ = ensure_durable_directory (checkpoint_dir root)
    val _ = if exists path then
        if encode (read_checkpoint root digest) = encode checkpoint then ()
        else raise Fail "conflicting immutable evaluation checkpoint"
      else write_atomic path (encode checkpoint) (fn temporary =>
        if encode (decode (hhPosixFS.read_text temporary)) = encode checkpoint
        then () else raise Fail "evaluation checkpoint validation failed")
  in
    publish_pointer root "PENDING" digest
  end

fun publish_prepared
    (fields : {root : string, checkpoint : checkpoint}) =
  with_root_lock (#root fields)
  (fn () => publish_prepared_unlocked fields)

fun read_exact_prefix path bytes =
  let
    val text = if exists path then hhPosixFS.read_text path else ""
    val _ = if String.size text >= bytes then () else raise Fail
      "evaluation journal is shorter than its checkpointed prefix"
  in
    (String.substring (text, 0, bytes), text)
  end

fun publish_journal_unlocked {root, path, checkpoint} =
  let
    val core = checkpoint_core checkpoint
    val pending = read_pointer (pointer_path root "PENDING")
    val _ = if pending = checkpoint_digest checkpoint then () else
      raise Fail "evaluation journal publication is not pending"
    val (prefix, current) = read_exact_prefix path (#journal_prefix_bytes core)
    val _ = if sha1 prefix = #journal_prefix_digest core then () else
      raise Fail "evaluation journal prefix digest mismatch"
    val target = prefix ^ bundle_text (checkpoint_lines checkpoint)
    val _ = if current = prefix orelse current = target then () else
      raise Fail "evaluation journal has an uncheckpointed tail"
    val _ = if current = target then ()
      else write_atomic path target (fn temporary =>
        let val actual = hhPosixFS.read_text temporary in
          if actual = target then () else raise Fail
            "evaluation journal bundle validation failed"
        end)
  in
    ()
  end

fun publish_journal
    (fields : {root : string, path : string, checkpoint : checkpoint}) =
  with_root_lock (#root fields)
  (fn () => publish_journal_unlocked fields)

fun validate_journal journal checkpoint =
  let
    val core = checkpoint_core checkpoint
    val target_bytes = #journal_prefix_bytes core +
      String.size (bundle_text (checkpoint_lines checkpoint))
    val text = if exists journal then hhPosixFS.read_text journal else ""
    val prefix = if String.size text >= #journal_prefix_bytes core then
        String.substring (text, 0, #journal_prefix_bytes core)
      else ""
  in
    if String.size text = target_bytes andalso
       sha1 prefix = #journal_prefix_digest core andalso
       sha1 (String.substring (text, #journal_prefix_bytes core,
         target_bytes - #journal_prefix_bytes core)) =
         checkpoint_bundle_digest checkpoint
    then () else raise Fail
      "evaluation journal does not match completed checkpoint"
  end

fun publish_complete_unlocked {root, journal, checkpoint} =
  let
    val digest = checkpoint_digest checkpoint
    val pending = read_pointer (pointer_path root "PENDING")
    val _ = if pending = digest then () else raise Fail
      "evaluation checkpoint completion does not match pending state"
    val _ = validate_journal journal checkpoint
  in
    publish_pointer root "HEAD" digest
  end

fun publish_complete
    (fields : {root : string, journal : string,
               checkpoint : checkpoint}) =
  with_root_lock (#root fields)
  (fn () => publish_complete_unlocked fields)

datatype recovery =
    Empty
  | Complete of checkpoint
  | Pending of {completed : checkpoint option, pending : checkpoint}

fun recover {root, journal} =
  let
    val head = if exists (pointer_path root "HEAD") then
        SOME (read_checkpoint root
          (read_pointer (pointer_path root "HEAD")))
      else NONE
    val pending = if exists (pointer_path root "PENDING") then
        SOME (read_checkpoint root
          (read_pointer (pointer_path root "PENDING")))
      else NONE
    fun validate_chain checkpoint =
      let
        val core = checkpoint_core checkpoint
      in
        case #previous core of
            NONE => if #ordinal core = 0 then () else raise Fail
              "evaluation checkpoint chain has no initial predecessor"
          | SOME previous =>
              let
                val prior = read_checkpoint root previous
                val prior_core = checkpoint_core prior
                val _ = if #episode prior_core = #episode core andalso
                  #ordinal prior_core + 1 = #ordinal core then () else
                    raise Fail "evaluation checkpoint chain is discontinuous"
              in
                validate_chain prior
              end
      end
    val _ = Option.app validate_chain head
    val _ = Option.app validate_chain pending
    fun predecessor checkpoint = #previous (checkpoint_core checkpoint)
    fun matches checkpoint =
      (validate_journal journal checkpoint; true) handle Fail _ => false
    fun prefix_matches checkpoint =
      let
        val core = checkpoint_core checkpoint
        val text = if exists journal then hhPosixFS.read_text journal else ""
      in
        String.size text = #journal_prefix_bytes core andalso
        sha1 text = #journal_prefix_digest core
      end
  in
    case (head, pending) of
        (NONE, NONE) => Empty
      | (SOME completed, NONE) =>
          if matches completed then Complete completed else raise Fail
            "evaluation journal does not match completed checkpoint"
      | (NONE, SOME next) =>
          if predecessor next = NONE andalso
             (prefix_matches next orelse matches next) then
            Pending {completed = NONE, pending = next}
          else raise Fail "evaluation pending checkpoint has no predecessor"
      | (SOME completed, SOME next) =>
          if checkpoint_digest completed = checkpoint_digest next then
            if matches completed then Complete completed else raise Fail
              "evaluation journal does not match completed checkpoint"
          else if predecessor next = SOME (checkpoint_digest completed) then
            if matches completed orelse prefix_matches next orelse
               matches next then
              Pending {completed = SOME completed, pending = next}
            else raise Fail
              "evaluation journal matches neither checkpoint boundary"
          else raise Fail "evaluation checkpoint chain mismatch"
  end

fun summary checkpoint =
  let val core = checkpoint_core checkpoint in
    String.concat
      [#episode core, ":", Int.toString (#ordinal core), ":",
       IntInf.toString (#model_generation core), ":",
       IntInf.toString (#committed_generation core), ":",
       checkpoint_digest checkpoint]
  end

end
