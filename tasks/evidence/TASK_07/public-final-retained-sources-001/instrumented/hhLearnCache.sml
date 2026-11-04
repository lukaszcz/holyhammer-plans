structure hhLearnCache :> hhLearnCache =
struct

val ERR = Feedback.mk_HOL_ERR "hhLearnCache"
exception CallbackFailure of exn
val cache_schema = 1
val assembled_schema = 1
val byte_order = "big-endian"
val integer_encoding = "unsigned-fixed-64"
val hash_algorithm = "aiLib.hash-string-poly263-v1"
val magic = "HOL4HHI1"
val assembled_magic = "HOL4HHA1"
val endian_marker = 16909060
val encoding_tag = 1
val header_size = 68

type compatibility_key =
  {canonical_digest : string, canonical_schema : string,
   extractor : string, variant_digest : string,
   hash_algorithm : string, hash_modulus : int,
   kernel_schema : string, raw_schema : string,
   policy : string, constants : string,
   revision : string option, view : string option,
   epoch : IntInf.int option, generation : IntInf.int option}

type document_contribution =
  {document : string, features : int list}
type candidate_contribution =
  {fact : string, statement : string, aliases : string list,
   ordinal : int, document : string, pure_logic : bool}
type witness_contribution =
  {identity : string, admitted : bool, eligible : bool,
   definition : bool, intact : bool, original_count : int}
type observation_contribution =
  {observation : string, document : string, premises : string list,
   witnesses : witness_contribution list}

datatype artifact = Artifact of
  {key : compatibility_key,
   documents : document_contribution list,
   candidates : candidate_contribution list,
   observations : observation_contribution list}

datatype assembled_artifact = AssembledArtifact of
  {key : compatibility_key, counts : hhLearn.integer_model_counts}

datatype rebuild_reason = Missing | Rejected of string
type metrics =
  {conversions : int, cache_hits : int, bytes_read : IntInf.int,
   bytes_written : IntInf.int,
   rebuilds : (string * rebuild_reason) list}
exception CacheFailure of {cause : exn, metrics : metrics}
type binary_reader =
  {read : int -> Word8Vector.vector, close : unit -> unit}
type reader_factory = string -> binary_reader

val empty_metrics : metrics =
  {conversions = 0, cache_hits = 0, bytes_read = 0,
   bytes_written = 0, rebuilds = []}

