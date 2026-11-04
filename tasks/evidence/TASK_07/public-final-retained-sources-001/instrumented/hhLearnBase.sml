structure hhLearnBase :> hhLearnBase =
struct

val ERR = Feedback.mk_HOL_ERR "hhLearnBase"
val artifact_schema = 1

type manifest_entry =
  {theory : string, revision : string, schema : int, extractor : string,
   content : string, file : string, rows : int}
datatype theory_status =
    Generated of manifest_entry
  | Resumed of manifest_entry
  | Failed of {theory : string, reason : string}
type generation =
  {statuses : theory_status list, complete : bool,
   canonical_extractions : int,
   integer_metrics : hhLearnCache.metrics}
datatype miss_reason = Missing | Malformed of string |
  Unsupported of string | Stale of string | Incompatible of string
exception LoadMiss of miss_reason
exception CallbackFailure of exn
type resolver_binding =
  {name : string, id : hhLearnData.fact_id, theorem : Thm.thm}

datatype artifact = Artifact of
  {theory : string, revision : string,
   closure : hhLearnData.revision_descriptor list, extractor : string,
   evidence : hhLearnData.evidence_set list}

datatype loaded_source = LoadedSource of
  {theory : string, evidence : hhLearnData.evidence_set list,
   artifact : artifact, base_path : string option, ordinal_offset : int}
type load_result =
  {evidence : hhLearnData.evidence_set, resolver : resolver_binding list,
   sources : loaded_source list, delta : hhLearnData.evidence_set list,
   activation : hhLearnData.activation,
   hits : int, misses : (string * miss_reason) list, reextractions : int}

fun artifact_theory (Artifact {theory, ...}) = theory
fun artifact_revision (Artifact {revision, ...}) = revision
fun artifact_evidence (Artifact {evidence, ...}) = evidence
fun artifact_extractor (Artifact {extractor, ...}) = extractor
fun artifact_revision_value (Artifact {theory, closure, ...}) =
  hhLearnData.theory_revision {owner = theory, closure = closure}

fun descriptor_line {name, hash, parents} =
  String.concatWith "\t" (["revision-entry", name, hash] @ parents)

fun sha1_text_with_checkpoint checkpoint text =
  let
    val size = String.size text
    fun read (offset, wanted) =
      let
        val count = Int.min (wanted, size - offset)
        fun byte index =
          let
            val _ = if index mod 1024 = 0 then checkpoint () else ()
          in Byte.charToByte (String.sub (text, offset + index)) end
      in (Word8Vector.tabulate (count, byte), offset + count) end
    val result = SHA1.sha1String read 0
    val _ = checkpoint ()
  in result end
fun sha1_text text = sha1_text_with_checkpoint (fn () => ()) text

fun split character text = String.fields (fn item => item = character) text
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
fun checked_filter checkpoint predicate items =
  (checkpoint ();
   List.filter (fn item =>
     let val result = predicate item val _ = checkpoint () in result end)
     items before checkpoint ())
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
fun checked_string_concat checkpoint chunks =
  let
    val _ = checkpoint ()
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
    val result = CharVector.tabulate (total, next)
    val _ = checkpoint ()
  in result end
fun checked_concat_with checkpoint separator items =
  let
    fun pieces [] = []
      | pieces [item] = (checkpoint (); [item])
      | pieces (item :: rest) =
          (checkpoint (); item :: separator :: pieces rest)
  in checked_string_concat checkpoint (pieces items) end
fun checked_pairwise_all checkpoint predicate pair =
  let
    val _ = checkpoint ()
    fun equal ([], []) = true
      | equal (left :: lefts, right :: rights) =
          let
            val _ = checkpoint ()
            val result = predicate (left, right)
            val _ = checkpoint ()
          in result andalso equal (lefts, rights) end
      | equal _ = false
    val result = equal pair
    val _ = checkpoint ()
  in result end
val string_compare_with_checkpoint =
  hhLearnData.compare_canonical_strings_with_checkpoint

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

fun read_text_with_checkpoint checkpoint path =
  hhReadinessMetrics.with_resource hhReadinessMetrics.IO
    {acquire = fn () => TextIO.openIn path, release = TextIO.closeIn}
    (fn (input, close) =>
  let
    fun loop chunks =
      let val chunk = hhReadinessMetrics.measure hhReadinessMetrics.IO
            (fn () =>
              let
                val _ = Task07Probe.hit "base-text-read"
                val chunk = TextIO.inputN (input, 65536)
                val _ = hhReadinessMetrics.count "bytes_read"
                  (IntInf.fromInt (String.size chunk))
              in chunk end)
          val _ = checkpoint ()
      in if chunk = "" then checked_reverse checkpoint chunks
         else loop (chunk :: chunks) end
    fun flatten chunks =
      let
        val total = checked_foldl checkpoint
          (fn (chunk, count) => count + String.size chunk) 0 chunks
        val remaining = ref chunks
        val current = ref ""
        val offset = ref 0
        fun next_chunk () = case !remaining of
            [] => raise ERR "read" "internal chunk length mismatch"
          | chunk :: rest =>
              (remaining := rest; current := chunk; offset := 0)
        fun next index =
          let
            val _ = if !offset = String.size (!current)
              then next_chunk () else ()
            val value = String.sub (!current, !offset)
            val _ = offset := !offset + 1
            val _ = if index mod 1024 = 0 then checkpoint () else ()
          in value end
      in CharVector.tabulate (total, next) end
    val result = Exn.capture (fn () => flatten (loop [])) ()
    val closed = Exn.capture close ()
  in
    case (result, closed) of
        (Exn.Res text, Exn.Res ()) => text
      | (Exn.Exn error, _) => Exn.reraise error
      | (_, Exn.Exn error) => Exn.reraise error
  end)
