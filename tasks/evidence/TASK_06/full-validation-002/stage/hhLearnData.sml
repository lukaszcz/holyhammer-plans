structure hhLearnData :> hhLearnData =
struct

open HolKernel aiLib

val ERR = mk_HOL_ERR "hhLearnData"

datatype digest_algorithm = SHA1_V1
datatype subject_kind = SavedSubject | LocalSubject
type revision_descriptor =
  {name : string, hash : string, parents : string list}

fun sha1_text_with_checkpoint checkpoint text =
  let
    val _ = checkpoint ()
    val size = String.size text
    fun read (offset, wanted) =
      let
        val count = Int.min (wanted, size - offset)
        val chunk = Word8Vector.tabulate (count, fn index =>
          let val absolute = offset + index
              val _ = if absolute mod 1024 = 0 then checkpoint () else ()
          in Byte.charToByte (String.sub (text, absolute)) end)
      in
        (chunk, offset + count)
      end
    val digest = SHA1.sha1String read 0
    val _ = checkpoint ()
  in digest end

fun sha1_text text = sha1_text_with_checkpoint (fn () => ()) text

fun frame text = Int.toString (String.size text) ^ ":" ^ text

fun concat_strings_with_checkpoint checkpoint chunks =
  let
    val _ = checkpoint ()
    val total = List.foldl (fn (chunk, count) =>
      (checkpoint (); count + String.size chunk)) 0 chunks
    val remaining = ref chunks
    val current = ref ""
    val offset = ref 0
    fun advance () = case !remaining of
        [] => raise ERR "canonical" "internal concatenation length mismatch"
      | chunk :: rest =>
          (remaining := rest; current := chunk; offset := 0;
           if chunk = "" then (checkpoint (); advance ()) else ())
    fun next index =
      let val _ = if !offset = String.size (!current) then advance () else ()
          val character = String.sub (!current, !offset)
          val _ = offset := !offset + 1
          val _ = if index mod 1024 = 0 then checkpoint () else ()
      in character end
    val result = if total = 0 then ""
      else CharVector.tabulate (total, next)
    val _ = checkpoint ()
  in result end

fun frame_with_checkpoint checkpoint text =
  concat_strings_with_checkpoint checkpoint
    [Int.toString (String.size text), ":", text]

fun checked_length checkpoint values =
  List.foldl (fn (_, count) => (checkpoint (); count + 1)) 0 values

fun canonical_sequence_with_checkpoint checkpoint tag values =
  let
    val _ = checkpoint ()
    val result = concat_strings_with_checkpoint checkpoint
      (frame_with_checkpoint checkpoint tag ::
       frame_with_checkpoint checkpoint
         (Int.toString (checked_length checkpoint values)) ::
       List.map (fn value =>
         (checkpoint (); frame_with_checkpoint checkpoint value)) values)
    val _ = checkpoint ()
  in result end

fun canonical_sequence tag values =
  canonical_sequence_with_checkpoint (fn () => ()) tag values

val string_work_quantum = 1024

(* Bound native comparison work to one cancellation quantum. Comparing each
   chunk preserves byte order, late differences and strict prefix ordering. *)
fun string_compare_with_checkpoint checkpoint (left, right) =
  let
    val left_size = String.size left
    val right_size = String.size right
    val bound = Int.min (left_size, right_size)
    fun loop index =
      if index = bound then
        (checkpoint (); Int.compare (left_size, right_size))
      else
        let
          val count = Int.min (string_work_quantum, bound - index)
          val _ = checkpoint ()
          val order = String.compare
            (String.substring (left, index, count),
             String.substring (right, index, count))
          val _ = checkpoint ()
        in case order of EQUAL => loop (index + count) | _ => order end
  in checkpoint (); loop 0 end

val compare_canonical_strings_with_checkpoint = string_compare_with_checkpoint

fun string_equal_with_checkpoint checkpoint pair =
  string_compare_with_checkpoint checkpoint pair = EQUAL

fun canonical_string_equal_with_checkpoint checkpoint pair =
  string_equal_with_checkpoint checkpoint pair

fun substring_with_checkpoint checkpoint text start count =
  let
    val _ = checkpoint ()
    val result = CharVector.tabulate (count, fn index =>
      (if index mod string_work_quantum = 0 then checkpoint () else ();
       String.sub (text, start + index)))
    val _ = checkpoint ()
  in result end

fun reverse_with_checkpoint checkpoint values =
  List.foldl (fn (item, result) => (checkpoint (); item :: result)) [] values

fun append_with_checkpoint checkpoint left right =
  let fun append [] = right
        | append (item :: rest) =
            (checkpoint (); item :: append rest)
  in checkpoint (); append left end

fun concat_lists_with_checkpoint checkpoint rows =
  reverse_with_checkpoint checkpoint
    (List.foldl (fn (row, result) => List.foldl (fn (item, current) =>
       (checkpoint (); item :: current)) result row) [] rows)

fun natural_int_with_checkpoint checkpoint label text =
  let
    val size = String.size text
    val maximum = valOf Int.maxInt
    fun loop index value =
      if index = size then value
      else
        let
          val _ = if index mod string_work_quantum = 0
            then checkpoint () else ()
          val character = String.sub (text, index)
          val digit = Char.ord character - Char.ord #"0"
          val _ = if digit < 0 orelse digit > 9 then
            raise ERR "canonical" ("invalid " ^ label) else ()
          val _ = if value > (maximum - digit) div 10 then
            raise ERR "canonical" (label ^ " exceeds machine integer") else ()
        in loop (index + 1) (value * 10 + digit) end
  in
    checkpoint ();
    if size = 0 then raise ERR "canonical" ("invalid " ^ label)
    else loop 0 0
  end

fun parse_frame_with_checkpoint checkpoint text offset =
  let
    val size = String.size text
    fun colon index =
      if index >= size then raise ERR "canonical" "missing frame colon"
      else
        let
          val _ = if (index - offset) mod string_work_quantum = 0
            then checkpoint () else ()
          val character = String.sub (text, index)
        in
          if character = #":" then index
          else if Char.isDigit character then colon (index + 1)
          else raise ERR "canonical" "invalid frame length"
        end
    val _ = checkpoint ()
    val separator = colon offset
    val digits = substring_with_checkpoint checkpoint text offset
      (separator - offset)
    val length = natural_int_with_checkpoint checkpoint "frame length" digits
    val start = separator + 1
  in
    if digits = "" orelse
       not (string_equal_with_checkpoint checkpoint
         (digits, Int.toString length)) orelse length < 0 orelse
       start + length > size then
      raise ERR "canonical" "frame length exceeds input"
    else
      (substring_with_checkpoint checkpoint text start length,
       start + length)
  end

fun parse_frame text offset =
  parse_frame_with_checkpoint (fn () => ()) text offset

fun parse_sequence_with_checkpoint checkpoint text =
  let
    val _ = checkpoint ()
    val (tag, after_tag) = parse_frame_with_checkpoint checkpoint text 0
    val (count_text, after_count) =
      parse_frame_with_checkpoint checkpoint text after_tag
    val count = natural_int_with_checkpoint checkpoint
      "sequence count" count_text
    fun fields 0 offset values =
          if offset = String.size text then
            reverse_with_checkpoint checkpoint values
          else raise ERR "canonical" "trailing canonical fields"
      | fields remaining offset values =
          if remaining < 0 then raise ERR "canonical" "negative field count"
          else
            let
              val (value, next) =
                parse_frame_with_checkpoint checkpoint text offset
            in checkpoint (); fields (remaining - 1) next (value :: values) end
    val result =
      if string_equal_with_checkpoint checkpoint
           (count_text, Int.toString count) then
        (tag, fields count after_count [])
      else raise ERR "canonical" "noncanonical sequence count"
    val _ = checkpoint ()
  in result end

fun parse_sequence text =
  parse_sequence_with_checkpoint (fn () => ()) text

fun valid_int_with_checkpoint checkpoint text =
  (let val value = natural_int_with_checkpoint checkpoint "integer" text
   in string_equal_with_checkpoint checkpoint (text, Int.toString value) end)
  handle Feedback.HOL_ERR _ => false
fun valid_int text = valid_int_with_checkpoint (fn () => ()) text

(* Recursive validation keeps slices into one immutable input. Framed child
   strings are never copied merely to inspect their descendants. *)
fun canonical_slice_bounds text (offset, length) =
  if offset < 0 orelse length < 0 orelse offset > String.size text orelse
     length > String.size text - offset then
    raise ERR "canonical" "frame length exceeds input"
  else offset + length

fun canonical_slice_equal checkpoint text (offset, length) literal =
  let
    val _ = canonical_slice_bounds text (offset, length)
    fun loop index =
      if index = length then (checkpoint (); true)
      else
        (if index mod string_work_quantum = 0 then checkpoint () else ();
         String.sub (text, offset + index) = String.sub (literal, index)
           andalso loop (index + 1))
  in
    checkpoint ();
    String.size literal = length andalso loop 0
  end

fun canonical_slice_compare checkpoint text (left, right) =
  let
    val _ = canonical_slice_bounds text left
    val _ = canonical_slice_bounds text right
    val (left_start, left_length) = left
    val (right_start, right_length) = right
    val bound = Int.min (left_length, right_length)
    fun loop index =
      if index = bound then
        (checkpoint (); Int.compare (left_length, right_length))
      else
        let
          val count = Int.min (string_work_quantum, bound - index)
          val _ = checkpoint ()
          val order = String.compare
            (String.substring (text, left_start + index, count),
             String.substring (text, right_start + index, count))
          val _ = checkpoint ()
        in case order of EQUAL => loop (index + count) | _ => order end
  in checkpoint (); loop 0 end

fun canonical_slice_natural checkpoint label text (offset, length) =
  let
    val _ = canonical_slice_bounds text (offset, length)
    val maximum = valOf Int.maxInt
    fun loop index value =
      if index = length then value
      else
        let
          val _ = if index mod string_work_quantum = 0
            then checkpoint () else ()
          val digit = Char.ord (String.sub (text, offset + index)) -
            Char.ord #"0"
          val _ = if digit < 0 orelse digit > 9 then
            raise ERR "canonical" ("invalid " ^ label) else ()
          val _ = if value > (maximum - digit) div 10 then
            raise ERR "canonical" (label ^ " exceeds machine integer") else ()
        in loop (index + 1) (value * 10 + digit) end
  in
    checkpoint ();
    if length = 0 then raise ERR "canonical" ("invalid " ^ label)
    else loop 0 0
  end

fun canonical_frame_slice checkpoint text limit offset =
  let
    val _ = canonical_slice_bounds text (offset, limit - offset)
    fun colon index =
      if index >= limit then raise ERR "canonical" "missing frame colon"
      else
        let
          val _ = if (index - offset) mod string_work_quantum = 0
            then checkpoint () else ()
          val character = String.sub (text, index)
        in
          if character = #":" then index
          else if Char.isDigit character then colon (index + 1)
          else raise ERR "canonical" "invalid frame length"
        end
    val _ = checkpoint ()
    val separator = colon offset
    val digits = (offset, separator - offset)
    val length = canonical_slice_natural checkpoint "frame length" text digits
    val start = separator + 1
  in
    if not (canonical_slice_equal checkpoint text digits
        (Int.toString length)) orelse length > limit - start then
      raise ERR "canonical" "frame length exceeds input"
    else ((start, length), start + length)
  end

fun canonical_sequence_slices checkpoint text (slice as (start, _)) =
  let
    val limit = canonical_slice_bounds text slice
    val _ = checkpoint ()
    val (tag, after_tag) = canonical_frame_slice checkpoint text limit start
    val (count_text, after_count) =
      canonical_frame_slice checkpoint text limit after_tag
    val count = canonical_slice_natural checkpoint "sequence count"
      text count_text
    fun fields 0 offset values =
          if offset = limit then reverse_with_checkpoint checkpoint values
          else raise ERR "canonical" "trailing canonical fields"
      | fields remaining offset values =
          let
            val _ = checkpoint ()
            val (value, next) =
              canonical_frame_slice checkpoint text limit offset
          in fields (remaining - 1) next (value :: values) end
  in
    if canonical_slice_equal checkpoint text count_text (Int.toString count)
    then (tag, fields count after_count [])
    else raise ERR "canonical" "noncanonical sequence count"
  end

(* Validation visits children in source order. Retain owner chunks until one
   final flattening avoids recopying the list accumulated by a left-heavy
   term. *)
datatype canonical_owners = CanonicalOwner of string
  | CanonicalOwners of canonical_owners list

fun canonical_owner_list checkpoint owners =
  let
    fun walk [] result = reverse_with_checkpoint checkpoint result
      | walk ([] :: rest) result = (checkpoint (); walk rest result)
      | walk ((CanonicalOwner owner :: siblings) :: rest) result =
          (checkpoint (); walk (siblings :: rest) (owner :: result))
      | walk ((CanonicalOwners children :: siblings) :: rest) result =
          (checkpoint (); walk (children :: siblings :: rest) result)
  in checkpoint (); walk [[owners]] [] end