fun add_metrics (left : metrics) (right : metrics) : metrics =
  {conversions = #conversions left + #conversions right,
   cache_hits = #cache_hits left + #cache_hits right,
   bytes_read = #bytes_read left + #bytes_read right,
   bytes_written = #bytes_written left + #bytes_written right,
   rebuilds = #rebuilds left @ #rebuilds right}

fun sha1_text_with_checkpoint checkpoint text =
  let
    val _ = checkpoint ()
    val length = String.size text
    fun input (offset, wanted) =
      let
        val count = Int.min (wanted, length - offset)
        fun byte index =
          let
            val _ = if index mod 1024 = 0 then checkpoint () else ()
          in Byte.charToByte (String.sub (text, offset + index)) end
      in (Word8Vector.tabulate (count, byte), offset + count) end
    val result = SHA1.sha1String input 0
    val _ = checkpoint ()
  in result end
fun sha1_text text = sha1_text_with_checkpoint (fn () => ()) text

fun frame text = Int.toString (size text) ^ ":" ^ text
fun optional_frame NONE = frame "none"
  | optional_frame (SOME text) = frame "some" ^ frame text
fun optional_int NONE = optional_frame NONE
  | optional_int (SOME value) = optional_frame (SOME (IntInf.toString value))

fun key_canonical (key : compatibility_key) = String.concat
  [frame "hhLearnCache.key.v1",
   frame (#canonical_digest key), frame (#canonical_schema key),
   frame (#extractor key), frame (#variant_digest key),
   frame (#hash_algorithm key), frame (Int.toString (#hash_modulus key)),
   frame (#kernel_schema key), frame (#raw_schema key),
   frame (#policy key), frame (#constants key),
   optional_frame (#revision key), optional_frame (#view key),
   optional_int (#epoch key), optional_int (#generation key)]

fun key_digest key = sha1_text (key_canonical key)

fun first_mismatch [] = NONE
  | first_mismatch ((name, equal) :: fields) =
      if equal then first_mismatch fields else SOME name

fun key_mismatch (expected : compatibility_key)
                 (actual : compatibility_key) =
  first_mismatch
    [("canonical digest",
      #canonical_digest expected = #canonical_digest actual),
     ("canonical schema",
      #canonical_schema expected = #canonical_schema actual),
     ("extractor", #extractor expected = #extractor actual),
     ("feature variant", #variant_digest expected = #variant_digest actual),
     ("hash algorithm",
      #hash_algorithm expected = #hash_algorithm actual),
     ("hash modulus", #hash_modulus expected = #hash_modulus actual),
     ("kernel schema", #kernel_schema expected = #kernel_schema actual),
     ("raw schema", #raw_schema expected = #raw_schema actual),
     ("training policy", #policy expected = #policy actual),
     ("learner constants", #constants expected = #constants actual),
     ("revision", #revision expected = #revision actual),
     ("view", #view expected = #view actual),
     ("epoch", #epoch expected = #epoch actual),
     ("generation", #generation expected = #generation actual)]

fun checked_map checkpoint function items =
  (checkpoint ();
   map (fn item =>
     let val result = function item val _ = checkpoint () in result end) items
   before checkpoint ())
fun checked_map_partial checkpoint function items =
  (checkpoint ();
   List.mapPartial
     (fn item => let val result = function item val _ = checkpoint ()
                 in result end) items
   before checkpoint ())
fun checked_foldl checkpoint function initial items =
  (checkpoint ();
   foldl (fn (item, state) =>
     let val result = function (item, state) val _ = checkpoint ()
     in result end) initial items
   before checkpoint ())
fun checked_reverse checkpoint items =
  checked_foldl checkpoint op:: [] items
fun checked_length checkpoint items =
  checked_foldl checkpoint (fn (_, count) => count + 1) 0 items
fun checked_all checkpoint predicate items =
  (checkpoint ();
   List.all (fn item =>
     let val result = predicate item val _ = checkpoint () in result end)
     items before checkpoint ())
fun checked_app checkpoint function items =
  (checkpoint ();
   List.app (fn item => (function item; checkpoint ())) items
   before checkpoint ())
fun checked_concat checkpoint rows = checked_reverse checkpoint
  (checked_foldl checkpoint
    (fn (row, result) => checked_foldl checkpoint op:: result row) [] rows)
fun checked_append checkpoint left right =
  let
    val _ = checkpoint ()
    fun append [] = right
      | append (item :: rest) = (checkpoint (); item :: append rest)
    val result = append left
    val _ = checkpoint ()
  in result end
fun bytes_to_string_with_checkpoint checkpoint bytes =
  let
    val _ = checkpoint ()
    val result = CharVector.tabulate (Word8Vector.length bytes, fn index =>
      let val value = Byte.byteToChar (Word8Vector.sub (bytes, index))
          val _ = if index mod 1024 = 0 then checkpoint () else ()
      in value end)
    val _ = checkpoint ()
  in result end
fun string_to_bytes_with_checkpoint checkpoint text =
  let
    val _ = checkpoint ()
    val result = Word8Vector.tabulate (String.size text, fn index =>
      let val value = Byte.charToByte (String.sub (text, index))
          val _ = if index mod 1024 = 0 then checkpoint () else ()
      in value end)
    val _ = checkpoint ()
  in result end
fun checked_string_concat checkpoint chunks =
  let
    val total = checked_foldl checkpoint
      (fn (chunk, count) => count + String.size chunk) 0 chunks
    val remaining = ref chunks
    val current = ref ""
    val offset = ref 0
    fun advance () = case !remaining of
        [] => raise ERR "checked_string_concat" "length mismatch"
      | chunk :: rest =>
          (remaining := rest; current := chunk; offset := 0;
           if chunk = "" then (checkpoint (); advance ()) else ())
    fun next index =
      let
        val _ = if !offset = String.size (!current) then advance () else ()
        val value = String.sub (!current, !offset)
        val _ = offset := !offset + 1
        val _ = if index mod 1024 = 0 then checkpoint () else ()
      in value end
    val result = if total = 0 then "" else CharVector.tabulate (total, next)
    val _ = checkpoint ()
  in result end

val string_compare_with_checkpoint =
  hhLearnData.compare_canonical_strings_with_checkpoint

fun frame_with_checkpoint checkpoint text = checked_string_concat checkpoint
  [Int.toString (String.size text), ":", text]
fun optional_frame_with_checkpoint checkpoint NONE =
      frame_with_checkpoint checkpoint "none"
  | optional_frame_with_checkpoint checkpoint (SOME text) =
      checked_string_concat checkpoint
        [frame_with_checkpoint checkpoint "some",
         frame_with_checkpoint checkpoint text]
fun optional_int_with_checkpoint checkpoint NONE =
      optional_frame_with_checkpoint checkpoint NONE
  | optional_int_with_checkpoint checkpoint (SOME value) =
      optional_frame_with_checkpoint checkpoint (SOME (IntInf.toString value))

fun key_canonical_with_checkpoint checkpoint (key : compatibility_key) =
  let
    val _ = checkpoint ()
    val result = checked_string_concat checkpoint
      [frame_with_checkpoint checkpoint "hhLearnCache.key.v1",
       frame_with_checkpoint checkpoint (#canonical_digest key),
       frame_with_checkpoint checkpoint (#canonical_schema key),
       frame_with_checkpoint checkpoint (#extractor key),
       frame_with_checkpoint checkpoint (#variant_digest key),
       frame_with_checkpoint checkpoint (#hash_algorithm key),
       frame_with_checkpoint checkpoint (Int.toString (#hash_modulus key)),
       frame_with_checkpoint checkpoint (#kernel_schema key),
       frame_with_checkpoint checkpoint (#raw_schema key),
       frame_with_checkpoint checkpoint (#policy key),
       frame_with_checkpoint checkpoint (#constants key),
       optional_frame_with_checkpoint checkpoint (#revision key),
       optional_frame_with_checkpoint checkpoint (#view key),
       optional_int_with_checkpoint checkpoint (#epoch key),
       optional_int_with_checkpoint checkpoint (#generation key)]
    val _ = checkpoint ()
  in result end
fun key_digest_with_checkpoint checkpoint key =
  sha1_text_with_checkpoint checkpoint
    (key_canonical_with_checkpoint checkpoint key)

fun checked_sort checkpoint compare values =
  let
    fun split ([], left, right) =
          (checked_reverse checkpoint left,
           checked_reverse checkpoint right)
      | split ([item], left, right) =
          (checkpoint ();
           (checked_reverse checkpoint (item :: left),
            checked_reverse checkpoint right))
      | split (left_item :: right_item :: rest, left, right) =
          (checkpoint ();
           split (rest, left_item :: left, right_item :: right))
    fun merge ([], right) = right
      | merge (left, []) = left
      | merge (left as left_item :: left_rest,
               right as right_item :: right_rest) =
          (checkpoint ();
           case compare (left_item, right_item) of
               GREATER => right_item :: merge (left, right_rest)
             | _ => left_item :: merge (left_rest, right))
    fun sort [] = []
      | sort [item] = (checkpoint (); [item])
      | sort items =
          let val (left, right) = split (items, [], [])
          in merge (sort left, sort right) end
    val _ = checkpoint ()
    val result = sort values
    val _ = checkpoint ()
  in result end

fun sort_unique_with_checkpoint checkpoint compare items =
  let
    fun collect [] = []
      | collect [item] = (checkpoint (); [item])
      | collect (left :: right :: rest) =
          (checkpoint ();
           if compare (left, right) = EQUAL then collect (right :: rest)
           else left :: collect (right :: rest))
    val _ = checkpoint ()
    val result = collect (checked_sort checkpoint compare items)
    val _ = checkpoint ()
  in result end

fun sort_unique compare items =
  sort_unique_with_checkpoint (fn () => ()) compare items

fun hash_string_with_checkpoint checkpoint text =
  let
    fun loop (index, value) =
      if index = String.size text then value
      else
        (checkpoint ();
         loop (index + 1,
           (value * 263 + Char.ord (String.sub (text, index))) mod
             aiLib.hash_modulo))
    val _ = checkpoint ()
    val result = loop (0, 0)
    val _ = checkpoint ()
  in result end

fun variant_digest_with_checkpoint checkpoint evidence =
  let
    val _ = checkpoint ()
    fun variants item =
      checked_append checkpoint
        (checked_map checkpoint hhLearnData.fact_record_variant
          (hhLearnData.evidence_facts item))
        (checked_map checkpoint (hhLearnData.document_variant o
          hhLearnData.document_record_id)
          (hhLearnData.evidence_documents item))
    val variants = checked_concat checkpoint
      (checked_map checkpoint variants evidence)
    val canonical = sort_unique_with_checkpoint checkpoint
      (string_compare_with_checkpoint checkpoint)
      (checked_map checkpoint hhLearnData.feature_variant_canonical variants)
  in sha1_text_with_checkpoint checkpoint
    (checked_string_concat checkpoint
      (checked_map checkpoint (frame_with_checkpoint checkpoint) canonical))
  before checkpoint () end

fun variant_digest evidence =
  variant_digest_with_checkpoint (fn () => ()) evidence

fun merge_observations_with_checkpoint checkpoint observations =
  let
    val _ = checkpoint ()
    val sorted = checked_sort checkpoint
      (hhLearnData.observation_compare_with_checkpoint checkpoint) observations
    fun collect [] = []
      | collect [item] = (checkpoint (); [item])
      | collect (left :: right :: rest) =
          (checkpoint ();
           if hhLearnData.observation_compare_with_checkpoint checkpoint
                (left, right) = EQUAL then
             collect (hhLearnData.merge_observation_with_checkpoint checkpoint
               left right :: rest)
           else left :: collect (right :: rest))
    val result = collect sorted
    val _ = checkpoint ()
  in result end

fun merge_source_proofs_with_checkpoint checkpoint proofs =
  let
    val _ = checkpoint ()
    val sorted = checked_sort checkpoint
      (hhLearnData.source_proof_compare_with_checkpoint checkpoint) proofs
    fun collect [] = []
      | collect [item] = (checkpoint (); [item])
      | collect (left :: right :: rest) =
          (checkpoint ();
           if hhLearnData.source_proof_compare_with_checkpoint checkpoint
                (left, right) = EQUAL then
             collect
               (hhLearnData.replace_source_proof_with_checkpoint checkpoint
                 left right :: rest)
           else left :: collect (right :: rest))
    val result = collect sorted
    val _ = checkpoint ()
  in result end

fun canonical_metadata_with_checkpoint checkpoint evidence =
  let
    val _ = checkpoint ()
    val documents = sort_unique_with_checkpoint checkpoint
      (hhLearnData.document_compare_with_checkpoint checkpoint)
      (checked_concat checkpoint (checked_map checkpoint
        (fn item => checked_map checkpoint hhLearnData.document_record_id
          (hhLearnData.evidence_documents item)) evidence))
    val by_variant = checked_foldl checkpoint (fn (document, table) =>
      let
        val variant = hhLearnData.feature_variant_canonical
          (hhLearnData.document_variant document)
        val canonical = hhLearnData.document_canonical document
      in
        case Redblackmap.peek (table, variant) of
            NONE => Redblackmap.insert (table, variant, canonical)
          | SOME old => if old = canonical then table else
              raise ERR "convert" "ambiguous feature-variant document"
      end) (Redblackmap.mkDict
        (string_compare_with_checkpoint checkpoint)) documents
    val facts = checked_sort checkpoint
      (hhLearnData.fact_record_inventory_compare_with_checkpoint checkpoint)
      (checked_concat checkpoint
        (checked_map checkpoint hhLearnData.evidence_facts evidence))
    fun candidate fact =
      let
        val id = hhLearnData.fact_record_id fact
        val variant = hhLearnData.feature_variant_canonical
          (hhLearnData.fact_record_variant fact)
        val document = case Redblackmap.peek (by_variant, variant) of
            SOME value => value
          | NONE => raise ERR "convert" "candidate document is missing"
      in
        {fact = hhLearnData.fact_id_canonical id,
         statement = hhLearnData.fact_id_statement id,
         aliases = hhLearnData.fact_record_aliases fact,
         ordinal = hhLearnData.fact_record_inventory_ordinal fact,
         document = document,
         pure_logic = hhLearnData.fact_record_pure_logic fact} :
        candidate_contribution
      end
    val candidates = checked_map checkpoint candidate facts
    val sources = merge_source_proofs_with_checkpoint checkpoint
      (checked_concat checkpoint
        (checked_map checkpoint hhLearnData.evidence_source_proofs evidence))
    val direct = checked_concat checkpoint
      (checked_map checkpoint hhLearnData.evidence_observations evidence)
    val observations = merge_observations_with_checkpoint checkpoint
      (checked_append checkpoint direct (checked_map_partial checkpoint
        (hhLearnData.source_proof_projection_with_checkpoint checkpoint)
        sources))
    fun witness item =
      let val dependency = hhLearnData.source_witness_evidence item in
        {identity = hhLearnData.source_witness_canonical item,
         admitted = hhLearnData.source_witness_admitted item,
         eligible = hhLearnData.source_witness_eligible item,
         definition = hhLearnData.source_witness_definition item,
         intact = hhLearnData.dependency_intact dependency,
         original_count = hhLearnData.dependency_original_count dependency} :
        witness_contribution
      end
    fun observation item =
      {observation = hhLearnData.observation_id_canonical
         (hhLearnData.observation_id item),
       document = hhLearnData.document_canonical
         (hhLearnData.observation_document item),
       premises = checked_map checkpoint hhLearnData.fact_id_canonical
         (hhLearnData.observation_premises item),
       witnesses = checked_map checkpoint witness
         (hhLearnData.observation_witnesses item)} :
      observation_contribution
    val result =
      (documents, candidates, checked_map checkpoint observation observations)
    val _ = checkpoint ()
  in result end

fun canonical_metadata evidence =
  canonical_metadata_with_checkpoint (fn () => ()) evidence

fun convert_with_checkpoint_unprofiled checkpoint {key, evidence} =
  let
    val _ = checkpoint ()
    val _ = if #hash_algorithm key = hash_algorithm andalso
      #hash_modulus key = aiLib.hash_modulo then () else
      raise ERR "convert" "requested integer hash regime is not active"
    val _ = if #kernel_schema key = Thm.kernelid andalso
      #raw_schema key = mlFeature.raw_format_schema then () else
      raise ERR "convert" "kernel or raw representation schema is not active"
    val _ = if #variant_digest key =
      variant_digest_with_checkpoint checkpoint evidence then () else
      raise ERR "convert" "feature-variant digest does not match evidence"
    val _ = if checked_all checkpoint (fn item =>
      hhLearnData.compatibility_extractor
        (hhLearnData.evidence_compatibility item) = #extractor key) evidence
      then () else raise ERR "convert" "extractor does not match evidence"
    val (documents, candidates, observations) =
      canonical_metadata_with_checkpoint checkpoint evidence
    fun integer_features document = sort_unique_with_checkpoint checkpoint
      Int.compare (checked_map checkpoint
        (hash_string_with_checkpoint checkpoint)
        (hhLearnData.document_features document))
    val conversions = checked_foldl checkpoint (fn (document, count) =>
      count + checked_foldl checkpoint (fn (_, total) => total + 1) 0
        (hhLearnData.document_features document)) 0 documents
    val document_rows = checked_map checkpoint (fn document =>
      {document = hhLearnData.document_canonical document,
       features = integer_features document} : document_contribution)
      documents
    val result =
      (Artifact {key = key, documents = document_rows,
         candidates = candidates, observations = observations}, conversions)
    val _ = checkpoint ()
  in result end

fun convert_with_checkpoint checkpoint fields =
  hhReadinessMetrics.measure hhReadinessMetrics.Conversion (fn () =>
    let
      val result as (_, conversions) =
        convert_with_checkpoint_unprofiled checkpoint fields
      val _ = hhReadinessMetrics.count "conversions"
        (IntInf.fromInt conversions)
    in result end)

fun convert fields = convert_with_checkpoint (fn () => ()) fields

fun canonical_candidates evidence =
  let val (_, candidates, _) = canonical_metadata evidence in candidates end

fun canonical_observations evidence =
  let val (_, _, observations) = canonical_metadata evidence
  in observations end

fun artifact_key (Artifact {key, ...}) = key
fun artifact_documents (Artifact {documents, ...}) = documents
fun artifact_candidates (Artifact {candidates, ...}) = candidates
fun artifact_observations (Artifact {observations, ...}) = observations

fun add_u width value chunks =
  let
    val _ = if value >= 0 then () else
      raise ERR "encode" "negative unsigned integer"
    fun bytes (0, current, result) =
          if current = 0 then result else
            raise ERR "encode" "unsigned integer is too large"
      | bytes (remaining, current, result) =
          bytes (remaining - 1, current div 256,
            Char.chr (IntInf.toInt (current mod 256)) :: result)
  in String.implode (bytes (width, value, [])) :: chunks end

fun add_u32 value chunks = add_u 4 value chunks
fun add_u64 value chunks = add_u 8 value chunks
fun add_bool value chunks =
  String.str (if value then Char.chr 1 else Char.chr 0) :: chunks
fun add_string value chunks =
  add_u64 (IntInf.fromInt (size value)) (value :: chunks)
fun add_optional_string value chunks = case value of
    NONE => add_bool false chunks
  | SOME text => add_bool true (add_string text chunks)
fun add_optional_int value chunks = case value of
    NONE => add_bool false chunks
  | SOME number => add_bool true (add_u64 number chunks)
fun add_list_with_checkpoint checkpoint add items chunks =
  let
    val _ = checkpoint ()
    val count = checked_foldl checkpoint (fn (_, total) => total + 1) 0 items
    val result = add_u64 (IntInf.fromInt count)
      (foldr (fn (item, rest) =>
         let val result = add item rest val _ = checkpoint () in result end)
         chunks items)
    val _ = checkpoint ()
  in result end
fun add_list add items chunks =
  add_list_with_checkpoint (fn () => ()) add items chunks

fun encode_key (key : compatibility_key) chunks =
  add_string (#canonical_digest key)
  (add_string (#canonical_schema key)
  (add_string (#extractor key)
  (add_string (#variant_digest key)
  (add_string (#hash_algorithm key)
  (add_u64 (IntInf.fromInt (#hash_modulus key))
  (add_string (#kernel_schema key)
  (add_string (#raw_schema key)
  (add_string (#policy key)
  (add_string (#constants key)
  (add_optional_string (#revision key)
  (add_optional_string (#view key)
  (add_optional_int (#epoch key)
  (add_optional_int (#generation key) chunks)))))))))))))

fun encode_witness (row : witness_contribution) chunks =
  add_string (#identity row)
  (add_bool (#admitted row)
  (add_bool (#eligible row)
  (add_bool (#definition row)
  (add_bool (#intact row)
  (add_u64 (IntInf.fromInt (#original_count row)) chunks)))))

fun encode_observation (row : observation_contribution) chunks =
  add_string (#observation row)
  (add_string (#document row)
  (add_list add_string (#premises row)
  (add_list encode_witness (#witnesses row) chunks)))

fun encode_candidate (row : candidate_contribution) chunks =
  add_string (#fact row)
  (add_string (#statement row)
  (add_list add_string (#aliases row)
  (add_u64 (IntInf.fromInt (#ordinal row))
  (add_string (#document row)
  (add_bool (#pure_logic row) chunks)))))

fun encode_document (row : document_contribution) chunks =
  add_string (#document row)
  (add_list (fn feature => add_u64 (IntInf.fromInt feature))
    (#features row) chunks)

fun payload_with_checkpoint checkpoint
    (Artifact {key, documents, candidates, observations}) =
  let
    fun observation row chunks =
      add_string (#observation row)
      (add_string (#document row)
      (add_list_with_checkpoint checkpoint add_string (#premises row)
      (add_list_with_checkpoint checkpoint encode_witness
        (#witnesses row) chunks)))
    fun candidate row chunks =
      add_string (#fact row)
      (add_string (#statement row)
      (add_list_with_checkpoint checkpoint add_string (#aliases row)
      (add_u64 (IntInf.fromInt (#ordinal row))
      (add_string (#document row)
      (add_bool (#pure_logic row) chunks)))))
    fun document row chunks =
      add_string (#document row)
      (add_list_with_checkpoint checkpoint
        (fn feature => add_u64 (IntInf.fromInt feature))
        (#features row) chunks)
  in checked_string_concat checkpoint (encode_key key
    (add_list_with_checkpoint checkpoint document documents
    (add_list_with_checkpoint checkpoint candidate candidates
    (add_list_with_checkpoint checkpoint observation observations []))))
  end

fun payload artifact = payload_with_checkpoint (fn () => ()) artifact

fun encode_with_checkpoint checkpoint artifact =
  let
    val body = payload_with_checkpoint checkpoint artifact
    val header = checked_string_concat checkpoint
      (magic :: add_u32 (IntInf.fromInt cache_schema)
      (add_u32 (IntInf.fromInt endian_marker)
      (add_u32 (IntInf.fromInt encoding_tag)
      (add_u64 (IntInf.fromInt (size body))
        [sha1_text_with_checkpoint checkpoint body]))))
    val result = string_to_bytes_with_checkpoint checkpoint
      (checked_string_concat checkpoint [header, body])
    val _ = checkpoint ()
  in result end

fun encode artifact = encode_with_checkpoint (fn () => ()) artifact

fun encode_frequency (feature, count) chunks =
  add_u64 (IntInf.fromInt feature)
    (add_u64 (IntInf.fromInt count) chunks)

fun encode_integer_document (row : hhLearn.integer_document) chunks =
  add_string (#document row)
    (add_list (fn feature => add_u64 (IntInf.fromInt feature))
      (#features row) chunks)

fun encode_reference (document, count) chunks =
  add_string document (add_u64 (IntInf.fromInt count) chunks)

fun encode_candidate_counts
      (row : hhLearn.integer_candidate_counts) chunks =
  add_string (#fact row)
    (add_string (#name row)
    (add_u64 (IntInf.fromInt (#total row))
    (add_list encode_frequency (#frequencies row) chunks)))

fun encode_observation_state
      (row : hhLearn.integer_observation_state) chunks =
  add_string (#observation row)
    (add_bool (#active row)
    (add_list add_string (#effective row)
    (add_list (fn feature => add_u64 (IntInf.fromInt feature))
      (#features row) chunks)))

(* Lists retain their original immutable rows. Iterator tasks create only
   the current row/feature; neither pass retains per-field chunk lists. *)
datatype binary_field =
    BinaryText of string
  | BinarySequence of binary_field list
  | BinaryRows of (unit -> (unit -> binary_field option))

fun binary_unsigned width value = BinaryText (hd (add_u width value []))
fun binary_int value = binary_unsigned 8 (IntInf.fromInt value)
fun binary_string text = BinarySequence
  [binary_int (String.size text), BinaryText text]
fun binary_list checkpoint field rows = BinarySequence
  [binary_int (checked_length checkpoint rows), BinaryRows (fn () =>
    let val remaining = ref rows
        fun next () = case !remaining of
            [] => NONE
          | item :: rest =>
              (checkpoint (); remaining := rest; SOME (field item))
    in next end)]

fun assembled_fields checkpoint (AssembledArtifact {key, counts}) =
  let
    fun document (row : hhLearn.integer_document) = BinarySequence
      [binary_string (#document row),
       binary_list checkpoint binary_int (#features row)]
    fun reference (name, count) = BinarySequence
      [binary_string name, binary_int count]
    fun frequency (feature, count) = BinarySequence
      [binary_int feature, binary_int count]
    fun candidate (row : hhLearn.integer_candidate_counts) = BinarySequence
      [binary_string (#fact row), binary_string (#name row),
       binary_int (#total row),
       binary_list checkpoint frequency (#frequencies row)]
    fun observation (row : hhLearn.integer_observation_state) = BinarySequence
      [binary_string (#observation row),
       BinaryText (hd (add_bool (#active row) [])),
       binary_list checkpoint binary_string (#effective row),
       binary_list checkpoint binary_int (#features row)]
  in BinarySequence
    [BinarySequence (map BinaryText (encode_key key [])),
     binary_list checkpoint document (#documents counts),
     binary_list checkpoint reference (#references counts),
     binary_list checkpoint candidate (#candidates counts),
     binary_list checkpoint observation (#observations counts)] end

datatype binary_task =
    Field of binary_field
  | Fields of binary_field list
  | Rows of (unit -> binary_field option)

fun binary_cursor checkpoint field : hhCanonicalStream.cursor =
  let
    val pending = ref [Field field]
    val current = ref ""
    val offset = ref 0
    fun close () = (pending := []; current := ""; offset := 0)
    fun next () =
      (checkpoint ();
       if !offset < String.size (!current) then
         let val count = Int.min (256, String.size (!current) - !offset)
             val piece = String.substring (!current, !offset, count)
             val _ = offset := !offset + count
         in SOME piece end
       else case !pending of
           [] => (current := ""; NONE)
         | task :: rest =>
             (pending := rest;
              case task of
                  Field (BinaryText text) =>
                    (current := text; offset := 0; next ())
                | Field (BinarySequence fields) =>
                    (pending := Fields fields :: rest; next ())
                | Field (BinaryRows factory) =>
                    (pending := Rows (factory ()) :: rest; next ())
                | Fields [] => next ()
                | Fields (item :: items) =>
                    (pending := Field item :: Fields items :: rest; next ())
                | Rows iterator =>
                    (case iterator () of NONE => next ()
                     | SOME item =>
                         (pending := Field item :: task :: rest; next ()))))
  in {next = next, close = close} end

fun assembled_body_cursor checkpoint artifact =
  binary_cursor checkpoint (assembled_fields checkpoint artifact)

fun assembled_payload_with_checkpoint checkpoint artifact =
  let
    val cursor = assembled_body_cursor checkpoint artifact
    fun collect result = case #next cursor () of
        NONE => checked_string_concat checkpoint
          (checked_reverse checkpoint result)
      | SOME piece => collect (piece :: result)
    val result = Exn.capture collect []
    val _ = #close cursor ()
  in Exn.release result end

fun assembled_payload artifact =
  assembled_payload_with_checkpoint (fn () => ()) artifact

fun assembled_header checkpoint {bytes, digest} =
  checked_string_concat checkpoint
    (assembled_magic :: add_u32 (IntInf.fromInt assembled_schema)
    (add_u32 (IntInf.fromInt endian_marker)
    (add_u32 (IntInf.fromInt encoding_tag)
    (add_u64 bytes [digest]))))

fun encode_assembled_with_checkpoint checkpoint artifact =
  let
    val body = assembled_payload_with_checkpoint checkpoint artifact
    val header = assembled_header checkpoint
      {bytes = IntInf.fromInt (String.size body),
       digest = sha1_text_with_checkpoint checkpoint body}
    val result = string_to_bytes_with_checkpoint checkpoint
      (checked_string_concat checkpoint [header, body])
    val _ = checkpoint ()
  in result end

fun encode_assembled artifact =
  encode_assembled_with_checkpoint (fn () => ()) artifact

type cursor = {text : string, offset : int ref, limit : int}

fun require ({offset, limit, ...} : cursor) count caller =
  if count >= 0 andalso !offset <= limit - count then ()
  else raise ERR caller "truncated field"

fun take_string_with_checkpoint checkpoint
      (cursor as {text, offset, ...} : cursor) count caller =
  let
    val _ = checkpoint ()
    val _ = require cursor count caller
    val start = !offset
    val result = CharVector.tabulate (count, fn index =>
      (if index mod 1024 = 0 then checkpoint () else ();
       String.sub (text, start + index)))
    val _ = offset := start + count
    val _ = checkpoint ()
  in result end
fun take_string cursor count caller =
  take_string_with_checkpoint (fn () => ()) cursor count caller

fun get_u width (cursor as {text, offset, ...} : cursor) caller =
  let
    val _ = require cursor width caller
    fun loop (index, value) =
      if index = width then value else
        loop (index + 1, value * 256 +
          IntInf.fromInt (Char.ord (String.sub (text, !offset + index))))
    val value = loop (0, 0)
    val _ = offset := !offset + width
  in value end

fun get_u32 cursor caller = get_u 4 cursor caller
fun get_u64 cursor caller = get_u 8 cursor caller

fun bounded_int caller value =
  let val maximum = case Int.maxInt of SOME item => IntInf.fromInt item
        | NONE => value
  in
    if value <= maximum then IntInf.toInt value
    else raise ERR caller "integer exceeds runtime range"
  end

fun get_bool cursor caller =
  case bounded_int caller (get_u 1 cursor caller) of
      0 => false
    | 1 => true
    | _ => raise ERR caller "invalid boolean tag"

fun get_string_with_checkpoint checkpoint cursor caller =
  take_string_with_checkpoint checkpoint cursor
    (bounded_int caller (get_u64 cursor caller)) caller
fun get_string cursor caller =
  get_string_with_checkpoint (fn () => ()) cursor caller
fun get_optional_string cursor caller =
  if get_bool cursor caller then SOME (get_string cursor caller) else NONE
fun get_optional_int cursor caller =
  if get_bool cursor caller then SOME (get_u64 cursor caller) else NONE
fun get_list_with_checkpoint checkpoint get cursor caller =
  let
    val _ = checkpoint ()
    val count = bounded_int caller (get_u64 cursor caller)
    fun loop (0, result) = checked_reverse checkpoint result
      | loop (remaining, result) =
          let val item = get cursor caller val _ = checkpoint ()
          in loop (remaining - 1, item :: result) end
    val result = loop (count, [])
    val _ = checkpoint ()
  in result end

fun get_list get cursor caller =
  get_list_with_checkpoint (fn () => ()) get cursor caller

fun decode_key_with_checkpoint checkpoint cursor caller : compatibility_key =
  {canonical_digest = get_string_with_checkpoint checkpoint cursor caller,
   canonical_schema = get_string_with_checkpoint checkpoint cursor caller,
   extractor = get_string_with_checkpoint checkpoint cursor caller,
   variant_digest = get_string_with_checkpoint checkpoint cursor caller,
   hash_algorithm = get_string_with_checkpoint checkpoint cursor caller,
   hash_modulus = bounded_int caller (get_u64 cursor caller),
   kernel_schema = get_string_with_checkpoint checkpoint cursor caller,
   raw_schema = get_string_with_checkpoint checkpoint cursor caller,
   policy = get_string_with_checkpoint checkpoint cursor caller,
   constants = get_string_with_checkpoint checkpoint cursor caller,
   revision = if get_bool cursor caller then
     SOME (get_string_with_checkpoint checkpoint cursor caller) else NONE,
   view = if get_bool cursor caller then
     SOME (get_string_with_checkpoint checkpoint cursor caller) else NONE,
   epoch = get_optional_int cursor caller,
   generation = get_optional_int cursor caller}

fun decode_witness_with_checkpoint checkpoint cursor caller :
      witness_contribution =
  {identity = get_string_with_checkpoint checkpoint cursor caller,
   admitted = get_bool cursor caller,
   eligible = get_bool cursor caller,
   definition = get_bool cursor caller,
   intact = get_bool cursor caller,
   original_count = bounded_int caller (get_u64 cursor caller)}

fun decode_observation_with_checkpoint checkpoint cursor caller :
      observation_contribution =
  {observation = get_string_with_checkpoint checkpoint cursor caller,
   document = get_string_with_checkpoint checkpoint cursor caller,
   premises = get_list_with_checkpoint checkpoint
     (get_string_with_checkpoint checkpoint) cursor caller,
   witnesses = get_list_with_checkpoint checkpoint
     (decode_witness_with_checkpoint checkpoint) cursor caller}

fun decode_candidate_with_checkpoint checkpoint cursor caller :
      candidate_contribution =
  {fact = get_string_with_checkpoint checkpoint cursor caller,
   statement = get_string_with_checkpoint checkpoint cursor caller,
   aliases = get_list_with_checkpoint checkpoint
     (get_string_with_checkpoint checkpoint) cursor caller,
   ordinal = bounded_int caller (get_u64 cursor caller),
   document = get_string_with_checkpoint checkpoint cursor caller,
   pure_logic = get_bool cursor caller}

fun decode_document_with_checkpoint checkpoint cursor caller :
      document_contribution =
  {document = get_string_with_checkpoint checkpoint cursor caller,
   features = get_list_with_checkpoint checkpoint (fn stream => fn name =>
      bounded_int name (get_u64 stream name)) cursor caller}

fun strictly_increasing_with_checkpoint checkpoint compare items =
  let fun ordered [] = true
        | ordered [_] = (checkpoint (); true)
        | ordered (left :: (rest as right :: _)) =
            (checkpoint (); compare (left, right) = LESS andalso ordered rest)
  in ordered items end

fun strictly_increasing compare items =
  strictly_increasing_with_checkpoint (fn () => ()) compare items

fun unique_strings_with_checkpoint checkpoint caller items =
  if strictly_increasing_with_checkpoint checkpoint
      (string_compare_with_checkpoint checkpoint)
      (checked_sort checkpoint (string_compare_with_checkpoint checkpoint)
        items) orelse
      checked_foldl checkpoint (fn (_, count) => count + 1) 0 items < 2
  then () else raise ERR "decode" ("duplicate " ^ caller)

fun unique_strings caller items =
  unique_strings_with_checkpoint (fn () => ()) caller items

fun validate_artifact_with_checkpoint checkpoint
      (artifact as Artifact {key, documents, candidates, observations}) =
  let
    val _ = if #hash_modulus key > 0 then () else
      raise ERR "decode" "nonpositive hash modulus"
    val _ = unique_strings_with_checkpoint checkpoint "candidate identity"
      (checked_map checkpoint #fact candidates)
    val _ = if strictly_increasing_with_checkpoint checkpoint
      (string_compare_with_checkpoint checkpoint)
      (checked_map checkpoint #document documents) orelse
      checked_length checkpoint documents < 2 then () else
      raise ERR "decode" "document rows are not in canonical order"
    fun candidate_order (left : candidate_contribution,
                         right : candidate_contribution) =
      case Int.compare (#ordinal left, #ordinal right) of
          EQUAL => string_compare_with_checkpoint checkpoint
            (#fact left, #fact right)
        | order => order
    val _ = if strictly_increasing_with_checkpoint checkpoint
      candidate_order candidates orelse
      checked_length checkpoint candidates < 2 then () else
      raise ERR "decode" "candidate rows are not in canonical order"
    val _ = if strictly_increasing_with_checkpoint checkpoint
      (string_compare_with_checkpoint checkpoint)
      (checked_map checkpoint #observation observations) orelse
      checked_length checkpoint observations < 2 then () else
      raise ERR "decode" "observation rows are not in canonical order"
    val document_set = checked_foldl checkpoint
      (fn (row, set) => Redblackset.add (set, #document row))
      (Redblackset.empty (string_compare_with_checkpoint checkpoint))
      documents
    fun present document = Redblackset.member (document_set, document)
    val _ = checked_app checkpoint (fn row =>
      if strictly_increasing_with_checkpoint checkpoint Int.compare
        (#features row) then () else
        raise ERR "decode" "document features are not sorted and unique")
      documents
    val _ = checked_app checkpoint (fn row =>
      if present (#document row) andalso
         checked_length checkpoint (#aliases row) =
           checked_length checkpoint
           (sort_unique_with_checkpoint checkpoint
             (string_compare_with_checkpoint checkpoint)
             (#aliases row))
      then () else raise ERR "decode" "invalid candidate contribution")
      candidates
    val _ = checked_app checkpoint (fn row =>
      if not (null (#witnesses row)) andalso present (#document row) andalso
         (strictly_increasing_with_checkpoint checkpoint
           (string_compare_with_checkpoint checkpoint)
           (#premises row) orelse
           checked_length checkpoint (#premises row) < 2) andalso
         (strictly_increasing_with_checkpoint checkpoint
           (fn (left : witness_contribution,
                right : witness_contribution) =>
             string_compare_with_checkpoint checkpoint
               (#identity left, #identity right))
           (#witnesses row) orelse
           checked_length checkpoint (#witnesses row) < 2)
      then () else raise ERR "decode" "invalid observation contribution")
      observations
    val _ = checkpoint ()
  in artifact end

fun validate_artifact artifact =
  validate_artifact_with_checkpoint (fn () => ()) artifact

fun payload_cursor_with_checkpoint checkpoint bytes wanted_magic
    wanted_version =
  let
    val text = bytes_to_string_with_checkpoint checkpoint bytes
    val _ = checkpoint ()
    val total = size text
    val _ = if total >= header_size then () else
      raise ERR "decode" "truncated header"
    val header : cursor = {text = text, offset = ref 0, limit = header_size}
    val _ = if take_string_with_checkpoint checkpoint header 8 "decode" =
      wanted_magic then () else
      raise ERR "decode" "invalid magic"
    val version = bounded_int "decode" (get_u32 header "decode")
    val _ = if version = wanted_version then () else
      raise ERR "decode" "unsupported cache schema"
    val endian = bounded_int "decode" (get_u32 header "decode")
    val _ = if endian = endian_marker then () else
      raise ERR "decode" "byte-order marker mismatch"
    val encoding = bounded_int "decode" (get_u32 header "decode")
    val _ = if encoding = encoding_tag then () else
      raise ERR "decode" "integer encoding mismatch"
    val payload_length = bounded_int "decode" (get_u64 header "decode")
    val expected_digest = take_string_with_checkpoint checkpoint header 40
      "decode"
    val _ = if total = header_size + payload_length then () else
      raise ERR "decode" "payload size mismatch"
    val body = take_string_with_checkpoint checkpoint
      ({text = text, offset = ref header_size, limit = total} : cursor)
      payload_length "decode"
    val _ = checkpoint ()
    val _ = if sha1_text_with_checkpoint checkpoint body = expected_digest
      then () else
      raise ERR "decode" "integrity mismatch"
    val cursor : cursor =
      {text = body, offset = ref 0, limit = payload_length}
  in (cursor, payload_length) end

fun payload_cursor bytes wanted_magic wanted_version =
  payload_cursor_with_checkpoint (fn () => ()) bytes wanted_magic
    wanted_version

fun decode_with_checkpoint checkpoint bytes =
  let
    val (cursor, payload_length) = payload_cursor_with_checkpoint checkpoint
      bytes magic cache_schema
    val key = decode_key_with_checkpoint checkpoint cursor "decode"
    val document = decode_document_with_checkpoint checkpoint
    val candidate = decode_candidate_with_checkpoint checkpoint
    val observation = decode_observation_with_checkpoint checkpoint
    val documents = get_list_with_checkpoint checkpoint document cursor
      "decode"
    val candidates = get_list_with_checkpoint checkpoint candidate cursor
      "decode"
    val observations = get_list_with_checkpoint checkpoint observation cursor
      "decode"
    val _ = if !(#offset cursor) = payload_length then () else
      raise ERR "decode" "trailing payload bytes"
  in validate_artifact_with_checkpoint checkpoint
    (Artifact {key = key, documents = documents,
       candidates = candidates, observations = observations})
  end

fun decode bytes = decode_with_checkpoint (fn () => ()) bytes

fun decode_frequency cursor caller =
  (bounded_int caller (get_u64 cursor caller),
   bounded_int caller (get_u64 cursor caller))

fun decode_integer_document cursor caller : hhLearn.integer_document =
  {document = get_string cursor caller,
   features = get_list (fn stream => fn name =>
     bounded_int name (get_u64 stream name)) cursor caller}

fun decode_reference cursor caller =
  (get_string cursor caller,
   bounded_int caller (get_u64 cursor caller))

fun decode_candidate_counts cursor caller : hhLearn.integer_candidate_counts =
  {fact = get_string cursor caller, name = get_string cursor caller,
   total = bounded_int caller (get_u64 cursor caller),
   frequencies = get_list decode_frequency cursor caller}

fun decode_observation_state cursor caller :
      hhLearn.integer_observation_state =
  {observation = get_string cursor caller,
   active = get_bool cursor caller,
   effective = get_list get_string cursor caller,
   features = get_list (fn stream => fn name =>
     bounded_int name (get_u64 stream name)) cursor caller}

fun validate_assembled_with_checkpoint checkpoint artifact =
  let
    val _ = checkpoint ()
    val AssembledArtifact {key, counts} = artifact
    val documents = #documents counts
    val references = #references counts
    val candidates = #candidates counts
    val observations = #observations counts
    fun ordered compare items = checked_length checkpoint items < 2 orelse
      strictly_increasing_with_checkpoint checkpoint compare items
    val _ = if #hash_modulus key > 0 then () else
      raise ERR "decode_assembled" "nonpositive hash modulus"
    val _ = if ordered (string_compare_with_checkpoint checkpoint)
      (checked_map checkpoint #document documents) then () else
      raise ERR "decode_assembled" "document rows are not ordered"
    val document_set = checked_foldl checkpoint
      (fn (row, set) => Redblackset.add (set, #document row))
      (Redblackset.empty (string_compare_with_checkpoint checkpoint))
      documents
    val _ = checked_app checkpoint (fn row =>
      if ordered Int.compare (#features row) then () else
        raise ERR "decode_assembled" "document features are not ordered")
      documents
    val _ = if ordered (string_compare_with_checkpoint checkpoint)
      (checked_map checkpoint #1 references) andalso
      checked_all checkpoint (fn (document, count) => count > 0 andalso
        Redblackset.member (document_set, document)) references then () else
      raise ERR "decode_assembled" "invalid document references"
    val _ = unique_strings_with_checkpoint checkpoint
      "assembled candidate identity" (checked_map checkpoint #fact candidates)
    val _ = unique_strings_with_checkpoint checkpoint
      "assembled candidate name" (checked_map checkpoint #name candidates)
    val _ = checked_app checkpoint (fn row =>
      if #total row >= 0 andalso ordered Int.compare
        (checked_map checkpoint #1 (#frequencies row)) andalso
        checked_all checkpoint
          (fn (_, count) => count > 0 andalso count <= #total row)
          (#frequencies row) then () else
        raise ERR "decode_assembled" "invalid candidate counts") candidates
    val _ = if ordered (string_compare_with_checkpoint checkpoint)
      (checked_map checkpoint #observation observations) then ()
      else raise ERR "decode_assembled" "observation rows are not ordered"
    val _ = checked_app checkpoint (fn row =>
      if ordered (string_compare_with_checkpoint checkpoint)
           (#effective row) andalso
         ordered Int.compare (#features row) andalso
         (#active row orelse null (#effective row)) then () else
        raise ERR "decode_assembled" "invalid observation state") observations
    val _ = checkpoint ()
  in artifact end

fun validate_assembled artifact =
  validate_assembled_with_checkpoint (fn () => ()) artifact

fun assembled_artifact {key, counts} =
  validate_assembled (AssembledArtifact {key = key, counts = counts})

fun assembled_key (AssembledArtifact {key, ...}) = key
fun assembled_counts (AssembledArtifact {counts, ...}) = counts

fun decode_assembled_with_checkpoint checkpoint bytes =
  let
    val (cursor, payload_length) = payload_cursor_with_checkpoint checkpoint
      bytes assembled_magic assembled_schema
    val key = decode_key_with_checkpoint checkpoint cursor
      "decode_assembled"
    fun integer_document stream caller : hhLearn.integer_document =
      {document = get_string_with_checkpoint checkpoint stream caller,
       features = get_list_with_checkpoint checkpoint
         (fn input => fn name => bounded_int name (get_u64 input name))
         stream caller}
    fun candidate_counts stream caller : hhLearn.integer_candidate_counts =
      {fact = get_string_with_checkpoint checkpoint stream caller,
       name = get_string_with_checkpoint checkpoint stream caller,
       total = bounded_int caller (get_u64 stream caller),
       frequencies = get_list_with_checkpoint checkpoint decode_frequency
         stream caller}
    fun observation_state stream caller : hhLearn.integer_observation_state =
      {observation = get_string_with_checkpoint checkpoint stream caller,
       active = get_bool stream caller,
       effective = get_list_with_checkpoint checkpoint
         (get_string_with_checkpoint checkpoint) stream caller,
       features = get_list_with_checkpoint checkpoint
         (fn input => fn name => bounded_int name (get_u64 input name))
         stream caller}
    val documents = get_list_with_checkpoint checkpoint integer_document
      cursor "decode_assembled"
    fun reference stream caller =
      (get_string_with_checkpoint checkpoint stream caller,
       bounded_int caller (get_u64 stream caller))
    val references = get_list_with_checkpoint checkpoint reference cursor
      "decode_assembled"
    val candidates = get_list_with_checkpoint checkpoint candidate_counts
      cursor "decode_assembled"
    val observations = get_list_with_checkpoint checkpoint observation_state
      cursor "decode_assembled"
    val _ = if !(#offset cursor) = payload_length then () else
      raise ERR "decode_assembled" "trailing payload bytes"
    val _ = checkpoint ()
  in validate_assembled_with_checkpoint checkpoint (AssembledArtifact
       {key = key, counts = {documents = documents, references = references,
        candidates = candidates, observations = observations}})
  end

fun decode_assembled bytes =
  decode_assembled_with_checkpoint (fn () => ()) bytes

fun default_reader path =
  let val input = BinIO.openIn path
  in {read = fn count =>
        (Task07Probe.hit "cache-binary-read";
         BinIO.inputN (input, count)),
      close = fn () => BinIO.closeIn input}
  end

datatype 'a counted_result =
    CountedRead of 'a * IntInf.int
  | CountedFailure of exn * IntInf.int
  | CountedDiagnosticFailure of exn * IntInf.int

fun counted_read_with_checkpoint callback decoder
    (factory : reader_factory) path =
  let
    (* This boundary owns only its reader guard. Foreign caller/decoder
       guards retain their layers until their public owner unwraps them. *)
    exception ReaderCallbackFailure of exn
    exception ReaderDiagnosticFailure of exn
    val caller_attributes = Thread_Attributes.get_attributes ()
    val observed = ref (0 : IntInf.int)
    val first_abort = ref (NONE : exn option)
    fun fatal error = Exn.is_interrupt error orelse
      hhReadinessMetrics.is_cancelled error
    fun is_abort error = case error of
        ReaderCallbackFailure _ => true
      | ReaderDiagnosticFailure _ => true
      | CallbackFailure _ => true
      | _ => fatal error
    fun remember error =
      if is_abort error andalso not (Option.isSome (!first_abort))
      then first_abort := SOME error else ()
    (* A selected clock/checkpoint diagnostic is already primary before
       acquired resources retire. Ordinary read/decode errors have no guard. *)
    fun selected_diagnostic error = remember (ReaderDiagnosticFailure error)
    fun checkpoint () = (hhReadinessMetrics.checkpoint (); callback ())
      handle error =>
        let val failure = ReaderCallbackFailure error
            val _ = remember failure
        in Exn.reraise failure end
    val outcome = Exn.capture (fn () =>
      Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
        (fn original =>
      hhReadinessMetrics.with_resource_observing selected_diagnostic
        hhReadinessMetrics.IO
        {acquire = fn () => (checkpoint (); factory path),
         release = fn {close, ...} =>
           (close () handle error => (remember error; Exn.reraise error))}
        (fn ({read, ...}, close) =>
      let
        fun restore action argument =
          Thread_Attributes.with_attributes original
            (fn _ => action argument)
        fun loop chunks =
          let
            val bytes = hhReadinessMetrics.measure_observing
              selected_diagnostic hhReadinessMetrics.IO
              (fn () =>
                let
                  val bytes = read 65536
                  val count = IntInf.fromInt (Word8Vector.length bytes)
                  val _ = observed := !observed + count
                  val _ = hhReadinessMetrics.count "bytes_read" count
                in bytes end)
            val count = Word8Vector.length bytes
            val _ = checkpoint ()
          in
            if count = 0 then checked_reverse checkpoint chunks
            else loop (bytes :: chunks)
          end
        fun flatten chunks =
          let
            val total = checked_foldl checkpoint
              (fn (chunk, count) => count + Word8Vector.length chunk)
              0 chunks
            val remaining = ref chunks
            val current = ref (Word8Vector.fromList [])
            val offset = ref 0
            fun next_chunk () = case !remaining of
                [] => raise ERR "read" "internal chunk length mismatch"
              | chunk :: rest =>
                  (remaining := rest; current := chunk; offset := 0)
            fun next index =
              let
                val _ = if !offset = Word8Vector.length (!current)
                  then next_chunk () else ()
                val value = Word8Vector.sub (!current, !offset)
                val _ = offset := !offset + 1
                val _ = if index mod 1024 = 0 then checkpoint () else ()
              in value end
          in Word8Vector.tabulate (total, next) end
        val result = Exn.capture
          (restore (fn () => decoder (flatten (loop [])))) ()
      in
        case result of
            Exn.Res artifact =>
              (case Exn.capture close () of
                   Exn.Res () =>
                     (checkpoint (); CountedRead (artifact, !observed))
                 | Exn.Exn error =>
                     (remember error;
                      if is_abort error then Exn.reraise error
                      else (checkpoint (); Exn.reraise error)))
          | Exn.Exn error =>
              let
                val _ = remember error
                val retired = Exn.capture close ()
                val _ = case retired of
                    Exn.Exn close_error => remember close_error
                  | Exn.Res () => ()
              in
                case !first_abort of
                    SOME abort => Exn.reraise abort
                  | NONE => (checkpoint (); Exn.reraise error)
              end
      end)
      handle error => (remember error; Exn.reraise error))) ()
    (* A delivered interrupt can downgrade AsyncOnce to Synch. Repair
       that captured delivery once, after resource retirement. A fresh
       interrupt during re-enabling follows normal delivery semantics;
       there is no retry or promise to mask concurrent new requests. *)
    val repaired = Exn.capture (fn () =>
      if Thread_Attributes.convert_attributes
          (Thread_Attributes.get_attributes ()) =
          Thread_Attributes.convert_attributes caller_attributes
      then () else Thread_Attributes.set_attributes caller_attributes) ()
    (* Only an eligible abort selected before outer restoration outranks
       a later interrupt. Ordinary corrupt/success paths remain newly
       cancellable and cannot rebuild or publish after that delivery. *)
    val selected = case !first_abort of
        SOME error => Exn.Exn error
      | NONE =>
          (case outcome of
               Exn.Exn error =>
                 if is_abort error then outcome
                 else (case repaired of
                     Exn.Res () => outcome
                   | Exn.Exn failure => Exn.Exn failure)
             | Exn.Res _ =>
                 (case repaired of
                      Exn.Res () => outcome
                    | Exn.Exn failure => Exn.Exn failure))
  in
    case selected of
        Exn.Res result => result
      | Exn.Exn (ReaderDiagnosticFailure error) =>
          CountedDiagnosticFailure (error, !observed)
      | Exn.Exn (ReaderCallbackFailure error) => Exn.reraise error
      | Exn.Exn (failure as CallbackFailure _) => Exn.reraise failure
      | Exn.Exn error => CountedFailure (error, !observed)
  end

fun counted_read decoder factory path =
  counted_read_with_checkpoint (fn () => ()) decoder factory path

fun read_with factory path =
  case counted_read decode factory path of
      CountedRead result => result
    | CountedFailure (error, _) => Exn.reraise error
    | CountedDiagnosticFailure (error, _) => Exn.reraise error

fun read path = read_with default_reader path
datatype artifact_probe =
    ArtifactRead of artifact * IntInf.int
  | ArtifactReadFailure of exn * IntInf.int
fun probe_with factory path =
  case counted_read decode factory path of
      CountedRead result => ArtifactRead result
    | CountedFailure result => ArtifactReadFailure result
    | CountedDiagnosticFailure result => ArtifactReadFailure result
fun probe_with_checkpoint callback path =
  let fun checked () = callback ()
        handle error => raise CallbackFailure error
  in case counted_read_with_checkpoint checked
      (decode_with_checkpoint checked) default_reader path of
       CountedRead result => ArtifactRead result
     | CountedFailure result => ArtifactReadFailure result
     (* Production recovery must not classify a selected measurement
        diagnostic as corrupt bytes. The private result retains its origin
        until this public owner, after the complete reader boundary. *)
     | CountedDiagnosticFailure (error, _) => Exn.reraise error
  end
  handle CallbackFailure error => Exn.reraise error
fun probe path = probe_with default_reader path
fun validate_file path = ignore (read path)

fun read_assembled_with factory path =
  case counted_read decode_assembled factory path of
      CountedRead result => result
    | CountedFailure (error, _) => Exn.reraise error
    | CountedDiagnosticFailure (error, _) => Exn.reraise error

fun read_assembled path = read_assembled_with default_reader path
datatype assembled_probe =
    AssembledRead of assembled_artifact * IntInf.int
  | AssembledReadFailure of exn * IntInf.int
fun probe_assembled_with factory path =
  case counted_read decode_assembled factory path of
      CountedRead result => AssembledRead result
    | CountedFailure result => AssembledReadFailure result
    | CountedDiagnosticFailure result => AssembledReadFailure result
fun probe_assembled_with_checkpoint callback path =
  let fun checked () = callback ()
        handle error => raise CallbackFailure error
  in case counted_read_with_checkpoint checked
      (decode_assembled_with_checkpoint checked) default_reader path of
       CountedRead result => AssembledRead result
     | CountedFailure result => AssembledReadFailure result
     (* Same abort channel as callback failure; factory probes above retain
        their exact public original-error/known-byte failure tuples. *)
     | CountedDiagnosticFailure (error, _) => Exn.reraise error
  end
  handle CallbackFailure error => Exn.reraise error
fun probe_assembled path = probe_assembled_with default_reader path
fun validate_assembled_file path = ignore (read_assembled path)

fun validate_metadata_against_canonical_with_checkpoint checkpoint evidence
      (Artifact {documents, candidates, observations, ...}) =
  let
    val (expected_documents, expected_candidates, expected_observations) =
      canonical_metadata_with_checkpoint checkpoint evidence
    val expected_document_ids = checked_map checkpoint
      hhLearnData.document_canonical expected_documents
    fun string_list_identity values = checked_string_concat checkpoint
      (checked_map checkpoint (frame_with_checkpoint checkpoint) values)
    fun witness row chunks =
      add_string (#identity row)
      (add_bool (#admitted row)
      (add_bool (#eligible row)
      (add_bool (#definition row)
      (add_bool (#intact row)
      (add_u64 (IntInf.fromInt (#original_count row)) chunks)))))
    fun candidate row chunks =
      add_string (#fact row)
      (add_string (#statement row)
      (add_list_with_checkpoint checkpoint add_string (#aliases row)
      (add_u64 (IntInf.fromInt (#ordinal row))
      (add_string (#document row)
      (add_bool (#pure_logic row) chunks)))))
    fun observation row chunks =
      add_string (#observation row)
      (add_string (#document row)
      (add_list_with_checkpoint checkpoint add_string (#premises row)
      (add_list_with_checkpoint checkpoint witness (#witnesses row) chunks)))
    fun rows_identity add rows = checked_string_concat checkpoint
      (add_list_with_checkpoint checkpoint add rows [])
    val documents_equal = string_compare_with_checkpoint checkpoint
      (string_list_identity (checked_map checkpoint #document documents),
       string_list_identity expected_document_ids) = EQUAL
    val candidates_equal = string_compare_with_checkpoint checkpoint
      (rows_identity candidate candidates,
       rows_identity candidate expected_candidates) = EQUAL
    val observations_equal = string_compare_with_checkpoint checkpoint
      (rows_identity observation observations,
       rows_identity observation expected_observations) = EQUAL
    val _ = checkpoint ()
  in
    if documents_equal andalso candidates_equal andalso observations_equal
    then checkpoint ()
    else raise ERR "validate_metadata_against_canonical"
      "integer contribution metadata disagrees with canonical strings"
  end

fun validate_metadata_against_canonical evidence artifact =
  validate_metadata_against_canonical_with_checkpoint (fn () => ())
    evidence artifact

fun validate_against_canonical evidence artifact =
  let
    val (expected, _) = convert
      {key = artifact_key artifact, evidence = evidence}
  in
    if encode expected = encode artifact then () else
      raise ERR "validate_against_canonical"
        "integer contributions disagree with canonical strings"
  end

fun cache_path_with_checkpoint checkpoint {base_path, key} =
  let
    val _ = checkpoint ()
    val result = checked_string_concat checkpoint
      [base_path, ".integer-v", Int.toString cache_schema, "-",
       Int.toString (#hash_modulus key), "-",
       key_digest_with_checkpoint checkpoint key, ".bin"]
    val _ = checkpoint ()
  in result end
fun cache_path fields =
  cache_path_with_checkpoint (fn () => ()) fields

fun assembled_path_with_checkpoint checkpoint {cache_root, key} =
  let
    val _ = checkpoint ()
    val name = checked_string_concat checkpoint
      ["assembled-v", Int.toString assembled_schema, "-",
       key_digest_with_checkpoint checkpoint key, ".bin"]
    val result = OS.Path.concat (cache_root, name)
    val _ = checkpoint ()
  in result end
fun assembled_path fields =
  assembled_path_with_checkpoint (fn () => ()) fields

fun missing_file error = case error of
    OS.SysErr (_, SOME code) => OS.errorName code = "ENOENT"
  | IO.Io {cause, ...} => missing_file cause
  | _ => false

fun publish_bytes_unprofiled checkpoint path bytes validate =
  let
    val _ = checkpoint ()
    val contents = bytes_to_string_with_checkpoint checkpoint bytes
    val _ = hhPosixFS.ensure_directory_with_checkpoint checkpoint
      (OS.Path.dir path)
    val temporary = hhPosixFS.write_validated_temp_with_checkpoint checkpoint
      {target = path, contents = contents, validate = validate}
    (* No callback follows this call: its checkpoint is the last reversible
       boundary, before rename. *)
    val _ = hhPosixFS.atomic_publish_with_checkpoint checkpoint
      {temporary = temporary, target = path}
  in IntInf.fromInt (Word8Vector.length bytes) end

fun publish_bytes_with_checkpoint checkpoint path bytes validate =
  hhReadinessMetrics.measure hhReadinessMetrics.IO (fn () =>
    let
      val written = publish_bytes_unprofiled checkpoint path bytes validate
      val _ = hhReadinessMetrics.count "bytes_written" written
    in written end)

fun publish_bytes path bytes validate =
  publish_bytes_with_checkpoint (fn () => ()) path bytes validate

fun publish_with_checkpoint checkpoint path artifact =
  publish_bytes_with_checkpoint checkpoint path
    (encode_with_checkpoint checkpoint artifact)
    (fn file =>
      case probe_with_checkpoint checkpoint file of
          ArtifactRead _ => ()
        | ArtifactReadFailure (error, _) => Exn.reraise error)

fun publish path artifact =
  publish_with_checkpoint (fn () => ()) path artifact

fun assembled_file_cursor checkpoint header artifact =
  binary_cursor checkpoint (BinarySequence
    [BinaryText header, assembled_fields checkpoint artifact])

fun file_cursor factory path : hhCanonicalStream.cursor =
  let val reader = factory path
  in {next = fn () =>
        let val bytes = hhReadinessMetrics.measure hhReadinessMetrics.IO
              (fn () =>
                let val result = #read reader 256
                    val _ = hhReadinessMetrics.count "bytes_read"
                      (IntInf.fromInt (Word8Vector.length result))
                in result end)
        in if Word8Vector.length bytes = 0 then NONE
           else SOME (Byte.bytesToString bytes) end,
      close = #close reader} end

fun validate_assembled_bytes_with_checkpoint checkpoint
      {path, artifact, reader, header} =
  if hhCanonicalStream.equal_with_checkpoint checkpoint
    {current = fn () => file_cursor reader path,
     expected = fn () => assembled_file_cursor checkpoint header artifact}
  then () else raise ERR "publish_assembled"
    "temporary assembled artifact differs from exact encoding"

fun validate_assembled_stream_with_checkpoint checkpoint
      {path, artifact, reader} =
  let val summary = hhCanonicalStream.digest_with_checkpoint checkpoint
        (fn () => assembled_body_cursor checkpoint artifact)
      val header = assembled_header checkpoint summary
  in validate_assembled_bytes_with_checkpoint checkpoint
    {path = path, artifact = artifact, reader = reader, header = header} end

fun publish_assembled_with_timing checkpoint timing path artifact =
  hhReadinessMetrics.measure hhReadinessMetrics.IO (fn () =>
    let
      fun measure phase action =
        let val _ = checkpoint ()
            val started = Time.now ()
            val result = action ()
            val elapsed = Time.toMicroseconds (Time.- (Time.now (), started))
            val _ = checkpoint ()
            val _ = timing {phase = phase, elapsed_us = elapsed}
        in result end
      val summary = measure "assembled-publication-count-hash" (fn () =>
        hhCanonicalStream.digest_with_checkpoint checkpoint
          (fn () => assembled_body_cursor checkpoint artifact))
      val header = assembled_header checkpoint summary
      val written = #bytes summary + IntInf.fromInt (String.size header)
      val _ = hhPosixFS.ensure_directory_with_checkpoint checkpoint
        (OS.Path.dir path)
      val write_started = Time.now ()
      val temporary =
        hhPosixFS.write_validated_stream_temp_with_checkpoint checkpoint
          {target = path,
           source = fn () => assembled_file_cursor checkpoint header artifact,
           validate = fn file =>
             let
               val elapsed = Time.toMicroseconds
                 (Time.- (Time.now (), write_started))
               val _ = checkpoint ()
               val _ = timing {phase = "assembled-publication-write-sync",
                 elapsed_us = elapsed}
             in measure "assembled-publication-temp-validation" (fn () =>
               validate_assembled_bytes_with_checkpoint checkpoint
                 {path = file, artifact = artifact,
                  reader = default_reader, header = header}) end}
      (* Atomic publication owns its last reversible checkpoint; no
         diagnostic callback follows successful rename/directory sync. *)
      val _ = hhPosixFS.atomic_publish_with_checkpoint checkpoint
        {temporary = temporary, target = path}
      val _ = hhReadinessMetrics.count "bytes_written" written
    in written end)

fun publish_assembled_with_checkpoint checkpoint path artifact =
  publish_assembled_with_timing checkpoint (fn _ => ()) path artifact

fun publish_assembled path artifact =
  publish_assembled_with_checkpoint (fn () => ()) path artifact

fun ensure_with_checkpoint callback {path, key, evidence, reader} =
  let
    fun checkpoint () = (hhReadinessMetrics.checkpoint (); callback ())
      handle error => raise CallbackFailure error
    fun fail metrics error =
      case error of
          CallbackFailure cause => Exn.reraise cause
        | _ => if (Exn.is_interrupt error orelse
                   hhReadinessMetrics.is_cancelled error) then
              Exn.reraise error
          else raise CacheFailure {cause = error, metrics = metrics}
    fun rebuild reason bytes_read =
      let
        val (artifact, conversions) = convert_with_checkpoint checkpoint
          {key = key, evidence = evidence}
          handle error => fail
            {conversions = 0, cache_hits = 0,
             bytes_read = bytes_read, bytes_written = 0,
             rebuilds = [(path, reason)]} error
        val completed : metrics =
          {conversions = conversions, cache_hits = 0,
           bytes_read = bytes_read, bytes_written = 0,
           rebuilds = [(path, reason)]}
        val bytes_written = publish_with_checkpoint checkpoint path artifact
          handle error => fail completed error
      in
        (artifact,
         {conversions = conversions, cache_hits = 0,
          bytes_read = bytes_read, bytes_written = bytes_written,
          rebuilds = [(path, reason)]} : metrics)
      end
    val attempt = counted_read_with_checkpoint checkpoint
      (decode_with_checkpoint checkpoint) reader path
  in
    case attempt of
        CountedRead (artifact, bytes) =>
          (case key_mismatch key (artifact_key artifact) of
               NONE =>
                 ((validate_metadata_against_canonical_with_checkpoint
                     checkpoint evidence artifact;
                   (artifact,
                    {conversions = 0, cache_hits = 1, bytes_read = bytes,
                     bytes_written = 0, rebuilds = []} : metrics))
                  handle error =>
                    (case error of
                         CallbackFailure cause => Exn.reraise cause
                       | _ => if (Exn.is_interrupt error orelse
                   hhReadinessMetrics.is_cancelled error) then
              Exn.reraise error
                         else rebuild
                      (Rejected (General.exnMessage error)) bytes))
             | SOME field => rebuild
                 (Rejected (field ^ " mismatch")) bytes)
      | CountedDiagnosticFailure (error, _) => Exn.reraise error
      | CountedFailure (error, bytes) =>
          if (Exn.is_interrupt error orelse
                   hhReadinessMetrics.is_cancelled error) then
              Exn.reraise error
          else if missing_file error then rebuild Missing bytes
          else rebuild (Rejected (General.exnMessage error)) bytes
  end
  handle CallbackFailure error => Exn.reraise error

fun ensure fields = ensure_with_checkpoint (fn () => ()) fields

end