fun line_safe caller text =
  if List.exists
    (fn c => c = #"\n" orelse c = #"\r" orelse c = #"\t")
    (String.explode text) then
    raise ERR caller "newline in framed field"
  else text

fun encode_body_with_checkpoint checkpoint
    (Artifact {theory, revision, closure, extractor, evidence}) =
  let
    val rows = checked_map checkpoint
      (hhLearnData.encode_evidence_with_checkpoint checkpoint) evidence
  in checked_string_concat checkpoint
    [checked_concat_with checkpoint "\n" (checked_concat checkpoint
       [["HHLEARNBASE\t" ^ Int.toString artifact_schema,
         "theory\t" ^ line_safe "encode_artifact" theory,
         "revision\t" ^ line_safe "encode_artifact" revision,
         "extractor\t" ^ line_safe "encode_artifact" extractor,
         "closure\t" ^ Int.toString (length closure)],
        checked_map checkpoint descriptor_line closure,
        ["rows\t" ^ Int.toString (length rows)], rows]), "\n"]
  end

fun encode_body artifact =
  encode_body_with_checkpoint (fn () => ()) artifact

fun encode_artifact_with_checkpoint checkpoint artifact =
  let val body = encode_body_with_checkpoint checkpoint artifact
      val result = checked_string_concat checkpoint
        [body, "complete\t", sha1_text_with_checkpoint checkpoint body, "\n"]
      val _ = checkpoint ()
  in result end

fun encode_artifact artifact =
  encode_artifact_with_checkpoint (fn () => ()) artifact

fun artifact_digest_with_checkpoint checkpoint artifact =
  sha1_text_with_checkpoint checkpoint
    (encode_artifact_with_checkpoint checkpoint artifact)
fun artifact_digest artifact =
  artifact_digest_with_checkpoint (fn () => ()) artifact

fun integer_key_with_checkpoint checkpoint artifact :
      hhLearnCache.compatibility_key =
  let
    val revision = artifact_revision_value artifact
    val evidence = artifact_evidence artifact
  in
    {canonical_digest = artifact_digest_with_checkpoint checkpoint artifact,
     canonical_schema = "hhLearnBase.artifact.v1/evidence." ^
       Int.toString hhLearnData.codec_version,
     extractor = artifact_extractor artifact,
     variant_digest = hhLearnCache.variant_digest_with_checkpoint checkpoint
       evidence,
     hash_algorithm = hhLearnCache.hash_algorithm,
     hash_modulus = aiLib.hash_modulo,
     kernel_schema = Thm.kernelid,
     raw_schema = mlFeature.raw_format_schema,
     policy = hhLearn.training_policy_schema,
     constants = hhLearn.constants_identity hhLearn.default_constants,
     revision = SOME (hhLearnData.theory_revision_canonical revision),
     view = SOME ("base-theory:" ^ artifact_theory artifact),
     epoch = NONE, generation = NONE}
  end

fun integer_key artifact =
  integer_key_with_checkpoint (fn () => ()) artifact

fun integer_cache_path {base_path, artifact} =
  hhLearnCache.cache_path
    {base_path = base_path, key = integer_key artifact}

fun loaded_source_theory (LoadedSource {theory, ...}) = theory
fun loaded_source_evidence (LoadedSource {evidence, ...}) = evidence
fun loaded_source_artifact (LoadedSource {artifact, ...}) = artifact
fun loaded_source_ordinal_offset (LoadedSource {ordinal_offset, ...}) =
  ordinal_offset
fun loaded_source_integer_details_with_checkpoint checkpoint
    (LoadedSource {artifact, base_path, ...}) =
  let
    val key = integer_key_with_checkpoint checkpoint artifact
    val integer = Option.map (fn path =>
      {path = hhLearnCache.cache_path_with_checkpoint checkpoint
         {base_path = path, key = key}, key = key}) base_path
    val _ = checkpoint ()
  in {key = key, integer = integer} end
fun loaded_source_integer (source as LoadedSource {base_path, ...}) =
  case base_path of NONE => NONE
    | SOME _ => #integer
        (loaded_source_integer_details_with_checkpoint (fn () => ()) source)

fun required prefix line =
  case split #"\t" line of
      [key, value] => if key = prefix then value else
        raise ERR "decode_artifact" ("expected " ^ prefix)
    | _ => raise ERR "decode_artifact" ("malformed " ^ prefix)

fun parse_nat caller text =
  case Int.fromString text of
      SOME value => if value >= 0 andalso Int.toString value = text then value
        else raise ERR caller "non-canonical natural number"
    | NONE => raise ERR caller "invalid natural number"

fun strict_lines_with_checkpoint checkpoint caller text =
  let
    val size = String.size text
    fun scan start index lines =
      if index = size then
        if start = size then checked_reverse checkpoint lines
        else raise ERR caller "missing final newline"
      else
        let val _ = if index mod 1024 = 0 then checkpoint () else () in
          if String.sub (text, index) = #"\n" then
            scan (index + 1) (index + 1)
              (String.substring (text, start, index - start) :: lines)
          else scan start (index + 1) lines
        end
  in scan 0 0 [] end

fun strict_lines caller text =
  strict_lines_with_checkpoint (fn () => ()) caller text

fun decode_artifact_with_checkpoint checkpoint text =
  let
    val lines = strict_lines_with_checkpoint checkpoint "decode_artifact" text
    val _ = if length lines >= 7 then () else
      raise ERR "decode_artifact" "truncated artifact"
    val header = hd lines
    val _ = if header = "HHLEARNBASE\t" ^ Int.toString artifact_schema
      then () else raise ERR "decode_artifact" "unsupported schema"
    val theory = required "theory" (List.nth (lines, 1))
    val revision = required "revision" (List.nth (lines, 2))
    val extractor = required "extractor" (List.nth (lines, 3))
    val closure_count = parse_nat "decode_artifact" (required "closure"
      (List.nth (lines, 4)))
    fun descriptor line =
      case split #"\t" line of
          "revision-entry" :: name :: hash :: parents =>
            {name = name, hash = hash, parents = parents}
        | _ => raise ERR "decode_artifact" "malformed revision descriptor"
    val closure = checked_map checkpoint descriptor
      (List.take (List.drop (lines, 5), closure_count))
    val rows_offset = 5 + closure_count
    val count = parse_nat "decode_artifact" (required "rows"
      (List.nth (lines, rows_offset)))
    val _ = if length lines = rows_offset + count + 2 then () else
      raise ERR "decode_artifact" "row count mismatch"
    val rows = List.take (List.drop (lines, rows_offset + 1), count)
    val trailer = List.nth (lines, rows_offset + count + 1)
    val digest = required "complete" trailer
    val body = checked_string_concat checkpoint
      [checked_concat_with checkpoint "\n"
         (List.take (lines, rows_offset + count + 1)), "\n"]
    val _ = if sha1_text_with_checkpoint checkpoint body = digest then () else
      raise ERR "decode_artifact" "content digest mismatch"
    val decode = hhLearnData.prepare_evidence_decoder_with_checkpoint
      checkpoint
    val evidence = checked_map checkpoint decode rows
    val owner_revision = hhLearnData.theory_revision_with_checkpoint checkpoint
      {owner = theory, closure = closure}
    val owner_scope = hhLearnData.revision_scope_of_revisions_with_checkpoint
      checkpoint [owner_revision]
    val _ = if hhLearnData.theory_revision_hash owner_revision = revision
      then () else raise ERR "decode_artifact" "revision header mismatch"
    fun validate_evidence item =
      let
        val compatibility = hhLearnData.evidence_compatibility item
        val facts = hhLearnData.evidence_facts item
        val documents = hhLearnData.evidence_documents item
        val proofs = hhLearnData.evidence_source_proofs item
        val observations = hhLearnData.evidence_observations item
        val _ = if hhLearnData.revision_scope_equal_with_checkpoint checkpoint
          (hhLearnData.compatibility_scope compatibility, owner_scope)
          then () else raise ERR "decode_artifact"
            "compatibility revision scope mismatch"
        val _ = if hhLearnData.compatibility_extractor compatibility = extractor
          then () else raise ERR "decode_artifact" "extractor mismatch"
        val (fact, document, proof, witness) =
          case (facts, documents, proofs, observations) of
              ([fact], [document], [proof], []) =>
                (case hhLearnData.source_proof_witnesses proof of
                     [witness] => (fact, hhLearnData.document_record_id
                       document, proof, witness)
                   | _ => raise ERR "decode_artifact"
                       "base row requires one source witness")
            | _ => raise ERR "decode_artifact"
                "base row requires one fact, document, and source proof"
        val id = hhLearnData.fact_record_id fact
        val variant = hhLearnData.fact_record_variant fact
        val dependency = hhLearnData.source_witness_evidence witness
        fun scope_within scope = List.all (fn entry =>
          List.exists (fn owner => owner = entry)
            (hhLearnData.revision_scope_entries owner_scope))
          (hhLearnData.revision_scope_entries scope)
        fun dependency_owner_within (dependency_theory, _) = List.exists
          (fn (owner, _) => owner = dependency_theory)
          (hhLearnData.revision_scope_entries owner_scope)
        fun validate_fact fact =
          let
            val id = hhLearnData.fact_record_id fact
            val name = valOf (hhLearnData.fact_id_name id) handle Option =>
              raise ERR "decode_artifact" "base fact is not saved"
            val _ = if String.isPrefix (theory ^ "Theory.") name then () else
              raise ERR "decode_artifact" "foreign fact in theory artifact"
            val _ = if string_compare_with_checkpoint checkpoint
              (hhLearnData.revision_scope_canonical
                 (hhLearnData.fact_id_scope id),
               hhLearnData.revision_scope_canonical owner_scope) = EQUAL
              then () else
              raise ERR "decode_artifact" "fact revision scope mismatch"
            val _ = if string_compare_with_checkpoint checkpoint
              (hhLearnData.feature_variant_extractor
                 (hhLearnData.fact_record_variant fact), extractor) = EQUAL
              then () else
              raise ERR "decode_artifact" "fact variant extractor mismatch"
          in () end
        val _ = validate_fact fact
        val _ = if string_compare_with_checkpoint checkpoint
          (hhLearnData.document_canonical document,
           hhLearnData.document_canonical
             (hhLearnData.source_proof_document proof)) = EQUAL andalso
          hhLearnData.fact_id_equal_with_checkpoint checkpoint
            (id, hhLearnData.source_proof_owner proof) andalso
          string_compare_with_checkpoint checkpoint
            (hhLearnData.feature_variant_canonical variant,
             hhLearnData.feature_variant_canonical
               (hhLearnData.document_variant document)) = EQUAL
          then () else raise ERR "decode_artifact"
            "base row relationships do not agree"
        val _ = if hhLearnData.compatibility_mode compatibility =
              hhLearnData.feature_variant_mode variant andalso
            hhLearnData.compatibility_witness compatibility =
              hhLearnData.feature_variant_witness variant
          then () else raise ERR "decode_artifact"
            "compatibility does not match feature variant"
        val _ = if hhLearnData.source_witness_db_class witness =
              hhLearnData.fact_record_db_class fact andalso
            hhLearnData.source_witness_definition witness =
              hhLearnData.fact_record_definition fact andalso
            hhLearnData.source_witness_pure_logic witness =
              hhLearnData.fact_record_pure_logic fact andalso
            hhLearnData.dependency_raw_ids dependency =
              hhLearnData.fact_record_human_dependency_order fact
          then () else raise ERR "decode_artifact"
            "source witness does not match fact metadata"
        val _ = if List.all (scope_within o hhLearnData.fact_id_scope)
              (hhLearnData.dependency_resolved dependency) andalso
            List.all dependency_owner_within
              (hhLearnData.dependency_raw_ids dependency)
          then () else raise ERR "decode_artifact"
            "dependency revision is outside artifact closure"
      in () end
    val _ = checked_app checkpoint validate_evidence evidence
  in
    Artifact {theory = theory, revision = revision, closure = closure,
      extractor = extractor, evidence = evidence}
  end

fun decode_artifact text =
  decode_artifact_with_checkpoint (fn () => ()) text

fun read_artifact_with_checkpoint checkpoint path =
  decode_artifact_with_checkpoint checkpoint
    (read_text_with_checkpoint checkpoint path)

fun read_artifact path =
  read_artifact_with_checkpoint (fn () => ()) path
fun validate_artifact path = ignore (read_artifact path)

fun db_class DB.Axm = hhLearnData.AxiomClass
  | db_class DB.Def = hhLearnData.DefinitionClass
  | db_class DB.Thm = hhLearnData.TheoremClass

fun depnumber theorem = SOME (Dep.depnumber_of
  (Dep.depid_of (Tag.dep_of (Thm.tag theorem))))
  handle Feedback.HOL_ERR _ => NONE
fun dependencies theorem = Dep.depidl_of (Tag.dep_of (Thm.tag theorem))

type captured_row =
  {theory : string, name : string, theorem : Thm.thm,
   info : DB.thminfo, ordinal : int}

fun capture_rows_with_checkpoint checkpoint context theories =
  let
    fun one theory = Portable.mapi (fn ordinal => fn
      (((owner, name), (theorem, info)) : DB.data) =>
        let
          val row =
            {theory = owner, name = name, theorem = theorem, info = info,
             ordinal = ordinal} : captured_row
          val _ = checkpoint ()
        in row end) (DB.thy_in context theory)
  in checked_concat checkpoint (checked_map checkpoint one theories) end

fun capture_rows context theories =
  capture_rows_with_checkpoint (fn () => ()) context theories

fun dep_compare_with_checkpoint checkpoint
      ((left_theory, left_number), (right_theory, right_number)) =
  case string_compare_with_checkpoint checkpoint (left_theory, right_theory) of
      EQUAL => (checkpoint (); Int.compare (left_number, right_number))
    | order => order
fun dep_compare pair = dep_compare_with_checkpoint (fn () => ()) pair

(* These tables belong to exactly one serial captured-context operation.
   Preparation and row construction remain lazy in the original passes.
   A theory's ordinal names one immutable row in this captured rows list;
   depnumber is deliberately not the key, since aliases keep distinct IDs. *)
fun shared_row_identity_with_checkpoint checkpoint context =
  let
    val owners = ref (Redblackmap.mkDict
      (string_compare_with_checkpoint checkpoint))
    val identities = ref (Redblackmap.mkDict
      (dep_compare_with_checkpoint checkpoint))
    fun prepared owner =
      case Redblackmap.peek (!owners, owner) of
          SOME value => value
        | NONE =>
            let
              val value =
                hhLearnData.prepare_saved_fact_owner_in_with_checkpoint
                  checkpoint context owner
              val next = Redblackmap.insert (!owners, owner, value)
              val _ = owners := next
            in value end
    fun identity (row : captured_row) =
      let
        val _ = checkpoint ()
        val key = (#theory row, #ordinal row)
        val result = case Redblackmap.peek (!identities, key) of
            SOME value => value
          | NONE =>
              let
                val owner = prepared (#theory row)
                val value =
                  hhLearnData.saved_fact_id_from_prepared_with_checkpoint
                    checkpoint owner
                    {name = #name row,
                     statement = Thm.dest_thm (#theorem row)}
                val next = Redblackmap.insert (!identities, key, value)
                val _ = identities := next
              in value end
        val _ = checkpoint ()
      in result end
  in identity end

fun dependency_index_with_checkpoint checkpoint context identity rows =
  let
    fun add (row, index) =
      let
        val next = case depnumber (#theorem row) of
            NONE => index
          | SOME number =>
              let val key = (#theory row, number) in
                if Redblackmap.inDomain (index, key) then index
                else
                  let val resolved = case DB.lookup_in context
                      {Thy = #theory row, Name = #name row} of
                         SOME (theorem, _) =>
                           if Theory.uptodate_thm_in context theorem
                           then SOME (identity row) else NONE
                       | NONE => NONE
                  in Redblackmap.insert
                    (index, key, (row, resolved, [])) end
              end
        val _ = checkpoint ()
      in next end
    val first = checked_foldl checkpoint add
      (Redblackmap.mkDict (dep_compare_with_checkpoint checkpoint)) rows
    fun add_alias (row, index) =
      let
        val next = case depnumber (#theorem row) of
            NONE => index
          | SOME number =>
              let
                val key = (#theory row, number)
                val (first_row, resolved, aliases) =
                  valOf (Redblackmap.peek (index, key))
                val alias = #theory row ^ "Theory." ^ #name row
              in Redblackmap.insert
                (index, key, (first_row, resolved, alias :: aliases)) end
        val _ = checkpoint ()
      in next end
    val result = checked_foldl checkpoint add_alias first rows
    val _ = checkpoint ()
  in result end

fun dependency_index context identity rows =
  dependency_index_with_checkpoint (fn () => ()) context identity rows

fun capture_from_rows_with_checkpoint checkpoint
    context identity rows dep_index theory =
  let
    val revision = hhLearnData.theory_revision_in_with_checkpoint checkpoint
      context theory
    val owned = checked_filter checkpoint
      (fn row => #theory row = theory) rows
    val userdefs = DefnBaseCore.userdef_thmnames_in context
    fun is_userdef owner name = List.exists (fn {Thy, Name} =>
      (checkpoint (); Thy = owner andalso Name = name)) userdefs
    fun resolve raw =
      case Redblackmap.peek (dep_index, raw) of
          NONE => NONE
        | SOME (_, resolved, _) => resolved
    fun aliases row =
      case depnumber (#theorem row) of
          NONE => [#theory row ^ "Theory." ^ #name row]
        | SOME number =>
            let val (_, _, names) = valOf (Redblackmap.peek
              (dep_index, (#theory row, number)))
            in checked_reverse checkpoint names end
    fun make row =
      let
        val id = identity row
        val goal = Thm.dest_thm (#theorem row)
        val captured = hhReadinessMetrics.measure
          hhReadinessMetrics.Extraction (fn () =>
            mlFeature.sfea_of_goal_in_with_checkpoint checkpoint
              context true goal)
        val _ = hhReadinessMetrics.count "base_feature_rows" 1
        val document = hhLearnData.document_of_captured_with_checkpoint
          checkpoint (hhLearnData.fact_subject id) captured
        val raw = dependencies (#theorem row)
        val resolutions = checked_map checkpoint
          (fn item => (item, resolve item)) raw
        val resolved = checked_map_partial checkpoint #2 resolutions
        val unresolved = checked_map_partial checkpoint
          (fn (item, NONE) => SOME item | _ => NONE) resolutions
        val evidence = hhLearnData.dependency_evidence_with_checkpoint
          checkpoint {source = hhLearnData.KernelDependencies, raw_ids = raw,
           original_count = checked_foldl checkpoint
             (fn (_, count) => count + 1) 0 raw,
           intact = null unresolved,
           resolved = resolved, unresolved = unresolved}
        val definition = #class (#info row) = DB.Def orelse
          is_userdef (#theory row) (#name row)
        val fresh = Theory.uptodate_thm_in context (#theorem row)
        val pure = hhLearn.pure_logic_concl_with_checkpoint checkpoint
          (Thm.concl (#theorem row))
        val witness = hhLearnData.source_witness_with_checkpoint checkpoint
          {source = "kernel:" ^ #theory row ^ "Theory." ^ #name row,
           evidence = evidence, db_class = db_class (#class (#info row)),
           definition = definition, pure_logic = pure, admitted = fresh,
           eligible = fresh andalso null unresolved andalso not definition,
           provenance = hhLearnData.HumanProof,
           audit = if fresh then [] else ["stale-in-captured-context"]}
        val fact = hhLearnData.fact_record_with_checkpoint checkpoint
          {id = id, aliases = aliases row,
           variant = hhLearnData.document_variant document,
           db_class = db_class (#class (#info row)), definition = definition,
           pure_logic = pure, inventory_ordinal = #ordinal row,
           human_dependency_order = raw}
        val proof = hhLearnData.source_proof_with_checkpoint checkpoint
          {owner = id, document = document, witness = witness}
        val compatibility = hhLearnData.compatibility_with_checkpoint
          checkpoint
          {scope = hhLearnData.fact_id_scope id,
           extractor = mlFeature.captured_extractor captured,
           mode = mlFeature.captured_mode captured,
           witness = mlFeature.captured_witness captured}
        val result = hhLearnData.evidence_set_with_checkpoint checkpoint
          {compatibility = compatibility, facts = [fact],
           documents = [hhLearnData.document_record document],
           source_proofs = [proof], observations = []}
        val _ = checkpoint ()
      in result end
    val evidence = checked_map checkpoint make owned
    val extractor = case evidence of
        first :: _ => hhLearnData.compatibility_extractor
          (hhLearnData.evidence_compatibility first)
      | [] => mlFeature.feature_extractor_schema
  in
    Artifact {theory = theory,
      revision = hhLearnData.theory_revision_hash revision,
      closure = hhLearnData.theory_revision_descriptors revision,
      extractor = extractor, evidence = evidence}
  end

fun capture_from_rows context identity rows dep_index theory =
  capture_from_rows_with_checkpoint (fn () => ())
    context identity rows dep_index theory

fun capture_theory context theory =
  let
    val runtime = hhTheoryInventory.capture_runtime context [theory]
    val rows = capture_rows context (#order runtime)
    val identity = shared_row_identity_with_checkpoint (fn () => ()) context
    val index = dependency_index context identity rows
  in capture_from_rows context identity rows index theory end

fun captured_validation_with_checkpoint checkpoint
    context identity rows dep_index =
  let
    val row_ids = checked_map checkpoint (fn row =>
      let val id = identity row
      in (hhLearnData.fact_id_canonical id, (row, id)) end) rows
    val id_index = checked_foldl checkpoint
      (fn ((key, value), table) => Redblackmap.insert (table, key, value))
      (Redblackmap.mkDict (string_compare_with_checkpoint checkpoint)) row_ids
    fun indexed_row id = case Redblackmap.peek
      (id_index, hhLearnData.fact_id_canonical id) of
        SOME (row, current) =>
          if hhLearnData.fact_id_equal_with_checkpoint checkpoint
               (current, id) andalso
             hhLearnData.fact_id_consistent_with_checkpoint checkpoint
               (current, id)
          then SOME row else NONE
      | NONE => NONE
    fun exact_fact_ids (left, right) =
      hhLearnData.fact_id_equal_with_checkpoint checkpoint (left, right)
      andalso hhLearnData.fact_id_consistent_with_checkpoint checkpoint
        (left, right)
    val userdefs = DefnBaseCore.userdef_thmnames_in context
    fun is_userdef owner name = List.exists
      (fn {Thy, Name} => Thy = owner andalso Name = name) userdefs
    fun validate_row evidence =
      let
        val fact = case hhLearnData.evidence_facts evidence of
            [item] => item
          | _ => raise ERR "load" "stored base row has invalid fact shape"
        val id = hhLearnData.fact_record_id fact
        val row = valOf (indexed_row id) handle Option =>
          raise LoadMiss (Stale "stored binding or statement is stale")
        val owner = #theory row
        val name = #name row
        val theorem = #theorem row
        val current_id = identity row
        val _ = if Theory.uptodate_thm_in context theorem andalso
          hhLearnData.fact_id_equal_with_checkpoint checkpoint
            (id, current_id) andalso
          hhLearnData.fact_id_consistent_with_checkpoint checkpoint
            (id, current_id) then () else
          raise LoadMiss (Stale "stored binding is stale")
        val variant = hhLearnData.fact_record_variant fact
        val mode = hhLearnData.feature_variant_mode variant
        val _ = if mode then () else
          raise LoadMiss (Unsupported "stored base feature mode")
        val {extractor, input} =
          mlFeature.feature_variant_input_with_checkpoint checkpoint mode
            (Thm.dest_thm theorem)
        val _ = if string_compare_with_checkpoint checkpoint
          (extractor, hhLearnData.feature_variant_extractor variant) = EQUAL
          andalso string_compare_with_checkpoint checkpoint
            (input, hhLearnData.feature_variant_input variant) = EQUAL
          then () else
          raise LoadMiss (Incompatible "stored feature input")
        val witness = hhLearnData.feature_variant_witness variant
        val _ = if mlFeature.witness_valid_in_with_checkpoint checkpoint
          context witness then () else
          raise LoadMiss (Stale "stored feature witness")
        val class = db_class (#class (#info row))
        val definition = #class (#info row) = DB.Def orelse
          is_userdef owner name
        val pure = hhLearn.pure_logic_concl_with_checkpoint checkpoint
          (Thm.concl theorem)
        val _ = if class = hhLearnData.fact_record_db_class fact andalso
          definition = hhLearnData.fact_record_definition fact andalso
          pure = hhLearnData.fact_record_pure_logic fact then () else
          raise LoadMiss (Stale "stored classification")
        val proof = hd (hhLearnData.evidence_source_proofs evidence)
        val source = hd (hhLearnData.source_proof_witnesses proof)
        val stored = hhLearnData.source_witness_evidence source
        val raw = dependencies theorem
        fun resolve item = case Redblackmap.peek (dep_index, item) of
            SOME (_, SOME resolved, _) => SOME resolved
          | _ => NONE
        val resolved_raw = checked_map_partial checkpoint resolve raw
        val unresolved = checked_filter checkpoint
          (not o Option.isSome o resolve) raw
        val expected = hhLearnData.dependency_evidence_with_checkpoint
          checkpoint {source = hhLearnData.KernelDependencies, raw_ids = raw,
           original_count = checked_foldl checkpoint
             (fn (_, count) => count + 1) 0 raw,
           intact = null unresolved,
           resolved = resolved_raw, unresolved = unresolved}
        val _ = if checked_pairwise_all checkpoint
          (fn pair => dep_compare_with_checkpoint checkpoint pair = EQUAL)
          (raw, hhLearnData.dependency_raw_ids stored) andalso
          checked_foldl checkpoint (fn (_, count) => count + 1) 0 raw =
            hhLearnData.dependency_original_count stored andalso
          (null unresolved) = hhLearnData.dependency_intact stored andalso
          checked_pairwise_all checkpoint exact_fact_ids
            (hhLearnData.dependency_resolved expected,
             hhLearnData.dependency_resolved stored) andalso
          checked_pairwise_all checkpoint
            (fn pair => dep_compare_with_checkpoint checkpoint pair = EQUAL)
            (unresolved, hhLearnData.dependency_unresolved stored)
          then () else
          raise LoadMiss (Stale "stored dependency resolution")
      in () end
    fun expected_aliases row =
      case depnumber (#theorem row) of
          NONE => [#theory row ^ "Theory." ^ #name row]
        | SOME number =>
            let val (_, _, aliases) = valOf (Redblackmap.peek
              (dep_index, (#theory row, number)))
            in aliases end
    fun validate_inventory theory evidence =
      let
        val owned = checked_filter checkpoint
          (fn row => #theory row = theory) rows
        fun pair (row, stored) =
          let
            val fact = hd (hhLearnData.evidence_facts stored)
            val current = identity row
          in
            hhLearnData.fact_id_equal_with_checkpoint checkpoint
              (current, hhLearnData.fact_record_id fact) andalso
            hhLearnData.fact_id_consistent_with_checkpoint checkpoint
              (current, hhLearnData.fact_record_id fact) andalso
            hhLearnData.fact_record_inventory_ordinal fact =
              #ordinal row andalso
            hhLearnData.fact_record_aliases fact = expected_aliases row
          end
      in
        if checked_foldl checkpoint (fn (_, count) => count + 1) 0 owned =
             checked_foldl checkpoint (fn (_, count) => count + 1) 0 evidence
           andalso
          checked_pairwise_all checkpoint pair (owned, evidence)
        then () else
          raise LoadMiss
            (Stale "stored theory inventory is incomplete or reordered")
      end
    fun validate_canonical theory evidence =
      (List.app (fn item => (validate_row item; checkpoint ())) evidence;
       validate_inventory theory evidence; checkpoint ())
  in
    {validate_canonical = validate_canonical, indexed_row = indexed_row,
     exact_fact_ids = exact_fact_ids, is_userdef = is_userdef,
     row_ids = row_ids}
  end

fun captured_validation context identity rows dep_index =
  captured_validation_with_checkpoint (fn () => ())
    context identity rows dep_index

fun manifest_line ({theory, revision, schema, extractor, content, file,
                    rows} : manifest_entry) =
  String.concatWith "\t" (map (line_safe "manifest_line")
    [theory, revision, Int.toString schema, extractor,
     content, file, Int.toString rows])

fun parse_manifest_line line =
  case split #"\t" line of
      [theory, revision, schema, extractor, content, file, rows] =>
        {theory = theory, revision = revision,
         schema = parse_nat "read_manifest" schema, extractor = extractor,
         content = content, file = file,
         rows = parse_nat "read_manifest" rows} : manifest_entry
    | _ => raise ERR "read_manifest" "malformed manifest entry"

fun read_manifest_with_checkpoint checkpoint path =
  let
    val present = (ignore (OS.FileSys.modTime path); true)
      handle error as OS.SysErr (_, SOME code) =>
        if OS.errorName code = "ENOENT" then false else raise error
    val text = if present then
        SOME (read_text_with_checkpoint checkpoint path) else NONE
  in
    case text of
        NONE => []
      | SOME contents =>
    (case strict_lines_with_checkpoint checkpoint "read_manifest" contents of
         "HHLEARNBASE-MANIFEST\t1" :: rows =>
           checked_map checkpoint parse_manifest_line rows
       | _ => raise ERR "read_manifest" "invalid manifest header")
  end

fun read_manifest path =
  read_manifest_with_checkpoint (fn () => ()) path

fun entry_equal (left : manifest_entry, right : manifest_entry) =
  manifest_line left = manifest_line right

fun entry_key (entry : manifest_entry) =
  (#theory entry, #revision entry, #schema entry, #extractor entry,
   #content entry)

fun write_manifest path entries =
  let
    val contents = "HHLEARNBASE-MANIFEST\t1\n" ^
      String.concatWith "\n" (map manifest_line entries) ^
      (if null entries then "" else "\n")
    val temporary = hhPosixFS.write_validated_temp
      {target = path, contents = contents,
       validate = fn candidate => ignore (read_manifest candidate)}
  in hhPosixFS.atomic_publish {temporary = temporary, target = path} end

type prepared_artifact =
  {entry : manifest_entry, path : string, temporary : string,
   contents : string}

fun prepare_one output_root artifact contents content : prepared_artifact =
  let
    val theory = artifact_theory artifact
    val directory = OS.Path.concat (OS.Path.concat (output_root, theory),
      artifact_revision artifact)
    val _ = hhPosixFS.ensure_directory directory
    val filename = "schema" ^ Int.toString artifact_schema ^ "-" ^
      sha1_text (artifact_extractor artifact) ^ "-" ^ content ^ ".base"
    val path = OS.Path.concat (directory, filename)
    val relative = OS.Path.concat (OS.Path.concat (theory,
      artifact_revision artifact), filename)
    val entry : manifest_entry =
      {theory = theory, revision = artifact_revision artifact,
       schema = artifact_schema, extractor = artifact_extractor artifact,
       content = content, file = relative,
       rows = length (artifact_evidence artifact)}
    val temporary = hhPosixFS.write_validated_temp
      {target = path, contents = contents, validate = validate_artifact}
  in {entry = entry, path = path, temporary = temporary,
      contents = contents} end

fun install_prepared
  ({path, temporary, contents, ...} : prepared_artifact) =
  let
    val exists = (ignore (OS.FileSys.modTime path); true)
      handle error as OS.SysErr (_, SOME code) =>
        if OS.errorName code = "ENOENT" then false else raise error
    val identical = exists andalso hhPosixFS.read_text path = contents
    val _ = if identical then () else if exists then
      raise ERR "generate" "content-named artifact contains different bytes"
    else hhPosixFS.atomic_publish {temporary = temporary, target = path}
  in identical end

fun generate {context, theories, output_root} =
  let
    val _ = hhPosixFS.ensure_directory output_root
    fun classify theory =
      (ignore (hhLearnData.theory_revision_in context theory); NONE)
      handle error as Feedback.HOL_ERR _ => SOME (General.exnMessage error)
    val classified = map (fn theory => (theory, classify theory)) theories
    val valid = List.mapPartial
      (fn (theory, NONE) => SOME theory | _ => NONE) classified
    val runtime = hhTheoryInventory.capture_runtime context valid
    val rows = capture_rows context (#order runtime)
    val identity = shared_row_identity_with_checkpoint (fn () => ()) context
    val index = dependency_index context identity rows
    val {validate_canonical, ...} =
      captured_validation context identity rows index
    val manifest = OS.Path.concat (output_root, "manifest")
    val lock = OS.Path.concat (output_root, "manifest.lock")
    fun manifest_entries () = read_manifest manifest
      handle error => if (Exn.is_interrupt error orelse
                   hhReadinessMetrics.is_cancelled error) then
              Exn.reraise error else []
    fun manifest_matches artifact entry =
      artifact_theory artifact = #theory entry andalso
      artifact_revision artifact = #revision entry andalso
      artifact_extractor artifact = #extractor entry andalso
      length (artifact_evidence artifact) = #rows entry andalso
      artifact_digest artifact = #content entry
    fun ensure_integer base_path artifact =
      hhLearnCache.ensure
        {path = integer_cache_path
           {base_path = base_path, artifact = artifact},
         key = integer_key artifact, evidence = artifact_evidence artifact,
         reader = hhLearnCache.default_reader}
    fun reusable theory =
      let
        val revision = hhLearnData.theory_revision_in context theory
        val revision_hash = hhLearnData.theory_revision_hash revision
        val entries = List.filter (fn entry =>
          #theory entry = theory andalso
          #revision entry = revision_hash andalso
          #schema entry = artifact_schema) (manifest_entries ())
        fun find [] = NONE
          | find (entry :: rest) =
              ((let
                  val path = OS.Path.concat (output_root, #file entry)
                  val artifact = read_artifact path
                  val _ = if manifest_matches artifact entry andalso
                    hhLearnData.theory_revision_equal
                      (artifact_revision_value artifact, revision)
                    then () else raise ERR "generate"
                      "manifest and canonical artifact disagree"
                  val _ = validate_canonical theory
                    (artifact_evidence artifact)
                in SOME (entry, path, artifact) end)
               handle error => if (Exn.is_interrupt error orelse
                   hhReadinessMetrics.is_cancelled error) then
                   Exn.reraise error
                 else find rest)
      in
        case find entries of
            NONE => NONE
          | SOME (entry, path, artifact) =>
              let val (_, metrics) = ensure_integer path artifact
              in SOME (entry, metrics) end
      end
    fun failed theory extractions error =
      if (Exn.is_interrupt error orelse
                   hhReadinessMetrics.is_cancelled error) then
              Exn.reraise error
      else case error of
          hhLearnCache.CacheFailure {cause, metrics} =>
            (Failed {theory = theory,
               reason = General.exnMessage cause}, metrics, extractions)
        | _ =>
            (Failed {theory = theory,
               reason = General.exnMessage error},
             hhLearnCache.empty_metrics, extractions)
    fun one theory =
      ((case reusable theory of
            SOME (entry, metrics) => (Resumed entry, metrics, 0)
          | NONE =>
          ((let
             val artifact = capture_from_rows
               context identity rows index theory
             val contents = encode_artifact artifact
             val content = sha1_text contents
             val prepared = prepare_one output_root artifact contents content
             fun cleanup () = OS.FileSys.remove (#temporary prepared)
               handle OS.SysErr _ => ()
             val (entry, metrics) =
               (hhPosixFS.with_advisory_lock lock (fn () =>
                 let
                   val current = read_manifest manifest
                   val entry = #entry prepared
                   val _ = install_prepared prepared
                   val path = #path prepared
                   val same_key = List.filter (fn item =>
                     entry_key item = entry_key entry) current
                   val _ = if List.all (fn item => entry_equal (item, entry))
                     same_key then () else raise ERR "generate"
                       "manifest key names conflicting immutable artifact"
                   val merged = if List.exists
                     (fn item => entry_equal (item, entry)) current
                     then current else current @ [entry]
                   val _ = write_manifest manifest merged
                   val (_, metrics) = ensure_integer path artifact
                 in (entry, metrics) end)
                 before cleanup ())
                handle error => (cleanup (); raise error)
           in (Generated entry, metrics, 1) end)
           handle error => failed theory 1 error))
       handle error => failed theory 0 error)
    val results = map (fn (theory, result) => case result of
        NONE => one theory
      | SOME reason =>
          (Failed {theory = theory, reason = reason},
           hhLearnCache.empty_metrics, 0)) classified
    val statuses = map #1 results
    val metrics = foldl (fn ((_, item, _), total) =>
      hhLearnCache.add_metrics total item) hhLearnCache.empty_metrics results
    val canonical_extractions = foldl (fn ((_, _, count), total) =>
      total + count) 0 results
    val complete = List.all (fn Failed _ => false | _ => true) statuses
  in
    {statuses = statuses, complete = complete,
     canonical_extractions = canonical_extractions,
     integer_metrics = metrics}
  end

fun load_with_validation_workers_checkpoint workers callback progress
    {context, theories, validation_theories, base_root, delta} =
  let
    fun checkpoint () = (hhReadinessMetrics.checkpoint (); callback ())
      handle error => raise CallbackFailure error
    val _ = checkpoint ()
    val runtime = hhTheoryInventory.capture_runtime_with_checkpoint checkpoint
      context theories
    val closure_order = #order runtime
    val validation_runtime =
      hhTheoryInventory.capture_runtime_with_checkpoint checkpoint context
        validation_theories
    val validation_order = #order validation_runtime
    fun string_equal pair =
      hhLearnData.canonical_string_equal_with_checkpoint checkpoint pair
    val order = checked_filter checkpoint (fn theory =>
      checked_all checkpoint (fn wanted =>
        not (string_equal (wanted, theory))) theories = false)
      closure_order
    val _ = progress "capture current bindings started"
    val rows = capture_rows_with_checkpoint checkpoint context
      validation_order
    val identity = shared_row_identity_with_checkpoint checkpoint context
    val dep_index = dependency_index_with_checkpoint checkpoint
      context identity rows
    (* Ordinary operations retain their lazy serial identity factory.
       Explicit preparation workers receive only a frozen exact row index. *)
    val validation_identity = if workers = 1 then identity else
      let
        val frozen = checked_foldl checkpoint (fn (row, table) =>
          Redblackmap.insert
            (table, (#theory row, #ordinal row), identity row))
          (Redblackmap.mkDict (dep_compare_with_checkpoint checkpoint)) rows
      in fn (row : captured_row) =>
        case Redblackmap.peek (frozen, (#theory row, #ordinal row)) of
            SOME value => value
          | NONE => raise ERR "load" "uncaptured preparation row identity"
      end
    val {validate_canonical, indexed_row, exact_fact_ids, is_userdef,
         row_ids} =
      captured_validation_with_checkpoint checkpoint
        context validation_identity rows dep_index
    val _ = progress "capture current bindings completed"
    val manifest_path = OS.Path.concat (base_root, "manifest")
    val manifest_result =
      (SOME (read_manifest_with_checkpoint checkpoint manifest_path), NONE)
      handle CallbackFailure error => Exn.reraise error
           | error => if (Exn.is_interrupt error orelse
                   hhReadinessMetrics.is_cancelled error) then
              Exn.reraise error else
               (NONE, SOME (Malformed (General.exnMessage error)))
    fun artifact_matches theory revision entry =
      string_equal (#theory entry, theory) andalso
      string_equal (#revision entry, revision) andalso
      #schema entry = artifact_schema
    fun choose theory =
      let
        val revision = hhLearnData.theory_revision_in_with_checkpoint
          checkpoint context theory
        val hash = hhLearnData.theory_revision_hash revision
        val owner_entries = case manifest_result of
            (SOME entries, _) => checked_filter checkpoint
              (fn entry => string_equal (#theory entry, theory)) entries
          | _ => []
        val theory_entries = case manifest_result of
            (SOME entries, _) => checked_filter checkpoint
              (fn entry => string_equal (#theory entry, theory) andalso
                string_equal (#revision entry, hash)) entries
          | _ => []
        val candidates = case manifest_result of
            (SOME _, _) =>
              checked_filter checkpoint (artifact_matches theory hash)
                theory_entries
          | _ => []
        fun attempt [] last = (NONE, last)
          | attempt (entry :: rest) last =
              ((let
                  val _ = checkpoint ()
                  val path = OS.Path.concat (base_root, #file entry)
                  val bytes = read_text_with_checkpoint checkpoint path
                  val artifact = decode_artifact_with_checkpoint checkpoint
                    bytes
                  val evidence = artifact_evidence artifact
                  val _ = if
                    hhLearnData.theory_revision_equal_with_checkpoint
                      checkpoint (artifact_revision_value artifact, revision)
                    then () else
                    raise LoadMiss (Stale "stored parent revision")
                  val _ = if
                    string_equal (artifact_theory artifact, #theory entry)
                    andalso string_equal
                      (artifact_revision artifact, #revision entry)
                    andalso string_equal
                      (artifact_extractor artifact, #extractor entry) andalso
                    checked_foldl checkpoint
                      (fn (_, count) => count + 1) 0 evidence = #rows entry
                    andalso
                    sha1_text_with_checkpoint checkpoint bytes =
                      #content entry then () else
                    raise ERR "load" "manifest and artifact disagree"
                  val _ = validate_canonical theory evidence
                in (SOME (artifact, path), NONE) end)
               handle LoadMiss reason => attempt rest (SOME reason)
                    | CallbackFailure error => Exn.reraise error
                    | error => if (Exn.is_interrupt error orelse
                   hhReadinessMetrics.is_cancelled error) then
                        Exn.reraise error
                      else attempt rest
                        (SOME (Malformed (General.exnMessage error))))
        val (stored, rejected) = attempt candidates NONE
      in
        case stored of
            SOME (artifact, path) =>
              (fn () => (artifact, SOME path, NONE, true))
          | NONE => (fn () =>
              let
                val artifact = capture_from_rows_with_checkpoint checkpoint
                  context identity rows dep_index theory
                val reason = case manifest_result of
                    (_, SOME problem) => problem
                  | _ => (case rejected of SOME problem => problem | NONE =>
                      if null theory_entries then
                        if null owner_entries then Missing
                        else Stale "stored owner revision"
                      else if null candidates then
                        Unsupported "no supported base schema"
                      else Incompatible "no applicable complete base variant")
              in (artifact, NONE, SOME reason, false) end)
      end
    fun rebase offset evidence =
      let
        val facts = checked_map checkpoint
          (fn fact => hhLearnData.fact_record_with_checkpoint checkpoint
          {id = hhLearnData.fact_record_id fact,
           aliases = hhLearnData.fact_record_aliases fact,
           variant = hhLearnData.fact_record_variant fact,
           db_class = hhLearnData.fact_record_db_class fact,
           definition = hhLearnData.fact_record_definition fact,
           pure_logic = hhLearnData.fact_record_pure_logic fact,
           inventory_ordinal = offset +
             hhLearnData.fact_record_inventory_ordinal fact,
           human_dependency_order =
             hhLearnData.fact_record_human_dependency_order fact})
          (hhLearnData.evidence_facts evidence)
      in
        hhLearnData.evidence_set_with_checkpoint checkpoint
          {compatibility = hhLearnData.evidence_compatibility evidence,
           facts = facts,
           documents = hhLearnData.evidence_documents evidence,
           source_proofs = hhLearnData.evidence_source_proofs evidence,
           observations = hhLearnData.evidence_observations evidence}
      end
    fun ordinal_span evidence = checked_foldl checkpoint
      (fn (fact, span) =>
      Int.max (span, hhLearnData.fact_record_inventory_ordinal fact + 1)) 0
      (checked_concat checkpoint (checked_map checkpoint
        hhLearnData.evidence_facts evidence))
    (* Only immutable artifact validation runs in workers. Missing-base
       extraction and ordinal rebasing remain on the caller thread. *)
    val choices = if workers = 1 then
        map (fn theory => fn () => choose theory ()) order
      else hhPreparation.map workers choose order
    fun gather ((theory, chosen),
        (sets, sources, misses, hits, extracted, offset)) =
      let val (artifact, base_path, miss, hit) = chosen ()
          val evidence = artifact_evidence artifact
          val rebased = checked_map checkpoint (rebase offset) evidence
          val source = LoadedSource
            {theory = theory, evidence = rebased, artifact = artifact,
             base_path = base_path, ordinal_offset = offset}
          val result =
            (checked_append checkpoint sets rebased,
             checked_append checkpoint sources [source],
             case miss of
                 NONE => misses
               | SOME reason => checked_append checkpoint misses
                   [(theory, reason)],
            hits + (if hit then 1 else 0),
            extracted + (if hit then 0 else 1),
            offset + ordinal_span evidence)
          val _ = checkpoint ()
          val _ = progress ("source " ^ theory ^
            (if hit then " validated" else " reextracted"))
      in result end
    val (base, sources, misses, hits, reextractions, _) =
      checked_foldl checkpoint gather ([], [], [], 0, 0, 0)
        (ListPair.zip (order, choices))
    val _ = progress "canonical source validation completed"
    val _ = hhReadinessMetrics.count "base_hits" (IntInf.fromInt hits)
    val _ = hhReadinessMetrics.count "base_misses"
      (IntInf.fromInt (length misses))
    val _ = hhReadinessMetrics.count "base_reextractions"
      (IntInf.fromInt reextractions)
    val row_for_id = indexed_row
    fun admitted_saved_id id = case row_for_id id of
        SOME row => Theory.uptodate_thm_in context (#theorem row)
      | NONE => false
    fun variant_current variant =
      case hhLearnData.subject_fact_id
        (hhLearnData.feature_variant_subject variant) of
          NONE => mlFeature.witness_valid_in_with_checkpoint checkpoint
            context (hhLearnData.feature_variant_witness variant)
        | SOME id =>
            (case hhLearnData.fact_id_kind id of
                 hhLearnData.LocalSubject =>
                   mlFeature.witness_valid_in_with_checkpoint checkpoint
                     context (hhLearnData.feature_variant_witness variant)
               | hhLearnData.SavedSubject =>
                   (case row_for_id id of
                        NONE => false
                      | SOME row =>
                          let
                            val mode = hhLearnData.feature_variant_mode variant
                            val {extractor, input} =
                              mlFeature.feature_variant_input_with_checkpoint
                                checkpoint mode (Thm.dest_thm (#theorem row))
                          in
                            Theory.uptodate_thm_in context
                              (#theorem row) andalso
                            string_compare_with_checkpoint checkpoint
                              (extractor,
                               hhLearnData.feature_variant_extractor variant) =
                              EQUAL andalso
                            string_compare_with_checkpoint checkpoint
                              (input,
                               hhLearnData.feature_variant_input variant) =
                              EQUAL andalso
                            mlFeature.witness_valid_in_with_checkpoint
                              checkpoint context
                              (hhLearnData.feature_variant_witness variant)
                          end))
    fun admissible_id id =
      hhLearnData.fact_id_kind id = hhLearnData.LocalSubject orelse
      admitted_saved_id id
    val current_facts = checked_concat checkpoint
      (checked_map checkpoint hhLearnData.evidence_facts base)
    fun current_fact id = List.find (fn fact =>
      (checkpoint ();
       hhLearnData.fact_id_equal_with_checkpoint checkpoint
         (hhLearnData.fact_record_id fact, id) andalso
       hhLearnData.fact_id_consistent_with_checkpoint checkpoint
         (hhLearnData.fact_record_id fact, id))) current_facts
    fun normalize_fact fact =
      case (row_for_id (hhLearnData.fact_record_id fact),
            current_fact (hhLearnData.fact_record_id fact)) of
          (SOME row, SOME current) =>
            let
              val owner = #theory row
              val name = #name row
              val definition = #class (#info row) = DB.Def orelse
                is_userdef owner name
              val valid = variant_current
                (hhLearnData.fact_record_variant fact) andalso
                db_class (#class (#info row)) =
                  hhLearnData.fact_record_db_class fact andalso
                definition = hhLearnData.fact_record_definition fact andalso
                hhLearn.pure_logic_concl_with_checkpoint checkpoint
                  (Thm.concl (#theorem row)) =
                  hhLearnData.fact_record_pure_logic fact
            in
              if valid then SOME
                (hhLearnData.fact_record_with_checkpoint checkpoint
                {id = hhLearnData.fact_record_id fact,
                 aliases = hhLearnData.fact_record_aliases fact,
                 variant = hhLearnData.fact_record_variant fact,
                 db_class = hhLearnData.fact_record_db_class current,
                 definition = hhLearnData.fact_record_definition current,
                 pure_logic = hhLearnData.fact_record_pure_logic current,
                 inventory_ordinal =
                   hhLearnData.fact_record_inventory_ordinal current,
                 human_dependency_order =
                   hhLearnData.fact_record_human_dependency_order current})
              else NONE
            end
        | _ => NONE
    fun sanitize evidence =
      let
        val facts = checked_map_partial checkpoint (fn fact =>
          if hhLearnData.fact_id_kind (hhLearnData.fact_record_id fact) =
            hhLearnData.SavedSubject then normalize_fact fact else NONE)
          (hhLearnData.evidence_facts evidence)
        val documents = checked_filter checkpoint
          (variant_current o hhLearnData.document_variant o
            hhLearnData.document_record_id)
          (hhLearnData.evidence_documents evidence)
        fun resolution_matches evidence =
          let
            val raw = hhLearnData.dependency_raw_ids evidence
            fun resolve item = case Redblackmap.peek (dep_index, item) of
                SOME (_, SOME id, _) => SOME id
              | _ => NONE
            val resolved_raw = checked_map_partial checkpoint resolve raw
            val unresolved = checked_filter checkpoint
              (not o Option.isSome o resolve) raw
            val expected = hhLearnData.dependency_evidence_with_checkpoint
              checkpoint {source = hhLearnData.KernelDependencies,
               raw_ids = raw,
               original_count = checked_foldl checkpoint
                 (fn (_, count) => count + 1) 0 raw,
               intact = null unresolved,
               resolved = resolved_raw, unresolved = unresolved}
          in
            checked_pairwise_all checkpoint exact_fact_ids
              (hhLearnData.dependency_resolved expected,
               hhLearnData.dependency_resolved evidence) andalso
            checked_pairwise_all checkpoint (fn pair =>
              dep_compare_with_checkpoint checkpoint pair = EQUAL)
              (unresolved, hhLearnData.dependency_unresolved evidence) andalso
            checked_foldl checkpoint (fn (_, count) => count + 1) 0 raw =
              hhLearnData.dependency_original_count evidence andalso
            (null unresolved) = hhLearnData.dependency_intact evidence
          end
        fun witness_ok metadata witness =
          let val evidence = hhLearnData.source_witness_evidence witness
          in
            (case metadata of NONE => true | SOME (class, definition, pure) =>
              hhLearnData.source_witness_db_class witness = class andalso
              hhLearnData.source_witness_definition witness = definition andalso
              hhLearnData.source_witness_pure_logic witness = pure) andalso
            (case hhLearnData.dependency_source evidence of
                 hhLearnData.KernelDependencies => resolution_matches evidence
               | hhLearnData.SuppliedPremises =>
                   null (hhLearnData.dependency_unresolved evidence) andalso
                   checked_all checkpoint admissible_id
                     (hhLearnData.dependency_resolved evidence))
          end
        fun sanitize_proof proof =
          let
            val owner = hhLearnData.source_proof_owner proof
            val metadata = case row_for_id owner of
                NONE => NONE
              | SOME row => SOME
                  (db_class (#class (#info row)),
                   #class (#info row) = DB.Def orelse
                     is_userdef (#theory row) (#name row),
                   hhLearn.pure_logic_concl_with_checkpoint checkpoint
                     (Thm.concl (#theorem row)))
            val owner_ok = hhLearnData.fact_id_kind owner =
              hhLearnData.LocalSubject orelse Option.isSome metadata
            val witnesses = checked_filter checkpoint (witness_ok metadata)
              (hhLearnData.source_proof_witnesses proof)
            fun fresh witness = hhLearnData.source_proof_with_checkpoint
              checkpoint {owner = owner, document =
                hhLearnData.source_proof_document proof, witness = witness}
            fun add (witness, NONE) = SOME (fresh witness)
              | add (witness, SOME old) = SOME
                  (hhLearnData.replace_source_proof_with_checkpoint checkpoint
                    old (fresh witness))
          in
            if owner_ok andalso variant_current (hhLearnData.document_variant
              (hhLearnData.source_proof_document proof)) andalso
              not (null witnesses)
            then checked_foldl checkpoint add NONE witnesses else NONE
          end
        fun observation_ok observation = variant_current
          (hhLearnData.document_variant
            (hhLearnData.observation_document observation)) andalso
          checked_all checkpoint (fn id => hhLearnData.fact_id_kind id =
            hhLearnData.SavedSubject andalso admitted_saved_id id)
            (hhLearnData.observation_premises observation)
      in
        hhLearnData.evidence_set_with_checkpoint checkpoint
          {compatibility = hhLearnData.evidence_compatibility evidence,
           facts = facts, documents = documents,
           source_proofs = checked_map_partial checkpoint sanitize_proof
             (hhLearnData.evidence_source_proofs evidence),
           observations = checked_filter checkpoint observation_ok
             (hhLearnData.evidence_observations evidence)}
      end
    val applicable_delta = checked_map checkpoint sanitize delta
    val scope = hhLearnData.revision_scope_of_revisions_with_checkpoint
      checkpoint (checked_map checkpoint
        (hhLearnData.theory_revision_in_with_checkpoint checkpoint context)
        order)
    fun evidence_witness evidence =
      let
        val fact_variants = checked_map checkpoint
          hhLearnData.fact_record_variant
          (hhLearnData.evidence_facts evidence)
        val document_variants = checked_map checkpoint
          (hhLearnData.document_variant o
          hhLearnData.document_record_id)
          (hhLearnData.evidence_documents evidence)
      in
        checked_concat checkpoint (checked_map checkpoint
          hhLearnData.feature_variant_witness
          (checked_append checkpoint fact_variants document_variants))
      end
    val queried = checked_concat checkpoint
      (checked_map checkpoint evidence_witness
        (checked_append checkpoint base applicable_delta))
    val name_set = checked_foldl checkpoint
      (fn ((name, _), set) => Binaryset.add (set, name))
      (Binaryset.empty (string_compare_with_checkpoint checkpoint)) queried
    val names = Binaryset.foldr (fn (name, result) =>
      (checkpoint (); name :: result)) [] name_set
    val all_witness = checked_map checkpoint (fn name =>
      (name, Context.term_name_exists context name)) names
    val mode = true
    val {extractor, ...} =
      mlFeature.feature_variant_input_with_checkpoint checkpoint mode
        ([], boolSyntax.T)
    val activation = hhLearnData.activation_with_checkpoint checkpoint
      {scope = scope, extractor = extractor, mode = mode,
       witness = all_witness}
    val _ = checkpoint ()
    val _ = progress "canonical merge started"
    val merged = hhLearnData.merged_active
      (hhLearnData.merge_evidence_with_checkpoint checkpoint activation
        {base = base, delta = applicable_delta})
    val _ = checkpoint ()
    val _ = progress "canonical merge completed"
    val facts = checked_sort checkpoint
      (hhLearnData.fact_record_inventory_compare_with_checkpoint checkpoint)
      (hhLearnData.evidence_facts merged)
    val active_ids = checked_map checkpoint hhLearnData.fact_record_id facts
    val active_canonicals = checked_foldl checkpoint
      (fn (id, set) => Redblackset.add
        (set, hhLearnData.fact_id_canonical id))
      (Redblackset.empty (string_compare_with_checkpoint checkpoint))
      active_ids
    fun binding (canonical, (row, id)) =
      if Redblackset.member (active_canonicals, canonical) andalso
         Theory.uptodate_thm_in context (#theorem row) then
        SOME {name = #theory row ^ "Theory." ^ #name row,
          id = id, theorem = #theorem row}
      else NONE
    val resolver = checked_map_partial checkpoint binding row_ids
    val _ = checkpoint ()
  in
    {evidence = merged, resolver = resolver, sources = sources,
     delta = applicable_delta, activation = activation,
     hits = hits, misses = misses, reextractions = reextractions}
  end
  handle CallbackFailure error => Exn.reraise error

fun load_with_validation_progress_checkpoint callback progress fields =
  load_with_validation_workers_checkpoint 1 callback progress fields

fun load_with_validation_checkpoint callback fields =
  load_with_validation_progress_checkpoint callback (fn _ => ()) fields

fun load_with_progress progress {context, theories, base_root, delta} =
  load_with_validation_progress_checkpoint (fn () => ()) progress
    {context = context, theories = theories, validation_theories = theories,
     base_root = base_root, delta = delta}

fun load_with_checkpoint checkpoint
    (fields as {context, theories, base_root, delta}) =
  load_with_validation_checkpoint checkpoint
    {context = context, theories = theories, validation_theories = theories,
     base_root = base_root, delta = delta}

fun load_with_preparation {workers, progress}
    {context, theories, base_root, delta} =
  load_with_validation_workers_checkpoint workers (fn () => ()) progress
    {context = context, theories = theories, validation_theories = theories,
     base_root = base_root, delta = delta}

fun load fields = load_with_checkpoint (fn () => ()) fields

end