fun validate_canonical_type_slice checkpoint text slice =
  let
    val (tag, fields) = canonical_sequence_slices checkpoint text slice
    fun named name = canonical_slice_equal checkpoint text tag name
  in
    case fields of
        [_] => if named "type-variable" then
          (checkpoint (); CanonicalOwners [])
          else raise ERR "canonical" "invalid canonical type"
      | thy :: _ :: arguments =>
          if named "type-operator" then
            CanonicalOwners
              [CanonicalOwner (substring_with_checkpoint checkpoint text
                 (#1 thy) (#2 thy)),
               CanonicalOwners (List.map (fn argument =>
                 (checkpoint ();
                  validate_canonical_type_slice checkpoint text argument))
                 arguments)]
          else raise ERR "canonical" "invalid canonical type"
      | _ => raise ERR "canonical" "invalid canonical type"
  end

fun validate_canonical_type_with_checkpoint checkpoint text =
  canonical_owner_list checkpoint
    (validate_canonical_type_slice checkpoint text (0, String.size text))

fun validate_canonical_type text =
  validate_canonical_type_with_checkpoint (fn () => ()) text

fun validate_canonical_term_slice checkpoint text binders slice =
  let
    fun binder_at _ [] = NONE
      | binder_at 0 (binder :: _) = (checkpoint (); SOME binder)
      | binder_at index (_ :: rest) =
          (checkpoint (); binder_at (index - 1) rest)
    fun append left right = CanonicalOwners [left, right]
    val (tag, fields) = canonical_sequence_slices checkpoint text slice
    fun named name = canonical_slice_equal checkpoint text tag name
    fun ty value = validate_canonical_type_slice checkpoint text value
    fun term value =
      validate_canonical_term_slice checkpoint text binders value
    fun invalid () = raise ERR "canonical" "invalid canonical term"
  in
    case fields of
        [position, type_text] =>
          if named "bound-variable" then
            let
              val index = canonical_slice_natural checkpoint
                "integer" text position
                handle Feedback.HOL_ERR _ => raise ERR "canonical"
                  "invalid bound-variable position"
              val _ = if canonical_slice_equal checkpoint text position
                  (Int.toString index) then () else raise ERR "canonical"
                    "invalid bound-variable position"
            in
              case binder_at index binders of
                  SOME binder =>
                    if canonical_slice_compare checkpoint text
                        (binder, type_text) = EQUAL then ty type_text
                    else raise ERR "canonical"
                      "invalid bound-variable position/type"
                | NONE => raise ERR "canonical"
                    "invalid bound-variable position/type"
            end
          else if named "free-variable" then ty type_text
          else if named "combination" then
            append (term position) (term type_text)
          else if named "abstraction" then
            append (ty position)
              (validate_canonical_term_slice checkpoint text
                (position :: binders) type_text)
          else invalid ()
      | [thy, _, type_text] =>
          if named "constant" then
            CanonicalOwners
              [CanonicalOwner (substring_with_checkpoint checkpoint text
                 (#1 thy) (#2 thy)), ty type_text]
          else invalid ()
      | _ => invalid ()
  end

fun validate_canonical_term_with_checkpoint checkpoint text =
  canonical_owner_list checkpoint
    (validate_canonical_term_slice checkpoint text [] (0, String.size text))
fun validate_canonical_term text =
  validate_canonical_term_with_checkpoint (fn () => ()) text

fun validate_structural_goal_with_checkpoint checkpoint text =
  let
    val _ = checkpoint ()
    fun sequence slice = canonical_sequence_slices checkpoint text slice
    fun named tag name = canonical_slice_equal checkpoint text tag name
    val (tag, fields) = sequence (0, String.size text)
    val result = case fields of
        [assumptions, conclusion] =>
          if not (named tag "hh-goal-struct-v1") then
            raise ERR "canonical" "unsupported structural goal schema"
          else
            let
              val (assumption_tag, terms) = sequence assumptions
              val (conclusion_tag, conclusions) = sequence conclusion
            in
              case conclusions of
                  [term] =>
                    if named assumption_tag "assumption-set" andalso
                        named conclusion_tag "conclusion" then
                      let
                        fun ordered [] = true
                          | ordered [_] = (checkpoint (); true)
                          | ordered (left :: (rest as right :: _)) =
                              canonical_slice_compare checkpoint text
                                (left, right) = LESS andalso ordered rest
                        val _ = if ordered terms then () else
                          raise ERR "canonical"
                            "noncanonical structural assumptions"
                        val rows = List.map (fn item =>
                          (checkpoint ();
                           validate_canonical_term_slice checkpoint text []
                             item)) terms
                      in
                        CanonicalOwners
                          [CanonicalOwners rows,
                           validate_canonical_term_slice checkpoint text []
                             term]
                      end
                    else raise ERR "canonical" "invalid structural goal"
                | _ => raise ERR "canonical" "invalid structural goal"
            end
      | _ => raise ERR "canonical" "invalid structural goal"
    val _ = checkpoint ()
  in canonical_owner_list checkpoint result end

fun validate_structural_goal text =
  validate_structural_goal_with_checkpoint (fn () => ()) text

fun checked_reverse_early checkpoint values =
  List.foldl (fn (item, result) => (checkpoint (); item :: result)) [] values

fun checked_sort_early checkpoint compare values =
  let
    fun split ([], left, right) =
          (checked_reverse_early checkpoint left,
           checked_reverse_early checkpoint right)
      | split ([item], left, right) =
          (checkpoint ();
           (checked_reverse_early checkpoint (item :: left),
            checked_reverse_early checkpoint right))
      | split (left_item :: right_item :: rest, left, right) =
          (checkpoint ();
           split (rest, left_item :: left, right_item :: right))
    fun merge ([], right) = (checkpoint (); right)
      | merge (left, []) = (checkpoint (); left)
      | merge (left as x :: xs, right as y :: ys) =
          (checkpoint ();
           case compare (x, y) of
               GREATER => y :: merge (left, ys)
             | _ => x :: merge (xs, right))
    fun sort [] = (checkpoint (); [])
      | sort [item] = (checkpoint (); [item])
      | sort items =
          let val (left, right) = split (items, [], [])
          in merge (sort left, sort right) end
  in checkpoint (); sort values end

fun sort_unique_with_checkpoint checkpoint compare values =
  let
    fun collect [] = (checkpoint (); [])
      | collect [value] = (checkpoint (); [value])
      | collect (value :: (rest as next :: _)) =
          (checkpoint ();
           if compare (value, next) = EQUAL then collect rest
           else value :: collect rest)
    val result = collect (checked_sort_early checkpoint compare values)
    val _ = checkpoint ()
  in result end

fun sort_unique compare values =
  sort_unique_with_checkpoint (fn () => ()) compare values

val structural_goal_digest_schema = "hh-goal-struct-v1"

fun string_list_equal_with_checkpoint checkpoint (left, right) =
  let
    fun loop ([], []) = true
      | loop (left_item :: left_rest, right_item :: right_rest) =
          string_compare_with_checkpoint checkpoint
            (left_item, right_item) = EQUAL andalso
          loop (left_rest, right_rest)
      | loop _ = (checkpoint (); false)
    val _ = checkpoint ()
    val result = loop (left, right)
    val _ = checkpoint ()
  in result end

(* Framed trees retain lengths without copying every encoded descendant.
   Only the returned string is materialized; there is no retained cache. *)
datatype canonical_text = CanonicalChunk of string
  | CanonicalNode of int * canonical_text list

fun canonical_text_size (CanonicalChunk text) = String.size text
  | canonical_text_size (CanonicalNode (length, _)) = length

fun canonical_text_join checkpoint children =
  let
    val maximum = String.maxSize
    fun add (child, total) =
      let val _ = checkpoint () val length = canonical_text_size child in
        if length > maximum - total then
          raise ERR "canonical" "canonical encoding exceeds string size"
        else total + length
      end
    val length = List.foldl add 0 children
    val _ = checkpoint ()
  in CanonicalNode (length, children) end

fun canonical_text_frame checkpoint value =
  canonical_text_join checkpoint
    [CanonicalChunk (Int.toString (canonical_text_size value) ^ ":"), value]

fun canonical_text_sequence checkpoint tag values =
  let
    fun framed value = (checkpoint (); canonical_text_frame checkpoint value)
    val count = checked_length checkpoint values
    val children = framed (CanonicalChunk tag) ::
      framed (CanonicalChunk (Int.toString count)) :: List.map framed values
  in canonical_text_join checkpoint children end

fun canonical_text_string checkpoint value =
  let
    (* A stack of sibling lists avoids copying pending descendants when
       descending a node, including long chains and empty chunks. *)
    val pending = ref [[value]]
    val current = ref ""
    val offset = ref 0
    fun advance () =
      (checkpoint ();
       case !pending of
           [] => raise ERR "canonical" "internal encoding length mismatch"
         | [] :: rest => (pending := rest; advance ())
         | (CanonicalChunk text :: siblings) :: rest =>
             (pending := siblings :: rest; current := text; offset := 0;
              if text = "" then advance () else ())
         | (CanonicalNode (_, children) :: siblings) :: rest =>
             (pending := children :: siblings :: rest; advance ()))
    fun next index =
      let
        val _ = if index mod string_work_quantum = 0
          then checkpoint () else ()
        val _ = if !offset = String.size (!current) then advance () else ()
        val character = String.sub (!current, !offset)
        val _ = offset := !offset + 1
      in character end
    val result = CharVector.tabulate (canonical_text_size value, next)
    val _ = checkpoint ()
  in result end

fun canonical_type_text checkpoint ty =
  let
    val _ = checkpoint ()
    fun chunk text = CanonicalChunk text
    val result =
      if Type.is_vartype ty then
        canonical_text_sequence checkpoint "type-variable"
          [chunk (Type.dest_vartype ty)]
      else
        let
          val {Thy, Tyop, Args} = Type.dest_thy_type ty
          val arguments = List.map (fn argument =>
            (checkpoint (); canonical_type_text checkpoint argument)) Args
        in
          canonical_text_sequence checkpoint "type-operator"
            (chunk Thy :: chunk Tyop :: arguments)
        end
    val _ = checkpoint ()
  in result end

fun canonical_type_with_checkpoint checkpoint ty =
  canonical_text_string checkpoint (canonical_type_text checkpoint ty)

fun canonical_type ty =
  canonical_type_with_checkpoint (fn () => ()) ty

fun canonical_term_text checkpoint open_abs tm =
  let
    fun chunk text = CanonicalChunk text
    fun bound_index _ [] = (checkpoint (); NONE)
      | bound_index variable (binder :: rest) =
          (checkpoint ();
           if Term.term_eq variable binder then SOME 0
           else
             case bound_index variable rest of
                 SOME index => SOME (index + 1)
               | NONE => NONE)
    fun encode bound current =
      let
        val _ = checkpoint ()
        val result =
          if Term.is_var current then
            let
              val (name, ty) = Term.dest_var current
              val index = bound_index current bound
              val fields = case index of
                  SOME position =>
                    [chunk (Int.toString position),
                     canonical_type_text checkpoint ty]
                | NONE => [chunk name, canonical_type_text checkpoint ty]
              val tag = if Option.isSome index then "bound-variable"
                else "free-variable"
            in canonical_text_sequence checkpoint tag fields end
          else if Term.is_const current then
            let val {Thy, Name, Ty} = Term.dest_thy_const current in
              canonical_text_sequence checkpoint "constant"
                [chunk Thy, chunk Name, canonical_type_text checkpoint Ty]
            end
          else if Term.is_comb current then
            let val (operator, operand) = Term.dest_comb current in
              canonical_text_sequence checkpoint "combination"
                [encode bound operator, encode bound operand]
            end
          else
            let val (binder, body) = open_abs current in
              canonical_text_sequence checkpoint "abstraction"
                [canonical_type_text checkpoint (Term.type_of binder),
                 encode (binder :: bound) body]
            end
        val _ = checkpoint ()
      in result end
    val result = encode [] tm
    val _ = checkpoint ()
  in result end

fun canonical_term_using_with_checkpoint checkpoint open_abs tm =
  canonical_text_string checkpoint (canonical_term_text checkpoint open_abs tm)

fun canonical_term_using open_abs tm =
  canonical_term_using_with_checkpoint (fn () => ()) open_abs tm
val canonical_term = canonical_term_using Term.dest_abs

fun canonical_goal_using_with_checkpoint checkpoint open_abs
      (assumptions, conclusion) =
  let
    val _ = checkpoint ()
    val encoded = List.map (fn assumption =>
      (checkpoint ();
       canonical_term_using_with_checkpoint checkpoint open_abs assumption))
      assumptions
    val sorted = sort_unique_with_checkpoint checkpoint
      (string_compare_with_checkpoint checkpoint) encoded
    val terms = List.map (fn text => (checkpoint (); CanonicalChunk text))
      sorted
    val result = canonical_text_string checkpoint
      (canonical_text_sequence checkpoint structural_goal_digest_schema
        [canonical_text_sequence checkpoint "assumption-set" terms,
         canonical_text_sequence checkpoint "conclusion"
           [canonical_term_text checkpoint open_abs conclusion]])
    val _ = checkpoint ()
  in result end

fun structural_goal_text_with_checkpoint checkpoint goal =
  canonical_goal_using_with_checkpoint checkpoint Term.dest_abs goal
fun structural_goal_text goal =
  structural_goal_text_with_checkpoint (fn () => ()) goal

fun structural_goal_sha1_with_checkpoint checkpoint goal =
  sha1_text_with_checkpoint checkpoint
    (structural_goal_text_with_checkpoint checkpoint goal)
fun structural_goal_sha1 goal =
  structural_goal_sha1_with_checkpoint (fn () => ()) goal

fun goal_inventory_sha1_with_checkpoint checkpoint entries =
  let
    val rows = List.map (fn (name, goal) =>
      (checkpoint ();
       canonical_sequence_with_checkpoint checkpoint "theorem"
         [name, structural_goal_text_with_checkpoint checkpoint goal])) entries
    val result = sha1_text_with_checkpoint checkpoint
      (canonical_sequence_with_checkpoint checkpoint
        "hh-target-thmdata-inventory-v1" rows)
    val _ = checkpoint ()
  in result end
fun goal_inventory_sha1 entries =
  goal_inventory_sha1_with_checkpoint (fn () => ()) entries

datatype revision_node = RevisionNode of
  {name : string, hash : string, parents : string list}
datatype theory_revision = TheoryRevision of
  {owner : revision_node, closure : revision_node list,
   canonical : string, index : string}
datatype revision_scope = RevisionScope of
  {nodes : revision_node list, canonical : string, index : string}

fun node_name (RevisionNode {name, ...}) = name
fun node_hash (RevisionNode {hash, ...}) = hash
fun node_parents (RevisionNode {parents, ...}) = parents
fun node_compare_with_checkpoint checkpoint (left, right) =
  case string_compare_with_checkpoint checkpoint
      (node_name left, node_name right) of
      EQUAL => string_compare_with_checkpoint checkpoint
        (node_hash left, node_hash right)
    | order => order
fun node_compare pair = node_compare_with_checkpoint (fn () => ()) pair

fun node_text_with_checkpoint checkpoint node =
  let
    val _ = checkpoint ()
    val revision_text =
      if node_name node = "min" andalso node_hash node = "" then
        canonical_sequence_with_checkpoint checkpoint
          "ur-theory-revision" ["min"]
      else
        canonical_sequence_with_checkpoint checkpoint
          "sealed-theory-revision" [node_name node, node_hash node]
    val result = canonical_sequence_with_checkpoint checkpoint "revision-node"
      [revision_text,
       canonical_sequence_with_checkpoint checkpoint "direct-parents"
         (node_parents node)]
    val _ = checkpoint ()
  in result end
fun node_text node = node_text_with_checkpoint (fn () => ()) node

fun node_descriptor (RevisionNode fields) : revision_descriptor = fields

fun descriptor_node_with_checkpoint checkpoint
      ({name, hash, parents} : revision_descriptor) =
  let
    val _ = checkpoint ()
    val result = RevisionNode
      {name = name, hash = hash,
       parents = sort_unique_with_checkpoint checkpoint
         (string_compare_with_checkpoint checkpoint) parents}
    val _ = checkpoint ()
  in result end
fun descriptor_node descriptor =
  descriptor_node_with_checkpoint (fn () => ()) descriptor

fun node_in_with_checkpoint checkpoint context name =
  let
    val _ = checkpoint ()
    val hash = Theory.hash_in context name
  in
    if hash = "" andalso name <> "min" then
      raise ERR "theory_revision_in"
        ("empty revision hash for non-ur theory " ^ name)
    else
      let
        val result = RevisionNode
          {name = name, hash = hash,
           parents = checked_sort_early checkpoint
             (string_compare_with_checkpoint checkpoint)
             (Theory.parents_in context name)}
        val _ = checkpoint ()
      in result end
  end
fun node_in context name =
  node_in_with_checkpoint (fn () => ()) context name

fun theory_revision_name (TheoryRevision {owner, ...}) = node_name owner
fun theory_revision_hash (TheoryRevision {owner, ...}) = node_hash owner
fun theory_revision_descriptors (TheoryRevision {closure, ...}) =
  map node_descriptor closure
fun theory_revision_canonical (TheoryRevision {canonical, ...}) = canonical
fun theory_revision_index (TheoryRevision {index, ...}) = index
fun theory_revision_compare_with_checkpoint checkpoint (left, right) =
  string_compare_with_checkpoint checkpoint
    (theory_revision_canonical left, theory_revision_canonical right)
fun theory_revision_compare pair =
  theory_revision_compare_with_checkpoint (fn () => ()) pair
fun theory_revision_equal_with_checkpoint checkpoint pair =
  theory_revision_compare_with_checkpoint checkpoint pair = EQUAL
fun theory_revision_equal pair =
  theory_revision_equal_with_checkpoint (fn () => ()) pair

fun check_scope_nodes_with_checkpoint checkpoint nodes =
  let
    val sorted = checked_sort_early checkpoint
      (node_compare_with_checkpoint checkpoint) nodes
    fun check [] = (checkpoint (); [])
      | check [node] = (checkpoint (); [node])
      | check (node :: (rest as next :: _)) =
          (checkpoint ();
           if not (string_equal_with_checkpoint checkpoint
               (node_name node, node_name next)) then node :: check rest
           else if not (string_equal_with_checkpoint checkpoint
               (node_hash node, node_hash next)) then
             raise ERR "revision_scope_of_revisions"
               ("conflicting revisions for theory " ^ node_name node)
           else if not (string_list_equal_with_checkpoint checkpoint
             (node_parents node, node_parents next)) then
             raise ERR "revision_scope_of_revisions"
               ("conflicting parent metadata for theory " ^ node_name node)
           else check rest)
    val result = check sorted
    val _ = checkpoint ()
  in result end
fun check_scope_nodes nodes =
  check_scope_nodes_with_checkpoint (fn () => ()) nodes

fun theory_revision_with_checkpoint checkpoint {owner, closure} =
  let
    val _ = checkpoint ()
    val nodes = check_scope_nodes_with_checkpoint checkpoint
      (List.map (fn descriptor =>
        (checkpoint ();
         descriptor_node_with_checkpoint checkpoint descriptor)) closure)
    fun valid_hash node =
      if node_name node = "min" then
        node_hash node = "" andalso null (node_parents node)
      else node_hash node <> ""
    fun exists_name name values = List.exists (fn node =>
      (checkpoint ();
       string_equal_with_checkpoint checkpoint (name, node_name node))) values
    fun seen_name name values = List.exists (fn item =>
      (checkpoint ();
       string_equal_with_checkpoint checkpoint (name, item))) values
    fun present name = exists_name name nodes
    fun visit trail seen name =
      if seen_name name trail then
        raise ERR "theory_revision" "cyclic revision closure"
      else if seen_name name seen then seen
      else
        case List.find (fn node =>
          (checkpoint ();
           string_equal_with_checkpoint checkpoint (name, node_name node)))
          nodes of
            NONE => raise ERR "theory_revision" "missing parent revision"
          | SOME node =>
              foldl (fn (parent, acc) => visit (name :: trail) acc parent)
                (name :: seen) (node_parents node)
    val reached = sort_unique_with_checkpoint checkpoint
      (string_compare_with_checkpoint checkpoint) (visit [] [] owner)
    val names = sort_unique_with_checkpoint checkpoint
      (string_compare_with_checkpoint checkpoint)
      (List.map (fn node => (checkpoint (); node_name node)) nodes)
    val owner_node =
      case List.find (fn node =>
        (checkpoint ();
         string_equal_with_checkpoint checkpoint (owner, node_name node)))
        nodes of
          SOME node => node
        | NONE => raise ERR "theory_revision" "missing owner revision"
  in
    if List.all (fn node => (checkpoint (); valid_hash node)) nodes andalso
       List.all (fn node => List.all (fn parent =>
         (checkpoint (); present parent)) (node_parents node)) nodes andalso
       string_list_equal_with_checkpoint checkpoint (reached, names)
    then
      let
        val canonical = canonical_sequence_with_checkpoint checkpoint
          "hh-theory-revision-v1"
          [canonical_sequence_with_checkpoint checkpoint "owner"
             [owner, node_hash owner_node],
           canonical_sequence_with_checkpoint checkpoint "revision-closure"
             (List.map (node_text_with_checkpoint checkpoint) nodes)]
        val result = TheoryRevision
          {owner = owner_node, closure = nodes, canonical = canonical,
           index = sha1_text_with_checkpoint checkpoint canonical}
        val _ = checkpoint ()
      in result end
    else raise ERR "theory_revision" "invalid revision closure"
  end
fun theory_revision fields =
  theory_revision_with_checkpoint (fn () => ()) fields

fun theory_revision_in_with_checkpoint checkpoint context name =
  let
    val _ = checkpoint ()
    val names = sort_unique_with_checkpoint checkpoint
      (string_compare_with_checkpoint checkpoint)
      (name :: Theory.ancestry_in context name)
    val closure = List.map (fn owner =>
      (checkpoint ();
       node_descriptor (node_in_with_checkpoint checkpoint context owner)))
      names
    val result = theory_revision_with_checkpoint checkpoint
      {owner = name, closure = closure}
    val _ = checkpoint ()
  in result end
fun theory_revision_in context name =
  theory_revision_in_with_checkpoint (fn () => ()) context name

fun scope_of_nodes_with_checkpoint checkpoint nodes =
  let
    val _ = checkpoint ()
    val nodes' = check_scope_nodes_with_checkpoint checkpoint nodes
    fun exists_name name values = List.exists (fn node =>
      (checkpoint ();
       string_equal_with_checkpoint checkpoint (name, node_name node))) values
    fun seen_name name values = List.exists (fn item =>
      (checkpoint ();
       string_equal_with_checkpoint checkpoint (name, item))) values
    fun present name = exists_name name nodes'
    fun visit trail seen name =
      if seen_name name trail then
        raise ERR "revision_scope" "cyclic revision scope"
      else if seen_name name seen then seen
      else case List.find (fn node =>
          (checkpoint ();
           string_equal_with_checkpoint checkpoint (name, node_name node)))
          nodes' of
          NONE => raise ERR "revision_scope" "missing parent revision"
        | SOME node => foldl
            (fn (parent, acc) => (checkpoint ();
              visit (name :: trail) acc parent))
            (name :: seen) (node_parents node)
    val _ = if List.all (fn node =>
        (checkpoint ();
         (if node_name node = "min" then
            node_hash node = "" andalso null (node_parents node)
          else node_hash node <> "") andalso
         List.all (fn parent => (checkpoint (); present parent))
           (node_parents node))) nodes' then () else
      raise ERR "revision_scope" "invalid revision scope"
    val _ = foldl (fn (node, seen) =>
      (checkpoint (); visit [] seen (node_name node))) [] nodes'
    val canonical = canonical_sequence_with_checkpoint checkpoint
      "hh-revision-scope-v1"
      (List.map (node_text_with_checkpoint checkpoint) nodes')
    val result = RevisionScope
      {nodes = nodes', canonical = canonical,
       index = sha1_text_with_checkpoint checkpoint canonical}
    val _ = checkpoint ()
  in result end
fun scope_of_nodes nodes = scope_of_nodes_with_checkpoint (fn () => ()) nodes

fun revision_nodes (TheoryRevision {closure, ...}) = closure

val empty_revision_scope = scope_of_nodes []

fun revision_scope_of_revisions_with_checkpoint checkpoint revisions =
  let
    val _ = checkpoint ()
    val nodes = List.foldr (fn (revision, result) =>
      List.foldr (fn (node, rest) => (checkpoint (); node :: rest)) result
        (revision_nodes revision)) [] revisions
    val scope = scope_of_nodes_with_checkpoint checkpoint nodes
    val _ = checkpoint ()
  in scope end
fun revision_scope_of_revisions revisions =
  revision_scope_of_revisions_with_checkpoint (fn () => ()) revisions

fun revision_scope_entries_with_checkpoint checkpoint
      (RevisionScope {nodes, ...}) =
  List.map (fn node =>
    (checkpoint (); (node_name node, node_hash node))) nodes
fun revision_scope_entries scope =
  revision_scope_entries_with_checkpoint (fn () => ()) scope
fun revision_scope_canonical (RevisionScope {canonical, ...}) = canonical
fun revision_scope_index (RevisionScope {index, ...}) = index
fun revision_scope_compare_with_checkpoint checkpoint (left, right) =
  string_compare_with_checkpoint checkpoint
    (revision_scope_canonical left, revision_scope_canonical right)
fun revision_scope_compare pair =
  revision_scope_compare_with_checkpoint (fn () => ()) pair
fun revision_scope_equal_with_checkpoint checkpoint pair =
  revision_scope_compare_with_checkpoint checkpoint pair = EQUAL
fun revision_scope_equal pair =
  revision_scope_equal_with_checkpoint (fn () => ()) pair

fun goal_owner_names_using_with_checkpoint checkpoint open_abs
      (assumptions, conclusion) =
  let
    fun type_owners ty owners =
      (checkpoint ();
       if Type.is_vartype ty then owners
       else
         let val {Thy, Args, ...} = Type.dest_thy_type ty in
           foldl (fn (arg, acc) =>
             (checkpoint (); type_owners arg acc)) (Thy :: owners) Args
         end)
    fun term_owners tm owners =
      (checkpoint ();
       if Term.is_var tm then type_owners (Term.type_of tm) owners
       else if Term.is_const tm then
         let val {Thy, Ty, ...} = Term.dest_thy_const tm in
           type_owners Ty (Thy :: owners)
         end
       else if Term.is_comb tm then
         let val (operator, operand) = Term.dest_comb tm in
           term_owners operand (term_owners operator owners)
         end
       else
         let val (binder, body) = open_abs tm in
           term_owners body (type_owners (Term.type_of binder) owners)
         end)
    val collected = foldl (fn (assumption, owners) =>
      (checkpoint (); term_owners assumption owners))
      (term_owners conclusion []) assumptions
    val result = sort_unique_with_checkpoint checkpoint
      (string_compare_with_checkpoint checkpoint) collected
    val _ = checkpoint ()
  in result end

fun goal_owner_names_using open_abs goal =
  goal_owner_names_using_with_checkpoint (fn () => ()) open_abs goal

fun revision_scope_of_goal_with_checkpoint checkpoint context goal =
  let
    val _ = checkpoint ()
    fun exists name =
      (checkpoint (); Context.term_name_exists context name)
    val open_abs = Term.dest_abs_using exists
    val owners = goal_owner_names_using_with_checkpoint checkpoint open_abs goal
    val rows = List.map (fn owner =>
      (checkpoint (); owner :: Theory.ancestry_in context owner)) owners
    val names = sort_unique_with_checkpoint checkpoint
      (string_compare_with_checkpoint checkpoint)
      (List.foldr (fn (row, result) => List.foldr (fn (item, rest) =>
        (checkpoint (); item :: rest)) result row) [] rows)
    val scope = scope_of_nodes_with_checkpoint checkpoint
      (List.map (fn name =>
        (checkpoint (); node_in_with_checkpoint checkpoint context name))
        names)
    val _ = checkpoint ()
  in scope end
fun revision_scope_of_goal context goal =
  revision_scope_of_goal_with_checkpoint (fn () => ()) context goal

datatype fact_id = FactId of
  {kind : subject_kind, name : string option, statement : string,
   scope : revision_scope, canonical : string, index : string}
datatype goal_id = GoalId of
  {statement : string, scope : revision_scope,
   canonical : string, index : string}

fun scoped_goal_text_with_checkpoint checkpoint context goal =
  let
    val _ = checkpoint ()
    fun exists name =
      (checkpoint (); Context.term_name_exists context name)
  in canonical_goal_using_with_checkpoint checkpoint
       (Term.dest_abs_using exists) goal end

fun scoped_goal_text context goal =
  scoped_goal_text_with_checkpoint (fn () => ()) context goal

fun goal_id_in_with_checkpoint checkpoint context goal =
  let
    val _ = checkpoint ()
    val statement = scoped_goal_text_with_checkpoint checkpoint context goal
    val scope = revision_scope_of_goal_with_checkpoint checkpoint context goal
    val canonical = canonical_sequence_with_checkpoint checkpoint
      "hh-local-goal-id-v1" [statement, revision_scope_canonical scope]
    val result = GoalId
      {statement = statement, scope = scope, canonical = canonical,
       index = sha1_text_with_checkpoint checkpoint canonical}
    val _ = checkpoint ()
  in result end
fun goal_id_in context goal =
  goal_id_in_with_checkpoint (fn () => ()) context goal

fun goal_id_statement (GoalId {statement, ...}) = statement
fun goal_id_scope (GoalId {scope, ...}) = scope
fun goal_id_canonical (GoalId {canonical, ...}) = canonical
fun goal_id_index (GoalId {index, ...}) = index
fun goal_id_compare_with_checkpoint checkpoint (left, right) =
  string_compare_with_checkpoint checkpoint
    (goal_id_canonical left, goal_id_canonical right)
fun goal_id_compare pair = goal_id_compare_with_checkpoint (fn () => ()) pair
fun goal_id_equal_with_checkpoint checkpoint pair =
  goal_id_compare_with_checkpoint checkpoint pair = EQUAL
fun goal_id_equal pair = goal_id_equal_with_checkpoint (fn () => ()) pair

fun local_fact_id_in_with_checkpoint checkpoint context goal =
  let
    val _ = checkpoint ()
    val goal_id = goal_id_in_with_checkpoint checkpoint context goal
    val statement = goal_id_statement goal_id
    val scope = goal_id_scope goal_id
    val canonical = canonical_sequence_with_checkpoint checkpoint
      "hh-local-fact-id-v1" [statement, revision_scope_canonical scope]
    val result = FactId
      {kind = LocalSubject, name = NONE, statement = statement,
       scope = scope, canonical = canonical,
       index = sha1_text_with_checkpoint checkpoint canonical}
    val _ = checkpoint ()
  in result end
fun local_fact_id_in context goal =
  local_fact_id_in_with_checkpoint (fn () => ()) context goal

datatype prepared_saved_fact_owner = PreparedSavedFactOwner of
  {context : Context.t, owner : string, revision : theory_revision,
   scope : revision_scope}

fun prepare_saved_fact_owner_in_with_checkpoint checkpoint context owner =
  let
    val _ = checkpoint ()
    val revision = theory_revision_in_with_checkpoint checkpoint context owner
    val scope = revision_scope_of_revisions_with_checkpoint checkpoint
      [revision]
    val result = PreparedSavedFactOwner
      {context = context, owner = owner, revision = revision, scope = scope}
    val _ = checkpoint ()
  in result end
fun prepare_saved_fact_owner_in context owner =
  prepare_saved_fact_owner_in_with_checkpoint (fn () => ()) context owner

fun saved_fact_id_from_prepared_with_checkpoint checkpoint
      (PreparedSavedFactOwner {context, owner, revision, scope})
      {name, statement = goal} =
  let
    val _ = checkpoint ()
    val statement = scoped_goal_text_with_checkpoint checkpoint context goal
    val qualified = concat_strings_with_checkpoint checkpoint
      [owner, "Theory.", name]
    val canonical = canonical_sequence_with_checkpoint checkpoint
      "hh-saved-fact-id-v1"
      [qualified, theory_revision_canonical revision]
    val result = FactId
      {kind = SavedSubject, name = SOME qualified, statement = statement,
       scope = scope, canonical = canonical,
       index = sha1_text_with_checkpoint checkpoint canonical}
    val _ = checkpoint ()
  in result end
fun saved_fact_id_from_prepared prepared fields =
  saved_fact_id_from_prepared_with_checkpoint (fn () => ()) prepared fields

fun saved_fact_id_in_with_checkpoint checkpoint context
      {owner, name, statement} =
  let
    val prepared = prepare_saved_fact_owner_in_with_checkpoint checkpoint
      context owner
  in
    saved_fact_id_from_prepared_with_checkpoint checkpoint prepared
      {name = name, statement = statement}
  end
fun saved_fact_id_in context fields =
  saved_fact_id_in_with_checkpoint (fn () => ()) context fields

fun fact_id_kind (FactId {kind, ...}) = kind
fun fact_id_name (FactId {name, ...}) = name
fun fact_id_statement (FactId {statement, ...}) = statement
fun fact_id_scope (FactId {scope, ...}) = scope
fun fact_id_canonical (FactId {canonical, ...}) = canonical
fun fact_id_index (FactId {index, ...}) = index
fun fact_id_compare_with_checkpoint checkpoint (left, right) =
  string_compare_with_checkpoint checkpoint
    (fact_id_canonical left, fact_id_canonical right)
fun fact_id_compare pair = fact_id_compare_with_checkpoint (fn () => ()) pair
fun fact_id_equal_with_checkpoint checkpoint pair =
  fact_id_compare_with_checkpoint checkpoint pair = EQUAL
fun fact_id_equal pair = fact_id_equal_with_checkpoint (fn () => ()) pair
fun fact_id_consistent_with_checkpoint checkpoint (left, right) =
  not (fact_id_equal_with_checkpoint checkpoint (left, right)) orelse
  string_compare_with_checkpoint checkpoint
    (fact_id_statement left, fact_id_statement right) = EQUAL
fun fact_id_consistent pair =
  fact_id_consistent_with_checkpoint (fn () => ()) pair

datatype subject_id = FactSubject of fact_id | GoalSubject of goal_id

fun fact_subject fact = FactSubject fact
fun goal_subject goal = GoalSubject goal
fun subject_kind (FactSubject fact) = fact_id_kind fact
  | subject_kind (GoalSubject _) = LocalSubject
fun subject_fact_id (FactSubject fact) = SOME fact
  | subject_fact_id (GoalSubject _) = NONE
fun subject_scope (FactSubject fact) = fact_id_scope fact
  | subject_scope (GoalSubject goal) = goal_id_scope goal
fun subject_canonical_with_checkpoint checkpoint (FactSubject fact) =
      canonical_sequence_with_checkpoint checkpoint "fact-subject"
        [fact_id_canonical fact]
  | subject_canonical_with_checkpoint checkpoint (GoalSubject goal) =
      canonical_sequence_with_checkpoint checkpoint "goal-subject"
        [goal_id_canonical goal]
fun subject_canonical subject =
  subject_canonical_with_checkpoint (fn () => ()) subject
fun subject_compare_with_checkpoint checkpoint
      (FactSubject left, FactSubject right) =
      fact_id_compare_with_checkpoint checkpoint (left, right)
  | subject_compare_with_checkpoint checkpoint
      (GoalSubject left, GoalSubject right) =
      goal_id_compare_with_checkpoint checkpoint (left, right)
  | subject_compare_with_checkpoint checkpoint (FactSubject _, GoalSubject _) =
      (checkpoint (); LESS)
  | subject_compare_with_checkpoint checkpoint (GoalSubject _, FactSubject _) =
      (checkpoint (); GREATER)
fun subject_compare pair =
  subject_compare_with_checkpoint (fn () => ()) pair
fun subject_equal_with_checkpoint checkpoint pair =
  subject_compare_with_checkpoint checkpoint pair = EQUAL
fun subject_equal pair = subject_equal_with_checkpoint (fn () => ()) pair
fun subject_consistent_with_checkpoint checkpoint
      (FactSubject left, FactSubject right) =
      fact_id_consistent_with_checkpoint checkpoint (left, right)
  | subject_consistent_with_checkpoint checkpoint
      (GoalSubject left, GoalSubject right) =
      not (goal_id_equal_with_checkpoint checkpoint (left, right)) orelse
      string_equal_with_checkpoint checkpoint
        (goal_id_statement left, goal_id_statement right)
  | subject_consistent_with_checkpoint checkpoint _ = (checkpoint (); true)
fun subject_consistent pair =
  subject_consistent_with_checkpoint (fn () => ()) pair

datatype feature_variant = FeatureVariant of
  {subject : subject_id, extractor : string, mode : bool,
   input : string, witness : (string * bool) list,
   canonical : string, index : string}

fun witness_compare_with_checkpoint checkpoint
      ((left, _), (right, _)) =
  string_compare_with_checkpoint checkpoint (left, right)
fun witness_compare pair =
  witness_compare_with_checkpoint (fn () => ()) pair

fun bounded_reverse checkpoint values =
  List.foldl (fn (item, result) => (checkpoint (); item :: result)) [] values

fun bounded_sort checkpoint compare values =
  let
    fun split ([], left, right) =
          (bounded_reverse checkpoint left, bounded_reverse checkpoint right)
      | split ([item], left, right) =
          (checkpoint ();
           (bounded_reverse checkpoint (item :: left),
            bounded_reverse checkpoint right))
      | split (x :: y :: rest, left, right) =
          (checkpoint (); split (rest, x :: left, y :: right))
    fun merge ([], right) = right
      | merge (left, []) = left
      | merge (left as x :: xs, right as y :: ys) =
          (checkpoint ();
           case compare (x, y) of
               GREATER => y :: merge (left, ys)
             | _ => x :: merge (xs, right))
    fun sort [] = (checkpoint (); [])
      | sort [item] = (checkpoint (); [item])
      | sort items = let val (left, right) = split (items, [], [])
                     in merge (sort left, sort right) end
    val result = sort values
    val _ = checkpoint ()
  in result end

fun bounded_sort_unique checkpoint compare values =
  let
    fun unique [] = []
      | unique [item] = [item]
      | unique (x :: (rest as y :: _)) =
          (checkpoint ();
           if compare (x, y) = EQUAL then unique rest
           else x :: unique rest)
  in unique (bounded_sort checkpoint compare values) end

fun bounded_map checkpoint function values = List.map (fn value =>
  let val _ = checkpoint () in function value end) values
fun bounded_all checkpoint predicate values = List.all (fn value =>
  let val _ = checkpoint () in predicate value end) values
fun bounded_concat checkpoint rows = List.foldr (fn (row, result) =>
  List.foldr (fn (item, tail) => (checkpoint (); item :: tail)) result row)
  [] rows

fun canonical_witness_with_checkpoint checkpoint witness =
  let
    val sorted = bounded_sort checkpoint
      (witness_compare_with_checkpoint checkpoint) witness
    fun check [] = (checkpoint (); [])
      | check [entry] = (checkpoint (); [entry])
      | check ((entry as (name, answer)) ::
          (rest as (next_name, next_answer) :: _)) =
          (checkpoint ();
           if not (string_equal_with_checkpoint checkpoint
               (name, next_name)) then entry :: check rest
           else if answer = next_answer then check rest
           else raise ERR "feature_variant"
             ("inconsistent witness answers for " ^ name))
  in
    check sorted
  end

fun canonical_witness witness =
  canonical_witness_with_checkpoint (fn () => ()) witness

fun bool_text true = "true"
  | bool_text false = "false"

fun feature_variant_with_checkpoint checkpoint
      {subject, extractor, mode, input, witness} =
  let
    val witness' = canonical_witness_with_checkpoint checkpoint witness
    val witness_text = canonical_sequence_with_checkpoint checkpoint
      "fresh-name-witness" (bounded_map checkpoint (fn (name, answer) =>
        canonical_sequence_with_checkpoint checkpoint "query"
          [name, bool_text answer]) witness')
    val canonical = canonical_sequence_with_checkpoint checkpoint
      "hh-feature-variant-v1"
      [subject_canonical_with_checkpoint checkpoint subject, extractor,
       bool_text mode, input, witness_text]
    val result = FeatureVariant
      {subject = subject, extractor = extractor, mode = mode,
       input = input, witness = witness', canonical = canonical,
       index = sha1_text_with_checkpoint checkpoint canonical}
    val _ = checkpoint ()
  in result end

fun feature_variant fields =
  feature_variant_with_checkpoint (fn () => ()) fields

fun feature_variant_of_captured_with_checkpoint checkpoint subject captured =
  let
    val _ = checkpoint ()
    val result = feature_variant_with_checkpoint checkpoint
      {subject = subject,
       extractor = mlFeature.captured_extractor captured,
       mode = mlFeature.captured_mode captured,
       input = mlFeature.captured_fingerprint captured,
       witness = mlFeature.captured_witness captured}
    val _ = checkpoint ()
  in result end
fun feature_variant_of_captured subject captured =
  feature_variant_of_captured_with_checkpoint (fn () => ()) subject captured

fun feature_variant_subject (FeatureVariant {subject, ...}) = subject
fun feature_variant_extractor (FeatureVariant {extractor, ...}) = extractor
fun feature_variant_mode (FeatureVariant {mode, ...}) = mode
fun feature_variant_input (FeatureVariant {input, ...}) = input
fun feature_variant_witness (FeatureVariant {witness, ...}) = witness
fun feature_variant_canonical (FeatureVariant {canonical, ...}) = canonical
fun feature_variant_index (FeatureVariant {index, ...}) = index
fun feature_variant_compare_with_checkpoint checkpoint (left, right) =
  string_compare_with_checkpoint checkpoint
    (feature_variant_canonical left, feature_variant_canonical right)
fun feature_variant_compare pair =
  feature_variant_compare_with_checkpoint (fn () => ()) pair
fun feature_variant_equal pair = feature_variant_compare pair = EQUAL

datatype document_id = DocumentId of
  {variant : feature_variant, features : string list,
   canonical : string, index : string}

fun document_id_with_checkpoint checkpoint {variant, features} =
  let
    val _ = checkpoint ()
    val features' = bounded_sort_unique checkpoint
      (string_compare_with_checkpoint checkpoint) features
    val canonical = canonical_sequence_with_checkpoint checkpoint
      "hh-feature-document-v1"
      [feature_variant_canonical variant,
       revision_scope_canonical
         (subject_scope (feature_variant_subject variant)),
       canonical_sequence_with_checkpoint checkpoint
         "canonical-feature-set" features']
    val result = DocumentId
      {variant = variant, features = features', canonical = canonical,
       index = sha1_text_with_checkpoint checkpoint canonical}
    val _ = checkpoint ()
  in result end

fun document_id fields =
  document_id_with_checkpoint (fn () => ()) fields

fun document_of_captured_with_checkpoint checkpoint subject captured =
  let
    val _ = checkpoint ()
    val result = document_id_with_checkpoint checkpoint
      {variant = feature_variant_of_captured_with_checkpoint checkpoint
         subject captured,
       features = mlFeature.captured_sfea captured}
    val _ = checkpoint ()
  in result end
fun document_of_captured subject captured =
  document_of_captured_with_checkpoint (fn () => ()) subject captured

fun document_variant (DocumentId {variant, ...}) = variant
fun document_features (DocumentId {features, ...}) = features
fun document_scope document =
  subject_scope (feature_variant_subject (document_variant document))
fun document_canonical (DocumentId {canonical, ...}) = canonical
fun document_index (DocumentId {index, ...}) = index
fun document_compare_with_checkpoint checkpoint (left, right) =
  string_compare_with_checkpoint checkpoint
    (document_canonical left, document_canonical right)
fun document_compare pair =
  document_compare_with_checkpoint (fn () => ()) pair
fun document_equal pair = document_compare pair = EQUAL

fun check_fact_metadata_with_checkpoint checkpoint where_ facts =
  let
    fun add (fact, table) =
      let val key = fact_id_canonical fact in
        case Redblackmap.peek (table, key) of
            NONE => Redblackmap.insert
              (table, key, fact_id_statement fact)
          | SOME statement =>
              if string_equal_with_checkpoint checkpoint
                   (statement, fact_id_statement fact) then table
              else raise ERR where_ "inconsistent saved fact metadata"
      end
  in
    ignore (foldl (fn (fact, table) =>
      let val result = add (fact, table) val _ = checkpoint ()
      in result end) (Redblackmap.mkDict
        (string_compare_with_checkpoint checkpoint)) facts)
  end

fun check_fact_metadata where_ facts =
  check_fact_metadata_with_checkpoint (fn () => ()) where_ facts

fun subject_fact_occurrence (FactSubject fact) = [fact]
  | subject_fact_occurrence (GoalSubject _) = []

datatype db_class = AxiomClass | DefinitionClass | TheoremClass
datatype provenance = HumanProof | HammerSuccess
datatype dependency_source = KernelDependencies | SuppliedPremises

datatype dependency_evidence = DependencyEvidence of
  {source : dependency_source, raw_ids : (string * int) list,
   original_count : int, intact : bool, resolved : fact_id list,
   unresolved : (string * int) list}

fun raw_id_equal_with_checkpoint checkpoint
      ((left_name, left_number), (right_name, right_number)) =
  string_equal_with_checkpoint checkpoint (left_name, right_name) andalso
  left_number = right_number
fun raw_id_equal pair =
  raw_id_equal_with_checkpoint (fn () => ()) pair
fun remove_raw _ [] = NONE
  | remove_raw wanted (item :: items) =
      if raw_id_equal (wanted, item) then SOME items
      else Option.map (fn rest => item :: rest) (remove_raw wanted items)
fun raw_subset [] _ = true
  | raw_subset (item :: items) available =
      case remove_raw item available of
          NONE => false
        | SOME rest => raw_subset items rest

fun dependency_evidence_with_checkpoint checkpoint fields =
  let
    val _ = checkpoint ()
    fun remove _ [] = (checkpoint (); NONE)
      | remove wanted (item :: items) =
          (checkpoint ();
           if raw_id_equal_with_checkpoint checkpoint (wanted, item)
           then SOME items
           else case remove wanted items of
               NONE => NONE
             | SOME rest => (checkpoint (); SOME (item :: rest)))
    fun subset [] _ = true
      | subset (item :: items) available =
          (checkpoint ();
           case remove item available of
               NONE => false
             | SOME rest => subset items rest)
    val raw_count = checked_length checkpoint (#raw_ids fields)
    val resolved_count = checked_length checkpoint (#resolved fields)
    val unresolved_count = checked_length checkpoint (#unresolved fields)
    val result =
  if #original_count fields < 0 then
    raise ERR "dependency_evidence" "negative original dependency count"
  else
    (case #source fields of
         KernelDependencies =>
           if #original_count fields <> raw_count then
             raise ERR "dependency_evidence"
               "kernel dependency count does not match raw IDs"
           else if not (subset (#unresolved fields) (#raw_ids fields)) then
             raise ERR "dependency_evidence"
               "unresolved dependency is absent from raw IDs"
           else if resolved_count + unresolved_count > raw_count then
             raise ERR "dependency_evidence"
               "raw dependency resolution coverage mismatch"
           else if #intact fields andalso
                   (not (null (#unresolved fields)) orelse
                    resolved_count <> raw_count) then
             raise ERR "dependency_evidence"
               "intact evidence lacks complete resolution coverage"
           else DependencyEvidence fields
       | SuppliedPremises =>
           if not (null (#raw_ids fields)) orelse
              not (null (#unresolved fields)) then
             raise ERR "dependency_evidence"
               "supplied premises cannot contain kernel dependency IDs"
           else if #original_count fields <> resolved_count then
             raise ERR "dependency_evidence"
               "supplied premise count mismatch"
           else if not (#intact fields) then
             raise ERR "dependency_evidence"
               "supplied premise evidence must be complete"
           else DependencyEvidence fields)
    val _ = checkpoint ()
  in result end

fun dependency_evidence fields =
  dependency_evidence_with_checkpoint (fn () => ()) fields

fun dependency_source (DependencyEvidence {source, ...}) = source
fun dependency_raw_ids (DependencyEvidence {raw_ids, ...}) = raw_ids
fun dependency_original_count
      (DependencyEvidence {original_count, ...}) = original_count
fun dependency_intact (DependencyEvidence {intact, ...}) = intact
fun dependency_resolved (DependencyEvidence {resolved, ...}) = resolved
fun dependency_unresolved (DependencyEvidence {unresolved, ...}) = unresolved

datatype source_witness = SourceWitness of
  {source : string, evidence : dependency_evidence, db_class : db_class,
   definition : bool, pure_logic : bool, admitted : bool, eligible : bool,
   provenance : provenance, audit : string list, canonical : string}

fun db_class_text AxiomClass = "axiom"
  | db_class_text DefinitionClass = "definition"
  | db_class_text TheoremClass = "theorem"
fun provenance_text HumanProof = "human"
  | provenance_text HammerSuccess = "hammer"
fun raw_id_text_with_checkpoint checkpoint (name, number) =
  canonical_sequence_with_checkpoint checkpoint "dependency-id"
    [name, Int.toString number]
fun raw_id_text value = raw_id_text_with_checkpoint (fn () => ()) value

fun evidence_source_text_with_checkpoint checkpoint evidence =
  let
    val _ = checkpoint ()
    val result = case dependency_source evidence of
        KernelDependencies => canonical_sequence_with_checkpoint checkpoint
          "kernel-dependencies"
          [Int.toString (dependency_original_count evidence),
           canonical_sequence_with_checkpoint checkpoint "raw-dependencies"
             (List.map (fn raw =>
               (checkpoint (); raw_id_text_with_checkpoint checkpoint raw))
               (dependency_raw_ids evidence))]
      | SuppliedPremises => canonical_sequence_with_checkpoint checkpoint
          "supplied-premises"
          (List.map (fn fact => (checkpoint (); fact_id_canonical fact))
            (dependency_resolved evidence))
    val _ = checkpoint ()
  in result end
fun evidence_source_text evidence =
  evidence_source_text_with_checkpoint (fn () => ()) evidence

fun source_witness_with_checkpoint checkpoint
      {source, evidence, db_class, definition, pure_logic,
       admitted, eligible, provenance, audit} =
  let
    val _ = checkpoint ()
    val resolved = dependency_resolved evidence
    val unresolved = dependency_unresolved evidence
    val _ =
      if eligible andalso not admitted then
        raise ERR "source_witness" "eligible evidence is not admitted"
      else if eligible andalso not (dependency_intact evidence) then
        raise ERR "source_witness" "incomplete evidence is eligible"
      else if eligible andalso definition then
        raise ERR "source_witness" "definition evidence is eligible"
      else ()
    val _ = check_fact_metadata_with_checkpoint checkpoint
      "source_witness" resolved
    val audit' = bounded_sort_unique checkpoint
      (string_compare_with_checkpoint checkpoint) audit
    val canonical = canonical_sequence_with_checkpoint checkpoint
      "hh-source-witness-v1"
      [source,
       (case dependency_source evidence of
            KernelDependencies => "kernel"
          | SuppliedPremises => "supplied"),
       canonical_sequence_with_checkpoint checkpoint "raw-dependencies"
         (bounded_map checkpoint (raw_id_text_with_checkpoint checkpoint)
           (dependency_raw_ids evidence)),
       Int.toString (dependency_original_count evidence),
       bool_text (dependency_intact evidence),
       canonical_sequence_with_checkpoint checkpoint
         "resolved-dependencies"
         (bounded_map checkpoint fact_id_canonical resolved),
       canonical_sequence_with_checkpoint checkpoint
         "unresolved-dependencies"
         (bounded_map checkpoint (raw_id_text_with_checkpoint checkpoint)
           unresolved),
       db_class_text db_class, bool_text definition, bool_text pure_logic,
       bool_text admitted, bool_text eligible, provenance_text provenance,
       canonical_sequence_with_checkpoint checkpoint "audit" audit']
    val result = SourceWitness
      {source = source, evidence = evidence, db_class = db_class,
       definition = definition, pure_logic = pure_logic,
       admitted = admitted, eligible = eligible, provenance = provenance,
       audit = audit', canonical = canonical}
    val _ = checkpoint ()
  in result end

fun source_witness fields =
  source_witness_with_checkpoint (fn () => ()) fields

fun source_witness_source (SourceWitness {source, ...}) = source
fun source_witness_evidence (SourceWitness {evidence, ...}) = evidence
fun source_witness_db_class (SourceWitness {db_class, ...}) = db_class
fun source_witness_definition (SourceWitness {definition, ...}) = definition
fun source_witness_pure_logic (SourceWitness {pure_logic, ...}) = pure_logic
fun source_witness_admitted (SourceWitness {admitted, ...}) = admitted
fun source_witness_eligible (SourceWitness {eligible, ...}) = eligible
fun source_witness_provenance (SourceWitness {provenance, ...}) = provenance
fun source_witness_audit (SourceWitness {audit, ...}) = audit
fun source_witness_canonical (SourceWitness {canonical, ...}) = canonical
fun source_witness_compare_with_checkpoint checkpoint (left, right) =
  string_compare_with_checkpoint checkpoint
    (source_witness_canonical left, source_witness_canonical right)
fun source_witness_compare pair =
  source_witness_compare_with_checkpoint (fn () => ()) pair

datatype fact_record = FactRecord of
  {id : fact_id, aliases : string list, variant : feature_variant,
   db_class : db_class, definition : bool, pure_logic : bool,
   inventory_ordinal : int, human_dependency_order : (string * int) list}

fun fact_record_with_checkpoint checkpoint
      {id, aliases, variant, db_class, definition, pure_logic,
       inventory_ordinal, human_dependency_order} =
  let
    val _ = checkpoint ()
    fun unique_order [] _ result = bounded_reverse checkpoint result
      | unique_order (item :: items) seen result =
          (checkpoint ();
           if Redblackset.member (seen, item) then
             unique_order items seen result
           else unique_order items (Redblackset.add (seen, item))
             (item :: result))
    val aliases' = unique_order aliases
      (Redblackset.empty (string_compare_with_checkpoint checkpoint)) []
    val _ = List.app (fn _ => checkpoint ()) human_dependency_order
    (* Keep this seam immediately adjacent: callers can make cancellation
       pending here and the nested, potentially multi-megabyte subject
       comparison must observe it before inspecting the subject. *)
    val _ = checkpoint ()
    val _ = if subject_consistent_with_checkpoint checkpoint
        (feature_variant_subject variant, fact_subject id) then ()
      else raise ERR "fact_record" "inconsistent variant subject metadata"
    val _ = checkpoint ()
    val _ =
      if subject_equal_with_checkpoint checkpoint
        (feature_variant_subject variant, fact_subject id)
      then () else raise ERR "fact_record" "variant subject mismatch"
    val _ = if inventory_ordinal >= 0 then () else
      raise ERR "fact_record" "negative inventory ordinal"
    val result = FactRecord
      {id = id, aliases = aliases', variant = variant,
       db_class = db_class, definition = definition,
       pure_logic = pure_logic, inventory_ordinal = inventory_ordinal,
       human_dependency_order = human_dependency_order}
    val _ = checkpoint ()
  in result end

fun fact_record fields =
  fact_record_with_checkpoint (fn () => ()) fields

fun fact_record_id (FactRecord {id, ...}) = id
fun fact_record_aliases (FactRecord {aliases, ...}) = aliases
fun fact_record_variant (FactRecord {variant, ...}) = variant
fun fact_record_db_class (FactRecord {db_class, ...}) = db_class
fun fact_record_definition (FactRecord {definition, ...}) = definition
fun fact_record_pure_logic (FactRecord {pure_logic, ...}) = pure_logic
fun fact_record_inventory_ordinal
      (FactRecord {inventory_ordinal, ...}) = inventory_ordinal
fun fact_record_human_dependency_order
      (FactRecord {human_dependency_order, ...}) = human_dependency_order

datatype document_record = DocumentRecord of document_id
fun document_record document = DocumentRecord document
fun document_record_id (DocumentRecord document) = document

datatype observation_id = ObservationId of
  {canonical : string, index : string}
datatype proof_observation = ProofObservation of
  {id : observation_id, document : document_id, premises : fact_id list,
   witnesses : source_witness list}

fun observation_id_canonical (ObservationId {canonical, ...}) = canonical
fun observation_id_index (ObservationId {index, ...}) = index
fun observation_id (ProofObservation {id, ...}) = id
fun observation_document (ProofObservation {document, ...}) = document
fun observation_premises (ProofObservation {premises, ...}) = premises
fun observation_witnesses (ProofObservation {witnesses, ...}) = witnesses

fun proof_observation_with_checkpoint checkpoint
      {document, premises, witnesses} =
  let
    val subject = subject_fact_occurrence
      (feature_variant_subject (document_variant document))
    val _ = check_fact_metadata_with_checkpoint checkpoint
      "proof_observation" (List.foldr (fn (item, result) =>
        (checkpoint (); item :: result)) premises subject)
    val premises' = bounded_sort_unique checkpoint
      (fact_id_compare_with_checkpoint checkpoint) premises
    val witnesses' = bounded_sort_unique checkpoint
      (source_witness_compare_with_checkpoint checkpoint) witnesses
    val all_witness_premises = bounded_concat checkpoint
      (bounded_map checkpoint
        (dependency_resolved o source_witness_evidence) witnesses)
    val _ = check_fact_metadata_with_checkpoint checkpoint
      "proof_observation" (List.foldr (fn (item, result) =>
        (checkpoint (); item :: result)) all_witness_premises premises)
    val _ = if null witnesses' then
      raise ERR "proof_observation" "observation has no source witness"
      else ()
    val _ = if bounded_all checkpoint
        (dependency_intact o source_witness_evidence) witnesses' then () else
      raise ERR "proof_observation" "incomplete witness in observation"
    fun same_premises ([], []) = (checkpoint (); true)
      | same_premises (left :: lefts, right :: rights) =
          fact_id_equal_with_checkpoint checkpoint (left, right) andalso
          same_premises (lefts, rights)
      | same_premises _ = (checkpoint (); false)
    val _ = if bounded_all checkpoint (fn witness =>
        same_premises
          (bounded_sort_unique checkpoint
             (fact_id_compare_with_checkpoint checkpoint)
             (dependency_resolved (source_witness_evidence witness)),
           premises')) witnesses' then () else
      raise ERR "proof_observation" "witness premise projection mismatch"
    val canonical = canonical_sequence_with_checkpoint checkpoint
      "hh-proof-observation-v1"
      [document_canonical document,
       canonical_sequence_with_checkpoint checkpoint "complete-premise-set"
         (bounded_map checkpoint fact_id_canonical premises')]
    val id = ObservationId {canonical = canonical,
      index = sha1_text_with_checkpoint checkpoint canonical}
    val result = ProofObservation
      {id = id, document = document, premises = premises',
       witnesses = witnesses'}
    val _ = checkpoint ()
  in result end

fun proof_observation fields =
  proof_observation_with_checkpoint (fn () => ()) fields

fun observation_provenance observation =
  sort_unique String.compare
    (map (provenance_text o source_witness_provenance)
      (observation_witnesses observation))
  |> map (fn "human" => HumanProof | _ => HammerSuccess)

fun observation_compare_with_checkpoint checkpoint (left, right) =
  string_compare_with_checkpoint checkpoint
    (observation_id_canonical (observation_id left),
     observation_id_canonical (observation_id right))
fun observation_compare pair =
  observation_compare_with_checkpoint (fn () => ()) pair

fun merge_observation_with_checkpoint checkpoint left right =
  if observation_compare_with_checkpoint checkpoint (left, right) <>
      EQUAL then
    raise ERR "merge_observation" "different observation identities"
  else
    let
      val rows =
        [subject_fact_occurrence (feature_variant_subject
           (document_variant (observation_document left))),
         subject_fact_occurrence (feature_variant_subject
           (document_variant (observation_document right))),
         observation_premises left, observation_premises right,
         bounded_concat checkpoint (bounded_map checkpoint
           (dependency_resolved o source_witness_evidence)
           (List.foldr (fn (item, result) =>
              (checkpoint (); item :: result))
              (observation_witnesses right)
              (observation_witnesses left)))]
      val _ = check_fact_metadata_with_checkpoint checkpoint
        "merge_observation" (bounded_concat checkpoint rows)
    in
      proof_observation_with_checkpoint checkpoint
        {document = observation_document left,
         premises = observation_premises left,
         witnesses = List.foldr (fn (item, result) =>
           (checkpoint (); item :: result))
           (observation_witnesses right) (observation_witnesses left)}
    end

fun merge_observation left right =
  merge_observation_with_checkpoint (fn () => ()) left right

(* This exact source-derived key is immutable. It contains no activation,
   projection, model, epoch or generation. Keep the first witness rule used
   by the original comparator; replacements compute from their final list. *)
fun source_proof_identity_with_checkpoint checkpoint owner document witness =
  canonical_sequence_with_checkpoint checkpoint "hh-source-proof-key-v1"
    [fact_id_canonical owner, document_canonical document,
     provenance_text (source_witness_provenance witness),
     evidence_source_text_with_checkpoint checkpoint
       (source_witness_evidence witness)]

datatype source_proof = SourceProof of
  {owner : fact_id, document : document_id, witnesses : source_witness list,
   key : string}

fun source_proof_with_checkpoint checkpoint {owner, document, witness} =
  let
    val _ = checkpoint ()
    val occurrences = bounded_concat checkpoint
      [[owner], subject_fact_occurrence (feature_variant_subject
         (document_variant document)),
       dependency_resolved (source_witness_evidence witness)]
    val _ = check_fact_metadata_with_checkpoint checkpoint
      "source_proof" occurrences
    val result = if subject_equal_with_checkpoint checkpoint
        (feature_variant_subject (document_variant document),
         fact_subject owner)
      then SourceProof {owner = owner, document = document,
        witnesses = [witness], key = source_proof_identity_with_checkpoint
          checkpoint owner document witness}
      else raise ERR "source_proof" "owner/document subject mismatch"
    val _ = checkpoint ()
  in result end
fun source_proof fields =
  source_proof_with_checkpoint (fn () => ()) fields
fun source_proof_owner (SourceProof {owner, ...}) = owner
fun source_proof_document (SourceProof {document, ...}) = document
fun source_proof_witnesses (SourceProof {witnesses, ...}) = witnesses
fun source_proof_complete_with_checkpoint checkpoint proof =
  let
    fun loop [] = (checkpoint (); false)
      | loop (witness :: rest) =
          (checkpoint ();
           dependency_intact (source_witness_evidence witness) orelse loop rest)
  in checkpoint (); loop (source_proof_witnesses proof) end
fun source_proof_complete proof =
  source_proof_complete_with_checkpoint (fn () => ()) proof

fun source_proof_projection_with_checkpoint checkpoint proof =
  let
    val _ = checkpoint ()
    val complete = List.filter (fn witness =>
      (checkpoint (); dependency_intact (source_witness_evidence witness)))
      (source_proof_witnesses proof)
    val result = case complete of
        [] => NONE
      | witness :: _ => SOME (proof_observation_with_checkpoint checkpoint
          {document = source_proof_document proof,
           premises = dependency_resolved (source_witness_evidence witness),
           witnesses = complete})
    val _ = checkpoint ()
  in result end
fun source_proof_projection proof =
  source_proof_projection_with_checkpoint (fn () => ()) proof

fun source_proof_key_with_checkpoint checkpoint (SourceProof {key, ...}) =
  (checkpoint (); key)
fun source_proof_key proof =
  source_proof_key_with_checkpoint (fn () => ()) proof
fun same_source_proof_with_checkpoint checkpoint (left, right) =
  string_compare_with_checkpoint checkpoint
    (source_proof_key_with_checkpoint checkpoint left,
     source_proof_key_with_checkpoint checkpoint right) = EQUAL
fun same_source_proof pair =
  same_source_proof_with_checkpoint (fn () => ()) pair

fun replace_source_proof_with_checkpoint checkpoint old new =
  if not (same_source_proof_with_checkpoint checkpoint (old, new)) then
    raise ERR "replace_source_proof" "different source proof identities"
  else
    let
      val _ = check_fact_metadata_with_checkpoint checkpoint
        "replace_source_proof"
        (source_proof_owner old :: source_proof_owner new ::
         subject_fact_occurrence (feature_variant_subject
           (document_variant (source_proof_document old))) @
         subject_fact_occurrence (feature_variant_subject
           (document_variant (source_proof_document new))) @
         bounded_concat checkpoint (bounded_map checkpoint
           (dependency_resolved o source_witness_evidence)
           (List.foldr (fn (item, result) =>
              (checkpoint (); item :: result))
              (source_proof_witnesses new)
              (source_proof_witnesses old))))
      val old_complete = List.filter (fn witness =>
        (checkpoint (); dependency_intact (source_witness_evidence witness)))
        (source_proof_witnesses old)
      val new_complete = List.filter (fn witness =>
        (checkpoint (); dependency_intact (source_witness_evidence witness)))
        (source_proof_witnesses new)
      fun premise_key witness = bounded_map checkpoint fact_id_canonical
        (bounded_sort_unique checkpoint
          (fact_id_compare_with_checkpoint checkpoint)
          (dependency_resolved (source_witness_evidence witness)))
      val keys = bounded_map checkpoint premise_key
        (List.foldr (fn (item, result) =>
          (checkpoint (); item :: result)) new_complete old_complete)
      val _ = case keys of [] => () | key :: rest =>
        if bounded_all checkpoint (fn item =>
          string_list_equal_with_checkpoint checkpoint (key, item)) rest
        then () else
          raise ERR "replace_source_proof" "complete proof changed premises"
      val witnesses = bounded_sort_unique checkpoint
        (source_witness_compare_with_checkpoint checkpoint)
        (List.foldr (fn (item, result) =>
          (checkpoint (); item :: result))
          (source_proof_witnesses new) (source_proof_witnesses old))
      val owner = source_proof_owner new
      val document = source_proof_document new
      val key = source_proof_identity_with_checkpoint checkpoint
        owner document (hd witnesses)
      val result = SourceProof {owner = owner, document = document,
        witnesses = witnesses, key = key}
      val _ = checkpoint ()
    in result end


fun replace_source_proof old new =
  replace_source_proof_with_checkpoint (fn () => ()) old new

datatype compatibility = Compatibility of
  {scope : revision_scope, extractor : string, mode : bool,
   witness : (string * bool) list}
datatype activation = Activation of
  {scope : revision_scope, extractor : string, mode : bool,
   witness : (string * bool) list}
fun compatibility_with_checkpoint checkpoint
      {scope, extractor, mode, witness} =
  let
    val _ = checkpoint ()
    val result = Compatibility
      {scope = scope, extractor = extractor, mode = mode,
       witness = canonical_witness_with_checkpoint checkpoint witness}
    val _ = checkpoint ()
  in result end
fun compatibility fields =
  compatibility_with_checkpoint (fn () => ()) fields
fun compatibility_scope (Compatibility {scope, ...}) = scope
fun compatibility_extractor (Compatibility {extractor, ...}) = extractor
fun compatibility_mode (Compatibility {mode, ...}) = mode
fun compatibility_witness (Compatibility {witness, ...}) = witness
fun activation_with_checkpoint checkpoint
      {scope, extractor, mode, witness} =
  let
    val _ = checkpoint ()
    val result = Activation
      {scope = scope, extractor = extractor, mode = mode,
       witness = canonical_witness_with_checkpoint checkpoint witness}
    val _ = checkpoint ()
  in result end
fun activation fields = activation_with_checkpoint (fn () => ()) fields
fun string_pair_equal_with_checkpoint checkpoint
      ((left_name, left_value), (right_name, right_value)) =
  string_equal_with_checkpoint checkpoint (left_name, right_name) andalso
  string_equal_with_checkpoint checkpoint (left_value, right_value)

fun witness_answer_equal_with_checkpoint checkpoint
      ((left_name, left_answer), (right_name, right_answer)) =
  string_equal_with_checkpoint checkpoint (left_name, right_name) andalso
  left_answer = right_answer

fun list_contains_with_checkpoint checkpoint equal_to wanted values =
  let
    fun contains [] = (checkpoint (); false)
      | contains (item :: rest) =
          (checkpoint (); equal_to (wanted, item) orelse contains rest)
  in checkpoint (); contains values end

fun scope_applies_with_checkpoint checkpoint current required =
  let
    val entries = revision_scope_entries_with_checkpoint checkpoint current
    val required_entries =
      revision_scope_entries_with_checkpoint checkpoint required
  in
    bounded_all checkpoint (fn entry =>
      list_contains_with_checkpoint checkpoint
        (string_pair_equal_with_checkpoint checkpoint) entry entries)
      required_entries
  end

fun scope_applies current required =
  scope_applies_with_checkpoint (fn () => ()) current required

fun compatibility_applies_with_checkpoint checkpoint
      (Activation {scope, extractor, mode, witness}) descriptor =
  string_equal_with_checkpoint checkpoint
    (compatibility_extractor descriptor, extractor) andalso
  compatibility_mode descriptor = mode andalso
  scope_applies_with_checkpoint checkpoint scope
    (compatibility_scope descriptor) andalso
  bounded_all checkpoint (fn entry =>
    list_contains_with_checkpoint checkpoint
      (witness_answer_equal_with_checkpoint checkpoint) entry witness)
    (compatibility_witness descriptor)

fun compatibility_applies activation descriptor =
  compatibility_applies_with_checkpoint (fn () => ()) activation descriptor

fun variant_applies_with_checkpoint checkpoint
      (Activation {scope, extractor, mode, witness}) variant =
  string_equal_with_checkpoint checkpoint
    (feature_variant_extractor variant, extractor) andalso
  feature_variant_mode variant = mode andalso
  scope_applies_with_checkpoint checkpoint scope
    (subject_scope (feature_variant_subject variant)) andalso
  bounded_all checkpoint (fn entry =>
    list_contains_with_checkpoint checkpoint
      (witness_answer_equal_with_checkpoint checkpoint) entry witness)
    (feature_variant_witness variant)

fun variant_applies activation variant =
  variant_applies_with_checkpoint (fn () => ()) activation variant

datatype evidence_set = EvidenceSet of
  {compatibility : compatibility, facts : fact_record list,
   documents : document_record list, source_proofs : source_proof list,
   observations : proof_observation list}

fun fact_record_compare_with_checkpoint checkpoint (left, right) =
  case fact_id_compare_with_checkpoint checkpoint
      (fact_record_id left, fact_record_id right) of
      EQUAL => feature_variant_compare_with_checkpoint checkpoint
        (fact_record_variant left, fact_record_variant right)
    | order => order
fun fact_record_compare pair =
  fact_record_compare_with_checkpoint (fn () => ()) pair
fun fact_record_inventory_compare_with_checkpoint checkpoint (left, right) =
  (checkpoint ();
   case Int.compare (fact_record_inventory_ordinal left,
                     fact_record_inventory_ordinal right) of
       EQUAL => fact_record_compare_with_checkpoint checkpoint (left, right)
     | order => (checkpoint (); order))
fun fact_record_inventory_compare pair =
  fact_record_inventory_compare_with_checkpoint (fn () => ()) pair
fun document_record_compare_with_checkpoint checkpoint (left, right) =
  document_compare_with_checkpoint checkpoint
    (document_record_id left, document_record_id right)
fun document_record_compare pair =
  document_record_compare_with_checkpoint (fn () => ()) pair
fun source_proof_compare_with_checkpoint checkpoint (left, right) =
  string_compare_with_checkpoint checkpoint
    (source_proof_key_with_checkpoint checkpoint left,
     source_proof_key_with_checkpoint checkpoint right)
fun source_proof_compare pair =
  source_proof_compare_with_checkpoint (fn () => ()) pair

fun checked_map checkpoint function items =
  let
    val _ = checkpoint ()
    val result = map (fn item =>
      let val value = function item val _ = checkpoint () in value end) items
    val _ = checkpoint ()
  in result end
fun checked_foldl checkpoint function initial items =
  let
    val _ = checkpoint ()
    val result = foldl (fn (item, state) =>
      let val value = function (item, state) val _ = checkpoint ()
      in value end) initial items
    val _ = checkpoint ()
  in result end
fun checked_reverse checkpoint items =
  checked_foldl checkpoint op:: [] items
fun checked_all checkpoint predicate items =
  let
    val _ = checkpoint ()
    val result = List.all (fn item =>
      let val value = predicate item val _ = checkpoint () in value end) items
    val _ = checkpoint ()
  in result end
fun checked_app checkpoint function items =
  let
    val _ = checkpoint ()
    val result = List.app (fn item => (function item; checkpoint ())) items
    val _ = checkpoint ()
  in result end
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

(* Listsort.sort is one uninterruptible corpus-sized primitive.  This stable
   merge sort checkpoints while splitting and at every comparison instead. *)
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

fun checked_sort_unique checkpoint compare values =
  let
    fun collect [] = []
      | collect [value] = (checkpoint (); [value])
      | collect (value :: (rest as next :: _)) =
          (checkpoint ();
           if compare (value, next) = EQUAL then collect rest
           else value :: collect rest)
    val _ = checkpoint ()
    val result = collect (checked_sort checkpoint compare values)
    val _ = checkpoint ()
  in result end

fun record_occurrences_with_checkpoint checkpoint
    {facts, documents, source_proofs, observations} =
  let
    fun subject variant = subject_fact_occurrence
      (feature_variant_subject variant)
    fun witness_facts witnesses = checked_concat checkpoint
      (checked_map checkpoint
        (dependency_resolved o source_witness_evidence) witnesses)
    val fact_rows =
      [checked_map checkpoint fact_record_id facts,
       checked_concat checkpoint (checked_map checkpoint
         (subject o fact_record_variant) facts),
       checked_concat checkpoint (checked_map checkpoint
         (subject o document_variant o document_record_id) documents),
       checked_map checkpoint source_proof_owner source_proofs,
       checked_concat checkpoint (checked_map checkpoint
         (subject o document_variant o source_proof_document) source_proofs),
       checked_concat checkpoint (checked_map checkpoint
         (witness_facts o source_proof_witnesses) source_proofs),
       checked_concat checkpoint (checked_map checkpoint
         observation_premises observations),
       checked_concat checkpoint (checked_map checkpoint
         (subject o document_variant o observation_document) observations),
       checked_concat checkpoint (checked_map checkpoint
         (witness_facts o observation_witnesses) observations)]
  in checked_concat checkpoint fact_rows end

fun record_occurrences fields =
  record_occurrences_with_checkpoint (fn () => ()) fields

fun evidence_set_with_checkpoint checkpoint
    {compatibility, facts, documents, source_proofs, observations} =
  let
    val occurrences = record_occurrences_with_checkpoint checkpoint
      {facts = facts, documents = documents, source_proofs = source_proofs,
       observations = observations}
    val _ = check_fact_metadata_with_checkpoint checkpoint
      "evidence_set" occurrences
    val facts' = checked_sort checkpoint
      (fact_record_compare_with_checkpoint checkpoint) facts
    val documents' = checked_sort_unique checkpoint
      (document_record_compare_with_checkpoint checkpoint) documents
    val proofs' = checked_sort checkpoint
      (source_proof_compare_with_checkpoint checkpoint) source_proofs
    val observations' = checked_sort checkpoint
      (observation_compare_with_checkpoint checkpoint) observations
    fun no_duplicates compare message values =
      let fun check [] = () | check [_] = checkpoint ()
            | check (left :: (rest as right :: _)) =
                (checkpoint ();
                 if compare (left, right) = EQUAL then raise ERR
                   "evidence_set" message else check rest)
      in check values end
    val _ = no_duplicates
      (fact_record_compare_with_checkpoint checkpoint) "duplicate fact" facts'
    val _ = no_duplicates
      (source_proof_compare_with_checkpoint checkpoint)
      "duplicate source proof" proofs'
    val _ = no_duplicates
      (observation_compare_with_checkpoint checkpoint) "duplicate observation"
      observations'
    val document_ids = checked_foldl checkpoint (fn (document, ids) =>
      Redblackset.add (ids,
        document_canonical (document_record_id document)))
      (Redblackset.empty (string_compare_with_checkpoint checkpoint))
      documents'
    fun document_present document =
      Redblackset.member (document_ids, document_canonical document)
    val _ = if checked_all checkpoint
        (document_present o source_proof_document) proofs' andalso
      checked_all checkpoint (document_present o observation_document)
        observations' then () else
      raise ERR "evidence_set" "record references a missing document"
    val result = EvidenceSet
      {compatibility = compatibility, facts = facts',
       documents = documents', source_proofs = proofs',
       observations = observations'}
    val _ = checkpoint ()
  in result end

fun evidence_set fields =
  evidence_set_with_checkpoint (fn () => ()) fields

fun evidence_compatibility (EvidenceSet {compatibility, ...}) = compatibility
fun evidence_facts (EvidenceSet {facts, ...}) = facts
fun evidence_documents (EvidenceSet {documents, ...}) = documents
fun evidence_source_proofs (EvidenceSet {source_proofs, ...}) = source_proofs
fun evidence_observations (EvidenceSet {observations, ...}) = observations

fun merge_fact_record_with_checkpoint checkpoint base delta =
  let
    val base_id = fact_record_id base
    val delta_id = fact_record_id delta
    val _ = if fact_id_consistent_with_checkpoint checkpoint
      (base_id, delta_id) then () else
      raise ERR "merge_evidence" "inconsistent metadata for equal fact"
  in
    fact_record_with_checkpoint checkpoint
      {id = delta_id,
       aliases = checked_append checkpoint (fact_record_aliases base)
         (fact_record_aliases delta),
       variant = fact_record_variant delta,
       db_class = fact_record_db_class delta,
       definition = fact_record_definition delta,
       pure_logic = fact_record_pure_logic delta,
       inventory_ordinal = fact_record_inventory_ordinal delta,
       human_dependency_order =
         fact_record_human_dependency_order delta}
  end

fun merge_fact_record base delta =
  merge_fact_record_with_checkpoint (fn () => ()) base delta

fun merge_sorted_with_checkpoint checkpoint compare combine left right =
  let
    val _ = checkpoint ()
    fun merge ([], values) = values
      | merge (values, []) = values
      | merge (left as left_head :: left_tail,
               right as right_head :: right_tail) =
          (checkpoint ();
           case compare (left_head, right_head) of
               LESS => left_head :: merge (left_tail, right)
             | GREATER => right_head :: merge (left, right_tail)
             | EQUAL => combine left_head right_head ::
                 merge (left_tail, right_tail))
    val result = merge (left, right)
    val _ = checkpoint ()
  in result end

fun merge_sorted compare combine left right =
  merge_sorted_with_checkpoint (fn () => ()) compare combine left right

fun merge_source_with_checkpoint checkpoint old new =
  replace_source_proof_with_checkpoint checkpoint old new
fun merge_source old new =
  merge_source_with_checkpoint (fn () => ()) old new

fun compatibility_canonical_with_checkpoint checkpoint descriptor =
  canonical_sequence_with_checkpoint checkpoint "hh-compatibility-v1"
    [revision_scope_canonical (compatibility_scope descriptor),
     compatibility_extractor descriptor,
     bool_text (compatibility_mode descriptor),
     canonical_sequence_with_checkpoint checkpoint "fresh-name-witness"
       (checked_map checkpoint (fn (name, answer) =>
          canonical_sequence_with_checkpoint checkpoint "query"
            [name, bool_text answer])
         (compatibility_witness descriptor))]
fun compatibility_compare_with_checkpoint checkpoint (left, right) =
  string_compare_with_checkpoint checkpoint
    (compatibility_canonical_with_checkpoint checkpoint left,
     compatibility_canonical_with_checkpoint checkpoint right)
fun compatibility_compare pair =
  compatibility_compare_with_checkpoint (fn () => ()) pair

fun evidence_occurrences_with_checkpoint checkpoint evidence =
  record_occurrences_with_checkpoint checkpoint
    {facts = evidence_facts evidence,
     documents = evidence_documents evidence,
     source_proofs = evidence_source_proofs evidence,
     observations = evidence_observations evidence}

fun evidence_occurrences evidence =
  evidence_occurrences_with_checkpoint (fn () => ()) evidence

(* Preserve the existing sorted field/combine order. Legacy pair and
   retained-store callers still validate through the full constructor. *)
fun merge_fields_with_checkpoint checkpoint base delta =
  {compatibility = evidence_compatibility delta,
   facts = merge_sorted_with_checkpoint checkpoint
     (fact_record_compare_with_checkpoint checkpoint)
     (merge_fact_record_with_checkpoint checkpoint)
     (evidence_facts base) (evidence_facts delta),
   documents = merge_sorted_with_checkpoint checkpoint
     (document_record_compare_with_checkpoint checkpoint)
     (fn left => fn _ => left)
     (evidence_documents base) (evidence_documents delta),
   source_proofs = merge_sorted_with_checkpoint checkpoint
     (source_proof_compare_with_checkpoint checkpoint)
     (merge_source_with_checkpoint checkpoint)
     (evidence_source_proofs base) (evidence_source_proofs delta),
   observations = merge_sorted_with_checkpoint checkpoint
     (observation_compare_with_checkpoint checkpoint)
     (merge_observation_with_checkpoint checkpoint)
     (evidence_observations base)
     (evidence_observations delta)}

fun merge_sets_with_checkpoint checkpoint base delta =
  evidence_set_with_checkpoint checkpoint
    (merge_fields_with_checkpoint checkpoint base delta)

fun merge_sets base delta =
  merge_sets_with_checkpoint (fn () => ()) base delta

fun merge_retained_with_checkpoint checkpoint retained delta =
  let
    val _ = check_fact_metadata_with_checkpoint checkpoint "merge_retained"
      (checked_concat checkpoint (checked_map checkpoint
        (evidence_occurrences_with_checkpoint checkpoint)
        (delta :: retained)))
    fun insert [] = (checkpoint (); [delta])
      | insert (item :: items) =
          (checkpoint ();
           case compatibility_compare_with_checkpoint checkpoint
              (evidence_compatibility item, evidence_compatibility delta) of
               LESS => item :: insert items
             | EQUAL => merge_sets_with_checkpoint checkpoint item delta ::
                 items
             | GREATER => delta :: item :: items)
    val result = insert retained
    val _ = checkpoint ()
  in result end

fun merge_retained retained delta =
  merge_retained_with_checkpoint (fn () => ()) retained delta

datatype merged_evidence = MergedEvidence of
  {active : evidence_set, history : evidence_set list}
fun merged_active (MergedEvidence {active, ...}) = active
fun merged_history (MergedEvidence {history, ...}) = history

fun empty_set descriptor = evidence_set
  {compatibility = descriptor, facts = [], documents = [],
   source_proofs = [], observations = []}

fun merge_evidence_with_checkpoint checkpoint active_descriptor
    {base, delta} =
  let
    val all = checked_append checkpoint base delta
    val occurrences = checked_concat checkpoint
      (checked_map checkpoint
        (evidence_occurrences_with_checkpoint checkpoint) all)
    val _ = check_fact_metadata_with_checkpoint checkpoint "merge_evidence"
      occurrences
    val Activation active_fields = active_descriptor
    val descriptor = compatibility_with_checkpoint checkpoint active_fields
    fun pair_compare ((left_name, left_hash), (right_name, right_hash)) =
      case string_compare_with_checkpoint checkpoint
          (left_name, right_name) of
          EQUAL => string_compare_with_checkpoint checkpoint
            (left_hash, right_hash)
        | order => order
    fun answer_compare ((left_name, left_answer),
        (right_name, right_answer)) =
      case string_compare_with_checkpoint checkpoint
          (left_name, right_name) of
          EQUAL => if left_answer = right_answer then EQUAL
            else if left_answer then GREATER else LESS
        | order => order
    val scope_index = checked_foldl checkpoint
      (fn (item, index) => Redblackset.add (index, item))
      (Redblackset.empty pair_compare)
      (revision_scope_entries_with_checkpoint checkpoint
        (#scope active_fields))
    val witness_index = checked_foldl checkpoint
      (fn (item, index) => Redblackset.add (index, item))
      (Redblackset.empty answer_compare) (#witness active_fields)
    fun scope_present required = bounded_all checkpoint
      (fn entry => (checkpoint (); Redblackset.member (scope_index, entry)))
      (revision_scope_entries_with_checkpoint checkpoint required)
    fun variant_present variant =
      string_equal_with_checkpoint checkpoint
        (feature_variant_extractor variant, #extractor active_fields) andalso
      feature_variant_mode variant = #mode active_fields andalso
      scope_present (subject_scope (feature_variant_subject variant)) andalso
      bounded_all checkpoint (fn entry =>
        (checkpoint (); Redblackset.member (witness_index, entry)))
        (feature_variant_witness variant)
    fun filter_count predicate items =
      let
        fun collect [] kept total accepted =
              (checked_reverse checkpoint kept, total, accepted)
          | collect (item :: rest) kept total accepted =
              if predicate item then
                (checkpoint ();
                 collect rest (item :: kept) (total + 1) (accepted + 1))
              else
                (checkpoint (); collect rest kept (total + 1) accepted)
      in checkpoint (); collect items [] 0 0 end
    fun active_part evidence =
      let
        val (facts, fact_count, active_fact_count) = filter_count
          (variant_present o
            fact_record_variant) (evidence_facts evidence)
        val (documents, document_count, active_document_count) = filter_count
          (variant_present o
            document_variant o document_record_id)
          (evidence_documents evidence)
        fun proof_applies proof =
          variant_present
            (document_variant (source_proof_document proof)) andalso
          bounded_all checkpoint (fn item =>
            scope_present
              (fact_id_scope item))
            (checked_concat checkpoint (checked_map checkpoint
              (dependency_resolved o source_witness_evidence)
              (source_proof_witnesses proof)))
        val (proofs, proof_count, active_proof_count) = filter_count
          proof_applies (evidence_source_proofs evidence)
        fun observation_applies observation =
          variant_present
            (document_variant (observation_document observation)) andalso
          bounded_all checkpoint (fn premise =>
            scope_present
              (fact_id_scope premise)) (observation_premises observation)
        val (observations, observation_count, active_observation_count) =
          filter_count observation_applies
            (evidence_observations evidence)
        val active = evidence_set_with_checkpoint checkpoint
          {compatibility = descriptor, facts = facts,
           documents = documents, source_proofs = proofs,
           observations = observations}
        val inactive = fact_count <> active_fact_count orelse
          document_count <> active_document_count orelse
          proof_count <> active_proof_count orelse
          observation_count <> active_observation_count
      in checkpoint (); (active, inactive) end
    fun project items =
      let
        fun loop [] active history =
              (checked_reverse checkpoint active,
               checked_reverse checkpoint history)
          | loop (item :: rest) active history =
              let val (projected, inactive) = active_part item
              in
                checkpoint ();
                loop rest (projected :: active)
                  (if inactive then item :: history else history)
              end
      in loop items [] [] end
    val (active_base, base_history) = project base
    val (active_delta, delta_history) = project delta
    val history = checked_append checkpoint base_history delta_history
    (* Only this globally preflighted fold uses a private accumulator.
       Full projected constructors establish sorted uniqueness and reference
       closure; unchanged equal-record combiners preserve those invariants.
       Keep both ordered folds and the final full validation below. *)
    fun merge (item, acc) =
      EvidenceSet (merge_fields_with_checkpoint checkpoint acc item)
    val base_view = foldl (fn (item, acc) =>
      let val result = merge (item, acc) val _ = checkpoint ()
      in result end) (empty_set descriptor) active_base
    val combined = foldl (fn (item, acc) =>
      let val result = merge (item, acc) val _ = checkpoint ()
      in result end) base_view active_delta
    val active = evidence_set_with_checkpoint checkpoint
      {compatibility = descriptor, facts = evidence_facts combined,
       documents = evidence_documents combined,
       source_proofs = evidence_source_proofs combined,
       observations = evidence_observations combined}
  in
    MergedEvidence {active = active, history = history}
  end

fun merge_evidence active_descriptor fields =
  merge_evidence_with_checkpoint (fn () => ()) active_descriptor fields

val codec_version = 1

fun json_int value = JSON.INT (IntInf.fromInt value)
fun json_strings_with_checkpoint checkpoint values =
  JSON.ARRAY (checked_map checkpoint JSON.STRING values)
fun json_strings values = json_strings_with_checkpoint (fn () => ()) values

fun json_raw_ids_with_checkpoint checkpoint values = JSON.ARRAY
  (checked_map checkpoint (fn (name, number) => JSON.OBJECT
    [("name", JSON.STRING name), ("number", json_int number)]) values)
fun json_raw_ids values =
  json_raw_ids_with_checkpoint (fn () => ()) values

fun json_scope_with_checkpoint checkpoint (RevisionScope {nodes, ...}) =
  JSON.ARRAY (checked_map checkpoint (fn node => JSON.OBJECT
    [("name", JSON.STRING (node_name node)),
     ("hash", JSON.STRING (node_hash node)),
     ("parents", json_strings_with_checkpoint checkpoint
       (node_parents node))]) nodes)
fun json_scope scope = json_scope_with_checkpoint (fn () => ()) scope

fun json_fact_id_with_checkpoint checkpoint fact =
  let val _ = checkpoint () in JSON.OBJECT
    [("kind", JSON.STRING (case fact_id_kind fact of
         SavedSubject => "saved" | LocalSubject => "local")),
     ("name", case fact_id_name fact of NONE => JSON.NULL
         | SOME name => JSON.STRING name),
     ("statement", JSON.STRING (fact_id_statement fact)),
     ("scope", json_scope_with_checkpoint checkpoint (fact_id_scope fact)),
     ("canonical", JSON.STRING (fact_id_canonical fact)),
     ("index", JSON.STRING (fact_id_index fact))]
  end
fun json_fact_id fact =
  json_fact_id_with_checkpoint (fn () => ()) fact

fun json_goal_id_with_checkpoint checkpoint goal =
  let val _ = checkpoint () in JSON.OBJECT
    [("statement", JSON.STRING (goal_id_statement goal)),
     ("scope", json_scope_with_checkpoint checkpoint (goal_id_scope goal)),
     ("canonical", JSON.STRING (goal_id_canonical goal)),
     ("index", JSON.STRING (goal_id_index goal))]
  end
fun json_goal_id goal =
  json_goal_id_with_checkpoint (fn () => ()) goal

fun json_subject_with_checkpoint checkpoint (FactSubject fact) = JSON.OBJECT
      [("tag", JSON.STRING "fact"),
       ("fact", json_fact_id_with_checkpoint checkpoint fact)]
  | json_subject_with_checkpoint checkpoint (GoalSubject goal) = JSON.OBJECT
      [("tag", JSON.STRING "goal"),
       ("goal", json_goal_id_with_checkpoint checkpoint goal)]
fun json_subject subject =
  json_subject_with_checkpoint (fn () => ()) subject

fun json_variant_with_checkpoint checkpoint variant = JSON.OBJECT
  [("subject", json_subject_with_checkpoint checkpoint
      (feature_variant_subject variant)),
   ("extractor", JSON.STRING (feature_variant_extractor variant)),
   ("mode", JSON.BOOL (feature_variant_mode variant)),
   ("input", JSON.STRING (feature_variant_input variant)),
   ("witness", JSON.ARRAY (checked_map checkpoint
      (fn (name, answer) => JSON.OBJECT
        [("name", JSON.STRING name), ("answer", JSON.BOOL answer)])
      (feature_variant_witness variant))),
   ("canonical", JSON.STRING (feature_variant_canonical variant)),
   ("index", JSON.STRING (feature_variant_index variant))]
fun json_variant variant =
  json_variant_with_checkpoint (fn () => ()) variant

fun json_document_with_checkpoint checkpoint document = JSON.OBJECT
  [("variant", json_variant_with_checkpoint checkpoint
      (document_variant document)),
   ("features", json_strings_with_checkpoint checkpoint
      (document_features document)),
   ("canonical", JSON.STRING (document_canonical document)),
   ("index", JSON.STRING (document_index document))]
fun json_document document =
  json_document_with_checkpoint (fn () => ()) document

fun json_evidence_with_checkpoint checkpoint evidence = JSON.OBJECT
  [("source", JSON.STRING (case dependency_source evidence of
       KernelDependencies => "kernel" | SuppliedPremises => "supplied")),
   ("raw_ids", json_raw_ids_with_checkpoint checkpoint
      (dependency_raw_ids evidence)),
   ("original_count", json_int (dependency_original_count evidence)),
   ("intact", JSON.BOOL (dependency_intact evidence)),
   ("resolved", JSON.ARRAY (checked_map checkpoint
      (json_fact_id_with_checkpoint checkpoint)
      (dependency_resolved evidence))),
   ("unresolved", json_raw_ids_with_checkpoint checkpoint
      (dependency_unresolved evidence))]
fun json_evidence evidence =
  json_evidence_with_checkpoint (fn () => ()) evidence

fun json_witness_with_checkpoint checkpoint witness = JSON.OBJECT
  [("source", JSON.STRING (source_witness_source witness)),
   ("evidence", json_evidence_with_checkpoint checkpoint
      (source_witness_evidence witness)),
   ("db_class", JSON.STRING (db_class_text
      (source_witness_db_class witness))),
   ("definition", JSON.BOOL (source_witness_definition witness)),
   ("pure_logic", JSON.BOOL (source_witness_pure_logic witness)),
   ("admitted", JSON.BOOL (source_witness_admitted witness)),
   ("eligible", JSON.BOOL (source_witness_eligible witness)),
   ("provenance", JSON.STRING (provenance_text
      (source_witness_provenance witness))),
   ("audit", json_strings_with_checkpoint checkpoint
      (source_witness_audit witness))]
fun json_witness witness =
  json_witness_with_checkpoint (fn () => ()) witness

fun json_fact_record_with_checkpoint checkpoint fact = JSON.OBJECT
  [("id", json_fact_id_with_checkpoint checkpoint (fact_record_id fact)),
   ("aliases", json_strings_with_checkpoint checkpoint
      (fact_record_aliases fact)),
   ("variant", json_variant_with_checkpoint checkpoint
      (fact_record_variant fact)),
   ("db_class", JSON.STRING (db_class_text (fact_record_db_class fact))),
   ("definition", JSON.BOOL (fact_record_definition fact)),
   ("pure_logic", JSON.BOOL (fact_record_pure_logic fact)),
   ("inventory_ordinal", json_int (fact_record_inventory_ordinal fact)),
   ("human_dependency_order", json_raw_ids_with_checkpoint checkpoint
      (fact_record_human_dependency_order fact))]
fun json_fact_record fact =
  json_fact_record_with_checkpoint (fn () => ()) fact

fun json_source_proof_with_checkpoint checkpoint proof = JSON.OBJECT
  [("owner", json_fact_id_with_checkpoint checkpoint
      (source_proof_owner proof)),
   ("document", json_document_with_checkpoint checkpoint
      (source_proof_document proof)),
   ("witnesses", JSON.ARRAY (checked_map checkpoint
      (json_witness_with_checkpoint checkpoint)
      (source_proof_witnesses proof)))]
fun json_source_proof proof =
  json_source_proof_with_checkpoint (fn () => ()) proof

fun json_observation_with_checkpoint checkpoint observation = JSON.OBJECT
  [("id", JSON.OBJECT
      [("canonical", JSON.STRING (observation_id_canonical
          (observation_id observation))),
       ("index", JSON.STRING (observation_id_index
          (observation_id observation)))]),
   ("document", json_document_with_checkpoint checkpoint
      (observation_document observation)),
   ("premises", JSON.ARRAY (checked_map checkpoint
      (json_fact_id_with_checkpoint checkpoint)
      (observation_premises observation))),
   ("witnesses", JSON.ARRAY (checked_map checkpoint
      (json_witness_with_checkpoint checkpoint)
      (observation_witnesses observation)))]
fun json_observation observation =
  json_observation_with_checkpoint (fn () => ()) observation

fun evidence_source_with_checkpoint checkpoint evidence =
  let
    val facts = evidence_facts evidence
    val documents = evidence_documents evidence
    val proofs = evidence_source_proofs evidence
    val observations = evidence_observations evidence
    val descriptor = evidence_compatibility evidence
    val _ = checkpoint ()
    fun delayed make = JSONPrinter.Delayed
      (fn () => JSONPrinter.Value (make ()))
    (* Eager materialization retains the old checked_map callback sequence.
       A streaming traversal constructs only one immutable record at a time. *)
    fun records make items = JSONPrinter.Array (fn () =>
      let
        val _ = checkpoint ()
        val remaining = ref items
        val ended = ref false
        fun next () = case !remaining of
            [] => if !ended then NONE else
              (ended := true; checkpoint (); NONE)
          | item :: rest =>
              let val value = make item
                  val _ = checkpoint ()
                  val _ = remaining := rest
              in SOME (JSONPrinter.Value value) end
      in next end)
  in
    JSONPrinter.Object
      [("schema", JSONPrinter.Value (JSON.STRING "hh-learning-evidence")),
       ("version", JSONPrinter.Value (json_int codec_version)),
       ("compatibility", delayed (fn () => JSON.OBJECT
         [("scope", json_scope_with_checkpoint checkpoint
            (compatibility_scope descriptor)),
          ("extractor", JSON.STRING
             (compatibility_extractor descriptor)),
          ("mode", JSON.BOOL (compatibility_mode descriptor)),
          ("witness", JSON.ARRAY (checked_map checkpoint
             (fn (name, answer) => JSON.OBJECT
               [("name", JSON.STRING name),
                ("answer", JSON.BOOL answer)])
             (compatibility_witness descriptor)))])),
       ("fact_count", delayed (fn () =>
          json_int (checked_length checkpoint facts))),
       ("facts", records (json_fact_record_with_checkpoint checkpoint) facts),
       ("document_count", delayed (fn () =>
          json_int (checked_length checkpoint documents))),
       ("documents", records
          (json_document_with_checkpoint checkpoint o document_record_id)
          documents),
       ("source_proof_count", delayed (fn () =>
          json_int (checked_length checkpoint proofs))),
       ("source_proofs", records
          (json_source_proof_with_checkpoint checkpoint) proofs),
       ("observation_count", delayed (fn () =>
          json_int (checked_length checkpoint observations))),
       ("observations", records
          (json_observation_with_checkpoint checkpoint) observations)]
  end

fun evidence_json_with_checkpoint checkpoint evidence =
  JSONPrinter.source_value (evidence_source_with_checkpoint checkpoint evidence)

fun evidence_json evidence =
  evidence_json_with_checkpoint (fn () => ()) evidence

fun inspect_evidence checkpoint evidence =
  let
    fun inspect_id id =
      (List.app (fn _ => checkpoint ())
         (revision_scope_entries_with_checkpoint checkpoint
           (fact_id_scope id));
       checkpoint ())
    fun inspect_variant variant =
      (Option.app inspect_id (subject_fact_id
         (feature_variant_subject variant));
       List.app (fn _ => checkpoint ()) (feature_variant_witness variant);
       checkpoint ())
    fun inspect_document document =
      (inspect_variant (document_variant document);
       List.app (fn _ => checkpoint ()) (document_features document);
       checkpoint ())
    fun inspect_dependency dependency =
      (List.app (fn _ => checkpoint ()) (dependency_raw_ids dependency);
       List.app inspect_id (dependency_resolved dependency);
       List.app (fn _ => checkpoint ()) (dependency_unresolved dependency);
       checkpoint ())
    fun inspect_witness witness =
      (inspect_dependency (source_witness_evidence witness);
       List.app (fn _ => checkpoint ()) (source_witness_audit witness);
       checkpoint ())
    fun inspect_fact fact =
      (inspect_id (fact_record_id fact);
       inspect_variant (fact_record_variant fact);
       List.app (fn _ => checkpoint ()) (fact_record_aliases fact);
       List.app (fn _ => checkpoint ())
         (fact_record_human_dependency_order fact);
       checkpoint ())
    fun inspect_proof proof =
      (inspect_id (source_proof_owner proof);
       inspect_document (source_proof_document proof);
       List.app inspect_witness (source_proof_witnesses proof);
       checkpoint ())
    fun inspect_observation observation =
      (inspect_document (observation_document observation);
       List.app inspect_id (observation_premises observation);
       List.app inspect_witness (observation_witnesses observation);
       checkpoint ())
  in
    List.app (fn _ => checkpoint ())
      (revision_scope_entries_with_checkpoint checkpoint
        (compatibility_scope (evidence_compatibility evidence)));
    List.app (fn _ => checkpoint ())
      (compatibility_witness (evidence_compatibility evidence));
    List.app inspect_fact (evidence_facts evidence);
    List.app (inspect_document o document_record_id)
      (evidence_documents evidence);
    List.app inspect_proof (evidence_source_proofs evidence);
    List.app inspect_observation (evidence_observations evidence)
  end

exception DataCallbackFailure of exn

fun encode_evidence_with_checkpoint checkpoint evidence =
  let
    fun checked () = checkpoint ()
      handle error => raise DataCallbackFailure error
    val _ = checked ()
    val json = evidence_json_with_checkpoint checked evidence
    val encoded = JSONPrinter.valueToStringWithCheckpoint checked json
  in encoded end
  handle DataCallbackFailure error => Exn.reraise error

(* Cursor ownership is explicit; callbacks keep their original exception. *)
fun evidence_cursor_with_checkpoint checkpoint evidence =
  let
    fun checked () = checkpoint ()
      handle error => raise DataCallbackFailure error
    val source = evidence_source_with_checkpoint checked evidence
    val cursor = JSONPrinter.cursor_with_checkpoint checked source
    fun next () = #next cursor ()
      handle DataCallbackFailure error => Exn.reraise error
  in {next = next, close = #close cursor} : JSONPrinter.cursor end
  handle DataCallbackFailure error => Exn.reraise error

fun evidence_encoded_size_with_checkpoint checkpoint evidence =
  let
    val cursor = evidence_cursor_with_checkpoint checkpoint evidence
    fun count total = case #next cursor () of
        NONE => total
      | SOME piece => count (total + IntInf.fromInt (String.size piece))
    val result = Exn.capture (fn () => count 0) ()
    val _ = #close cursor ()
  in Exn.release result end

fun encode_evidence evidence =
  encode_evidence_with_checkpoint (fn () => ()) evidence

fun fields_of expected (JSON.OBJECT fields) =
      let
        val names = map #1 fields
        val sorted = Listsort.sort String.compare names
        val wanted = Listsort.sort String.compare expected
      in
        if sorted = wanted then fields else
          raise ERR "decode_evidence" "missing, duplicate, or unknown field"
      end
  | fields_of _ _ = raise ERR "decode_evidence" "expected object"
fun field expected name value =
  case List.find (equal name o #1) (fields_of expected value) of
      SOME (_, result) => result
    | NONE => raise ERR "decode_evidence" ("missing field " ^ name)

fun fields_of_with_checkpoint checkpoint expected (JSON.OBJECT fields) =
      let
        val names = checked_map checkpoint #1 fields
        val sorted = checked_sort checkpoint
          (string_compare_with_checkpoint checkpoint) names
        val wanted = checked_sort checkpoint
          (string_compare_with_checkpoint checkpoint) expected
      in
        if string_list_equal_with_checkpoint checkpoint (sorted, wanted)
        then fields
        else raise ERR "decode_evidence"
          "missing, duplicate, or unknown field"
      end
  | fields_of_with_checkpoint _ _ _ =
      raise ERR "decode_evidence" "expected object"

fun field_with_checkpoint checkpoint expected name value =
  let
    fun find [] = NONE
      | find ((candidate, result) :: rest) =
          (checkpoint ();
           if string_equal_with_checkpoint checkpoint (name, candidate)
           then SOME result else find rest)
  in
    case find (fields_of_with_checkpoint checkpoint expected value) of
        SOME result => result
      | NONE => raise ERR "decode_evidence" ("missing field " ^ name)
  end

fun cfield checkpoint expected name value =
  field_with_checkpoint checkpoint expected name value

fun string value = JSONUtil.asString value
fun boolean value = JSONUtil.asBool value
fun integer value = JSONUtil.asInt value
fun array decoder value = JSONUtil.arrayMap decoder value
fun array_with_checkpoint checkpoint decoder value =
  case value of
      JSON.ARRAY values => checked_map checkpoint decoder values
    | _ => raise ERR "decode_evidence" "expected array"
fun string_array value = array string value
fun string_array_with_checkpoint checkpoint value =
  array_with_checkpoint checkpoint string value

fun inspect_json checkpoint value =
  let
    fun string text =
      let fun loop index =
        if index = String.size text then ()
        else (if index mod 1024 = 0 then checkpoint () else ();
              loop (index + 1))
      in loop 0 end
  in
    case value of
        JSON.OBJECT fields => checked_app checkpoint (fn (name, item) =>
          (string name; inspect_json checkpoint item)) fields
      | JSON.ARRAY values => checked_app checkpoint
          (inspect_json checkpoint) values
      | JSON.STRING text => string text
      | _ => checkpoint ()
  end

val raw_id_fields = ["name", "number"]
fun raw_id_of_json value =
  (string (field raw_id_fields "name" value),
   integer (field raw_id_fields "number" value))
fun raw_ids_of_json value = array raw_id_of_json value

val revision_fields = ["name", "hash", "parents"]
fun descriptor_of_json value : revision_descriptor =
  {name = string (field revision_fields "name" value),
   hash = string (field revision_fields "hash" value),
   parents = string_array (field revision_fields "parents" value)}
fun scope_of_json value = scope_of_nodes
  (map descriptor_node (array descriptor_of_json value))

fun validate_statement_scope_with_checkpoint checkpoint exact scope owners =
  let
    val RevisionScope {nodes, ...} = scope
    val owners' = sort_unique_with_checkpoint checkpoint
      (string_compare_with_checkpoint checkpoint) owners
    fun exists name values = List.exists (fn item =>
      (checkpoint (); string_equal_with_checkpoint checkpoint (name, item)))
      values
    fun find_node name = List.find (fn node =>
      (checkpoint ();
       string_equal_with_checkpoint checkpoint (name, node_name node))) nodes
    fun visit seen name =
      if exists name seen then seen
      else case find_node name of
          NONE => raise ERR "decode_evidence"
            ("statement owner absent from revision scope: " ^ name)
        | SOME node => List.foldl (fn (parent, acc) =>
            (checkpoint (); visit acc parent)) (name :: seen)
            (node_parents node)
    val reached = sort_unique_with_checkpoint checkpoint
      (string_compare_with_checkpoint checkpoint)
      (List.foldl (fn (owner, seen) =>
         (checkpoint (); visit seen owner)) [] owners')
    val available = sort_unique_with_checkpoint checkpoint
      (string_compare_with_checkpoint checkpoint)
      (List.map (fn node => (checkpoint (); node_name node)) nodes)
  in
    if exact andalso not (string_list_equal_with_checkpoint checkpoint
        (reached, available)) then
      raise ERR "decode_evidence" "local statement has excess revision scope"
    else checkpoint ()
  end

fun validate_statement_scope exact scope owners =
  validate_statement_scope_with_checkpoint (fn () => ()) exact scope owners

fun owner_of_qualified_with_checkpoint checkpoint name =
  let
    val marker = "Theory."
    val marker_size = String.size marker
    val size = String.size name
    fun matches index offset =
      if offset = marker_size then true
      else
        (if offset mod string_work_quantum = 0 then checkpoint () else ();
         String.sub (name, index + offset) = String.sub (marker, offset) andalso
         matches index (offset + 1))
    fun seek index =
      if index + marker_size > size then NONE
      else
        (if index mod string_work_quantum = 0 then checkpoint () else ();
         if matches index 0 then
           SOME (substring_with_checkpoint checkpoint name 0 index)
         else seek (index + 1))
  in
    checkpoint ();
    case seek 0 of SOME owner => owner
      | NONE => raise ERR "decode_evidence" "invalid qualified fact name"
  end

fun owner_of_qualified name =
  owner_of_qualified_with_checkpoint (fn () => ()) name

fun historical_fact_with_checkpoint checkpoint
      {kind, name, statement, scope} =
  let
    val _ = checkpoint ()
    val owners = validate_structural_goal_with_checkpoint checkpoint statement
    val result = case (kind, name) of
        (SavedSubject, SOME qualified) =>
          let
            val owner = owner_of_qualified_with_checkpoint checkpoint qualified
            val _ = validate_statement_scope_with_checkpoint checkpoint false
              scope owners
            val closure = case scope of RevisionScope {nodes, ...} =>
              List.map (fn node => (checkpoint (); node_descriptor node)) nodes
            val revision = theory_revision_with_checkpoint checkpoint
              {owner = owner, closure = closure}
            val canonical = canonical_sequence_with_checkpoint checkpoint
              "hh-saved-fact-id-v1"
              [qualified, theory_revision_canonical revision]
          in FactId {kind = kind, name = name, statement = statement,
            scope = scope, canonical = canonical,
            index = sha1_text_with_checkpoint checkpoint canonical}
          end
      | (LocalSubject, NONE) =>
          let
            val _ = validate_statement_scope_with_checkpoint checkpoint true
              scope owners
            val canonical = canonical_sequence_with_checkpoint checkpoint
              "hh-local-fact-id-v1"
              [statement, revision_scope_canonical scope]
          in FactId {kind = kind, name = name, statement = statement,
            scope = scope, canonical = canonical,
            index = sha1_text_with_checkpoint checkpoint canonical}
          end
      | _ => raise ERR "decode_evidence" "invalid fact kind/name shape"
    val _ = checkpoint ()
  in result end

fun historical_fact fields =
  historical_fact_with_checkpoint (fn () => ()) fields

val fact_id_fields =
  ["kind", "name", "statement", "scope", "canonical", "index"]
fun fact_id_of_json value =
  let
    val kind = case string (field fact_id_fields "kind" value) of
        "saved" => SavedSubject | "local" => LocalSubject
      | _ => raise ERR "decode_evidence" "unknown fact kind"
    val name = case field fact_id_fields "name" value of
        JSON.NULL => NONE | item => SOME (string item)
    val fact = historical_fact
      {kind = kind, name = name,
       statement = string (field fact_id_fields "statement" value),
       scope = scope_of_json (field fact_id_fields "scope" value)}
  in
    if fact_id_canonical fact = string
         (field fact_id_fields "canonical" value) andalso
       fact_id_index fact = string (field fact_id_fields "index" value)
    then fact else raise ERR "decode_evidence" "inconsistent fact identity"
  end

val goal_id_fields = ["statement", "scope", "canonical", "index"]
fun goal_id_of_json value =
  let
    val statement = string (field goal_id_fields "statement" value)
    val scope = scope_of_json (field goal_id_fields "scope" value)
    val owners = validate_structural_goal statement
    val _ = validate_statement_scope true scope owners
    val canonical = canonical_sequence "hh-local-goal-id-v1"
      [statement, revision_scope_canonical scope]
    val goal = GoalId {statement = statement, scope = scope,
      canonical = canonical, index = sha1_text canonical}
  in
    if canonical = string (field goal_id_fields "canonical" value) andalso
       goal_id_index goal = string (field goal_id_fields "index" value)
    then goal else raise ERR "decode_evidence" "inconsistent goal identity"
  end

val subject_fact_fields = ["tag", "fact"]
val subject_goal_fields = ["tag", "goal"]
fun subject_of_json value =
  case value of
      JSON.OBJECT fields =>
        (case List.find (equal "tag" o #1) fields of
             SOME (_, JSON.STRING "fact") => FactSubject
               (fact_id_of_json (field subject_fact_fields "fact" value))
           | SOME (_, JSON.STRING "goal") => GoalSubject
               (goal_id_of_json (field subject_goal_fields "goal" value))
           | _ => raise ERR "decode_evidence" "unknown subject tag")
    | _ => raise ERR "decode_evidence" "expected subject object"

val witness_answer_fields = ["name", "answer"]
fun witness_answer_of_json value =
  (string (field witness_answer_fields "name" value),
   boolean (field witness_answer_fields "answer" value))
val variant_fields =
  ["subject", "extractor", "mode", "input", "witness", "canonical",
   "index"]
fun variant_of_json value =
  let
    val variant = feature_variant
      {subject = subject_of_json (field variant_fields "subject" value),
       extractor = string (field variant_fields "extractor" value),
       mode = boolean (field variant_fields "mode" value),
       input = string (field variant_fields "input" value),
       witness = array witness_answer_of_json
         (field variant_fields "witness" value)}
  in
    if feature_variant_canonical variant = string
         (field variant_fields "canonical" value) andalso
       feature_variant_index variant = string
         (field variant_fields "index" value)
    then variant else
      raise ERR "decode_evidence" "inconsistent feature variant"
  end

val document_fields = ["variant", "features", "canonical", "index"]
fun document_of_json value =
  let
    val document = document_id
      {variant = variant_of_json (field document_fields "variant" value),
       features = string_array (field document_fields "features" value)}
  in
    if document_canonical document = string
         (field document_fields "canonical" value) andalso
       document_index document = string
         (field document_fields "index" value)
    then document else
      raise ERR "decode_evidence" "inconsistent document identity"
  end

val evidence_fields =
  ["source", "raw_ids", "original_count", "intact", "resolved",
   "unresolved"]
fun evidence_of_json value = dependency_evidence
  {source = (case string (field evidence_fields "source" value) of
       "kernel" => KernelDependencies | "supplied" => SuppliedPremises
     | _ => raise ERR "decode_evidence" "unknown dependency source"),
   raw_ids = raw_ids_of_json (field evidence_fields "raw_ids" value),
   original_count = integer (field evidence_fields "original_count" value),
   intact = boolean (field evidence_fields "intact" value),
   resolved = array fact_id_of_json (field evidence_fields "resolved" value),
   unresolved = raw_ids_of_json (field evidence_fields "unresolved" value)}

fun db_class_of_text "axiom" = AxiomClass
  | db_class_of_text "definition" = DefinitionClass
  | db_class_of_text "theorem" = TheoremClass
  | db_class_of_text _ = raise ERR "decode_evidence" "unknown DB class"
fun provenance_of_text "human" = HumanProof
  | provenance_of_text "hammer" = HammerSuccess
  | provenance_of_text _ =
      raise ERR "decode_evidence" "unknown provenance"
val source_witness_fields =
  ["source", "evidence", "db_class", "definition", "pure_logic",
   "admitted", "eligible", "provenance", "audit"]
fun source_witness_of_json value = source_witness
  {source = string (field source_witness_fields "source" value),
   evidence = evidence_of_json (field source_witness_fields "evidence" value),
   db_class = db_class_of_text
     (string (field source_witness_fields "db_class" value)),
   definition = boolean (field source_witness_fields "definition" value),
   pure_logic = boolean (field source_witness_fields "pure_logic" value),
   admitted = boolean (field source_witness_fields "admitted" value),
   eligible = boolean (field source_witness_fields "eligible" value),
   provenance = provenance_of_text
     (string (field source_witness_fields "provenance" value)),
   audit = string_array (field source_witness_fields "audit" value)}

val fact_record_fields =
  ["id", "aliases", "variant", "db_class", "definition", "pure_logic",
   "inventory_ordinal", "human_dependency_order"]
fun fact_record_of_json value = fact_record
  {id = fact_id_of_json (field fact_record_fields "id" value),
   aliases = string_array (field fact_record_fields "aliases" value),
   variant = variant_of_json (field fact_record_fields "variant" value),
   db_class = db_class_of_text
     (string (field fact_record_fields "db_class" value)),
   definition = boolean (field fact_record_fields "definition" value),
   pure_logic = boolean (field fact_record_fields "pure_logic" value),
   inventory_ordinal = integer
     (field fact_record_fields "inventory_ordinal" value),
   human_dependency_order = raw_ids_of_json
     (field fact_record_fields "human_dependency_order" value)}

val source_proof_fields = ["owner", "document", "witnesses"]
fun source_proof_of_json value =
  let
    val owner = fact_id_of_json (field source_proof_fields "owner" value)
    val document = document_of_json
      (field source_proof_fields "document" value)
    val witnesses = array source_witness_of_json
      (field source_proof_fields "witnesses" value)
  in
    case witnesses of
        [] => raise ERR "decode_evidence" "source proof has no witness"
      | witness :: rest => foldl (fn (item, proof) => replace_source_proof
          proof (source_proof {owner = owner, document = document,
            witness = item}))
          (source_proof {owner = owner, document = document,
             witness = witness}) rest
  end

val observation_id_fields = ["canonical", "index"]
val observation_fields = ["id", "document", "premises", "witnesses"]
fun observation_of_json value =
  let
    val observation = proof_observation
      {document = document_of_json
         (field observation_fields "document" value),
       premises = array fact_id_of_json
         (field observation_fields "premises" value),
       witnesses = array source_witness_of_json
         (field observation_fields "witnesses" value)}
    val encoded_id = field observation_fields "id" value
  in
    if observation_id_canonical (observation_id observation) = string
         (field observation_id_fields "canonical" encoded_id) andalso
       observation_id_index (observation_id observation) = string
         (field observation_id_fields "index" encoded_id)
    then observation else
      raise ERR "decode_evidence" "inconsistent observation identity"
  end

val compatibility_fields = ["scope", "extractor", "mode", "witness"]
fun compatibility_of_json value = compatibility
  {scope = scope_of_json (field compatibility_fields "scope" value),
   extractor = string (field compatibility_fields "extractor" value),
   mode = boolean (field compatibility_fields "mode" value),
   witness = array witness_answer_of_json
     (field compatibility_fields "witness" value)}

fun raw_id_of_json_with_checkpoint checkpoint value =
  (string (cfield checkpoint raw_id_fields "name" value),
   integer (cfield checkpoint raw_id_fields "number" value))

fun raw_ids_of_json_with_checkpoint checkpoint value =
  array_with_checkpoint checkpoint
    (raw_id_of_json_with_checkpoint checkpoint) value

fun witness_answer_of_json_with_checkpoint checkpoint value =
  (string (cfield checkpoint witness_answer_fields
     "name" value),
   boolean (cfield checkpoint witness_answer_fields
     "answer" value))

fun descriptor_of_json_with_checkpoint checkpoint value :
      revision_descriptor =
  {name = string (cfield checkpoint revision_fields
     "name" value),
   hash = string (cfield checkpoint revision_fields
     "hash" value),
   parents = string_array_with_checkpoint checkpoint
     (cfield checkpoint revision_fields "parents" value)}

(* Reuse only exactly equal, already validated component fields. The maps
   belong to one artifact decoder, never to a global/context cache. Retain
   only component trees; the whole row and its input text are not retained. *)
fun json_equal_with_checkpoint checkpoint (left, right) =
  let
    fun pairs compare ([], []) = (checkpoint (); true)
      | pairs compare (x :: xs, y :: ys) =
          (checkpoint (); compare (x, y) andalso pairs compare (xs, ys))
      | pairs _ _ = (checkpoint (); false)
    fun same pair = json_equal_with_checkpoint checkpoint pair
    fun field_pair ((a, x), (b, y)) =
      string_equal_with_checkpoint checkpoint (a, b) andalso same (x, y)
    val _ = checkpoint ()
  in
    case (left, right) of
        (JSON.STRING a, JSON.STRING b) =>
          string_equal_with_checkpoint checkpoint (a, b)
      | (JSON.INT a, JSON.INT b) => a = b
      | (JSON.BOOL a, JSON.BOOL b) => a = b
      | (JSON.NULL, JSON.NULL) => true
      | (JSON.ARRAY a, JSON.ARRAY b) => pairs same (a, b)
      | (JSON.OBJECT a, JSON.OBJECT b) => pairs field_pair (a, b)
      | _ => false
  end

type json_decoders =
  {fact_id : JSON.value -> fact_id,
   document : JSON.value -> document_id,
   source_witness : JSON.value -> source_witness,
   fact_record : JSON.value -> fact_record,
   source_proof : JSON.value -> source_proof,
   observation : JSON.value -> proof_observation,
   compatibility : JSON.value -> compatibility}

fun prepare_json_decoders () =
  let
    val active_checkpoint = ref (fn () => ())
    fun compare pair = string_compare_with_checkpoint
      (fn () => (!active_checkpoint) ()) pair
    val facts = ref (Redblackmap.mkDict compare)
    val variants = ref (Redblackmap.mkDict compare)
    val documents = ref (Redblackmap.mkDict compare)
    fun memo checkpoint cache fields decode value =
      let
        (* cfield rejects malformed outer fields even on warm-cache hits. *)
        val canonical = string (cfield checkpoint fields "canonical" value)
        val bucket = case Redblackmap.peek (!cache, canonical) of
            SOME entries => entries | NONE => []
        fun find [] = NONE
          | find ((original, decoded) :: rest) =
              if json_equal_with_checkpoint checkpoint (value, original)
              then SOME decoded else find rest
      in
        case find bucket of
            SOME decoded => (checkpoint (); decoded)
          | NONE =>
              let
                val decoded = decode value
                val _ = checkpoint ()
                val updated = Redblackmap.insert (!cache, canonical,
                  (value, decoded) :: bucket)
                val _ = checkpoint ()
                val _ = cache := updated
              in decoded end
      end
    fun scope_of_json_with_checkpoint checkpoint value =
      scope_of_nodes_with_checkpoint checkpoint
        (bounded_map checkpoint (descriptor_node_with_checkpoint checkpoint)
          (array_with_checkpoint checkpoint
            (descriptor_of_json_with_checkpoint checkpoint) value))

    fun fact_id_uncached checkpoint value =
      let
        val _ = checkpoint ()
        val kind = case string (cfield checkpoint
          fact_id_fields "kind" value) of
            "saved" => SavedSubject | "local" => LocalSubject
          | _ => raise ERR "decode_evidence" "unknown fact kind"
        val name = case cfield checkpoint fact_id_fields "name" value of
            JSON.NULL => NONE | item => SOME (string item)
        val fact = historical_fact_with_checkpoint checkpoint
          {kind = kind, name = name,
           statement = string (cfield checkpoint
             fact_id_fields "statement" value),
           scope = scope_of_json_with_checkpoint checkpoint
             (cfield checkpoint fact_id_fields "scope" value)}
        val _ = checkpoint ()
      in
        if string_equal_with_checkpoint checkpoint
             (fact_id_canonical fact,
              string (cfield checkpoint
                fact_id_fields "canonical" value)) andalso
           string_equal_with_checkpoint checkpoint
             (fact_id_index fact,
              string (cfield checkpoint fact_id_fields "index" value))
        then fact else raise ERR "decode_evidence" "inconsistent fact identity"
      end

    fun fact_id_of_json_with_checkpoint checkpoint value =
      memo checkpoint facts fact_id_fields
        (fact_id_uncached checkpoint) value

    fun goal_id_of_json_with_checkpoint checkpoint value =
      let
        val statement = string (cfield checkpoint
          goal_id_fields "statement" value)
        val scope = scope_of_json_with_checkpoint checkpoint
          (cfield checkpoint goal_id_fields "scope" value)
        val _ = checkpoint ()
        val owners = validate_structural_goal_with_checkpoint checkpoint
          statement
        val _ = validate_statement_scope_with_checkpoint checkpoint true
          scope owners
        val canonical = canonical_sequence_with_checkpoint checkpoint
          "hh-local-goal-id-v1" [statement, revision_scope_canonical scope]
        val goal = GoalId {statement = statement, scope = scope,
          canonical = canonical,
          index = sha1_text_with_checkpoint checkpoint canonical}
      in
        if string_equal_with_checkpoint checkpoint
             (canonical,
              string (cfield checkpoint
                goal_id_fields "canonical" value)) andalso
           string_equal_with_checkpoint checkpoint
             (goal_id_index goal,
              string (cfield checkpoint goal_id_fields "index" value))
        then goal else raise ERR "decode_evidence" "inconsistent goal identity"
      end

    fun subject_of_json_with_checkpoint checkpoint value =
      case value of
          JSON.OBJECT fields =>
            (checkpoint ();
             case List.find (equal "tag" o #1) fields of
                 SOME (_, JSON.STRING "fact") => FactSubject
                   (fact_id_of_json_with_checkpoint checkpoint
                     (cfield checkpoint subject_fact_fields "fact" value))
               | SOME (_, JSON.STRING "goal") => GoalSubject
                   (goal_id_of_json_with_checkpoint checkpoint
                     (cfield checkpoint subject_goal_fields "goal" value))
               | _ => raise ERR "decode_evidence" "unknown subject tag")
        | _ => raise ERR "decode_evidence" "expected subject object"

    fun variant_uncached checkpoint value =
      let
        val variant = feature_variant_with_checkpoint checkpoint
          {subject = subject_of_json_with_checkpoint checkpoint
             (cfield checkpoint variant_fields "subject" value),
           extractor = string (cfield checkpoint
             variant_fields "extractor" value),
           mode = boolean (cfield checkpoint variant_fields "mode" value),
           input = string (cfield checkpoint variant_fields "input" value),
           witness = array_with_checkpoint checkpoint
           (witness_answer_of_json_with_checkpoint checkpoint)
             (cfield checkpoint variant_fields "witness" value)}
      in
        if string_equal_with_checkpoint checkpoint
             (feature_variant_canonical variant,
              string (cfield checkpoint
                variant_fields "canonical" value)) andalso
           string_equal_with_checkpoint checkpoint
             (feature_variant_index variant,
              string (cfield checkpoint variant_fields "index" value))
        then variant else raise ERR "decode_evidence"
          "inconsistent feature variant"
      end

    fun variant_of_json_with_checkpoint checkpoint value =
      memo checkpoint variants variant_fields
        (variant_uncached checkpoint) value

    fun document_uncached checkpoint value =
      let
        val document = document_id_with_checkpoint checkpoint
          {variant = variant_of_json_with_checkpoint checkpoint
             (cfield checkpoint document_fields "variant" value),
           features = string_array_with_checkpoint checkpoint
             (cfield checkpoint document_fields "features" value)}
      in
        if string_equal_with_checkpoint checkpoint
             (document_canonical document,
              string (cfield checkpoint
                document_fields "canonical" value)) andalso
           string_equal_with_checkpoint checkpoint
             (document_index document,
              string (cfield checkpoint document_fields "index" value))
        then document else raise ERR "decode_evidence"
          "inconsistent document identity"
      end

    fun document_of_json_with_checkpoint checkpoint value =
      memo checkpoint documents document_fields
        (document_uncached checkpoint) value

    fun evidence_of_json_with_checkpoint checkpoint value =
      dependency_evidence_with_checkpoint checkpoint
        {source = (case string (cfield checkpoint
          evidence_fields "source" value) of
             "kernel" => KernelDependencies | "supplied" => SuppliedPremises
           | _ => raise ERR "decode_evidence" "unknown dependency source"),
         raw_ids = raw_ids_of_json_with_checkpoint checkpoint
           (cfield checkpoint evidence_fields "raw_ids" value),
         original_count = integer
           (cfield checkpoint evidence_fields "original_count" value),
         intact = boolean (cfield checkpoint evidence_fields "intact" value),
         resolved = array_with_checkpoint checkpoint
           (fact_id_of_json_with_checkpoint checkpoint)
           (cfield checkpoint evidence_fields "resolved" value),
         unresolved = raw_ids_of_json_with_checkpoint checkpoint
           (cfield checkpoint evidence_fields "unresolved" value)}

    fun source_witness_of_json_with_checkpoint checkpoint value =
      source_witness_with_checkpoint checkpoint
        {source = string (cfield checkpoint
          source_witness_fields "source" value),
         evidence = evidence_of_json_with_checkpoint checkpoint
           (cfield checkpoint source_witness_fields "evidence" value),
         db_class = db_class_of_text
           (string (cfield checkpoint source_witness_fields "db_class" value)),
         definition = boolean
           (cfield checkpoint source_witness_fields "definition" value),
         pure_logic = boolean
           (cfield checkpoint source_witness_fields "pure_logic" value),
         admitted = boolean
           (cfield checkpoint source_witness_fields "admitted" value),
         eligible = boolean
           (cfield checkpoint source_witness_fields "eligible" value),
         provenance = provenance_of_text
           (string (cfield checkpoint
             source_witness_fields "provenance" value)),
         audit = string_array_with_checkpoint checkpoint
           (cfield checkpoint source_witness_fields "audit" value)}

    fun fact_record_of_json_with_checkpoint checkpoint value =
      fact_record_with_checkpoint checkpoint
        {id = fact_id_of_json_with_checkpoint checkpoint
           (cfield checkpoint fact_record_fields "id" value),
         aliases = string_array_with_checkpoint checkpoint
           (cfield checkpoint fact_record_fields "aliases" value),
         variant = variant_of_json_with_checkpoint checkpoint
           (cfield checkpoint fact_record_fields "variant" value),
         db_class = db_class_of_text
           (string (cfield checkpoint fact_record_fields "db_class" value)),
         definition = boolean
           (cfield checkpoint fact_record_fields "definition" value),
         pure_logic = boolean
           (cfield checkpoint fact_record_fields "pure_logic" value),
         inventory_ordinal = integer
           (cfield checkpoint fact_record_fields "inventory_ordinal" value),
         human_dependency_order = raw_ids_of_json_with_checkpoint checkpoint
           (cfield checkpoint
             fact_record_fields "human_dependency_order" value)}

    fun source_proof_of_json_with_checkpoint checkpoint value =
      let
        val owner = fact_id_of_json_with_checkpoint checkpoint
          (cfield checkpoint source_proof_fields "owner" value)
        val document = document_of_json_with_checkpoint checkpoint
          (cfield checkpoint source_proof_fields "document" value)
        val witnesses = array_with_checkpoint checkpoint
          (source_witness_of_json_with_checkpoint checkpoint)
          (cfield checkpoint source_proof_fields "witnesses" value)
        fun merge (item, proof) =
          let val result = replace_source_proof_with_checkpoint checkpoint proof
                (source_proof_with_checkpoint checkpoint
                  {owner = owner, document = document, witness = item})
              val _ = checkpoint ()
          in result end
      in
        case witnesses of
            [] => raise ERR "decode_evidence" "source proof has no witness"
          | witness :: rest => List.foldl merge
              (source_proof_with_checkpoint checkpoint
                {owner = owner, document = document, witness = witness}) rest
      end

    fun observation_of_json_with_checkpoint checkpoint value =
      let
        val observation = proof_observation_with_checkpoint checkpoint
          {document = document_of_json_with_checkpoint checkpoint
             (cfield checkpoint observation_fields "document" value),
           premises = array_with_checkpoint checkpoint
             (fact_id_of_json_with_checkpoint checkpoint)
             (cfield checkpoint observation_fields "premises" value),
           witnesses = array_with_checkpoint checkpoint
             (source_witness_of_json_with_checkpoint checkpoint)
             (cfield checkpoint observation_fields "witnesses" value)}
        val encoded_id = cfield checkpoint observation_fields "id" value
      in
        if string_compare_with_checkpoint checkpoint
             (observation_id_canonical (observation_id observation), string
               (cfield checkpoint observation_id_fields "canonical"
                 encoded_id)) = EQUAL
           andalso string_compare_with_checkpoint checkpoint
             (observation_id_index (observation_id observation), string
               (cfield checkpoint
                 observation_id_fields "index" encoded_id)) = EQUAL
        then observation else raise ERR "decode_evidence"
          "inconsistent observation identity"
      end

    fun compatibility_of_json_with_checkpoint checkpoint value =
      compatibility_with_checkpoint checkpoint
        {scope = scope_of_json_with_checkpoint checkpoint
           (cfield checkpoint compatibility_fields "scope" value),
         extractor = string
           (cfield checkpoint compatibility_fields "extractor" value),
         mode = boolean (cfield checkpoint compatibility_fields "mode" value),
         witness = array_with_checkpoint checkpoint
           (witness_answer_of_json_with_checkpoint checkpoint)
           (cfield checkpoint compatibility_fields "witness" value)}
  in fn checkpoint =>
    (active_checkpoint := checkpoint;
     {fact_id = fact_id_of_json_with_checkpoint checkpoint,
     document = document_of_json_with_checkpoint checkpoint,
     source_witness = source_witness_of_json_with_checkpoint checkpoint,
     fact_record = fact_record_of_json_with_checkpoint checkpoint,
     source_proof = source_proof_of_json_with_checkpoint checkpoint,
     observation = observation_of_json_with_checkpoint checkpoint,
     compatibility = compatibility_of_json_with_checkpoint checkpoint} :
      json_decoders)
  end

fun fact_id_of_json_with_checkpoint checkpoint value =
  #fact_id (prepare_json_decoders () checkpoint) value

fun document_of_json_with_checkpoint checkpoint value =
  #document (prepare_json_decoders () checkpoint) value

fun source_witness_of_json_with_checkpoint checkpoint value =
  #source_witness (prepare_json_decoders () checkpoint) value

fun fact_record_of_json_with_checkpoint checkpoint value =
  #fact_record (prepare_json_decoders () checkpoint) value

fun source_proof_of_json_with_checkpoint checkpoint value =
  #source_proof (prepare_json_decoders () checkpoint) value

fun observation_of_json_with_checkpoint checkpoint value =
  #observation (prepare_json_decoders () checkpoint) value

fun compatibility_of_json_with_checkpoint checkpoint value =
  #compatibility (prepare_json_decoders () checkpoint) value

val top_fields =
  ["schema", "version", "compatibility", "fact_count", "facts",
   "document_count", "documents", "source_proof_count", "source_proofs",
   "observation_count", "observations"]
fun decode_value_using_with_checkpoint decoders checkpoint value =
  let
    val components : json_decoders = decoders checkpoint
    val _ = inspect_json checkpoint value
    val schema = string (cfield checkpoint top_fields "schema" value)
    val version = integer (cfield checkpoint top_fields "version" value)
    val _ = if schema = "hh-learning-evidence" then () else
      raise ERR "decode_evidence" "unsupported evidence schema"
    val _ = if version = codec_version then () else
      raise ERR "decode_evidence"
        ("unsupported evidence version " ^ Int.toString version)
    fun checked_array decoder encoded =
      case encoded of
          JSON.ARRAY values => checked_map checkpoint decoder values
        | _ => raise ERR "decode_evidence" "expected array"
    val facts = checked_array
      (#fact_record components)
      (cfield checkpoint top_fields "facts" value)
    val documents = checked_array
      (document_record o #document components)
      (cfield checkpoint top_fields "documents" value)
    val proofs = checked_array
      (#source_proof components)
      (cfield checkpoint top_fields "source_proofs" value)
    val observations = checked_array
      (#observation components)
      (cfield checkpoint top_fields "observations" value)
    fun check_count label expected actual =
      if expected = actual then () else
        raise ERR "decode_evidence" (label ^ " length mismatch")
    val _ = check_count "fact"
      (integer (cfield checkpoint top_fields "fact_count" value))
      (checked_length checkpoint facts)
    val _ = check_count "document"
      (integer (cfield checkpoint top_fields "document_count" value))
      (checked_length checkpoint documents)
    val _ = check_count "source proof"
      (integer (cfield checkpoint top_fields "source_proof_count" value))
      (checked_length checkpoint proofs)
    val _ = check_count "observation"
      (integer (cfield checkpoint top_fields "observation_count" value))
      (checked_length checkpoint observations)
  in
    evidence_set_with_checkpoint checkpoint
      {compatibility = #compatibility components
         (cfield checkpoint top_fields "compatibility" value),
       facts = facts, documents = documents, source_proofs = proofs,
       observations = observations}
  end

fun decode_value_with_checkpoint checkpoint value =
  decode_value_using_with_checkpoint (prepare_json_decoders ())
    checkpoint value

fun decode_value value = decode_value_with_checkpoint (fn () => ()) value

fun decode_evidence_using_with_checkpoint decoders checkpoint text =
  let
    fun checked () = checkpoint ()
      handle error => raise DataCallbackFailure error
    val _ = checked ()
    val source = JSONParser.openString text
    val parsed = Exn.capture (JSONParser.parseWithCheckpoint checked) source
    val _ = JSONParser.close source
    val value = case parsed of Exn.Res result => result
      | Exn.Exn error => Exn.reraise error
    val evidence = decode_value_using_with_checkpoint decoders checked value
    (* Requiring our deterministic byte representation also rejects trailing
       JSON values/comments and duplicate/reordered fields accepted by the
       permissive shared parser. *)
    val _ = if string_equal_with_checkpoint checked
      (encode_evidence_with_checkpoint checked evidence, text) then () else
      raise ERR "decode_evidence" "noncanonical or trailing input"
  in
    evidence
  end
  handle DataCallbackFailure error => Exn.reraise error
       | HOL_ERR error => raise HOL_ERR error
       | error => if Exn.is_interrupt error then raise error
                  else raise ERR "decode_evidence"
                    "malformed evidence encoding"

fun prepare_evidence_decoder_with_checkpoint checkpoint =
  decode_evidence_using_with_checkpoint (prepare_json_decoders ()) checkpoint

fun decode_evidence_with_checkpoint checkpoint text =
  prepare_evidence_decoder_with_checkpoint checkpoint text

fun decode_evidence text =
  decode_evidence_with_checkpoint (fn () => ()) text

val retained_snapshot_codec_version = 1

fun snapshot_documents evidence =
  sort_unique document_record_compare
    (List.concat (map evidence_documents evidence))

fun json_document_ref document =
  JSON.STRING (document_canonical document)

fun json_snapshot_source_proof proof = JSON.OBJECT
  [("owner", json_fact_id (source_proof_owner proof)),
   ("document", json_document_ref (source_proof_document proof)),
   ("witnesses", JSON.ARRAY
      (map json_witness (source_proof_witnesses proof)))]

fun json_snapshot_observation observation = JSON.OBJECT
  [("id", JSON.OBJECT
      [("canonical", JSON.STRING (observation_id_canonical
          (observation_id observation))),
       ("index", JSON.STRING (observation_id_index
          (observation_id observation)))]),
   ("document", json_document_ref (observation_document observation)),
   ("premises", JSON.ARRAY (map json_fact_id
      (observation_premises observation))),
   ("witnesses", JSON.ARRAY (map json_witness
      (observation_witnesses observation)))]

fun json_snapshot_bucket bucket = JSON.OBJECT
  [("compatibility", JSON.OBJECT
      [("scope", json_scope
          (compatibility_scope (evidence_compatibility bucket))),
       ("extractor", JSON.STRING
          (compatibility_extractor (evidence_compatibility bucket))),
       ("mode", JSON.BOOL
          (compatibility_mode (evidence_compatibility bucket))),
       ("witness", JSON.ARRAY (map (fn (name, answer) => JSON.OBJECT
          [("name", JSON.STRING name), ("answer", JSON.BOOL answer)])
          (compatibility_witness (evidence_compatibility bucket))))]),
   ("fact_count", json_int (length (evidence_facts bucket))),
   ("facts", JSON.ARRAY (map json_fact_record (evidence_facts bucket))),
   ("document_count", json_int (length (evidence_documents bucket))),
   ("documents", JSON.ARRAY (map
      (json_document_ref o document_record_id)
      (evidence_documents bucket))),
   ("source_proof_count", json_int
      (length (evidence_source_proofs bucket))),
   ("source_proofs", JSON.ARRAY (map json_snapshot_source_proof
      (evidence_source_proofs bucket))),
   ("observation_count", json_int
      (length (evidence_observations bucket))),
   ("observations", JSON.ARRAY (map json_snapshot_observation
      (evidence_observations bucket)))]

fun encode_retained_snapshot evidence =
  let
    val buckets = Listsort.sort (fn (left, right) => compatibility_compare
      (evidence_compatibility left, evidence_compatibility right)) evidence
    val documents = snapshot_documents buckets
  in
    JSONPrinter.valueToString (JSON.OBJECT
      [("schema", JSON.STRING "hh-learning-retained-snapshot"),
       ("version", json_int retained_snapshot_codec_version),
       ("document_count", json_int (length documents)),
       ("documents", JSON.ARRAY (map
          (json_document o document_record_id) documents)),
       ("bucket_count", json_int (length buckets)),
       ("buckets", JSON.ARRAY (map json_snapshot_bucket buckets))])
  end

fun snapshot_documents_with_checkpoint checkpoint evidence =
  checked_sort_unique checkpoint
    (document_record_compare_with_checkpoint checkpoint)
    (checked_concat checkpoint
      (checked_map checkpoint evidence_documents evidence))

fun json_document_ref_with_checkpoint checkpoint document =
  let
    val _ = checkpoint ()
    val result = JSON.STRING (document_canonical document)
    val _ = checkpoint ()
  in result end

fun json_snapshot_source_proof_with_checkpoint checkpoint proof =
  let
    val _ = checkpoint ()
    val result = JSON.OBJECT
      [("owner", json_fact_id_with_checkpoint checkpoint
          (source_proof_owner proof)),
       ("document", json_document_ref_with_checkpoint checkpoint
          (source_proof_document proof)),
       ("witnesses", JSON.ARRAY (checked_map checkpoint
          (json_witness_with_checkpoint checkpoint)
          (source_proof_witnesses proof)))]
    val _ = checkpoint ()
  in result end

fun json_snapshot_observation_with_checkpoint checkpoint observation =
  let
    val _ = checkpoint ()
    val result = JSON.OBJECT
      [("id", JSON.OBJECT
          [("canonical", JSON.STRING (observation_id_canonical
              (observation_id observation))),
           ("index", JSON.STRING (observation_id_index
              (observation_id observation)))]),
       ("document", json_document_ref_with_checkpoint checkpoint
          (observation_document observation)),
       ("premises", JSON.ARRAY (checked_map checkpoint
          (json_fact_id_with_checkpoint checkpoint)
          (observation_premises observation))),
       ("witnesses", JSON.ARRAY (checked_map checkpoint
          (json_witness_with_checkpoint checkpoint)
          (observation_witnesses observation)))]
    val _ = checkpoint ()
  in result end

fun json_snapshot_bucket_with_checkpoint checkpoint bucket =
  let
    val _ = checkpoint ()
    val descriptor = evidence_compatibility bucket
    val facts = evidence_facts bucket
    val documents = evidence_documents bucket
    val proofs = evidence_source_proofs bucket
    val observations = evidence_observations bucket
    val result = JSON.OBJECT
      [("compatibility", JSON.OBJECT
          [("scope", json_scope_with_checkpoint checkpoint
              (compatibility_scope descriptor)),
           ("extractor", JSON.STRING (compatibility_extractor descriptor)),
           ("mode", JSON.BOOL (compatibility_mode descriptor)),
           ("witness", JSON.ARRAY (checked_map checkpoint
              (fn (name, answer) =>
                (checkpoint ();
                 JSON.OBJECT [("name", JSON.STRING name),
                              ("answer", JSON.BOOL answer)]))
              (compatibility_witness descriptor)))]),
       ("fact_count", json_int (checked_length checkpoint facts)),
       ("facts", JSON.ARRAY (checked_map checkpoint
          (json_fact_record_with_checkpoint checkpoint) facts)),
       ("document_count", json_int (checked_length checkpoint documents)),
       ("documents", JSON.ARRAY (checked_map checkpoint
          (json_document_ref_with_checkpoint checkpoint o document_record_id)
          documents)),
       ("source_proof_count", json_int (checked_length checkpoint proofs)),
       ("source_proofs", JSON.ARRAY (checked_map checkpoint
          (json_snapshot_source_proof_with_checkpoint checkpoint) proofs)),
       ("observation_count", json_int
          (checked_length checkpoint observations)),
       ("observations", JSON.ARRAY (checked_map checkpoint
          (json_snapshot_observation_with_checkpoint checkpoint)
          observations))]
    val _ = checkpoint ()
  in result end

fun encode_retained_snapshot_with_checkpoint checkpoint evidence =
  let
    val _ = checkpoint ()
    val buckets = checked_sort checkpoint
      (fn (left, right) => compatibility_compare_with_checkpoint checkpoint
        (evidence_compatibility left, evidence_compatibility right)) evidence
    val documents = snapshot_documents_with_checkpoint checkpoint buckets
    val value = JSON.OBJECT
      [("schema", JSON.STRING "hh-learning-retained-snapshot"),
       ("version", json_int retained_snapshot_codec_version),
       ("document_count", json_int (checked_length checkpoint documents)),
       ("documents", JSON.ARRAY (checked_map checkpoint
          (json_document_with_checkpoint checkpoint o document_record_id)
          documents)),
       ("bucket_count", json_int (checked_length checkpoint buckets)),
       ("buckets", JSON.ARRAY (checked_map checkpoint
          (json_snapshot_bucket_with_checkpoint checkpoint) buckets))]
    val result = JSONPrinter.valueToStringWithCheckpoint checkpoint value
    val _ = checkpoint ()
  in result end

val snapshot_source_proof_fields = ["owner", "document", "witnesses"]
val snapshot_observation_fields =
  ["id", "document", "premises", "witnesses"]
val snapshot_bucket_fields =
  ["compatibility", "fact_count", "facts", "document_count", "documents",
   "source_proof_count", "source_proofs", "observation_count",
   "observations"]
val retained_snapshot_fields =
  ["schema", "version", "document_count", "documents", "bucket_count",
   "buckets"]

fun decode_retained_snapshot_value_with_checkpoint checkpoint value =
  let
    val _ = checkpoint ()
    val schema = string
      (cfield checkpoint retained_snapshot_fields "schema" value)
    val version = integer
      (cfield checkpoint retained_snapshot_fields "version" value)
    val _ = if schema = "hh-learning-retained-snapshot" then () else
      raise ERR "decode_retained_snapshot" "unsupported snapshot schema"
    val _ = if version = retained_snapshot_codec_version then () else
      raise ERR "decode_retained_snapshot"
        ("unsupported snapshot version " ^ Int.toString version)
    val documents = array_with_checkpoint checkpoint
      (document_record o document_of_json_with_checkpoint checkpoint)
      (cfield checkpoint retained_snapshot_fields "documents" value)
    val _ = if integer
      (cfield checkpoint retained_snapshot_fields "document_count"
      value) = checked_length checkpoint documents then () else
      raise ERR "decode_retained_snapshot" "document length mismatch"
    val document_table = List.foldl (fn (document, table) =>
      (checkpoint ();
       Redblackmap.insert (table,
         document_canonical (document_record_id document), document)))
      (Redblackmap.mkDict (string_compare_with_checkpoint checkpoint))
      documents
    fun find_document canonical =
      case Redblackmap.peek (document_table, canonical) of
          SOME document => document
        | NONE => raise ERR "decode_retained_snapshot"
            "unknown document reference"
    fun document_ref encoded = find_document (string encoded)
    fun proof_of_json encoded =
      let
        val owner = fact_id_of_json_with_checkpoint checkpoint
          (cfield checkpoint snapshot_source_proof_fields "owner" encoded)
        val document = document_record_id (document_ref
          (cfield checkpoint snapshot_source_proof_fields "document" encoded))
        val witnesses = array_with_checkpoint checkpoint
          (source_witness_of_json_with_checkpoint checkpoint)
          (cfield checkpoint snapshot_source_proof_fields "witnesses" encoded)
      in
        case witnesses of
            [] => raise ERR "decode_retained_snapshot"
              "source proof has no witness"
          | witness :: rest => List.foldl (fn (item, proof) =>
              (checkpoint ();
               replace_source_proof_with_checkpoint checkpoint proof
                 (source_proof_with_checkpoint checkpoint
                   {owner = owner, document = document, witness = item})))
              (source_proof_with_checkpoint checkpoint
                {owner = owner, document = document, witness = witness}) rest
      end
    fun observation_of_snapshot encoded =
      let
        val observation = proof_observation_with_checkpoint checkpoint
          {document = document_record_id (document_ref
             (cfield checkpoint snapshot_observation_fields "document"
               encoded)),
           premises = array_with_checkpoint checkpoint
             (fact_id_of_json_with_checkpoint checkpoint)
             (cfield checkpoint snapshot_observation_fields "premises" encoded),
           witnesses = array_with_checkpoint checkpoint
             (source_witness_of_json_with_checkpoint checkpoint)
             (cfield checkpoint snapshot_observation_fields "witnesses"
               encoded)}
        val encoded_id = cfield checkpoint snapshot_observation_fields
          "id" encoded
      in
        if string_compare_with_checkpoint checkpoint
             (observation_id_canonical (observation_id observation),
              string (cfield checkpoint observation_id_fields "canonical"
                encoded_id)) =
             EQUAL andalso string_compare_with_checkpoint checkpoint
             (observation_id_index (observation_id observation),
              string (cfield checkpoint observation_id_fields "index"
                encoded_id)) = EQUAL
        then (checkpoint (); observation)
        else raise ERR "decode_retained_snapshot"
          "inconsistent observation identity"
      end
    fun bucket_of_json encoded =
      let
        val facts = array_with_checkpoint checkpoint
          (fact_record_of_json_with_checkpoint checkpoint)
          (cfield checkpoint snapshot_bucket_fields "facts" encoded)
        val bucket_documents = array_with_checkpoint checkpoint document_ref
          (cfield checkpoint snapshot_bucket_fields "documents" encoded)
        val proofs = array_with_checkpoint checkpoint proof_of_json
          (cfield checkpoint snapshot_bucket_fields "source_proofs" encoded)
        val observations = array_with_checkpoint checkpoint
          observation_of_snapshot
          (cfield checkpoint snapshot_bucket_fields "observations" encoded)
        fun check_count name expected actual =
          if expected = actual then () else
            raise ERR "decode_retained_snapshot" (name ^ " length mismatch")
        val _ = check_count "fact"
          (integer (cfield checkpoint snapshot_bucket_fields "fact_count"
            encoded))
          (checked_length checkpoint facts)
        val _ = check_count "document"
          (integer (cfield checkpoint snapshot_bucket_fields "document_count"
            encoded))
          (checked_length checkpoint bucket_documents)
        val _ = check_count "source proof"
          (integer (cfield checkpoint snapshot_bucket_fields
            "source_proof_count" encoded))
          (checked_length checkpoint proofs)
        val _ = check_count "observation"
          (integer (cfield checkpoint snapshot_bucket_fields
            "observation_count" encoded))
          (checked_length checkpoint observations)
      in
        evidence_set_with_checkpoint checkpoint
          {compatibility = compatibility_of_json_with_checkpoint checkpoint
             (cfield checkpoint snapshot_bucket_fields "compatibility" encoded),
           facts = facts, documents = bucket_documents,
           source_proofs = proofs, observations = observations}
      end
    val buckets = array_with_checkpoint checkpoint bucket_of_json
      (cfield checkpoint retained_snapshot_fields "buckets" value)
    val _ = if integer
      (cfield checkpoint retained_snapshot_fields "bucket_count" value) =
      checked_length checkpoint buckets then () else
      raise ERR "decode_retained_snapshot"
        "bucket length mismatch"
    fun distinct [] = true
      | distinct [_] = true
      | distinct (left :: (rest as right :: _)) =
          compatibility_compare_with_checkpoint checkpoint
            (evidence_compatibility left, evidence_compatibility right) = LESS
          andalso distinct rest
    val _ = if distinct buckets then () else
      raise ERR "decode_retained_snapshot"
        "duplicate or unordered compatibility bucket"
    val retained = List.foldl (fn (bucket, history) =>
      (checkpoint ();
       merge_retained_with_checkpoint checkpoint history bucket)) [] buckets
    val _ = checkpoint ()
  in retained end

fun decode_retained_snapshot_value value =
  decode_retained_snapshot_value_with_checkpoint (fn () => ()) value

fun decode_retained_snapshot_with_checkpoint checkpoint text =
  let
    fun checked () = checkpoint ()
      handle error => raise DataCallbackFailure error
    val _ = checked ()
    val source = JSONParser.openString text
    val parsed = Exn.capture (JSONParser.parseWithCheckpoint checked) source
    val _ = JSONParser.close source
    val value = case parsed of Exn.Res result => result
      | Exn.Exn error => Exn.reraise error
    val _ = inspect_json checked value
    val evidence = decode_retained_snapshot_value_with_checkpoint checked value
    val _ = checked_app checked (inspect_evidence checked) evidence
    val _ = checked ()
    val _ = if string_equal_with_checkpoint checked
      (encode_retained_snapshot_with_checkpoint checked evidence, text)
      then () else
      raise ERR "decode_retained_snapshot" "noncanonical or trailing input"
    val _ = checked ()
  in evidence end
  handle DataCallbackFailure error => Exn.reraise error
       | HOL_ERR error => raise HOL_ERR error
       | error => if Exn.is_interrupt error then raise error
                  else raise ERR "decode_retained_snapshot"
                    "malformed retained snapshot encoding"

fun decode_retained_snapshot text =
  decode_retained_snapshot_with_checkpoint (fn () => ()) text

fun indexed_exact_match
      ({digest = left_digest, canonical = left_canonical},
       {digest = right_digest, canonical = right_canonical}) =
  left_digest = right_digest andalso left_canonical = right_canonical

fun valid_index SHA1_V1 {digest, canonical} = digest = sha1_text canonical

end
