structure hhLearnStore :> hhLearnStore =
struct

val ERR = Feedback.mk_HOL_ERR "hhLearnStore"
exception ReplayCallbackFailure of exn
exception CommitCancelled
val work_quantum = 1024
val schema_version = 2
val readable_schema_versions = [1, 2]
val initial_digest = String.implode (List.tabulate (40, fn _ => #"0"))

fun sha1_with_checkpoint checkpoint text =
  let
    val _ = checkpoint ()
    val size = String.size text
    fun read (offset, wanted) =
      let
        val count = Int.min (wanted, size - offset)
        val chunk = Word8Vector.tabulate (count, fn index =>
          let val absolute = offset + index
              val _ = if absolute mod work_quantum = 0
                then checkpoint () else ()
          in Byte.charToByte (String.sub (text, absolute)) end)
      in (chunk, offset + count) end
    val result = SHA1.sha1String read 0
    val _ = checkpoint ()
  in result end

fun sha1 text = sha1_with_checkpoint (fn () => ()) text

fun slice_with_checkpoint checkpoint text start count =
  let
    val _ = checkpoint ()
    val result = CharVector.tabulate (count, fn index =>
      let val _ = if index mod work_quantum = 0 then checkpoint () else ()
      in String.sub (text, start + index) end)
    val _ = checkpoint ()
  in result end

fun checked_reverse checkpoint values =
  let
    val _ = checkpoint ()
    val result = List.foldl (fn (value, current) =>
      (checkpoint (); value :: current)) [] values
    val _ = checkpoint ()
  in result end

fun checked_concat checkpoint chunks =
  let
    val _ = checkpoint ()
    val total = List.foldl (fn (chunk, count) =>
      (checkpoint (); count + String.size chunk)) 0 chunks
    val remaining = ref chunks
    val current = ref ""
    val offset = ref 0
    fun advance () = case !remaining of
        [] => raise ERR "checked_concat" "length mismatch"
      | chunk :: rest =>
          (remaining := rest; current := chunk; offset := 0;
           if chunk = "" then (checkpoint (); advance ()) else ())
    fun next index =
      let
        val _ = if !offset = String.size (!current) then advance () else ()
        val character = String.sub (!current, !offset)
        val _ = offset := !offset + 1
        val _ = if index mod work_quantum = 0 then checkpoint () else ()
      in character end
    val result = if total = 0 then "" else CharVector.tabulate (total, next)
    val _ = checkpoint ()
  in result end

fun zeros_with_checkpoint checkpoint count =
  let
    val _ = checkpoint ()
    val result = CharVector.tabulate (count, fn index =>
      (if index mod work_quantum = 0 then checkpoint () else (); #"0"))
    val _ = checkpoint ()
  in result end
fun hex_with_checkpoint checkpoint width value =
  let
    val alphabet = "0123456789ABCDEF"
    fun digits current result =
      if current = 0 then result
      else
        let
          val _ = checkpoint ()
          val (quotient, remainder) = IntInf.divMod (current, 16)
        in digits quotient
          (String.sub (alphabet, IntInf.toInt remainder) :: result) end
    val _ = checkpoint ()
    val characters = if value = 0 then [#"0"] else digits value []
    val character_count = List.foldl (fn (_, count) =>
      (checkpoint (); count + 1)) 0 characters
    val padding = width - character_count
    val _ = if value < 0 orelse padding < 0 then
      raise ERR "hex" "integer outside frame field" else ()
    val character_text = checked_concat checkpoint
      (List.map (fn character =>
        (checkpoint (); String.str character)) characters)
    val result = checked_concat checkpoint
      [zeros_with_checkpoint checkpoint padding, character_text]
    val _ = checkpoint ()
  in result end
fun zeros count = zeros_with_checkpoint (fn () => ()) count
fun hex width value = hex_with_checkpoint (fn () => ()) width value

fun unhex_with_checkpoint checkpoint label text =
  let
    fun digit character =
      if #"0" <= character andalso character <= #"9" then
        SOME (Char.ord character - Char.ord #"0")
      else if #"A" <= character andalso character <= #"F" then
        SOME (10 + Char.ord character - Char.ord #"A")
      else NONE
    val value = CharVector.foldl (fn (character, total) =>
      (checkpoint ();
       case digit character of
           SOME number => total * 16 + IntInf.fromInt number
         | NONE => raise ERR "replay" ("invalid " ^ label))) 0 text
    val _ = if hex_with_checkpoint checkpoint (String.size text) value = text
      then () else raise ERR "replay" ("noncanonical " ^ label)
    val _ = checkpoint ()
  in value end
fun unhex label text = unhex_with_checkpoint (fn () => ()) label text

fun bounded label value remaining =
  if value > IntInf.fromInt remaining then
    raise ERR "replay" (label ^ " exceeds remaining input")
  else IntInf.toInt value

datatype header = Header of
  {schema : int, store_id : string, reset_epoch : IntInf.int,
   snapshot_generation : IntInf.int}

fun header (fields : {store_id : string, reset_epoch : IntInf.int,
                      snapshot_generation : IntInf.int}) =
  if #reset_epoch fields < 0 orelse #snapshot_generation fields < 0 then
    raise ERR "header" "negative epoch or generation"
  else Header
    {schema = schema_version, store_id = #store_id fields,
     reset_epoch = #reset_epoch fields,
     snapshot_generation = #snapshot_generation fields}
fun header_store_id (Header {store_id, ...}) = store_id
fun header_schema_version (Header {schema, ...}) = schema
fun header_reset_epoch (Header {reset_epoch, ...}) = reset_epoch
fun header_snapshot_generation
      (Header {snapshot_generation, ...}) = snapshot_generation

val header_magic = "HOL4HHJ1"
val header_end = "HJEND001"
val header_prefix_size = 96

fun header_fixed_with_checkpoint checkpoint
      (Header {schema, store_id, reset_epoch, snapshot_generation}) =
  checked_concat checkpoint
    [header_magic, hex_with_checkpoint checkpoint 8 (IntInf.fromInt schema),
     hex_with_checkpoint checkpoint 8
       (IntInf.fromInt (String.size store_id)),
     hex_with_checkpoint checkpoint 16 reset_epoch,
     hex_with_checkpoint checkpoint 16 snapshot_generation]
fun header_fixed value =
  header_fixed_with_checkpoint (fn () => ()) value

fun encode_header_with_checkpoint checkpoint value =
  let
    val _ = checkpoint ()
    val fixed = header_fixed_with_checkpoint checkpoint value
    val prefix = checked_concat checkpoint
      [fixed, sha1_with_checkpoint checkpoint fixed]
    val body = checked_concat checkpoint [prefix, header_store_id value]
    val result = checked_concat checkpoint
      [body, sha1_with_checkpoint checkpoint body, header_end]
    val _ = checkpoint ()
  in result end
fun encode_header value = encode_header_with_checkpoint (fn () => ()) value

datatype operation = Operation of char * hhLearnData.evidence_set option
  | Snapshot of hhLearnData.evidence_set list

fun fact_bundle_with_checkpoint checkpoint
      {compatibility, fact, document, source_proof} =
  if hhLearnData.feature_variant_compare_with_checkpoint checkpoint
    (hhLearnData.fact_record_variant fact,
     hhLearnData.document_variant (hhLearnData.document_record_id document)) =
       EQUAL then
    hhLearnData.evidence_set_with_checkpoint checkpoint
      {compatibility = compatibility, facts = [fact], documents = [document],
       source_proofs =
         (case source_proof of NONE => [] | SOME item => [item]),
       observations = []}
  else raise ERR "upsert_fact_variant" "fact/document variant mismatch"

fun fact_bundle fields =
  fact_bundle_with_checkpoint (fn () => ()) fields

fun observation_bundle_with_checkpoint checkpoint
      {compatibility, document, observation} =
  hhLearnData.evidence_set_with_checkpoint checkpoint
    {compatibility = compatibility, facts = [], documents = [document],
     source_proofs = [], observations = [observation]}

fun observation_bundle fields =
  observation_bundle_with_checkpoint (fn () => ()) fields

fun upsert_fact_variant_with_checkpoint checkpoint fields =
  Operation (#"F", SOME (fact_bundle_with_checkpoint checkpoint fields))
fun upsert_fact_variant fields =
  upsert_fact_variant_with_checkpoint (fn () => ()) fields
fun insert_observation_with_checkpoint checkpoint fields =
  Operation (#"O", SOME (observation_bundle_with_checkpoint checkpoint fields))
fun insert_observation fields =
  insert_observation_with_checkpoint (fn () => ()) fields
fun merge_provenance_with_checkpoint checkpoint fields =
  Operation (#"P", SOME (observation_bundle_with_checkpoint checkpoint fields))
fun merge_provenance fields =
  merge_provenance_with_checkpoint (fn () => ()) fields
val reset = Operation (#"R", NONE)

fun operation_text_with_checkpoint checkpoint (Operation (tag, value)) =
  let
    val _ = checkpoint ()
    val body = case value of
        NONE => ""
      | SOME evidence =>
          hhLearnData.encode_evidence_with_checkpoint checkpoint evidence
    val result = checked_concat checkpoint
      [String.str tag,
       hex_with_checkpoint checkpoint 16 (IntInf.fromInt (String.size body)),
       body]
    val _ = checkpoint ()
  in result end
  | operation_text_with_checkpoint checkpoint (Snapshot evidence) =
      let
        val _ = checkpoint ()
        val body = hhLearnData.encode_retained_snapshot_with_checkpoint
          checkpoint evidence
        val result = checked_concat checkpoint
          ["S", hex_with_checkpoint checkpoint 16
             (IntInf.fromInt (String.size body)), body]
        val _ = checkpoint ()
      in result end
fun operation_text operation =
  operation_text_with_checkpoint (fn () => ()) operation

fun payload_with_checkpoint checkpoint operations =
  checked_concat checkpoint
    (List.map (fn operation =>
      (checkpoint (); operation_text_with_checkpoint checkpoint operation))
      operations)
fun payload operations = payload_with_checkpoint (fn () => ()) operations
val transaction_magic = "TXBG"
val commit_magic = "CMIT"
val transaction_end = "TEND"
val transaction_prefix_size = 180
val trailer_size = 80

datatype transaction = Transaction of {bytes : string, digest : string}
fun transaction_digest (Transaction {digest, ...}) = digest
fun transaction_bytes (Transaction {bytes, ...}) = bytes

fun encode_transaction_with_checkpoint checkpoint
      {epoch, sequence, previous_digest, operations} =
  let
    val _ = checkpoint ()
    val _ = if epoch >= 0 andalso sequence > 0 then () else
      raise ERR "encode_transaction" "negative epoch or invalid sequence"
    val _ = if String.size previous_digest = 40 then () else
      raise ERR "encode_transaction" "previous digest must have 40 bytes"
    val (operation_count, reset_count, snapshot_count) = List.foldl
      (fn (operation, (count, resets, snapshots)) =>
        (checkpoint ();
         case operation of
             Operation (#"R", _) => (count + 1, resets + 1, snapshots)
           | Snapshot _ => (count + 1, resets, snapshots + 1)
           | _ => (count + 1, resets, snapshots)))
      (0, 0, 0) operations
    val _ = if reset_count = 0 orelse
      (reset_count = 1 andalso operation_count = 1) then () else
      raise ERR "encode_transaction" "reset must be a singleton transaction"
    val _ = if snapshot_count = 0 orelse
      (snapshot_count = 1 andalso operation_count = 1) then () else
      raise ERR "encode_transaction"
        "retained snapshot must be a singleton transaction"
    val body = payload_with_checkpoint checkpoint operations
    val fixed = checked_concat checkpoint
      [transaction_magic, hex_with_checkpoint checkpoint 16 sequence,
       previous_digest, hex_with_checkpoint checkpoint 16 epoch,
       hex_with_checkpoint checkpoint 8 (IntInf.fromInt operation_count),
       hex_with_checkpoint checkpoint 16 (IntInf.fromInt (String.size body)),
       sha1_with_checkpoint checkpoint body]
    val prefix = checked_concat checkpoint
      [fixed, sha1_with_checkpoint checkpoint fixed]
    val committed = checked_concat checkpoint
      [prefix, body, commit_magic,
       hex_with_checkpoint checkpoint 16 sequence,
       hex_with_checkpoint checkpoint 16 (IntInf.fromInt (String.size body))]
    val digest = sha1_with_checkpoint checkpoint committed
    val result = Transaction
      {bytes = checked_concat checkpoint
         [committed, digest, transaction_end], digest = digest}
    val _ = checkpoint ()
  in result end
fun encode_transaction fields =
  encode_transaction_with_checkpoint (fn () => ()) fields

datatype replay_status = Clean
  | IncompleteTail of {valid_bytes : int, tail_bytes : int}
  | Corrupt of {offset : int, reason : string}
  | UnsupportedSchema of int
  | MalformedHeader of string
type replay =
  {header : header option, evidence : hhLearnData.evidence_set list,
   current_epoch : IntInf.int, sequence : IntInf.int,
   committed_digest : string, committed_bytes : int,
   status : replay_status}
type file_ops = {read_bytes : string -> string}
fun slice text start count = String.substring (text, start, count)

datatype header_parse = HeaderOK of header * int
  | HeaderShort
  | HeaderBad of string
  | HeaderNewer of int

fun decode_header_with_checkpoint checkpoint text =
  let
    val _ = checkpoint ()
    fun slice text start count =
      slice_with_checkpoint checkpoint text start count
    val size = String.size text
    fun magic_prefix () =
      size <= String.size header_magic andalso
      text = String.substring (header_magic, 0, size)
    val result =
      if size < 8 then
      if magic_prefix () then HeaderShort else HeaderBad "bad journal magic"
    else if slice text 0 8 <> header_magic then
      HeaderBad "bad journal magic"
    else if size < 16 then HeaderShort
    else
      let
        val version = unhex_with_checkpoint checkpoint "schema"
          (slice text 8 8)
      in
        if not (List.exists (fn supported =>
          version = IntInf.fromInt supported) readable_schema_versions) then
          HeaderNewer (bounded "schema" version (valOf Int.maxInt))
        else if size < header_prefix_size then HeaderShort
        else
          let
            val fixed = slice text 0 56
            val _ = if slice text 56 40 =
              sha1_with_checkpoint checkpoint fixed then () else
              raise ERR "header" "header prefix digest mismatch"
            val store_size_value = unhex_with_checkpoint checkpoint
              "store identity length" (slice text 16 8)
          in
            if store_size_value + 48 >
              IntInf.fromInt (size - header_prefix_size) then HeaderShort
            else
              let
                val store_size = bounded "store identity length"
                  store_size_value (size - header_prefix_size - 48)
                val reset_epoch = unhex_with_checkpoint checkpoint
                  "reset epoch" (slice text 24 16)
                val generation = unhex_with_checkpoint checkpoint
                  "snapshot generation" (slice text 40 16)
                val body_size = header_prefix_size + store_size
                val body = slice text 0 body_size
                val _ = if slice text body_size 40 =
                  sha1_with_checkpoint checkpoint body andalso
                  slice text (body_size + 40) 8 = header_end then () else
                  raise ERR "header" "header digest or trailer mismatch"
                val value = Header
                  {schema = IntInf.toInt version,
                   store_id = slice text header_prefix_size store_size,
                   reset_epoch = reset_epoch,
                   snapshot_generation = generation}
              in HeaderOK (value, body_size + 48) end
          end
      end
    val _ = checkpoint ()
  in result end
  handle Feedback.HOL_ERR error =>
    (checkpoint (); HeaderBad (Feedback.message_of error))


fun decode_header text =
  decode_header_with_checkpoint (fn () => ()) text

fun valid_fact_bundle_with_checkpoint checkpoint evidence =
  (checkpoint ();
   case (hhLearnData.evidence_facts evidence,
        hhLearnData.evidence_documents evidence) of
      ([fact], [document]) =>
        hhLearnData.feature_variant_compare_with_checkpoint checkpoint
          (hhLearnData.fact_record_variant fact,
           hhLearnData.document_variant
             (hhLearnData.document_record_id document)) = EQUAL andalso
        (case hhLearnData.evidence_source_proofs evidence of
             [] => true | [_] => true | _ => false) andalso
        null (hhLearnData.evidence_observations evidence)
    | _ => false)

fun valid_observation_bundle_with_checkpoint checkpoint evidence =
  (checkpoint ();
  null (hhLearnData.evidence_facts evidence) andalso
  (case hhLearnData.evidence_documents evidence of [_] => true | _ => false)
    andalso null (hhLearnData.evidence_source_proofs evidence) andalso
  (case hhLearnData.evidence_observations evidence of [_] => true | _ => false))

fun parse_payload_with_checkpoint checkpoint schema text expected_count =
  let
    val _ = checkpoint ()
    fun slice text start count =
      slice_with_checkpoint checkpoint text start count
    val size = String.size text
    fun loop offset result =
      if offset = size then checked_reverse checkpoint result
      else if size - offset < 17 then
        raise ERR "payload" "truncated operation frame"
      else
        let
          val tag = String.sub (text, offset)
          val count = bounded "operation length"
            (unhex_with_checkpoint checkpoint "operation length"
              (slice text (offset + 1) 16))
            (size - offset - 17)
          val start = offset + 17
          val value = slice text start count
          val operation = case tag of
              #"R" => if value = "" then reset else
                raise ERR "payload" "reset payload is not empty"
            | #"F" =>
                let val evidence = hhLearnData.decode_evidence_with_checkpoint
                  checkpoint value in
                  if valid_fact_bundle_with_checkpoint checkpoint evidence then
                    Operation (#"F", SOME evidence)
                  else raise ERR "payload" "invalid fact bundle"
                end
            | #"O" =>
                let val evidence = hhLearnData.decode_evidence_with_checkpoint
                  checkpoint value in
                  if valid_observation_bundle_with_checkpoint checkpoint
                    evidence then
                    Operation (#"O", SOME evidence)
                  else raise ERR "payload" "invalid observation bundle"
                end
            | #"P" =>
                let val evidence = hhLearnData.decode_evidence_with_checkpoint
                  checkpoint value in
                  if valid_observation_bundle_with_checkpoint checkpoint
                    evidence then
                    Operation (#"P", SOME evidence)
                  else raise ERR "payload" "invalid provenance bundle"
                end
            | #"S" =>
                if schema = 2 then
                  Snapshot
                    (hhLearnData.decode_retained_snapshot_with_checkpoint
                      checkpoint value)
                else raise ERR "payload" "snapshot requires journal schema 2"
            | _ => raise ERR "payload" "unknown operation tag"
        in checkpoint (); loop (start + count) (operation :: result) end
    val operations = loop 0 []
    val (operation_count, reset_count, snapshot_count) = List.foldl
      (fn (operation, (count, resets, snapshots)) =>
        (checkpoint ();
         case operation of
             Operation (#"R", _) => (count + 1, resets + 1, snapshots)
           | Snapshot _ => (count + 1, resets, snapshots + 1)
           | _ => (count + 1, resets, snapshots)))
      (0, 0, 0) operations
    val _ = if operation_count <> expected_count then
      raise ERR "payload" "operation count mismatch"
      else ()
    val _ = if reset_count = 0 orelse
      (reset_count = 1 andalso operation_count = 1) then ()
      else raise ERR "payload" "reset is not a singleton transaction"
    val _ = if snapshot_count = 0 orelse
      (snapshot_count = 1 andalso operation_count = 1) then () else
      raise ERR "payload" "snapshot is not a singleton transaction"
    val _ = checkpoint ()
  in operations end


fun parse_payload schema text expected_count =
  parse_payload_with_checkpoint (fn () => ()) schema text expected_count

fun projected_observations_with_checkpoint checkpoint evidence =
  List.mapPartial (fn proof =>
    (checkpoint ();
     hhLearnData.source_proof_projection_with_checkpoint checkpoint proof))
    (hhLearnData.evidence_source_proofs evidence)
fun projected_observations evidence =
  projected_observations_with_checkpoint (fn () => ()) evidence

fun observation_present_with_checkpoint checkpoint retained wanted =
  let
    val _ = checkpoint ()
    fun present evidence =
      let
        val projected = projected_observations_with_checkpoint checkpoint
          evidence
        val all = List.foldr (fn (item, result) =>
          (checkpoint (); item :: result)) projected
          (hhLearnData.evidence_observations evidence)
      in List.exists (fn observation =>
        (checkpoint ();
         hhLearnData.observation_compare_with_checkpoint checkpoint
           (observation, wanted) = EQUAL)) all end
    val result = List.exists (fn evidence =>
      (checkpoint (); present evidence)) retained
    val _ = checkpoint ()
  in result end

fun apply_with_checkpoint checkpoint operations (epoch, evidence) =
  let
    val _ = checkpoint ()
    fun one (Snapshot retained, (current, _)) = (current, retained)
      | one (Operation (#"R", NONE), _) = (epoch + 1, [])
      | one (Operation (#"P", SOME value), (current, retained)) =
          let val observation = hd (hhLearnData.evidence_observations value)
          in
            if observation_present_with_checkpoint checkpoint retained
                observation then
              (current, hhLearnData.merge_retained_with_checkpoint
                checkpoint retained value)
            else raise ERR "replay" "provenance merge has no observation"
          end
      | one (Operation (_, SOME value), (current, retained)) =
          (current, hhLearnData.merge_retained_with_checkpoint
            checkpoint retained value)
      | one _ = raise ERR "replay" "invalid decoded operation"
    val result = List.foldl (fn (operation, state) =>
      let val result = one (operation, state) val _ = checkpoint ()
      in result end) (epoch, evidence) operations
    val _ = checkpoint ()
  in result end

fun apply operations state =
  apply_with_checkpoint (fn () => ()) operations state

fun replay_bytes_observing_with_checkpoint callback observe text =
  let
    fun checkpoint () = callback ()
      handle error => raise ReplayCallbackFailure error
    fun slice text start count =
      slice_with_checkpoint checkpoint text start count
    fun sha1 text = sha1_with_checkpoint checkpoint text
    val _ = checkpoint ()
    val size = String.size text
    fun base status =
      {header = NONE, evidence = [], current_epoch = 0, sequence = 0,
       committed_digest = initial_digest, committed_bytes = 0,
       status = status}
    val result =
      case decode_header_with_checkpoint checkpoint text of
        HeaderShort => base (IncompleteTail
          {valid_bytes = 0, tail_bytes = size})
      | HeaderBad reason => base (MalformedHeader reason)
      | HeaderNewer version => base (UnsupportedSchema version)
      | HeaderOK (journal_header, start) =>
          let
            fun finish evidence epoch sequence digest committed status =
              {header = SOME journal_header, evidence = evidence,
               current_epoch = epoch, sequence = sequence,
               committed_digest = digest, committed_bytes = committed,
               status = status}
            fun corrupt state offset reason =
              finish (#1 state) (#2 state) (#3 state) (#4 state) (#5 state)
                (Corrupt {offset = offset, reason = reason})
            fun incomplete state =
              finish (#1 state) (#2 state) (#3 state) (#4 state) (#5 state)
                (IncompleteTail {valid_bytes = #5 state,
                  tail_bytes = size - #5 state})
            fun loop state =
              let
                val (evidence, epoch, sequence, previous, offset,
                     first_frame) = state
              in
                if offset = size then
                  finish evidence epoch sequence previous offset Clean
                else if size - offset < transaction_prefix_size then
                  if slice text offset (Int.min (4, size - offset)) =
                    String.substring (transaction_magic, 0,
                      Int.min (4, size - offset)) then
                    incomplete state
                  else corrupt state offset "transaction magic mismatch"
                else if slice text offset 4 <> transaction_magic then
                  corrupt state offset "transaction magic mismatch"
                else
                  let
                    val fixed = slice text offset 140
                    val _ = if slice text (offset + 140) 40 = sha1 fixed
                      then () else
                      raise ERR "replay" "transaction prefix digest mismatch"
                    val frame_sequence = unhex_with_checkpoint checkpoint
                      "sequence" (slice text (offset + 4) 16)
                    val prior = slice text (offset + 20) 40
                    val frame_epoch = unhex_with_checkpoint checkpoint
                      "transaction epoch" (slice text (offset + 60) 16)
                    val count_value = unhex_with_checkpoint checkpoint
                      "operation count" (slice text (offset + 76) 8)
                    val body_size_value = unhex_with_checkpoint checkpoint
                      "payload length" (slice text (offset + 84) 16)
                    val body_digest = slice text (offset + 100) 40
                    val remaining =
                      size - offset - transaction_prefix_size
                  in
                    if body_size_value + IntInf.fromInt trailer_size >
                      IntInf.fromInt remaining then
                      incomplete state
                    else
                      let
                        val body_size = bounded "payload length"
                          body_size_value (remaining - trailer_size)
                        val count = bounded "operation count" count_value
                          body_size
                        val body_start = offset + transaction_prefix_size
                        val trailer = body_start + body_size
                        val frame_size = transaction_prefix_size + body_size +
                          trailer_size
                        val frame_end = offset + frame_size
                        val _ = if slice text trailer 4 = commit_magic andalso
                          slice text (frame_end - 4) 4 = transaction_end
                          then () else
                          raise ERR "replay" "commit trailer mismatch"
                        val trailer_sequence =
                          unhex_with_checkpoint checkpoint "trailer sequence"
                            (slice text (trailer + 4) 16)
                        val trailer_length =
                          unhex_with_checkpoint checkpoint
                            "trailer payload length"
                            (slice text (trailer + 20) 16)
                        val digest = slice text (trailer + 36) 40
                        val committed = slice text offset
                          (transaction_prefix_size + body_size + 36)
                        val body = slice text body_start body_size
                        val _ = if frame_epoch = epoch then () else
                          raise ERR "replay" "reset epoch mismatch"
                        val _ = if trailer_sequence = frame_sequence andalso
                          trailer_length = body_size_value then () else
                          raise ERR "replay" "commit trailer fields mismatch"
                        val _ = if sha1 body = body_digest then () else
                          raise ERR "replay" "payload digest mismatch"
                        val _ = if sha1 committed = digest then () else
                          raise ERR "replay" "commit digest mismatch"
                        val operations =
                          parse_payload_with_checkpoint checkpoint
                            (header_schema_version journal_header) body count
                        val snapshot_frame = case operations of
                            [Snapshot _] => true | _ => false
                        val initial_snapshot =
                          header_schema_version journal_header = 2 andalso
                          first_frame andalso snapshot_frame
                        val expected_sequence = if initial_snapshot then
                          header_snapshot_generation journal_header
                          else sequence + 1
                        val _ = if frame_sequence = expected_sequence then ()
                          else raise ERR "replay"
                            "transaction sequence mismatch"
                        val _ = if prior = previous then () else
                          raise ERR "replay" "previous digest mismatch"
                        val _ = if not snapshot_frame orelse initial_snapshot
                          then () else raise ERR "replay"
                            "snapshot is not the initial transaction"
                        val (next_epoch, next_evidence) =
                          apply_with_checkpoint checkpoint operations
                            (epoch, evidence)
                        val _ = observe (finish next_evidence next_epoch
                          frame_sequence digest frame_end Clean)
                      in loop (next_evidence, next_epoch, frame_sequence,
                        digest, frame_end, false) end
                  end
                  handle Feedback.HOL_ERR error =>
                    corrupt state offset (Feedback.message_of error)
              end
            val generation = header_snapshot_generation journal_header
            val _ = if generation = 0 then observe
              (finish [] (header_reset_epoch journal_header) generation
                initial_digest start Clean) else ()
          in
            loop ([], header_reset_epoch journal_header, generation,
              initial_digest, start, true)
          end
    val _ = checkpoint ()
  in result end
  handle ReplayCallbackFailure error => Exn.reraise error

fun replay_bytes_with_checkpoint checkpoint text =
  replay_bytes_observing_with_checkpoint checkpoint (fn _ => ()) text

fun replay_bytes text =
  replay_bytes_with_checkpoint (fn () => ()) text

type sequence_replay = {latest : replay, prefix : replay}

fun replay_bytes_at_sequence_with_checkpoint checkpoint sequence text =
  let
    val _ = if sequence >= 0 then () else
      raise ERR "replay_at_sequence" "negative requested sequence"
    val requested = ref (NONE : replay option)
    fun observe replay = if #sequence replay = sequence then
        requested := SOME replay
      else ()
    val latest = replay_bytes_observing_with_checkpoint checkpoint observe text
    val _ = case (#header latest, #status latest) of
        (SOME _, Clean) => ()
      | (SOME _, IncompleteTail _) => ()
      | _ => raise ERR "replay_at_sequence"
          "journal has no usable committed prefix"
    val prefix = case !requested of
        SOME replay => replay
      | NONE => raise ERR "replay_at_sequence"
          "requested journal sequence is unavailable"
  in {latest = latest, prefix = prefix} : sequence_replay end

fun replay_bytes_at_sequence sequence text =
  replay_bytes_at_sequence_with_checkpoint (fn () => ()) sequence text

fun replay_file_with {read_bytes} path = replay_bytes (read_bytes path)

fun replay_file_using_checkpoint checkpoint replay path =
  hhReadinessMetrics.with_resource hhReadinessMetrics.IO
    {acquire = fn () => (checkpoint (); TextIO.openIn path),
     release = TextIO.closeIn}
    (fn (input, close) =>
  let
    fun loop chunks =
      let val chunk = hhReadinessMetrics.measure hhReadinessMetrics.IO
            (fn () =>
              let
                val _ = Task07Probe.hit "store-text-read"
                val chunk = TextIO.inputN (input, 65536)
                val _ = hhReadinessMetrics.count "bytes_read"
                  (IntInf.fromInt (String.size chunk))
              in chunk end)
          val _ = checkpoint ()
      in if chunk = "" then checked_reverse checkpoint chunks
         else loop (chunk :: chunks) end
    val captured = Exn.capture loop []
    val closed = Exn.capture close ()
    val chunks = case (captured, closed) of
        (Exn.Res result, Exn.Res ()) => result
      | (Exn.Exn error, _) => Exn.reraise error
      | (_, Exn.Exn error) => Exn.reraise error
    val total = List.foldl (fn (chunk, count) =>
      (checkpoint (); count + String.size chunk)) 0 chunks
    val remaining = ref chunks
    val current = ref ""
    val offset = ref 0
    fun advance () = case !remaining of
        [] => raise ERR "replay_file" "chunk length mismatch"
      | chunk :: rest =>
          (remaining := rest; current := chunk; offset := 0;
           if chunk = "" then (checkpoint (); advance ()) else ())
    fun next index =
      let
        val _ = if !offset = String.size (!current) then advance () else ()
        val character = String.sub (!current, !offset)
        val _ = offset := !offset + 1
        val _ = if index mod work_quantum = 0 then checkpoint () else ()
      in character end
  in
    replay
      (if total = 0 then "" else CharVector.tabulate (total, next))
  end)

fun replay_file_with_checkpoint checkpoint path =
  replay_file_using_checkpoint checkpoint
    (replay_bytes_with_checkpoint checkpoint) path

fun replay_file path =
  replay_file_with_checkpoint (fn () => ()) path

fun replay_file_at_sequence_with_checkpoint checkpoint sequence path =
  replay_file_using_checkpoint checkpoint
    (replay_bytes_at_sequence_with_checkpoint checkpoint sequence) path

fun replay_file_at_sequence sequence path =
  replay_file_at_sequence_with_checkpoint (fn () => ()) sequence path

type writer_ops =
  {try_lock : Posix.IO.file_desc -> bool,
   unlock : Posix.IO.file_desc -> unit,
   write_vec : Posix.IO.file_desc * Word8VectorSlice.slice -> int,
   sync : Posix.IO.file_desc -> unit,
   truncate : Posix.IO.file_desc * Position.int -> unit,
   rename : {old : string, new : string} -> unit,
   sync_directory : string -> unit}

datatype persistence_error = Cancelled
  | LockUnavailable
  | EpochChanged of {expected : IntInf.int, actual : IntInf.int}
  | StoreIdentityChanged of {expected : string, actual : string}
  | MigrationRequired of int
  | SourceAdvanced of {expected : IntInf.int, actual : IntInf.int}
  | JournalRejected of replay_status
  | PersistenceIO of string
datatype pending = PendingRequest of
  {epoch : IntInf.int, operations : operation list}
datatype commit_outcome = Durable of
  {epoch : IntInf.int, sequence : IntInf.int, digest : string,
   committed_bytes : int, wrote_frame : bool}
  | NotDurable of {pending : pending, error : persistence_error}

datatype maintenance_kind = Compaction | Migration
datatype maintenance_thresholds = MaintenanceThresholds of
  {max_journal_bytes : IntInf.int, size_factor : IntInf.int}
datatype maintenance_source = MaintenanceSource of
  {schema : int, store_id : string, epoch : IntInf.int,
   sequence : IntInf.int, digest : string, bytes_digest : string}
datatype maintenance_pending = MaintenancePending of
  {kind : maintenance_kind, source : maintenance_source,
   target_bytes : string, target_digest : string,
   target_sequence : IntInf.int, epoch : IntInf.int}
datatype preparation_outcome = MaintenanceNotRequired
  | MaintenancePrepared of maintenance_pending
  | MaintenancePreparationFailed of persistence_error
datatype maintenance_outcome = MaintenanceDurable of
  {kind : maintenance_kind, epoch : IntInf.int, sequence : IntInf.int,
   digest : string, committed_bytes : int}
  | MaintenanceNotDurable of
      {pending : maintenance_pending, error : persistence_error}
  | MaintenanceUnavailable of persistence_error

val write_lock = Posix.IO.FLock.flock
  {ltype = Posix.IO.F_WRLCK, whence = Posix.IO.SEEK_SET,
   start = 0, len = 0, pid = NONE}
val unlock_lock = Posix.IO.FLock.flock
  {ltype = Posix.IO.F_UNLCK, whence = Posix.IO.SEEK_SET,
   start = 0, len = 0, pid = NONE}

val default_writer_ops : writer_ops =
  {try_lock = fn fd =>
     ((Posix.IO.setlk (fd, write_lock); true)
      handle error as OS.SysErr (_, SOME code) =>
        if OS.errorName code = "EAGAIN" orelse OS.errorName code = "EACCES"
        then false else raise error),
   unlock = fn fd => ignore (Posix.IO.setlk (fd, unlock_lock)),
   write_vec = Posix.IO.writeVec,
   sync = Posix.IO.fsync,
   truncate = Posix.FileSys.ftruncate,
   rename = OS.FileSys.rename,
   sync_directory = hhPosixFS.sync_path}

datatype writer_resource = WriterResource of
  {root : string, state_path : string, lock_path : string,
   mutex : Mutex.mutex, initial_header : header,
   adopted_store_id : string option ref, recovery_counter : int ref,
   read_retry_observer : unit -> unit, ops : writer_ops, owners : int ref,
   self : writer_resource option ref}

datatype writer = Writer of writer_resource option ref

val writer_registry_lock = ref (SOME
  (Lock.new "hhLearnStore.writer-registry"))
(* Poly/ML weakens ref cells rather than arbitrary values.  Each resource
   therefore owns a self-cell; the registry weakens that cell, leaving a
   collectable cycle when no writer handle retains the resource. *)
val writer_registry = ref
  ([] : writer_resource option ref option ref list)

fun resource_fields (WriterResource fields) = fields

fun current_writer_registry_lock name =
  case !writer_registry_lock of
      SOME value => value
    | NONE => raise ERR name "writer registry is suspended"

fun with_writer_registry name action =
  let val captured = current_writer_registry_lock name in
    Lock.synchronized captured (fn () =>
      case !writer_registry_lock of
          SOME current =>
            if Portable.pointer_eq (captured, current) then action ()
            else raise ERR name "writer registry lifecycle transition"
        | NONE => raise ERR name "writer registry lifecycle transition")
  end

fun writer_fields (Writer resource) =
  case !resource of
      SOME value => resource_fields value
    | NONE => raise ERR "writer" "writer handle is closed"

fun live_writer_resources () =
  let
    fun target weak = Option.mapPartial (fn cell => !cell) (!weak)
    fun retain (weak, (weaks, resources)) = case target weak of
        NONE => (weaks, resources)
      | SOME resource => (weak :: weaks, resource :: resources)
    val (weaks, resources) = List.foldl retain ([], []) (!writer_registry)
    val _ = writer_registry := rev weaks
  in rev resources end

fun writer_root writer = #root (writer_fields writer)
fun writer_identity writer =
  let
    val {root, state_path, initial_header, adopted_store_id, ...} =
      writer_fields writer
    fun configured () = header_store_id initial_header
    fun existing () =
      if not (OS.FileSys.access (state_path, [])) then configured ()
      else
        let val replayed = replay_file state_path in
          case #header replayed of
              SOME value =>
                let val identity = header_store_id value
                    val _ = adopted_store_id := SOME identity
                in identity end
            | NONE => configured ()
        end
  in
    {root = root,
     store_id = case !adopted_store_id of
         SOME value => value
       | NONE => existing ()}
  end

fun canonical_root path =
  let
    val _ = hhPosixFS.ensure_directory path
  in OS.FileSys.fullPath path end

fun open_with_flags path flags =
  let
    val fd = Posix.FileSys.createf
      (path, Posix.FileSys.O_RDWR, flags,
       Posix.FileSys.S.flags
         [Posix.FileSys.S.irusr, Posix.FileSys.S.iwusr])
    val _ = Posix.IO.setfd (fd, Posix.IO.FD.flags [Posix.IO.FD.cloexec])
      handle error => (Posix.IO.close fd handle OS.SysErr _ => (); raise error)
  in fd end

fun open_lock path = open_with_flags path (Posix.FileSys.O.flags [])

(* Opening every state descriptor nonblocking avoids an open-time FIFO stall.
   Regular files immediately have the flag cleared before their locked
   seek/read/replay path; only nonregular descriptors use bounded retries. *)
fun open_state path = open_with_flags path
  (Posix.FileSys.O.flags [Posix.FileSys.O.nonblock])

fun open_writer_with_observer read_retry_observer ops fields =
  with_writer_registry "open_writer"
    (fn () =>
      let
        val root = canonical_root (#state_dir fields)
        fun root_of resource = #root (resource_fields resource)
        val resource =
          case List.find (fn item => root_of item = root)
            (live_writer_resources ()) of
              SOME item => item
            | NONE =>
                Thread_Attributes.uninterruptible (fn _ => fn () => let
                  val self = ref (NONE : writer_resource option)
                  val lock_path = OS.Path.concat (root, "state.lock")
                  (* Preserve the stable lock-inode contract without keeping
                     an idle process descriptor in the resource. *)
                  val bootstrap = open_lock lock_path
                  val _ = Posix.IO.close bootstrap
                    handle error =>
                      (Posix.IO.close bootstrap handle OS.SysErr _ => ();
                       raise error)
                  val initial_header = header
                    {store_id = #store_id fields,
                     reset_epoch = #reset_epoch fields,
                     snapshot_generation = #snapshot_generation fields}
                  val item = WriterResource
                    {root = root, state_path = OS.Path.concat (root, "state"),
                     lock_path = lock_path,
                     mutex = Mutex.mutex (), initial_header = initial_header,
                     adopted_store_id = ref NONE, recovery_counter = ref 0,
                     read_retry_observer = read_retry_observer, ops = ops,
                     owners = ref 0, self = self}
                  val _ = self := SOME item
                  val _ = writer_registry :=
                    Weak.weak (SOME self) :: !writer_registry
                in item end) ()
        val {owners, ...} = resource_fields resource
      in
        Thread_Attributes.uninterruptible (fn _ => fn () =>
          (owners := !owners + 1;
           Writer (ref (SOME resource)))) ()
      end)

fun open_writer_with ops = open_writer_with_observer (fn () => ()) ops

fun open_writer_with_read_retry_observer observer ops =
  open_writer_with_observer observer ops

fun open_writer fields = open_writer_with default_writer_ops fields

fun close_writer (Writer resource_cell) =
  with_writer_registry "close_writer" (fn () =>
    Thread_Attributes.uninterruptible (fn _ => fn () =>
      case !resource_cell of
          NONE => ()
        | SOME resource =>
        let
          val fields = resource_fields resource
          val owners = #owners fields
          val _ = resource_cell := NONE
          val _ = owners := Int.max (0, !owners - 1)
        in
          if !owners <> 0 then ()
          else
            let
              val _ = writer_registry := List.filter
                (fn weak =>
                  case Option.mapPartial (fn cell => !cell) (!weak) of
                     NONE => false
                   | SOME item =>
                       not (Portable.pointer_eq (item, resource)))
                (!writer_registry)
            in () end
        end) ())

fun writer_registry_empty () =
  with_writer_registry "writer_registry_empty"
    (fn () => null (live_writer_resources ()))

fun suspend_writer_registry () =
  with_writer_registry "suspend_writer_registry" (fn () =>
    if null (live_writer_resources ()) then writer_registry_lock := NONE
    else raise ERR "suspend_writer_registry"
      "open writer resources remain at heap export")

fun resume_writer_registry () =
  case !writer_registry_lock of
      SOME _ => ()
    | NONE =>
        if null (live_writer_resources ()) then
          writer_registry_lock := SOME
            (Lock.new "hhLearnStore.writer-registry")
        else raise ERR "resume_writer_registry"
          "suspended writer registry retained resources"

fun error_message error =
  case error of
      OS.SysErr (message, _) => message
    | Feedback.HOL_ERR holerr => Feedback.message_of holerr
    | _ => General.exnMessage error

fun failed request error = NotDurable
  {pending = request,
   error = if Exn.is_interrupt error then Cancelled
           else PersistenceIO (error_message error)}

fun same_evidence_with_checkpoint checkpoint left right =
  let
    fun encode values = List.map (fn evidence =>
      (checkpoint ();
       hhLearnData.encode_evidence_with_checkpoint checkpoint evidence)) values
    fun same ([], []) = (checkpoint (); true)
      | same (left_text :: lefts, right_text :: rights) =
          hhLearnData.canonical_string_equal_with_checkpoint checkpoint
            (left_text, right_text) andalso
          same (lefts, rights)
      | same _ = (checkpoint (); false)
    val result = same (encode left, encode right)
    val _ = checkpoint ()
  in result end
fun same_evidence left right =
  same_evidence_with_checkpoint (fn () => ()) left right

fun deduplicate_with_checkpoint checkpoint operations (epoch, evidence) =
  let
    val _ = checkpoint ()
    fun loop kept state [] =
          (checked_reverse checkpoint kept, state)
      | loop kept state (operation :: rest) =
          let
            val _ = checkpoint ()
            val next as (next_epoch, next_evidence) =
              apply_with_checkpoint checkpoint [operation] state
          in
            if next_epoch = #1 state andalso
               same_evidence_with_checkpoint checkpoint next_evidence (#2 state)
            then loop kept state rest
            else loop (operation :: kept) next rest
          end
    val result = loop [] (epoch, evidence) operations
    val _ = checkpoint ()
  in result end
fun deduplicate operations state =
  deduplicate_with_checkpoint (fn () => ()) operations state

fun regular_descriptor fd =
  Posix.FileSys.ST.isReg (Posix.FileSys.fstat fd)

(* Poly/ML's Basis [readVec] waits for readiness before issuing a system call,
   even on an O_NONBLOCK descriptor. Use libc for the nonregular path so NONE
   means that an actual read system call returned EAGAIN/EWOULDBLOCK. *)
local
  val executable = Foreign.loadExecutable ()
  val libc_read = Foreign.buildCall3
    (Foreign.getSymbol executable "read",
     (Foreign.cInt, Foreign.cPointer, Foreign.cLong), Foreign.cLong)
  fun find_errno_symbol [] =
        raise ERR "commit" "cannot locate the C errno accessor"
    | find_errno_symbol (name :: names) =
        (Foreign.getSymbol executable name
         handle _ => find_errno_symbol names)
  val errno_location = Foreign.buildCall0
    (find_errno_symbol ["__errno_location", "__error"], (),
     Foreign.cPointer)

  fun errno_code () = Posix.Error.fromWord
    (SysWord.fromLargeWord
      (Word32.toLargeWord (Foreign.Memory.get32 (errno_location (), 0w0))))
in
  fun nonblocking_read fd size =
    let
      val buffer = Foreign.Memory.malloc (Word.fromInt size)
      fun free () = Foreign.Memory.free buffer
      fun read () =
        let
          val _ = Task07Probe.hit "store-nonblocking-read"
          val count = libc_read
            (SysWord.toInt (Posix.FileSys.fdToWord fd), buffer, size)
        in
          if count >= 0 then SOME (Word8Vector.tabulate (count, fn index =>
            Foreign.Memory.get8 (buffer, Word.fromInt index)))
          else
            let val code = errno_code () in
              if OS.errorName code = "EAGAIN" orelse
                 OS.errorName code = "EWOULDBLOCK"
              then NONE
              else raise OS.SysErr (OS.errorMsg code, SOME code)
            end
        end
      val result = read ()
        handle error => (free (); raise error)
      val _ = free ()
    in result end
end

fun read_all_with_checkpoint checkpoint read_retry_observer retry
      read_attempts regular fd =
  let
    fun finish chunks = checked_concat checkpoint
      (checked_reverse checkpoint chunks)
    fun regular_loop chunks =
      let
        val _ = checkpoint ()
        val _ = Task07Probe.hit "store-regular-read"
        val bytes = Posix.IO.readVec (fd, 65536)
        val _ = checkpoint ()
      in
        if Word8Vector.length bytes = 0 then finish chunks
        else regular_loop (Byte.bytesToString bytes :: chunks)
      end
    fun nonregular_loop remaining chunks =
      if remaining <= 0 then
        raise ERR "commit" "nonregular journal read attempts exhausted"
      else
        let
          val _ = checkpoint ()
          val available = nonblocking_read fd 65536
          val _ = checkpoint ()
        in
          case available of
              SOME bytes =>
                if Word8Vector.length bytes = 0 then finish chunks
                else nonregular_loop (remaining - 1)
                  (Byte.bytesToString bytes :: chunks)
            | NONE =>
                (read_retry_observer ();
                 checkpoint ();
                 if remaining = 1 then
                   raise ERR "commit"
                     "nonregular journal read attempts exhausted"
                 else (retry (); checkpoint ();
                       nonregular_loop (remaining - 1) chunks))
        end
  in
    if regular then
      (Posix.IO.setfl (fd, Posix.IO.O.flags []);
       ignore (Posix.IO.lseek (fd, 0, Posix.IO.SEEK_SET));
       regular_loop [])
    else nonregular_loop (Int.max (1, read_attempts)) []
  end

fun write_all write_vec fd text =
  let
    val vector = Byte.stringToBytes text
    val size = Word8Vector.length vector
    fun loop offset =
      if offset = size then ()
      else
        let
          val written = write_vec
            (fd, Word8VectorSlice.slice (vector, offset, NONE))
        in
          if written <= 0 then raise ERR "commit" "write made no progress"
          else loop (offset + written)
        end
  in loop 0 end

fun preserve_tail ops root counter bytes =
  let
    val directory = OS.Path.concat (root, "learning-recovery")
    val _ = hhPosixFS.ensure_directory directory
    fun choose next =
      let val candidate = OS.Path.concat
        (directory, "state-tail-" ^ Portable.unique_tmp_suffix () ^ "-" ^
         Int.toString next)
      in
        if OS.FileSys.access (candidate, []) handle OS.SysErr _ => false
        then choose (next + 1)
        else (counter := next; candidate)
      end
    val target = choose (!counter + 1)
    val temporary = hhPosixFS.write_validated_temp
      {target = target, contents = bytes,
       validate = fn path =>
         if hhPosixFS.read_text path = bytes then ()
         else raise ERR "repair" "recovery artifact validation failed"}
    val _ = hhPosixFS.atomic_publish
      {temporary = temporary, target = target}
    val _ = #sync_directory ops root
  in () end

fun acquire original_attributes cancelled attempts backoff try_lock mutex
    lock_fd =
  let
    fun restore action argument =
      Thread_Attributes.with_attributes original_attributes
        (fn _ => action argument)
    fun pause () = if Time.> (backoff, Time.zeroTime)
      then restore (fn () => OS.Process.sleep backoff) () else ()
    fun is_cancelled () = restore cancelled ()
    fun acquire_local 0 = false
      | acquire_local remaining =
          if is_cancelled () then false
          else if Mutex.trylock mutex then true
          else (pause (); acquire_local (remaining - 1))
    fun external 0 = false
      | external remaining =
          if is_cancelled () then false
          else if try_lock lock_fd then true
          else (pause (); external (remaining - 1))
  in
    if acquire_local attempts then
      ((if external attempts then true
        else (Mutex.unlock mutex; false))
       handle error => (Mutex.unlock mutex; raise error))
    else false
  end

fun release unlock mutex lock_fd =
  (unlock lock_fd before Mutex.unlock mutex)
  handle error => (Mutex.unlock mutex handle _ => (); raise error)

fun status_error replay =
  case #status replay of
      Clean => NONE
    | IncompleteTail _ => NONE
    | status => SOME (JournalRejected status)

fun one_attempt writer request cancelled attempts backoff =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original_attributes => let
    val fields = writer_fields writer
    fun restore action argument =
      Thread_Attributes.with_attributes original_attributes
        (fn _ => action argument)
    fun poll () =
      if restore cancelled () then raise CommitCancelled else ()
    fun read_retry () =
      if Time.> (backoff, Time.zeroTime) then
        restore (fn () => OS.Process.sleep backoff) ()
      else ()
    val PendingRequest {epoch = expected_epoch, operations} = request
    val {try_lock, unlock, write_vec, sync, truncate, ...} = #ops fields
    val lock_fd = open_lock (#lock_path fields)
    fun close_lock () = Posix.IO.close lock_fd handle OS.SysErr _ => ()
    val acquired =
      (acquire original_attributes cancelled attempts backoff try_lock
         (#mutex fields) lock_fd
       handle error => (close_lock (); raise error))
  in
    if not acquired then
      (close_lock ();
       NotDurable {pending = request,
         error = if restore cancelled () then Cancelled else LockUnavailable})
    else
      let
        fun finish result =
          let
            val released = Exn.capture
              (fn () => release unlock (#mutex fields) lock_fd) ()
            val _ = close_lock ()
          in
            case released of
                Exn.Res () => result
              | Exn.Exn error => case result of
                    NotDurable _ => result
                  | Durable _ => failed request error
          end
        val result =
          let
            val _ = poll ()
            val state_fd = open_state (#state_path fields)
            fun close () = Posix.IO.close state_fd
            fun work () =
              let
                val _ = poll ()
                val regular = regular_descriptor state_fd
                val bytes = read_all_with_checkpoint poll
                  (#read_retry_observer fields) read_retry attempts regular
                  state_fd
                val replayed = replay_bytes_with_checkpoint poll bytes
                val _ = poll ()
              in
                case status_error replayed of
                    SOME error => NotDurable {pending = request, error = error}
                  | NONE =>
                      let
                        val initial = #committed_bytes replayed = 0
                        val journal_header =
                          if initial then #initial_header fields
                          else valOf (#header replayed)
                        val actual_id = header_store_id journal_header
                        val expected_id = case !(#adopted_store_id fields) of
                            SOME identity => identity
                          | NONE => actual_id
                        val actual_epoch = if initial then
                          header_reset_epoch journal_header
                          else #current_epoch replayed
                      in
                        if not
                          (hhLearnData.canonical_string_equal_with_checkpoint
                             poll (actual_id, expected_id))
                        then NotDurable
                          {pending = request, error = StoreIdentityChanged
                            {expected = expected_id, actual = actual_id}}
                        else if not initial andalso
                          header_schema_version journal_header <>
                            schema_version then NotDurable
                          {pending = request, error = MigrationRequired
                            (header_schema_version journal_header)}
                        else if actual_epoch <> expected_epoch then NotDurable
                          {pending = request, error = EpochChanged
                            {expected = expected_epoch, actual = actual_epoch}}
                        else
                          let
                            val tail_size = String.size bytes -
                              #committed_bytes replayed
                            val tail = slice_with_checkpoint poll bytes
                              (#committed_bytes replayed) tail_size
                            val header_bytes = if initial then
                              encode_header_with_checkpoint poll journal_header
                              else ""
                            val base_sequence = if initial then
                              header_snapshot_generation journal_header
                              else #sequence replayed
                            val base_digest = if initial then initial_digest
                              else #committed_digest replayed
                            val (fresh, (result_epoch, _)) =
                              deduplicate_with_checkpoint poll operations
                                (actual_epoch, #evidence replayed)
                            val transaction =
                              encode_transaction_with_checkpoint poll
                                {epoch = actual_epoch,
                                 sequence = base_sequence + 1,
                                 previous_digest = base_digest,
                                 operations = fresh}
                            val frame = if null fresh then ""
                              else transaction_bytes transaction
                            val output = checked_concat poll
                              [header_bytes, frame]
                            val sequence = if null fresh then base_sequence
                              else base_sequence + 1
                            val digest = if null fresh then
                              base_digest
                              else transaction_digest transaction
                            val committed = #committed_bytes replayed +
                              String.size output
                            val _ = if regular then
                              ignore (Posix.IO.lseek
                                (state_fd,
                                 Position.fromInt (#committed_bytes replayed),
                                 Posix.IO.SEEK_SET))
                              else ()
                            (* This is the sole cancellation boundary.  Tail
                               preservation, truncation, append and sync form
                               one irreversible publication region. *)
                            val _ = poll ()
                            val _ = if tail = "" then ()
                              else preserve_tail (#ops fields) (#root fields)
                                (#recovery_counter fields) tail
                            val _ = if tail = "" then ()
                              else truncate
                                (state_fd,
                                 Position.fromInt (#committed_bytes replayed))
                            val _ = if output = "" then ()
                              else write_all write_vec state_fd output
                            val _ = sync state_fd
                            val _ =
                              if isSome (!(#adopted_store_id fields)) then ()
                              else #adopted_store_id fields := SOME actual_id
                          in
                            Durable {epoch = result_epoch,
                              sequence = sequence, digest = digest,
                              committed_bytes = committed,
                              wrote_frame = not (null fresh)}
                          end
                      end
              end
            val outcome = restore work ()
              handle CommitCancelled =>
                       NotDurable {pending = request, error = Cancelled}
                   | error =>
                       (close () handle _ => (); raise error)
            val _ = close ()
          in outcome end
          handle CommitCancelled =>
                   NotDurable {pending = request, error = Cancelled}
               | error => failed request error
      in finish result end
  end)
  handle CommitCancelled =>
           NotDurable {pending = request, error = Cancelled}
       | error => failed request error

fun run_attempts writer request cancelled attempts backoff =
  let
    fun loop 0 last = last
      | loop remaining _ =
          let
            val outcome =
              one_attempt writer request cancelled attempts backoff
          in
            case outcome of
                Durable _ => outcome
              | NotDurable {error = Cancelled, ...} => outcome
              | NotDurable {error = EpochChanged _, ...} => outcome
              | NotDurable {error = StoreIdentityChanged _, ...} => outcome
              | NotDurable {error = MigrationRequired _, ...} => outcome
              | NotDurable {error = SourceAdvanced _, ...} => outcome
              | NotDurable {error = JournalRejected _, ...} => outcome
              | _ => if remaining = 1 then outcome
                     else ((if Time.> (backoff, Time.zeroTime)
                            then OS.Process.sleep backoff else ();
                            loop (remaining - 1) outcome)
                           handle error => failed request error)
          end
    val fallback = NotDurable {pending = request, error = LockUnavailable}
  in if attempts <= 0 then fallback else loop attempts fallback end

fun commit writer {epoch, operations, cancelled, attempts, backoff} =
  run_attempts writer (PendingRequest {epoch = epoch, operations = operations})
    cancelled attempts backoff

fun retry writer {pending, cancelled, attempts, backoff} =
  run_attempts writer pending cancelled attempts backoff

fun maintenance_thresholds fields =
  if #max_journal_bytes fields < 0 orelse #size_factor fields < 0 then
    raise ERR "maintenance_thresholds" "negative maintenance threshold"
  else MaintenanceThresholds fields

val default_maintenance_thresholds = maintenance_thresholds
  {max_journal_bytes = 64 * 1024 * 1024, size_factor = 4}

fun should_compact
      (MaintenanceThresholds {max_journal_bytes, size_factor})
      {journal_bytes, snapshot_bytes} =
  journal_bytes > max_journal_bytes andalso
  journal_bytes > size_factor * snapshot_bytes

fun state_bytes_with_checkpoint checkpoint path =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      fun poll () = Thread_Attributes.with_attributes original
        (fn _ => checkpoint ())
      val _ = poll ()
      val fd = Posix.FileSys.openf
        (path, Posix.FileSys.O_RDONLY,
         Posix.FileSys.O.flags [Posix.FileSys.O.nonblock])
      fun close () = Posix.IO.close fd
      val _ = Posix.IO.setfd (fd, Posix.IO.FD.flags [Posix.IO.FD.cloexec])
        handle error => (close () handle _ => (); raise error)
      val result = Exn.capture (fn () =>
        (poll ();
         read_all_with_checkpoint poll (fn () => ()) (fn () => ())
           4096 (regular_descriptor fd) fd)) ()
      val _ = close ()
    in Exn.release result end)
  handle OS.SysErr (_, SOME code) =>
    if OS.errorName code = "ENOENT" then (checkpoint (); "")
    else raise OS.SysErr ("maintenance journal read", SOME code)

fun prefix_with_checkpoint checkpoint prefix text =
  let
    val size = String.size prefix
    fun same index =
      if index = size then (checkpoint (); true)
      else
        (if index mod work_quantum = 0 then checkpoint () else ();
         String.sub (prefix, index) = String.sub (text, index) andalso
         same (index + 1))
    val _ = checkpoint ()
  in size <= String.size text andalso same 0 end

fun target_snapshot_with_checkpoint checkpoint replayed =
  let
    val _ = checkpoint ()
    val journal_header = valOf (#header replayed)
    val target_sequence = #sequence replayed + 1
    val target_header = header
      {store_id = header_store_id journal_header,
       reset_epoch = #current_epoch replayed,
       snapshot_generation = target_sequence}
    val snapshot = encode_transaction_with_checkpoint checkpoint
      {epoch = #current_epoch replayed, sequence = target_sequence,
       previous_digest = initial_digest,
       operations = [Snapshot (#evidence replayed)]}
    val bytes = checked_concat checkpoint
      [encode_header_with_checkpoint checkpoint target_header,
       transaction_bytes snapshot]
    val _ = checkpoint ()
  in
    {bytes = bytes, digest = transaction_digest snapshot,
     sequence = target_sequence}
  end

fun prepare_kind checkpoint writer kind thresholds =
  let
    val fields = writer_fields writer
    val bytes = state_bytes_with_checkpoint checkpoint (#state_path fields)
    val replayed = replay_bytes_with_checkpoint checkpoint bytes
  in
    case status_error replayed of
        SOME error => MaintenancePreparationFailed error
      | NONE =>
          (case #header replayed of
               NONE => MaintenanceNotRequired
             | SOME journal_header =>
                 let
                   val source_schema = header_schema_version journal_header
                   val expected_schema = case kind of
                       Compaction => schema_version
                     | Migration => 1
                   val applicable = source_schema = expected_schema
                   val target = if applicable then
                       SOME (target_snapshot_with_checkpoint checkpoint
                         replayed)
                     else NONE
                 in
                   if kind = Compaction andalso source_schema = 1 then
                     MaintenancePreparationFailed
                       (MigrationRequired source_schema)
                   else if not applicable then MaintenanceNotRequired
                   else case target of
                       NONE => MaintenanceNotRequired
                     | SOME target =>
                         let
                           val required = case thresholds of
                               NONE => true
                             | SOME limits => should_compact limits
                                 {journal_bytes =
                                    IntInf.fromInt (String.size bytes),
                                  snapshot_bytes = IntInf.fromInt
                                    (String.size (#bytes target))}
                           val source = MaintenanceSource
                             {schema = source_schema,
                              store_id = header_store_id journal_header,
                              epoch = #current_epoch replayed,
                              sequence = #sequence replayed,
                              digest = #committed_digest replayed,
                              bytes_digest =
                                sha1_with_checkpoint checkpoint bytes}
                         in
                           checkpoint ();
                           if not required then MaintenanceNotRequired
                           else MaintenancePrepared (MaintenancePending
                             {kind = kind, source = source,
                              target_bytes = #bytes target,
                              target_digest = #digest target,
                              target_sequence = #sequence target,
                              epoch = #current_epoch replayed})
                         end
                 end)
  end
  handle error => MaintenancePreparationFailed
    (if Exn.is_interrupt error then Cancelled
     else PersistenceIO (error_message error))

fun prepare_compaction_with_checkpoint checkpoint writer thresholds =
  prepare_kind checkpoint writer Compaction (SOME thresholds)

fun prepare_compaction writer thresholds =
  prepare_compaction_with_checkpoint (fn () => ()) writer thresholds

fun prepare_migration_with_checkpoint checkpoint writer =
  prepare_kind checkpoint writer Migration NONE

fun prepare_migration writer =
  prepare_migration_with_checkpoint (fn () => ()) writer

fun same_source_with_checkpoint checkpoint
      (MaintenanceSource expected) bytes replayed =
  case #header replayed of
      NONE => false
    | SOME journal_header =>
        header_schema_version journal_header = #schema expected andalso
        header_store_id journal_header = #store_id expected andalso
        #current_epoch replayed = #epoch expected andalso
        #sequence replayed = #sequence expected andalso
        #committed_digest replayed = #digest expected andalso
        sha1_with_checkpoint checkpoint bytes = #bytes_digest expected
        andalso (checkpoint (); true)

fun maintenance_pending_equal (left : maintenance_pending, right) =
  left = right

fun maintenance_failed pending error = MaintenanceNotDurable
  {pending = pending,
   error = if Exn.is_interrupt error then Cancelled
           else PersistenceIO (error_message error)}

fun unique_maintenance_path target label =
  target ^ "." ^ label ^ "." ^ Portable.unique_tmp_suffix ()

fun sync_open_state ops state_fd root =
  (#sync ops state_fd; #sync_directory ops root)

fun write_staged_with_checkpoint checkpoint (ops : writer_ops) path
      contents =
  let
    val _ = checkpoint ()
    val fd = Posix.FileSys.createf
      (path, Posix.FileSys.O_RDWR,
       Posix.FileSys.O.flags [Posix.FileSys.O.nonblock],
       Posix.FileSys.S.flags
         [Posix.FileSys.S.irusr, Posix.FileSys.S.iwusr])
    fun close () = Posix.IO.close fd
    val _ = Posix.IO.setfd (fd, Posix.IO.FD.flags [Posix.IO.FD.cloexec])
      handle error => (close () handle _ => (); raise error)
    val _ = if regular_descriptor fd then () else
      (close (); raise ERR "maintenance" "temporary is not a regular file")
    fun write offset =
      if offset = String.size contents then checkpoint ()
      else
        let
          val count = Int.min (65536, String.size contents - offset)
          val text = slice_with_checkpoint checkpoint contents offset count
          val bytes = Byte.stringToBytes text
          fun chunk position =
            if position = count then checkpoint ()
            else
              let
                val _ = checkpoint ()
                val written = #write_vec ops
                  (fd, Word8VectorSlice.slice (bytes, position, NONE))
                val _ = checkpoint ()
                val _ = if written > 0 then () else
                  raise ERR "maintenance" "temporary write made no progress"
              in chunk (position + written) end
          val _ = chunk 0
        in write (offset + count) end
    val result = Exn.capture (fn () =>
      (checkpoint (); #truncate ops (fd, Position.fromInt 0);
       write 0; #sync ops fd; checkpoint ())) ()
    val _ = close ()
  in Exn.release result end

fun one_maintenance_attempt writer
      (pending as MaintenancePending request) cancelled attempts backoff =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original_attributes => let
      val fields = writer_fields writer
      fun restore action argument =
        Thread_Attributes.with_attributes original_attributes
          (fn _ => action argument)
      fun poll () =
        if restore cancelled () then raise Interrupt else ()
      val ops = #ops fields
      val lock_fd = open_lock (#lock_path fields)
      fun close_lock () = Posix.IO.close lock_fd handle OS.SysErr _ => ()
      val acquired =
        (acquire original_attributes cancelled attempts backoff
           (#try_lock ops) (#mutex fields) lock_fd
         handle error => (close_lock (); raise error))
    in
      if not acquired then
        (close_lock ();
         MaintenanceNotDurable
           {pending = pending,
            error = if restore cancelled () then Cancelled
                    else LockUnavailable})
      else
        let
          fun finish result =
            let
              val released = Exn.capture (fn () => release (#unlock ops)
                (#mutex fields) lock_fd) ()
              val _ = close_lock ()
            in
              case released of
                  Exn.Res () => result
                | Exn.Exn error => case result of
                      MaintenanceNotDurable _ => result
                    | MaintenanceUnavailable _ => result
                    | MaintenanceDurable _ =>
                        maintenance_failed pending error
            end
          val staged = ref ([] : string list)
          fun remove path = OS.FileSys.remove path handle OS.SysErr _ => ()
          fun stage target label contents =
            let
              val temporary = unique_maintenance_path target label
              val _ = staged := temporary :: !staged
              val _ = write_staged_with_checkpoint poll ops temporary contents
              val validated = state_bytes_with_checkpoint poll temporary
              val _ = if hhLearnData.canonical_string_equal_with_checkpoint
                poll (validated, contents) then () else
                raise ERR "maintenance" "temporary validation failed"
            in temporary end
          fun recovery directory label contents =
            let
              val _ = poll ()
              val _ = hhPosixFS.ensure_directory directory
              fun choose next =
                let val target = OS.Path.concat (directory,
                  label ^ Portable.unique_tmp_suffix () ^ "-" ^
                  Int.toString next)
                in
                  poll ();
                  if OS.FileSys.access (target, [])
                    handle OS.SysErr _ => false then choose (next + 1)
                  else (#recovery_counter fields := next; target)
                end
              val target = choose (!(#recovery_counter fields) + 1)
              val temporary = stage target "tmp" contents
            in (temporary, target, directory) end
          val result = Exn.capture (fn () =>
            let
              (* Acquisition may itself request cancellation.  No validation
                 or staging is allowed before this first protected poll. *)
              val _ = poll ()
              val bytes = state_bytes_with_checkpoint poll (#state_path fields)
              val replayed = replay_bytes_with_checkpoint poll bytes
              val MaintenanceSource source = #source request
              fun durable_current () = MaintenanceDurable
                {kind = #kind request, epoch = #current_epoch replayed,
                 sequence = #sequence replayed,
                 digest = #committed_digest replayed,
                 committed_bytes = #committed_bytes replayed}
            in
              case status_error replayed of
                  SOME error => MaintenanceNotDurable
                    {pending = pending, error = error}
                | NONE => (case #header replayed of
                    NONE => MaintenanceNotDurable
                      {pending = pending,
                       error = JournalRejected (#status replayed)}
                  | SOME journal_header =>
                    let
                      val actual_id = header_store_id journal_header
                      val expected_id = Option.getOpt
                        (!(#adopted_store_id fields), actual_id)
                      val _ = poll ()
                      val _ = if actual_id = expected_id andalso
                        not (isSome (!(#adopted_store_id fields))) then
                          #adopted_store_id fields := SOME actual_id else ()
                    in
                      if actual_id <> expected_id then
                        MaintenanceNotDurable
                          {pending = pending, error = StoreIdentityChanged
                            {expected = expected_id, actual = actual_id}}
                      else if actual_id <> #store_id source then
                        MaintenanceNotDurable
                          {pending = pending, error = StoreIdentityChanged
                            {expected = #store_id source, actual = actual_id}}
                      else if prefix_with_checkpoint poll
                          (#target_bytes request) bytes andalso
                          #status replayed = Clean then
                        let
                          val _ = poll ()
                          (* This is acknowledgment of an earlier uncertain
                             publication, not a new replacement. *)
                          val fd = open_state (#state_path fields)
                          val result = Exn.capture (fn () =>
                            (poll (); Thread_Attributes.with_attributes
                              Thread_Attributes.no_interrupts (fn _ =>
                                (sync_open_state ops fd (#root fields);
                                 durable_current ())))) ()
                          val _ = Posix.IO.close fd
                        in Exn.release result end
                      else if not (same_source_with_checkpoint poll
                        (#source request) bytes replayed) then
                        MaintenanceNotDurable
                          {pending = pending, error = SourceAdvanced
                            {expected = #sequence source,
                             actual = #sequence replayed}}
                      else
                        let
                          val tail = slice_with_checkpoint poll bytes
                            (#committed_bytes replayed)
                            (String.size bytes - #committed_bytes replayed)
                          val recoveries =
                            (if tail = "" then [] else
                               [recovery (OS.Path.concat
                                 (#root fields, "learning-recovery"))
                                 "state-tail-" tail]) @
                            (case #kind request of
                                 Compaction => []
                               | Migration => [recovery (OS.Path.concat
                                   (#root fields, "learning-recovery"))
                                   "state-schema1-" bytes])
                          val temporary = stage (#state_path fields)
                            "maintenance" (#target_bytes request)
                          val _ = List.app (fn (old, new, directory) =>
                            (#rename ops {old = old, new = new};
                             #sync_directory ops directory)) recoveries
                          (* Recovery additions are safe with the original
                             state intact.  Persist their parent before the
                             primary replacement, then check cancellation at
                             that last reversible boundary. *)
                          val _ = if null recoveries then () else
                            #sync_directory ops (#root fields)
                          val _ = poll ()
                        in
                          Thread_Attributes.with_attributes
                            Thread_Attributes.no_interrupts (fn _ =>
                              (#rename ops {old = temporary,
                                 new = #state_path fields};
                               #sync_directory ops (#root fields);
                               #adopted_store_id fields := SOME actual_id;
                               MaintenanceDurable
                                 {kind = #kind request, epoch = #epoch request,
                                  sequence = #target_sequence request,
                                  digest = #target_digest request,
                                  committed_bytes =
                                    String.size (#target_bytes request)}))
                        end
                    end)
            end) ()
          val _ = List.app remove (!staged)
          val outcome = case result of
              Exn.Res value => value
            | Exn.Exn error => maintenance_failed pending error
        in finish outcome end
    end)
  handle error => maintenance_failed pending error

fun run_maintenance_attempts writer pending cancelled attempts backoff =
  let
    fun loop 0 last = last
      | loop remaining _ =
          let
            val outcome = one_maintenance_attempt writer pending cancelled
              attempts backoff
          in
            case outcome of
                MaintenanceDurable _ => outcome
              | MaintenanceNotDurable {error = Cancelled, ...} => outcome
              | MaintenanceNotDurable {error = SourceAdvanced _, ...} =>
                  outcome
              | MaintenanceNotDurable
                  {error = StoreIdentityChanged _, ...} => outcome
              | MaintenanceNotDurable {error = JournalRejected _, ...} =>
                  outcome
              | _ => if remaining = 1 then outcome
                     else ((if Time.> (backoff, Time.zeroTime) then
                              OS.Process.sleep backoff else ();
                            loop (remaining - 1) outcome)
                           handle error => maintenance_failed pending error)
          end
    val fallback = MaintenanceNotDurable
      {pending = pending, error = LockUnavailable}
  in if attempts <= 0 then fallback else loop attempts fallback end

fun publish_maintenance writer {pending, cancelled, attempts, backoff} =
  run_maintenance_attempts writer pending cancelled attempts backoff

val retry_maintenance = publish_maintenance

fun run_prepared prepare writer cancelled attempts backoff =
  let
    fun loop remaining outstanding =
      case prepare writer of
          MaintenanceNotRequired => outstanding
        | MaintenancePreparationFailed error =>
            (case outstanding of
                 SOME (MaintenanceNotDurable {pending, ...}) =>
                   SOME (MaintenanceNotDurable
                     {pending = pending, error = error})
               | SOME outcome => SOME outcome
               | NONE => SOME (MaintenanceUnavailable error))
        | MaintenancePrepared pending =>
            let val outcome = publish_maintenance writer
              {pending = pending, cancelled = cancelled,
               attempts = remaining, backoff = backoff}
            in
              case outcome of
                  MaintenanceNotDurable {error = SourceAdvanced _, ...} =>
                    if remaining > 1 then
                      loop (remaining - 1) (SOME outcome)
                    else SOME outcome
                | _ => SOME outcome
            end
  in loop attempts NONE end

fun compact writer {thresholds, cancelled, attempts, backoff} =
  run_prepared (fn writer => prepare_compaction writer thresholds)
    writer cancelled attempts backoff

fun migrate writer {cancelled, attempts, backoff} =
  run_prepared prepare_migration writer cancelled attempts backoff

end
