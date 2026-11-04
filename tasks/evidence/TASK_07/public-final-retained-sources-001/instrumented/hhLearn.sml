structure hhLearn :> hhLearn =
struct

open HolKernel aiLib

val ERR = mk_HOL_ERR "hhLearn"

type constants =
  {init_val : real,
   pos_weight : real,
   def_val : real,
   tau : real,
   def_prior_weight : int,
   max_dependencies : int,
   log_base : real,
   unit_weight : real,
   steep_base : real,
   smooth_base : real,
   smooth_exponent : real,
   smooth_rank_factor : real,
   smooth_offset : real,
   scaled_avg_factor : real,
   nb_mesh_weight : real,
   knn_mesh_weight : real,
   chained_weight : real,
   proximity_weight : real,
   learner_weight : real,
   final_mepo_weight : real,
   final_mash_weight : real,
   max_proximity_facts : int,
   over_request_numerator : int,
   over_request_denominator : int,
   max_suggestions_factor : int,
   max_suggestions_extra : int}

(* Isabelle's learner and mesh constants are kept in one value.  Later tuning
   must replace this record as a whole rather than mixing parameter sets. *)
val default_constants : constants =
  {init_val = 30.0,
   pos_weight = 5.0,
   def_val = ~18.0,
   tau = 0.2,
   def_prior_weight = 1000,
   max_dependencies = 20,
   log_base = 2.0,
   unit_weight = 1.0,
   steep_base = 0.62,
   smooth_base = 1.3,
   smooth_exponent = 15.5,
   smooth_rank_factor = 0.2,
   smooth_offset = 15.0,
   scaled_avg_factor = 100000000.0,
   nb_mesh_weight = 0.5,
   knn_mesh_weight = 0.5,
   chained_weight = 0.9,
   proximity_weight = 0.4,
   learner_weight = 0.1,
   final_mepo_weight = 0.5,
   final_mash_weight = 0.5,
   max_proximity_facts = 100,
   over_request_numerator = 51,
   over_request_denominator = 50,
   max_suggestions_factor = 2,
   max_suggestions_extra = 25}

val training_policy_schema = "hhLearn.nb-policy.v1"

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
fun checked_app checkpoint function items =
  (checkpoint ();
   List.app (fn item => (function item; checkpoint ())) items
   before checkpoint ())
fun checked_all checkpoint predicate items =
  (checkpoint ();
   List.all (fn item =>
     let val result = predicate item val _ = checkpoint () in result end)
     items before checkpoint ())
fun checked_exists checkpoint predicate items =
  (checkpoint ();
   List.exists (fn item =>
     let val result = predicate item val _ = checkpoint () in result end)
     items before checkpoint ())
fun checked_filter checkpoint predicate items =
  (checkpoint ();
   List.filter (fn item =>
     let val result = predicate item val _ = checkpoint () in result end)
     items before checkpoint ())
fun checked_tabulate checkpoint count function =
  let fun loop index result =
        if index = count then checked_reverse checkpoint result
        else let val item = function index val _ = checkpoint ()
             in loop (index + 1) (item :: result) end
  in loop 0 [] end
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
fun checked_zip checkpoint pair =
  let
    val _ = checkpoint ()
    fun zip ([], []) = []
      | zip (left :: lefts, right :: rights) =
          (checkpoint (); (left, right) :: zip (lefts, rights))
      | zip _ = raise ERR "checked_zip" "length mismatch"
    val result = zip pair
    val _ = checkpoint ()
  in result end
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
fun checked_unique checkpoint compare values =
  let fun collect [] = []
        | collect [item] = (checkpoint (); [item])
        | collect (left :: (rest as right :: _)) =
            (checkpoint ();
             if compare (left, right) = EQUAL then collect rest
             else left :: collect rest)
    val _ = checkpoint ()
    val result = collect (checked_sort checkpoint compare values)
    val _ = checkpoint ()
  in result end
fun checked_vector checkpoint values =
  let
    val _ = checkpoint ()
    val count = checked_foldl checkpoint (fn (_, total) => total + 1) 0 values
    val remaining = ref values
    val result = Vector.tabulate (count, fn _ =>
      case !remaining of
          [] => raise ERR "checked_vector" "internal length mismatch"
        | item :: rest =>
            (remaining := rest; checkpoint (); item))
    val _ = checkpoint ()
  in result end
fun checked_array_vector checkpoint source =
  Vector.tabulate (Array.length source, fn index =>
    let val item = Array.sub (source, index) val _ = checkpoint ()
    in item end)
fun checked_dict_items checkpoint compare table = checked_sort checkpoint
  (fn ((left, _), (right, _)) => compare (left, right))
  (Redblackmap.foldl (fn (key, value, result) =>
    (checkpoint (); (key, value) :: result)) [] table)

fun framed text = Int.toString (size text) ^ ":" ^ text

fun real_identity value = Real.fmt (StringCvt.GEN (SOME 17)) value

fun constants_identity (constants : constants) =
  String.concat (map framed
    ["hhLearn.constants.v1",
     real_identity (#init_val constants),
     real_identity (#pos_weight constants),
     real_identity (#def_val constants),
     real_identity (#tau constants),
     Int.toString (#def_prior_weight constants),
     Int.toString (#max_dependencies constants),
     real_identity (#log_base constants),
     real_identity (#unit_weight constants),
     real_identity (#steep_base constants),
     real_identity (#smooth_base constants),
     real_identity (#smooth_exponent constants),
     real_identity (#smooth_rank_factor constants),
     real_identity (#smooth_offset constants),
     real_identity (#scaled_avg_factor constants),
     real_identity (#nb_mesh_weight constants),
     real_identity (#knn_mesh_weight constants),
     real_identity (#chained_weight constants),
     real_identity (#proximity_weight constants),
     real_identity (#learner_weight constants),
     real_identity (#final_mepo_weight constants),
     real_identity (#final_mash_weight constants),
     Int.toString (#max_proximity_facts constants),
     Int.toString (#over_request_numerator constants),
     Int.toString (#over_request_denominator constants),
     Int.toString (#max_suggestions_factor constants),
     Int.toString (#max_suggestions_extra constants)])

type frequency_table = (int, int) Redblackmap.dict
type weight_table = (int, real) Redblackmap.dict
type idf_table =
  {nfacts : int, dffreq : frequency_table, weights : weight_table}

fun increment key table =
  case Redblackmap.peek (table, key) of
      SOME count => dadd key (count + 1) table
    | NONE => dadd key 1 table

fun create_idf_table_with_checkpoint checkpoint facts =
  let
    fun add_fact ((_, features), (nfacts, frequencies)) =
      (nfacts + 1,
       checked_foldl checkpoint (fn (feature, table) =>
         increment feature table) frequencies
         (checked_unique checkpoint Int.compare features))
    val (nfacts, dffreq) = checked_foldl checkpoint add_fact
      (0, dempty Int.compare) facts
    val ln_nfacts =
      if nfacts = 0 then 0.0 else Math.ln (Real.fromInt nfacts)
    val weights = checked_foldl checkpoint (fn ((feature, frequency), table) =>
      dadd feature (ln_nfacts - Math.ln (Real.fromInt frequency)) table)
      (dempty Int.compare)
      (checked_dict_items checkpoint Int.compare dffreq)
  in
    {nfacts = nfacts, dffreq = dffreq, weights = weights}
  end

fun create_idf_table facts =
  create_idf_table_with_checkpoint (fn () => ()) facts

fun idf_nfacts ({nfacts, ...} : idf_table) = nfacts

fun document_frequency ({dffreq, ...} : idf_table) feature =
  Redblackmap.peek (dffreq, feature)

fun idf_of ({weights, ...} : idf_table) feature =
  Redblackmap.peek (weights, feature)

fun idf_entries ({weights, ...} : idf_table) = dlist weights

(* Ranking can expand the fetchable subset, but training needs the original
   proof's completeness and size before any missing dependencies are removed. *)
type dep_info =
  {fetchable : mlThmData.thmid list, intact : bool, count : int}
type dep_table = (mlThmData.thmid, dep_info) Redblackmap.dict

val structural_goal_digest_schema =
  hhLearnData.structural_goal_digest_schema

val structural_goal_sha1 = hhLearnData.structural_goal_sha1

fun thmdata_inventory_sha1 entries =
  hhLearnData.goal_inventory_sha1
    (map (fn (name, theorem) => (name, dest_thm theorem)) entries)

type target_thmdata_cache_key = string * string
val target_thmdata_cache = ref
  (NONE : (target_thmdata_cache_key * mlThmData.thmdata) option)
val target_thmdata_build_count = ref 0

fun target_thmdata_cache_size () =
  if Option.isSome (!target_thmdata_cache) then 1 else 0

fun target_thmdata_cache_builds () = !target_thmdata_build_count

fun clean_target_thmdata_cache () =
  (target_thmdata_cache := NONE; target_thmdata_build_count := 0)

fun create_thmdata_for target =
  let
    val theories = Theory.ancestry target @ [target]
    fun qualify theory (name, theorem) =
      (theory ^ "Theory." ^ name, theorem)
    val database_entries = List.concat (map (fn theory =>
      map (qualify theory) (DB.thms theory)) theories)
    (* Namespace values belong to the interactive ambient context and have
       no theory ownership metadata.  Preserve legacy behavior only when
       that ambient theory is the requested target; an explicit historical
       or evaluation target must be independent of unrelated session state. *)
    val namespace_entries =
      if Theory.current_theory () = target then
        map (qualify mlThmData.namespace_tag)
          (mlThmData.unsafe_namespace_thms ())
      else []
    val entries = database_entries @ namespace_entries
    val inventory_sha1 = thmdata_inventory_sha1 entries
    val key = (target, inventory_sha1)
    fun add ((name, theorem), (facts, seen)) =
      let val theorem_goal = dest_thm theorem in
        if dmem theorem_goal seen orelse not (uptodate_thm theorem) then
          (facts, seen)
        else
          ((name, mlFeature.fea_of_goal_cached true theorem_goal) :: facts,
           dadd theorem_goal () seen)
      end
    fun build () =
      let
        val (facts, _) = foldl add
          ([], dempty goal_compare) entries
      in
        (mlFeature.learn_tfidf facts, facts)
      end
  in
    case !target_thmdata_cache of
        SOME (cached_key, thmdata) =>
          if cached_key = key then thmdata
          else
            let val replacement = build () in
              target_thmdata_build_count :=
                !target_thmdata_build_count + 1;
              target_thmdata_cache := SOME (key, replacement);
              replacement
            end
      | NONE =>
          let val thmdata = build () in
            target_thmdata_build_count := 1;
            target_thmdata_cache := SOME (key, thmdata);
            thmdata
          end
  end

fun intact_dependencies names : dep_info =
  {fetchable = names, intact = true, count = length names}

fun dep_table_of entries =
  dnew String.compare (map (fn (name, dependencies) =>
    (name, intact_dependencies dependencies)) entries)

fun build_dep_table dependencies facts =
  foldl
    (fn ((thmid, _), table) =>
      if dmem thmid table then table
      else dadd thmid (intact_dependencies (dependencies thmid)) table)
    (dempty String.compare) facts

fun create_dep_table (_, facts) =
  let
    fun dependency_info thmid =
      case total mlThmData.thm_of_name thmid of
          SOME (SOME (_, theorem)) =>
            let val (theory, _) = split_string "Theory." thmid in
              if theory = mlThmData.namespace_tag then
                SOME (intact_dependencies [])
              else
                let
                  val raw = Dep.depidl_of (Tag.dep_of (Thm.tag theorem))
                  val (intact, fetchable) =
                    mlThmData.intactdep_of_thm theorem
                in
                  SOME {fetchable = fetchable, intact = intact,
                        count = length raw}
                end
            end
        | _ => NONE
    fun add ((thmid, _), table) =
      if dmem thmid table then table
      else
        case dependency_info thmid of
            SOME info => dadd thmid info table
          | NONE => table
  in
    foldl add (dempty String.compare) facts
  end

fun dependencies_of (table : dep_table) thmid =
  Option.map #fetchable (Redblackmap.peek (table, thmid))

fun dependency_entries (table : dep_table) =
  map (fn (name, info) => (name, #fetchable info)) (dlist table)

fun pure_logic_concl_with_checkpoint checkpoint conclusion =
  let
    fun walk term =
      (checkpoint ();
       if is_const term then
         let val {Thy, ...} = dest_thy_const term in
           Thy = "min" orelse Thy = "bool"
         end
       else if is_comb term then walk (rator term) andalso walk (rand term)
       else if is_abs term then walk (body term)
       else true)
    val _ = checkpoint ()
    val result = walk conclusion
    val _ = checkpoint ()
  in result end
fun pure_logic_concl conclusion =
  pure_logic_concl_with_checkpoint (fn () => ()) conclusion

type fact_info =
  {thmid : mlThmData.thmid,
   features : mlFeature.fea,
   def : bool,
   concl : term option}

type score_parts =
  {prior : real,
   positive : real,
   absent : real,
   negative : real,
   total : real}

type sparse_frequency = (int, int) Redblackmap.dict
type observation_state =
  {observation : hhLearnData.proof_observation,
   active : bool, effective : string list, features : int list}
type incremental_state =
  {observations : (string, observation_state) Redblackmap.dict,
   reverse : (string, string list) Redblackmap.dict,
   documents : (string, int list) Redblackmap.dict,
   references : (string, int) Redblackmap.dict}
type training_candidate =
  {fact : hhLearnData.fact_record, name : mlThmData.thmid}
type training_allowed =
  {id : hhLearnData.fact_id, name : mlThmData.thmid}

type model_identity =
  {generation : int, source : string, schema : string, policy : string}
type model_metadata = {source : string, schema : string, policy : string}
type integer_document = {document : string, features : int list}
type integer_candidate_counts =
  {fact : string, name : string, total : int,
   frequencies : (int * int) list}
type integer_observation_state =
  {observation : string, active : bool, effective : string list,
   features : int list}
type integer_model_counts =
  {documents : integer_document list,
   references : (string * int) list,
   candidates : integer_candidate_counts list,
   observations : integer_observation_state list}

datatype model_change =
    AddCandidate of training_candidate
  | RemoveCandidate of hhLearnData.fact_id
  | AddDocument of hhLearnData.document_record
  | RemoveDocument of hhLearnData.document_id
  | AddSourceProof of hhLearnData.source_proof
  | RemoveSourceProof of hhLearnData.source_proof
  | AddObservation of hhLearnData.proof_observation
  | RemoveObservation of hhLearnData.observation_id
  | SetAllowed of training_allowed list

datatype model_delta = ModelDelta of
  model_metadata * model_change list

fun model_delta identity changes = ModelDelta (identity, changes)

datatype training_views = TrainingViews of
  {candidates : (training_candidate * hhLearnData.document_id) list,
   documents : hhLearnData.document_id list,
   source_proofs : hhLearnData.source_proof list,
   direct_observations : hhLearnData.proof_observation list,
   observations : hhLearnData.proof_observation list,
   allowed : (hhLearnData.fact_id * mlThmData.thmid) list}

type nb_model =
  {constants : constants,
   idf : idf_table,
   names : mlThmData.thmid vector,
   indices : (mlThmData.thmid, int) Redblackmap.dict,
   tfreq : int vector,
   sfreq : sparse_frequency vector,
   allowed : mlThmData.thmid list,
   allowed_known : (mlThmData.thmid * mlThmData.thmid) list,
   views : training_views option,
   identity : model_identity option,
   incremental : incremental_state option}

fun add_index ((fact : fact_info), (index, table)) =
  let val thmid = #thmid fact in
    if dmem thmid table then
      raise ERR "train_nb" ("duplicate theorem identifier " ^ thmid)
    else (index + 1, dadd thmid index table)
  end

fun add_weight amount key table =
  case Redblackmap.peek (table, key) of
      SOME count => dadd key (count + amount) table
    | NONE => dadd key amount table

fun train_nb constants idf dependencies facts =
  let
    val _ = Task07Probe.hit "nb-legacy"
    val number = length facts
    val _ =
      if idf_nfacts idf = number then ()
      else raise ERR "train_nb" "IDF and fact-table sizes differ"
    fun require_feature feature =
      if Option.isSome (idf_of idf feature) then ()
      else raise ERR "train_nb" "fact feature is absent from IDF table"
    val _ = List.app
      (fn (fact : fact_info) => List.app require_feature (#features fact))
      facts
    val information = Vector.fromList facts
    val names = Vector.map #thmid information
    val pure_logic = Vector.map
      (fn (fact : fact_info) =>
        case #concl fact of
            SOME conclusion => pure_logic_concl conclusion
          | NONE => false)
      information
    val (_, indices) =
      foldl add_index (0, dempty String.compare) facts
    val tfreq = Array.array (number, 0)
    val sfreq = Array.tabulate (number, fn _ => dempty Int.compare)

    fun add_use weight target features =
      let
        val frequencies = Array.sub (sfreq, target)
        val frequencies' = foldl
          (fn (feature, table) => add_weight weight feature table)
          frequencies features
      in
        Array.update (tfreq, target,
          Array.sub (tfreq, target) + weight);
        Array.update (sfreq, target, frequencies')
      end

    fun pure_dependency thmid =
      let
        val index = dfind thmid indices
      in
        Vector.sub (pure_logic, index)
      end

    fun usable_dependencies (fact : fact_info) =
      case Redblackmap.peek (dependencies, #thmid fact) of
          NONE => []
        | SOME {fetchable, intact, count} =>
            if #def fact orelse not intact orelse
               count > #max_dependencies constants orelse
               not (List.all (fn thmid => dmem thmid indices)
                 fetchable)
            then []
            else filter (not o pure_dependency)
              (mk_fast_set String.compare fetchable)

    fun learn index =
      if index = number then ()
      else
        let
          val fact = Vector.sub (information, index)
          val features = mk_fast_set Int.compare (#features fact)
          val _ = add_use (#def_prior_weight constants) index features
          val _ = List.app
            (fn dependency =>
              add_use 1 (dfind dependency indices) features)
            (usable_dependencies fact)
        in
          learn (index + 1)
        end
    val _ = learn 0
  in
    {constants = constants, idf = idf, names = names,
     indices = indices, tfreq = Array.vector tfreq,
     sfreq = Array.vector sfreq, allowed = Vector.foldr op:: [] names,
     allowed_known = map (fn name => (name, name))
       (Vector.foldr op:: [] names), views = NONE,
     identity = NONE, incremental = NONE}
  end

fun conclusion_of thmid =
  case total mlThmData.thm_of_name thmid of
      SOME (SOME (_, theorem)) => SOME (Thm.concl theorem)
    | _ => NONE

fun train_nb_from_thmdata constants idf dependencies statures (_, facts) =
  let
    fun fact_info (thmid, features) : fact_info =
      {thmid = thmid, features = features,
       def = #def (hhStature.stature_of statures thmid),
       concl = conclusion_of thmid}
  in
    train_nb constants idf dependencies (map fact_info facts)
  end

fun candidate_id ({fact, ...} : training_candidate) =
  hhLearnData.fact_record_id fact

fun candidate_compare
      ({fact = left, ...} : training_candidate,
       {fact = right, ...} : training_candidate) =
  hhLearnData.fact_record_inventory_compare (left, right)

fun candidate_name ({name, ...} : training_candidate) = name

fun fact_name fact =
  case hhLearnData.fact_id_name (hhLearnData.fact_record_id fact) of
      SOME name => SOME name
    | NONE =>
        (case hhLearnData.fact_record_aliases fact of
             name :: _ => SOME name
           | [] => NONE)

fun unique_named_with_checkpoint checkpoint where_ entries =
  let
    fun add ((fact, name), (ids, names)) =
      let val canonical = hhLearnData.fact_id_canonical fact in
        if dmem canonical ids then
          raise ERR where_ "duplicate exact fact identity"
        else if dmem name names then
          raise ERR where_ ("ambiguous candidate name " ^ name)
        else (dadd canonical () ids, dadd name () names)
      end
  in
    ignore (checked_foldl checkpoint add
      (dempty String.compare, dempty String.compare) entries)
  end

fun unique_named where_ entries =
  unique_named_with_checkpoint (fn () => ()) where_ entries

fun valid_candidate_name_with_checkpoint checkpoint
      ({fact, name} : training_candidate) =
  case hhLearnData.fact_id_name (hhLearnData.fact_record_id fact) of
      NONE => name <> ""
    | SOME saved => name = saved orelse
        checked_exists checkpoint (equal name)
          (hhLearnData.fact_record_aliases fact)

fun valid_candidate_name candidate =
  valid_candidate_name_with_checkpoint (fn () => ()) candidate

fun valid_allowed_name (fact, name) =
  case hhLearnData.fact_id_name fact of
      NONE => name <> ""
    | SOME saved => name = saved

fun check_fact_metadata_with_checkpoint checkpoint where_ facts =
  let
    fun add (fact, table) =
      let
        val key = hhLearnData.fact_id_canonical fact
        val statement = hhLearnData.fact_id_statement fact
      in
        case Redblackmap.peek (table, key) of
            NONE => dadd key statement table
          | SOME old => if old = statement then table else
              raise ERR where_ "inconsistent saved fact metadata"
      end
  in
    ignore (checked_foldl checkpoint add (dempty String.compare) facts)
  end

fun check_fact_metadata where_ facts =
  check_fact_metadata_with_checkpoint (fn () => ()) where_ facts

fun merge_observations_with_checkpoint checkpoint observations =
  let
    val sorted = checked_sort checkpoint
      (hhLearnData.observation_compare_with_checkpoint checkpoint) observations
    fun collect [] = []
      | collect [observation] = [observation]
      | collect (first :: second :: rest) =
          let val _ = checkpoint () in
            if hhLearnData.observation_compare_with_checkpoint checkpoint
                 (first, second) = EQUAL then
              collect (hhLearnData.merge_observation_with_checkpoint
                checkpoint first second :: rest)
            else first :: collect (second :: rest)
          end
    val result = collect sorted
    val _ = checkpoint ()
  in result end

fun merge_observations observations =
  merge_observations_with_checkpoint (fn () => ()) observations

fun merge_source_proofs_with_checkpoint checkpoint source_proofs =
  let
    val sorted = checked_sort checkpoint
      (hhLearnData.source_proof_compare_with_checkpoint checkpoint)
      source_proofs
    fun collect [] = []
      | collect [proof] = [proof]
      | collect (first :: second :: rest) =
          let val _ = checkpoint () in
            if hhLearnData.source_proof_compare_with_checkpoint checkpoint
                 (first, second) = EQUAL then
              collect (hhLearnData.replace_source_proof_with_checkpoint
                checkpoint first second :: rest)
            else first :: collect (second :: rest)
          end
    val result = collect sorted
    val _ = checkpoint ()
  in result end

fun merge_source_proofs source_proofs =
  merge_source_proofs_with_checkpoint (fn () => ()) source_proofs

fun training_views_with_checkpoint checkpoint
    {candidates, documents, source_proofs, observations, allowed} =
  let
    val candidates' = candidates
    val candidate_pairs = checked_map checkpoint (fn candidate =>
      (candidate_id candidate, candidate_name candidate)) candidates'
    val _ = if checked_all checkpoint
      (valid_candidate_name_with_checkpoint checkpoint) candidates'
      then () else
      raise ERR "training_views" "candidate has an invalid resolver name"
    val _ = unique_named_with_checkpoint checkpoint
      "training_views" candidate_pairs
    val allowed_pairs = checked_map checkpoint
      (fn ({id, name} : training_allowed) => (id, name)) allowed
    val _ = if checked_all checkpoint valid_allowed_name allowed_pairs
      then () else
      raise ERR "training_views" "allowed fact has an invalid resolver name"
    val _ = unique_named_with_checkpoint checkpoint
      "training_views" allowed_pairs
    val document_ids = checked_unique checkpoint
      (hhLearnData.document_compare_with_checkpoint checkpoint)
      (checked_map checkpoint hhLearnData.document_record_id documents)
    fun witness_facts witness = hhLearnData.dependency_resolved
      (hhLearnData.source_witness_evidence witness)
    fun document_fact document =
      case hhLearnData.subject_fact_id (hhLearnData.feature_variant_subject
          (hhLearnData.document_variant document)) of
          NONE => []
        | SOME fact => [fact]
    fun candidate_variant_fact candidate =
      case hhLearnData.subject_fact_id (hhLearnData.feature_variant_subject
          (hhLearnData.fact_record_variant (#fact candidate))) of
          NONE => []
        | SOME fact => [fact]
    fun proof_facts proof = checked_concat checkpoint
      [[hhLearnData.source_proof_owner proof],
       document_fact (hhLearnData.source_proof_document proof),
       checked_concat checkpoint (checked_map checkpoint witness_facts
         (hhLearnData.source_proof_witnesses proof))]
    fun observation_facts observation = checked_concat checkpoint
      [document_fact (hhLearnData.observation_document observation),
       hhLearnData.observation_premises observation,
       checked_concat checkpoint (checked_map checkpoint witness_facts
         (hhLearnData.observation_witnesses observation))]
    val metadata_facts = checked_concat checkpoint
      [checked_map checkpoint #1 candidate_pairs,
       checked_map checkpoint #1 allowed_pairs,
       checked_concat checkpoint (checked_map checkpoint
         (document_fact o hhLearnData.document_record_id) documents),
       checked_concat checkpoint
         (checked_map checkpoint candidate_variant_fact candidates'),
       checked_concat checkpoint
         (checked_map checkpoint proof_facts source_proofs),
       checked_concat checkpoint
         (checked_map checkpoint observation_facts observations)]
    val _ = check_fact_metadata_with_checkpoint checkpoint
      "training_views" metadata_facts
    fun add_document (document, table) =
      let val key = hhLearnData.feature_variant_canonical
        (hhLearnData.document_variant document)
      in
        case Redblackmap.peek (table, key) of
            NONE => dadd key [document] table
          | SOME old => dadd key (document :: old) table
      end
    val documents_by_variant = checked_foldl checkpoint add_document
      (dempty String.compare) document_ids
    fun matching_document candidate =
      let
        val variant = hhLearnData.fact_record_variant (#fact candidate)
        val matching = case Redblackmap.peek (documents_by_variant,
          hhLearnData.feature_variant_canonical variant) of
            NONE => []
          | SOME found => found
      in
        case matching of
            [document] => document
          | [] => raise ERR "training_views"
              ("candidate has no feature document: " ^
               candidate_name candidate)
          | _ => raise ERR "training_views"
              ("candidate has ambiguous feature documents: " ^
               candidate_name candidate)
      end
    val projected = checked_map checkpoint (fn candidate =>
      (candidate, matching_document candidate)) candidates'
    val source_proofs' = merge_source_proofs_with_checkpoint checkpoint
      source_proofs
    val projected_sources = checked_map_partial checkpoint
      (hhLearnData.source_proof_projection_with_checkpoint checkpoint)
      source_proofs'
    val observations' = merge_observations_with_checkpoint checkpoint
      (checked_append checkpoint observations projected_sources)
    val document_set = checked_foldl checkpoint
      (fn (document, set) => Redblackset.add
        (set, hhLearnData.document_canonical document))
      (Redblackset.empty String.compare) document_ids
    fun document_present document = Redblackset.member
      (document_set, hhLearnData.document_canonical document)
    val _ = if checked_all checkpoint
      (document_present o hhLearnData.source_proof_document) source_proofs'
      then () else raise ERR "training_views"
        "source proof references a missing feature document"
    val _ = if checked_all checkpoint
      (document_present o hhLearnData.observation_document) observations'
      then () else raise ERR "training_views"
        "observation references a missing feature document"
  in
    TrainingViews
      {candidates = projected, documents = document_ids,
       source_proofs = source_proofs', direct_observations = observations,
       observations = observations', allowed = allowed_pairs}
  end

fun training_views fields =
  training_views_with_checkpoint (fn () => ()) fields

fun training_views_of_evidence_with_checkpoint checkpoint
    {evidence, allowed} =
  let
    val ordered = checked_sort checkpoint
      hhLearnData.fact_record_inventory_compare
      (hhLearnData.evidence_facts evidence)
    fun select _ selected [] = selected
      | select statements selected (fact :: facts) =
          let
            val statement = hhLearnData.fact_id_statement
              (hhLearnData.fact_record_id fact)
            val _ = checkpoint ()
          in
            case fact_name fact of
                NONE => select statements selected facts
              | SOME name =>
                  if dmem statement statements then
                    select statements selected facts
                  else select (dadd statement () statements)
                    ({fact = fact, name = name} :: selected) facts
          end
    val candidates = select (dempty String.compare) [] ordered
  in
    training_views_with_checkpoint checkpoint
      {candidates = candidates,
       documents = hhLearnData.evidence_documents evidence,
       source_proofs = hhLearnData.evidence_source_proofs evidence,
       observations = hhLearnData.evidence_observations evidence,
       allowed = allowed}
  end

fun training_views_of_evidence fields =
  training_views_of_evidence_with_checkpoint (fn () => ()) fields

fun training_candidate_count
      (TrainingViews {candidates, ...}) = length candidates
fun training_document_count
      (TrainingViews {documents, ...}) = length documents
fun training_observation_count
      (TrainingViews {observations, ...}) = length observations
fun training_source_proof_count
      (TrainingViews {source_proofs, ...}) = length source_proofs
fun training_counts_with_checkpoint checkpoint
      (TrainingViews {candidates, documents, observations,
                      source_proofs, ...}) =
  let
    fun count items = checked_foldl checkpoint
      (fn (_, total) => total + 1) 0 items
    val witnesses = checked_foldl checkpoint (fn (proof, total) =>
      total + count (hhLearnData.source_proof_witnesses proof))
      0 source_proofs
  in
    {candidates = count candidates, documents = count documents,
     observations = count observations, source_proofs = count source_proofs,
     witnesses = witnesses}
  end

fun training_source_witness_count
      (TrainingViews {source_proofs, ...}) =
  length (List.concat (map hhLearnData.source_proof_witnesses source_proofs))

fun integer_features document =
  hhReadinessMetrics.measure hhReadinessMetrics.Conversion (fn () =>
    let
      val strings = hhLearnData.document_features document
      val result = mk_fast_set Int.compare (map (fn value =>
        (hhReadinessMetrics.checkpoint (); hash_string value)) strings)
      val _ = hhReadinessMetrics.count "selector_conversions"
        (IntInf.fromInt (length strings))
    in result end)

fun training_candidate_rows (TrainingViews {candidates, ...}) =
  map (fn (candidate, document) =>
    (candidate_name candidate, integer_features document)) candidates

fun training_candidate_thmdata views =
  let val rows = training_candidate_rows views
  in (mlFeature.learn_tfidf rows, rows) end

fun training_human_dependency_order
      (TrainingViews {candidates, ...}) =
  map (fn (candidate, _) =>
    (candidate_name candidate,
     hhLearnData.fact_record_human_dependency_order (#fact candidate)))
    candidates

fun witness_eligible constants witness =
  let val evidence = hhLearnData.source_witness_evidence witness in
    hhLearnData.source_witness_eligible witness andalso
    hhLearnData.source_witness_admitted witness andalso
    not (hhLearnData.source_witness_definition witness) andalso
    hhLearnData.dependency_intact evidence andalso
    hhLearnData.dependency_original_count evidence <=
      #max_dependencies constants
  end

fun train_nb_with_integer_documents checkpoint constants identity document_rows
      (views as TrainingViews {candidates, documents, source_proofs,
                      direct_observations, observations, allowed}) =
  let
    val _ = Task07Probe.hit "nb-integer"
    val document_table = checked_foldl checkpoint
      (fn ((row : integer_document), table) =>
        if Redblackmap.inDomain (table, #document row) then
          raise ERR "train_nb_from_integer_views" "duplicate integer document"
        else dadd (#document row)
          (checked_unique checkpoint Int.compare (#features row)) table)
      (dempty String.compare) document_rows
    val canonical_documents = checked_map checkpoint
      hhLearnData.document_canonical documents
    val _ = if length document_rows = length documents andalso
      checked_all checkpoint (fn document => Redblackmap.inDomain
        (document_table, document)) canonical_documents then () else
      raise ERR "train_nb_from_integer_views"
        "integer documents do not match the canonical view"
    fun features_of document = case Redblackmap.peek
      (document_table, hhLearnData.document_canonical document) of
        SOME features => features
      | NONE => raise ERR "train_nb_from_integer_views"
          "referenced integer document is missing"
    val idf_rows = Portable.mapi (fn index => fn document =>
      let val result = (Int.toString index, features_of document)
          val _ = checkpoint ()
      in result end) documents
    val idf = create_idf_table_with_checkpoint checkpoint idf_rows
    val _ = checked_app checkpoint (fn _ => ()) candidates
    val information = checked_vector checkpoint candidates
    val number = Vector.length information
    val names = Vector.tabulate (Vector.length information, fn index =>
      let val name = candidate_name (#1 (Vector.sub (information, index)))
          val _ = checkpoint ()
      in name end)
    val (_, indices) = checked_foldl checkpoint
      (fn (((candidate, _), (index, table))) =>
        (index + 1, dadd (candidate_name candidate) index table))
      (0, dempty String.compare) candidates
    val identity_indices = checked_foldl checkpoint
      (fn (((candidate, _), table)) =>
        dadd (hhLearnData.fact_id_canonical (candidate_id candidate))
          (dfind (candidate_name candidate) indices) table)
      (dempty String.compare) candidates
    val allowed_known = checked_map_partial checkpoint (fn (fact, name) =>
      case Redblackmap.peek (identity_indices,
          hhLearnData.fact_id_canonical fact) of
          SOME index => SOME (Vector.sub (names, index), name)
        | NONE => NONE) allowed
    val tfreq = Array.tabulate (number, fn _ =>
      (checkpoint (); 0))
    val sfreq = Array.tabulate (number, fn _ =>
      (checkpoint (); dempty Int.compare))
    fun add_use amount index features =
      let val frequencies = foldl
        (fn (feature, table) =>
          let val next = add_weight amount feature table
              val _ = checkpoint ()
          in next end)
        (Array.sub (sfreq, index)) features
      in
        Array.update (tfreq, index, Array.sub (tfreq, index) + amount);
        Array.update (sfreq, index, frequencies);
        checkpoint ()
      end
    val _ = checked_app checkpoint (fn ((_, document), index) =>
      add_use (#def_prior_weight constants) index
        (features_of document))
      (checked_zip checkpoint (candidates,
        checked_tabulate checkpoint number (fn x => x)))
    fun candidate_entry premise = Redblackmap.peek
      (identity_indices, hhLearnData.fact_id_canonical premise)
    fun observation_eligible observation =
      checked_exists checkpoint (witness_eligible constants)
        (hhLearnData.observation_witnesses observation) andalso
      checked_all checkpoint (Option.isSome o candidate_entry)
        (hhLearnData.observation_premises observation)
    fun effective_premises observation = checked_filter checkpoint
      (fn premise =>
      case candidate_entry premise of
          NONE => false
        | SOME index => not (hhLearnData.fact_record_pure_logic
            (#fact (#1 (Vector.sub (information, index))))))
      (hhLearnData.observation_premises observation)
    val _ = checked_app checkpoint (fn observation =>
      if observation_eligible observation then
        let val features = features_of
          (hhLearnData.observation_document observation)
        in checked_app checkpoint (fn premise =>
          add_use 1 (valOf (candidate_entry premise)) features)
          (effective_premises observation)
        end
      else ()) observations
    fun observation_state observation =
      let
        val active = observation_eligible observation
        val effective = if active then checked_map checkpoint
          hhLearnData.fact_id_canonical
          (effective_premises observation) else []
      in
        {observation = observation, active = active,
         effective = effective,
         features = features_of
           (hhLearnData.observation_document observation)}
      end
    fun add_observation_state (observation, table) = dadd
      (hhLearnData.observation_id_canonical
        (hhLearnData.observation_id observation))
      (observation_state observation) table
    val observation_states = checked_foldl checkpoint add_observation_state
      (dempty String.compare) observations
    fun add_reverse (observation, table) =
      let val key = hhLearnData.observation_id_canonical
        (hhLearnData.observation_id observation)
      in checked_foldl checkpoint (fn (premise, reverse) =>
        let val fact = hhLearnData.fact_id_canonical premise in
          case Redblackmap.peek (reverse, fact) of
              NONE => dadd fact [key] reverse
            | SOME keys => dadd fact (key :: keys) reverse
        end) table (hhLearnData.observation_premises observation)
      end
    val reverse = checked_foldl checkpoint add_reverse
      (dempty String.compare) observations
    val document_states = checked_foldl checkpoint (fn (document, table) =>
      dadd (hhLearnData.document_canonical document)
        (features_of document) table)
      (dempty String.compare) documents
    fun add_reference document table = increment
      (hhLearnData.document_canonical document) table
    val document_references = checked_foldl checkpoint
      (fn ((_, document), table) => add_reference document table)
      (checked_foldl checkpoint (fn (observation, table) => add_reference
        (hhLearnData.observation_document observation) table)
        (checked_foldl checkpoint (fn (source, table) => add_reference
          (hhLearnData.source_proof_document source) table)
          (dempty String.compare) source_proofs) direct_observations)
      candidates
  in
    {constants = constants, idf = idf, names = names,
     indices = indices, tfreq = checked_array_vector checkpoint tfreq,
     sfreq = checked_array_vector checkpoint sfreq,
     allowed = checked_map checkpoint #2 allowed,
     allowed_known = allowed_known,
     views = SOME views,
     identity = identity,
     incremental = SOME
       {observations = observation_states, reverse = reverse,
        documents = document_states, references = document_references}}
  end

fun integer_documents_of_views (TrainingViews {documents, ...}) =
  map (fn document =>
    {document = hhLearnData.document_canonical document,
     features = integer_features document} : integer_document) documents

fun train_nb_from_views constants views =
  train_nb_with_integer_documents (fn () => ()) constants NONE
    (integer_documents_of_views views) views

fun train_nb_from_integer_views_with_checkpoint checkpoint
    constants metadata views documents =
  hhReadinessMetrics.measure hhReadinessMetrics.Sparse (fn () =>
    train_nb_with_integer_documents
      (fn () => (hhReadinessMetrics.checkpoint (); checkpoint ())) constants
      (SOME {generation = 0, source = #source metadata,
        schema = #schema metadata, policy = #policy metadata})
      documents views)

fun train_nb_from_integer_views constants metadata views documents =
  train_nb_from_integer_views_with_checkpoint (fn () => ())
    constants metadata views documents

fun nb_model_identity ({identity, ...} : nb_model) = identity

fun train_nb_from_identified_views constants identity views =
  train_nb_from_integer_views constants identity views
    (integer_documents_of_views views)

fun nb_integer_model_counts_with_checkpoint checkpoint
      ({names, tfreq, sfreq, views, incremental, ...} : nb_model) =
  case (views, incremental) of
      (SOME (TrainingViews {candidates, ...}),
       SOME {observations, documents, references, ...}) =>
        let
          val candidate_rows = checked_map checkpoint
            (fn ((candidate, _), index) =>
              {fact = hhLearnData.fact_id_canonical (candidate_id candidate),
               name = Vector.sub (names, index),
               total = Vector.sub (tfreq, index),
               frequencies = checked_dict_items checkpoint Int.compare
                 (Vector.sub (sfreq, index))} :
              integer_candidate_counts)
            (checked_zip checkpoint (candidates,
              checked_tabulate checkpoint (length candidates) (fn x => x)))
          val observation_rows = checked_map checkpoint (fn (key,
              {active, effective, features, ...} : observation_state) =>
            {observation = key, active = active, effective = effective,
             features = features} : integer_observation_state)
            (checked_dict_items checkpoint String.compare observations)
          val document_rows = checked_map checkpoint
            (fn (document, features) =>
            {document = document, features = features} : integer_document)
            (checked_dict_items checkpoint String.compare documents)
        in
          {documents = document_rows,
           references = checked_dict_items checkpoint String.compare references,
           candidates = candidate_rows, observations = observation_rows}
        end
    | _ => raise ERR "nb_integer_model_counts"
        "model has no retained integer view"

fun nb_integer_model_counts model =
  nb_integer_model_counts_with_checkpoint (fn () => ()) model

fun same_fact_id left right =
  hhLearnData.fact_id_compare (left, right) = EQUAL

fun same_document left right =
  hhLearnData.document_compare (left, right) = EQUAL

fun same_source left right =
  hhLearnData.source_proof_compare (left, right) = EQUAL

fun same_observation_id observation id =
  hhLearnData.observation_id_canonical
    (hhLearnData.observation_id observation) =
  hhLearnData.observation_id_canonical id

fun replace_matching same key value values =
  let
    fun replace [] = [value]
      | replace (old :: rest) =
          if same key old then
            value :: List.filter (fn item => not (same key item)) rest
          else old :: replace rest
  in replace values end

fun remove_matching same key values =
  List.filter (fn old => not (same key old)) values

fun apply_view_change change
      (candidates, documents, sources, observations, allowed) =
  case change of
      AddCandidate candidate =>
        (replace_matching (fn id => fn old =>
           same_fact_id id (candidate_id old))
           (candidate_id candidate) candidate candidates,
         documents, sources, observations, allowed)
    | RemoveCandidate id =>
        (remove_matching (fn target => fn old =>
           same_fact_id target (candidate_id old)) id candidates,
         documents, sources, observations, allowed)
    | AddDocument record =>
        (candidates,
         replace_matching (fn id => fn old => same_document id
           (hhLearnData.document_record_id old))
           (hhLearnData.document_record_id record) record documents,
         sources, observations, allowed)
    | RemoveDocument id =>
        (candidates, remove_matching (fn target => fn old =>
           same_document target (hhLearnData.document_record_id old))
           id documents, sources, observations, allowed)
    | AddSourceProof proof =>
        (candidates, documents, sources @ [proof], observations, allowed)
    | RemoveSourceProof proof =>
        (candidates, documents,
         remove_matching same_source proof sources, observations, allowed)
    | AddObservation observation =>
        (candidates, documents, sources, observations @ [observation],
         allowed)
    | RemoveObservation id =>
        (candidates, documents, sources,
         List.filter (fn observation =>
           not (same_observation_id observation id)) observations,
         allowed)
    | SetAllowed allowed' =>
        (candidates, documents, sources, observations, allowed')

fun view_components
      (TrainingViews {candidates, documents, source_proofs,
                      direct_observations, allowed, ...}) =
  (map #1 candidates, map hhLearnData.document_record documents,
   source_proofs, direct_observations,
   map (fn (id, name) => {id = id, name = name}) allowed)

fun witness_lists_equal ([], []) = true
  | witness_lists_equal (left :: lefts, right :: rights) =
      hhLearnData.source_witness_compare (left, right) = EQUAL andalso
      witness_lists_equal (lefts, rights)
  | witness_lists_equal _ = false

fun observation_versions_equal left right =
  witness_lists_equal
    (hhLearnData.observation_witnesses left,
     hhLearnData.observation_witnesses right)

fun add_unique item items =
  if List.exists (equal item) items then items else item :: items

fun apply_delta
      (ModelDelta (metadata, changes))
      (model as {constants, idf, tfreq, sfreq, views,
                 identity = old_identity_option, incremental, ...} : nb_model) =
  case views of
      NONE => raise ERR "apply_delta"
        "legacy model has no exact retained training view"
    | SOME old_views =>
      let
        val old_identity = case old_identity_option of SOME value => value
          | NONE => raise ERR "apply_delta" "model identity is unversioned"
        val old_state = case incremental of SOME state => state | NONE =>
          raise ERR "apply_delta" "model lacks incremental indexes"
        fun document_fact document =
          case hhLearnData.subject_fact_id (hhLearnData.feature_variant_subject
              (hhLearnData.document_variant document)) of
              SOME fact => [fact]
            | NONE => []
        fun witness_facts witness = hhLearnData.dependency_resolved
          (hhLearnData.source_witness_evidence witness)
        fun candidate_facts ({fact, ...} : training_candidate) =
          hhLearnData.fact_record_id fact ::
          (case hhLearnData.subject_fact_id
              (hhLearnData.feature_variant_subject
                (hhLearnData.fact_record_variant fact)) of
               SOME id => [id]
             | NONE => [])
        fun source_facts source = hhLearnData.source_proof_owner source ::
          document_fact (hhLearnData.source_proof_document source) @
          List.concat (map witness_facts
            (hhLearnData.source_proof_witnesses source))
        fun observation_facts observation =
          document_fact (hhLearnData.observation_document observation) @
          hhLearnData.observation_premises observation @
          List.concat (map witness_facts
            (hhLearnData.observation_witnesses observation))
        val (old_candidates_raw, old_documents_raw, old_sources_raw,
             old_observations_raw, old_allowed_raw) =
          view_components old_views
        val old_facts = List.concat (map candidate_facts old_candidates_raw) @
          List.concat (map (document_fact o hhLearnData.document_record_id)
            old_documents_raw) @
          List.concat (map source_facts old_sources_raw) @
          List.concat (map observation_facts old_observations_raw) @
          map #id old_allowed_raw
        fun added_facts change = case change of
            AddCandidate candidate => candidate_facts candidate
          | AddDocument document => document_fact
              (hhLearnData.document_record_id document)
          | AddSourceProof source => source_facts source
          | AddObservation observation => observation_facts observation
          | SetAllowed allowed => map #id allowed
          | _ => []
        val _ = check_fact_metadata "apply_delta"
          (old_facts @ List.concat (map added_facts changes))
        val components = foldl (fn (change, state) =>
          apply_view_change change state)
          (view_components old_views) changes
        val (new_candidates, new_documents, new_sources,
             new_observations, new_allowed) = components
        val new_views = training_views
          {candidates = new_candidates, documents = new_documents,
           source_proofs = new_sources,
           observations = new_observations, allowed = new_allowed}
        val TrainingViews {candidates, documents, source_proofs,
              direct_observations, observations, allowed} = new_views
        val old_candidates = case old_views of
          TrainingViews {candidates, ...} => candidates
        val old_by_id = foldl (fn ((((candidate, _), index), table)) =>
          dadd (hhLearnData.fact_id_canonical (candidate_id candidate))
            index table)
          (dempty String.compare)
          (ListPair.zip (old_candidates,
             List.tabulate (length old_candidates, fn x => x)))
        val number = length candidates
        val names = Vector.fromList (map (candidate_name o #1) candidates)
        val (_, indices) = foldl (fn (((candidate, _), (index, table))) =>
          (index + 1, dadd (candidate_name candidate) index table))
          (0, dempty String.compare) candidates
        val identity_indices = foldl (fn ((((candidate, _), index), table)) =>
          dadd (hhLearnData.fact_id_canonical (candidate_id candidate))
            index table)
          (dempty String.compare)
          (ListPair.zip (candidates, List.tabulate (number, fn x => x)))
        val new_tfreq = Array.array (number, 0)
        val new_sfreq = Array.tabulate (number, fn _ => dempty Int.compare)
        val _ = List.app (fn ((candidate, _), index) =>
          case Redblackmap.peek (old_by_id,
              hhLearnData.fact_id_canonical (candidate_id candidate)) of
              NONE => ()
            | SOME old_index =>
                (Array.update (new_tfreq, index, Vector.sub (tfreq, old_index));
                 Array.update (new_sfreq, index,
                   Vector.sub (sfreq, old_index))))
          (ListPair.zip (candidates, List.tabulate (number, fn x => x)))
        fun adjust amount weight fact features =
          case Redblackmap.peek (identity_indices, fact) of
              NONE => ()
            | SOME index =>
                let
                  val delta = amount * weight
                  fun feature_update (feature, table) =
                    case Redblackmap.peek (table, feature) of
                        NONE => if delta = 0 then table
                          else dadd feature delta table
                      | SOME count =>
                          if count + delta = 0 then drem feature table
                          else dadd feature (count + delta) table
                in
                  Array.update (new_tfreq, index,
                    Array.sub (new_tfreq, index) + delta);
                  Array.update (new_sfreq, index,
                    foldl feature_update (Array.sub (new_sfreq, index))
                      features)
                end
        fun changed_candidate (change, ids) = case change of
            AddCandidate candidate => add_unique
              (hhLearnData.fact_id_canonical (candidate_id candidate)) ids
          | RemoveCandidate fact => add_unique
              (hhLearnData.fact_id_canonical fact) ids
          | _ => ids
        val event_changed_candidates = foldl changed_candidate [] changes
        fun candidate_document ((candidate, document), table) = dadd
          (hhLearnData.fact_id_canonical (candidate_id candidate))
          (integer_features document) table
        val old_candidate_documents = foldl candidate_document
          (dempty String.compare) old_candidates
        val new_candidate_documents = foldl candidate_document
          (dempty String.compare) candidates
        val candidate_keys = Redblackset.listItems (foldl
          (fn ((key, _), keys) => Redblackset.add (keys, key))
          (Redblackset.fromList String.compare
            (map #1 (dlist old_candidate_documents)))
          (dlist new_candidate_documents))
        val binding_changed_candidates = List.filter (fn key =>
          Redblackmap.peek (old_candidate_documents, key) <>
          Redblackmap.peek (new_candidate_documents, key)) candidate_keys
        val changed_candidates = foldl
          (fn (key, keys) => add_unique key keys)
          event_changed_candidates binding_changed_candidates
        val prior_weight = #def_prior_weight constants
        val _ = List.app (fn fact =>
          (case Redblackmap.peek (old_candidate_documents, fact) of
               SOME features => adjust ~1 prior_weight fact features
             | NONE => ();
           case Redblackmap.peek (new_candidate_documents, fact) of
               SOME features => adjust 1 prior_weight fact features
             | NONE => ())) changed_candidates
        fun raw_observations observations = foldl (fn (observation, table) =>
          dadd (hhLearnData.observation_id_canonical
            (hhLearnData.observation_id observation)) observation table)
          (dempty String.compare) observations
        val old_raw = case old_views of
          TrainingViews {observations, ...} => raw_observations observations
        val new_raw = raw_observations observations
        val all_observation_key_set = foldl (fn ((key, _), keys) =>
          Redblackset.add (keys, key))
          (Redblackset.fromList String.compare (map #1 (dlist new_raw)))
          (dlist old_raw)
        val all_observation_keys = Redblackset.listItems
          all_observation_key_set
        fun changed_observation key =
          case (Redblackmap.peek (old_raw, key),
                Redblackmap.peek (new_raw, key)) of
              (SOME old, SOME new) =>
                not (observation_versions_equal old new)
            | (NONE, NONE) => false
            | _ => true
        val witness_changed = List.filter changed_observation
          all_observation_keys
        fun reverse_keys reverse fact =
          case Redblackmap.peek (reverse, fact) of
              SOME keys => keys
            | NONE => []
        val affected_set = foldl (fn (fact, keys) => foldl
          (fn (key, set) => Redblackset.add (set, key)) keys
          (reverse_keys (#reverse old_state) fact))
          (Redblackset.fromList String.compare witness_changed)
          changed_candidates
        val affected = Redblackset.listItems affected_set
        val candidate_by_id = foldl (fn (((candidate, _), table)) =>
          dadd (hhLearnData.fact_id_canonical (candidate_id candidate))
            candidate table) (dempty String.compare) candidates
        fun candidate_entry premise = Redblackmap.peek
          (candidate_by_id, hhLearnData.fact_id_canonical premise)
        fun make_observation_state observation =
          let
            val active = List.exists (witness_eligible constants)
                (hhLearnData.observation_witnesses observation) andalso
              List.all (Option.isSome o candidate_entry)
                (hhLearnData.observation_premises observation)
            val effective = if active then List.mapPartial (fn premise =>
              case candidate_entry premise of
                  SOME candidate =>
                    if hhLearnData.fact_record_pure_logic (#fact candidate)
                    then NONE else SOME (hhLearnData.fact_id_canonical premise)
                | NONE => NONE) (hhLearnData.observation_premises observation)
              else []
          in
            {observation = observation, active = active,
             effective = effective,
             features = integer_features
               (hhLearnData.observation_document observation)}
          end
        fun retract_state ({active, effective, features, ...} :
            observation_state) =
          if active then List.app (fn fact => adjust ~1 1 fact features)
            effective else ()
        fun add_state ({active, effective, features, ...} :
            observation_state) =
          if active then List.app (fn fact => adjust 1 1 fact features)
            effective else ()
        val observation_states = foldl (fn (key, table) =>
          let
            val _ = case Redblackmap.peek (#observations old_state, key) of
                SOME state => retract_state state | NONE => ()
          in
            case Redblackmap.peek (new_raw, key) of
                NONE => drem key table
              | SOME observation =>
                  let val state = make_observation_state observation
                  in add_state state; dadd key state table end
          end) (#observations old_state) affected
        val membership_changed = List.filter (fn key =>
          case (Redblackmap.peek (old_raw, key),
                Redblackmap.peek (new_raw, key)) of
              (NONE, SOME _) => true
            | (SOME _, NONE) => true
            | _ => false) affected
        fun remove_reverse_key key observation reverse = foldl
          (fn (premise, table) =>
            let
              val fact = hhLearnData.fact_id_canonical premise
              val keys = case Redblackmap.peek (table, fact) of
                  SOME found => List.filter (fn old => old <> key) found
                | NONE => []
            in if null keys then drem fact table else dadd fact keys table end)
          reverse (hhLearnData.observation_premises observation)
        val reverse_without = foldl (fn (key, table) =>
          case Redblackmap.peek (old_raw, key) of
              SOME observation => remove_reverse_key key observation table
            | NONE => table) (#reverse old_state) membership_changed
        fun add_reverse_key key observation reverse = foldl
          (fn (premise, table) =>
            let val fact = hhLearnData.fact_id_canonical premise in
              case Redblackmap.peek (table, fact) of
                  NONE => dadd fact [key] table
                | SOME keys => dadd fact (add_unique key keys) table
            end) reverse (hhLearnData.observation_premises observation)
        val reverse = foldl (fn (key, table) =>
          case Redblackmap.peek (new_raw, key) of
              SOME observation => add_reverse_key key observation table
            | NONE => table) reverse_without membership_changed
        fun update_document_state (change, table) = case change of
            AddDocument record =>
              let val document = hhLearnData.document_record_id record in
                dadd (hhLearnData.document_canonical document)
                  (integer_features document) table
              end
          | RemoveDocument document =>
              drem (hhLearnData.document_canonical document) table
          | _ => table
        val new_document_states = foldl update_document_state
          (#documents old_state) changes
        fun add_reference document table = increment
          (hhLearnData.document_canonical document) table
        val document_references = foldl (fn ((_, document), table) =>
          add_reference document table)
          (foldl (fn (observation, table) => add_reference
            (hhLearnData.observation_document observation) table)
            (foldl (fn (source, table) => add_reference
              (hhLearnData.source_proof_document source) table)
              (dempty String.compare) source_proofs) direct_observations)
          candidates
        val old_document_states = #documents old_state
        val removed_documents = List.filter (fn (key, _) =>
          not (dmem key new_document_states)) (dlist old_document_states)
        val added_documents = List.filter (fn (key, _) =>
          not (dmem key old_document_states)) (dlist new_document_states)
        val {nfacts = old_nfacts, dffreq = old_df, ...} = idf
        fun update_df amount features table = foldl (fn (feature, counts) =>
          case Redblackmap.peek (counts, feature) of
              NONE => if amount > 0 then dadd feature amount counts else
                raise ERR "apply_delta" "negative document frequency"
            | SOME count => if count + amount = 0 then drem feature counts
                else if count + amount > 0 then dadd feature
                  (count + amount) counts else
                  raise ERR "apply_delta" "negative document frequency")
          table features
        val reduced_df = foldl (fn ((_, features), table) =>
          update_df ~1 features table) old_df removed_documents
        val new_df = foldl (fn ((_, features), table) =>
          update_df 1 features table) reduced_df added_documents
        val new_nfacts = old_nfacts - length removed_documents +
          length added_documents
        val ln_nfacts = if new_nfacts = 0 then 0.0 else
          Math.ln (Real.fromInt new_nfacts)
        val idf = if null removed_documents andalso null added_documents
          then idf
          else {nfacts = new_nfacts, dffreq = new_df,
            weights = dmap (fn (_, frequency) => ln_nfacts -
              Math.ln (Real.fromInt frequency)) new_df}
        val allowed_known = List.mapPartial (fn (fact, name) =>
          case Redblackmap.peek (identity_indices,
              hhLearnData.fact_id_canonical fact) of
              SOME index => SOME (Vector.sub (names, index), name)
            | NONE => NONE) allowed
        val result =
          {constants = constants, idf = idf, names = names,
           indices = indices, tfreq = Array.vector new_tfreq,
           sfreq = Array.vector new_sfreq, allowed = map #2 allowed,
           allowed_known = allowed_known,
           views = SOME (TrainingViews
             {candidates = candidates, documents = documents,
              source_proofs = source_proofs,
              direct_observations = direct_observations,
              observations = observations, allowed = allowed}),
           identity = SOME
             {generation = #generation old_identity + 1,
              source = #source metadata, schema = #schema metadata,
              policy = #policy metadata},
           incremental = SOME
             {observations = observation_states, reverse = reverse,
              documents = new_document_states,
              references = document_references}}
      in result end

and validate_model_with_checkpoint checkpoint
      ({idf, names, tfreq, sfreq, views, incremental, ...} : nb_model) =
  let
    val {nfacts, dffreq, ...} = idf
    val size = Vector.length names
    val _ = if Vector.length tfreq = size andalso Vector.length sfreq = size
      then () else raise ERR "validate_model" "inconsistent statistic sizes"
    fun validate_index index =
      let
        val total = Vector.sub (tfreq, index)
        val entries = checked_dict_items checkpoint Int.compare
          (Vector.sub (sfreq, index))
        val _ = if total >= 0 then () else
          raise ERR "validate_model" "negative total frequency"
        val _ = checked_app checkpoint (fn (feature, count) =>
          if count >= 0 andalso count <= total andalso
             Option.isSome (idf_of idf feature) then ()
          else raise ERR "validate_model" "invalid feature frequency") entries
      in () end
    val _ = checked_app checkpoint validate_index
      (checked_tabulate checkpoint size (fn x => x))
    val _ = checked_app checkpoint (fn (_, frequency) =>
      if frequency > 0 andalso frequency <= nfacts then () else
        raise ERR "validate_model" "invalid document frequency")
      (checked_dict_items checkpoint Int.compare dffreq)
    val _ = case views of NONE => () | SOME exact =>
      let val (candidates, documents, sources, observations, allowed) =
        view_components exact
      in ignore (training_views_with_checkpoint checkpoint
        {candidates = candidates, documents = documents,
         source_proofs = sources, observations = observations,
         allowed = allowed}) end
    val _ = case (views, incremental) of
        (_, NONE) => ()
      | (NONE, SOME _) =>
          raise ERR "validate_model" "incremental indexes lack exact view"
      | (SOME (TrainingViews {observations, ...}), SOME state) =>
          let
            val documents = #documents state
            val observation_index = #observations state
            val reverse = #reverse state
            fun observation_key observation =
              hhLearnData.observation_id_canonical
                (hhLearnData.observation_id observation)
            fun premise_present key premise =
              let val fact = hhLearnData.fact_id_canonical premise in
                case Redblackmap.peek (reverse, fact) of
                    SOME keys => checked_exists checkpoint (equal key) keys
                  | NONE => false
              end
            val document_items = checked_dict_items checkpoint
              String.compare documents
            val _ = if length document_items = idf_nfacts idf then ()
              else raise ERR "validate_model" "document index count mismatch"
            val _ = checked_app checkpoint (fn (document, count) =>
              if count > 0 andalso dmem document documents then () else
                raise ERR "validate_model" "invalid document reference")
              (checked_dict_items checkpoint String.compare
                (#references state))
            val _ = checked_app checkpoint (fn observation =>
              let val key = observation_key observation in
                if dmem key observation_index andalso
                   checked_all checkpoint (premise_present key)
                     (hhLearnData.observation_premises observation)
                then () else raise ERR "validate_model"
                  "inconsistent observation reverse index"
              end) observations
            val _ = checked_app checkpoint (fn (fact, keys) =>
              checked_app checkpoint (fn key =>
              case Redblackmap.peek (observation_index, key) of
                  SOME {observation, ...} =>
                    if checked_exists checkpoint (fn premise =>
                      hhLearnData.fact_id_canonical premise = fact)
                      (hhLearnData.observation_premises observation)
                    then () else raise ERR "validate_model"
                      "inconsistent reverse premise"
                | NONE => raise ERR "validate_model"
                    "reverse index references absent observation") keys)
              (checked_dict_items checkpoint String.compare reverse)
          in () end
  in () end

fun validate_model model =
  validate_model_with_checkpoint (fn () => ()) model

fun restore_nb_from_integer_counts_unprofiled checkpoint
      constants metadata
      (views as TrainingViews {candidates, documents, source_proofs,
        direct_observations, observations, allowed})
      ({documents = document_rows, references, candidates = count_rows,
        observations = observation_rows} : integer_model_counts) =
  let
    val _ = Task07Probe.hit "restore"
    fun unique where_ compare items =
      if length items = length (checked_unique checkpoint compare items) then ()
      else raise ERR "restore_nb_from_integer_counts" ("duplicate " ^ where_)
    val _ = unique "integer document identity" String.compare
      (checked_map checkpoint #document document_rows)
    val document_table = foldl (fn ((row : integer_document), table) =>
      let
        val next = dadd (#document row)
          (checked_unique checkpoint Int.compare (#features row)) table
        val _ = checkpoint ()
      in next end)
      (dempty String.compare) document_rows
    val canonical_documents = checked_map checkpoint
      hhLearnData.document_canonical documents
    val _ = if length document_rows = length canonical_documents andalso
      checked_all checkpoint (fn document => dmem document document_table)
        canonical_documents then () else
      raise ERR "restore_nb_from_integer_counts"
        "integer documents do not match canonical D"
    val number = length candidates
    val _ = if length count_rows = number then () else
      raise ERR "restore_nb_from_integer_counts"
        "candidate statistic count does not match C"
    fun candidate_matches ((candidate, _),
          row : integer_candidate_counts) =
      hhLearnData.fact_id_canonical (candidate_id candidate) = #fact row andalso
      candidate_name candidate = #name row
    val _ = if checked_all checkpoint candidate_matches
      (checked_zip checkpoint (candidates, count_rows)) then () else
      raise ERR "restore_nb_from_integer_counts"
        "candidate statistics do not match canonical C order"
    val names = checked_vector checkpoint
      (checked_map checkpoint #name count_rows)
    val (_, indices) = checked_foldl checkpoint
      (fn ((name, (index, table))) =>
      if dmem name table then raise ERR "restore_nb_from_integer_counts"
        "duplicate candidate name"
      else (index + 1, dadd name index table))
      (0, dempty String.compare) (checked_map checkpoint #name count_rows)
    val identity_indices = checked_foldl checkpoint
      (fn ((((candidate, _), index), table)) =>
        dadd (hhLearnData.fact_id_canonical (candidate_id candidate))
          index table)
      (dempty String.compare)
      (checked_zip checkpoint (candidates,
        checked_tabulate checkpoint number (fn x => x)))
    val allowed_known = checked_map_partial checkpoint (fn (fact, name) =>
      case Redblackmap.peek (identity_indices,
          hhLearnData.fact_id_canonical fact) of
          SOME index => SOME (Vector.sub (names, index), name)
        | NONE => NONE) allowed
    val idf = create_idf_table_with_checkpoint checkpoint
      (checked_map checkpoint (fn (row : integer_document) =>
        (#document row, #features row)) document_rows)
    val tfreq = checked_vector checkpoint
      (checked_map checkpoint #total count_rows)
    val sfreq = checked_vector checkpoint (checked_map checkpoint (fn row =>
      checked_foldl checkpoint
        (fn ((feature, count), table) =>
          if dmem feature table then
            raise ERR "restore_nb_from_integer_counts"
              "duplicate sparse frequency"
          else dadd feature count table)
        (dempty Int.compare) (#frequencies row)) count_rows)
    val exact_observations = checked_foldl checkpoint
      (fn (observation, table) =>
        dadd (hhLearnData.observation_id_canonical
          (hhLearnData.observation_id observation)) observation table)
      (dempty String.compare) observations
    val _ = unique "observation state" String.compare
      (checked_map checkpoint #observation observation_rows)
    val _ = if length observation_rows = length observations andalso
      checked_all checkpoint
        (fn row => dmem (#observation row) exact_observations)
        observation_rows then () else
      raise ERR "restore_nb_from_integer_counts"
        "observation states do not match canonical O"
    val candidate_by_id = checked_foldl checkpoint
      (fn (((candidate, _), table)) =>
        dadd (hhLearnData.fact_id_canonical (candidate_id candidate))
          candidate table) (dempty String.compare) candidates
    fun expected_projection observation =
      let
        val premises = hhLearnData.observation_premises observation
        val complete = checked_all checkpoint (fn premise => dmem
          (hhLearnData.fact_id_canonical premise) candidate_by_id) premises
        val active = complete andalso
          checked_exists checkpoint (witness_eligible constants)
            (hhLearnData.observation_witnesses observation)
        val effective = if active then checked_map_partial checkpoint
          (fn premise =>
          case Redblackmap.peek (candidate_by_id,
              hhLearnData.fact_id_canonical premise) of
              SOME candidate =>
                if hhLearnData.fact_record_pure_logic (#fact candidate)
                then NONE
                else SOME (hhLearnData.fact_id_canonical premise)
            | NONE => NONE) premises else []
      in (active, effective) end
    fun observation_state_of (row : integer_observation_state) =
      let
        val observation = dfind (#observation row) exact_observations
        val document = hhLearnData.document_canonical
          (hhLearnData.observation_document observation)
        val expected_features = dfind document document_table
        val (expected_active, expected_effective) =
          expected_projection observation
        val _ = if #features row = expected_features andalso
          #active row = expected_active andalso
          #effective row = expected_effective then () else
          raise ERR "restore_nb_from_integer_counts"
            "invalid restored observation projection"
      in
        {observation = observation, active = #active row,
         effective = #effective row, features = #features row} :
        observation_state
      end
    val observation_states = checked_foldl checkpoint (fn (row, table) =>
      dadd (#observation row) (observation_state_of row) table)
      (dempty String.compare) observation_rows
    fun add_reverse (observation, table) =
      let val key = hhLearnData.observation_id_canonical
        (hhLearnData.observation_id observation)
      in checked_foldl checkpoint (fn (premise, reverse) =>
        let val fact = hhLearnData.fact_id_canonical premise in
          case Redblackmap.peek (reverse, fact) of
              NONE => dadd fact [key] reverse
            | SOME keys => dadd fact (key :: keys) reverse
        end) table (hhLearnData.observation_premises observation)
      end
    val reverse = checked_foldl checkpoint add_reverse
      (dempty String.compare) observations
    val reference_table = checked_foldl checkpoint
      (fn ((document, count), table) =>
      if dmem document table then raise ERR "restore_nb_from_integer_counts"
        "duplicate document reference"
      else dadd document count table)
      (dempty String.compare) references
    fun increment_reference document table = increment
      (hhLearnData.document_canonical document) table
    val expected_references = checked_foldl checkpoint
      (fn ((_, document), table) => increment_reference document table)
      (checked_foldl checkpoint
        (fn (observation, table) => increment_reference
          (hhLearnData.observation_document observation) table)
        (checked_foldl checkpoint (fn (source, table) => increment_reference
          (hhLearnData.source_proof_document source) table)
          (dempty String.compare) source_proofs) direct_observations)
      candidates
    val _ = if checked_dict_items checkpoint String.compare reference_table =
      checked_dict_items checkpoint String.compare expected_references
      then () else
      raise ERR "restore_nb_from_integer_counts"
        "restored document references disagree with canonical view"
    val result : nb_model =
      {constants = constants, idf = idf, names = names, indices = indices,
       tfreq = tfreq, sfreq = sfreq,
       allowed = checked_map checkpoint #2 allowed,
       allowed_known = allowed_known, views = SOME views,
       identity = SOME {generation = 0, source = #source metadata,
         schema = #schema metadata, policy = #policy metadata},
       incremental = SOME {observations = observation_states,
         reverse = reverse, documents = document_table,
         references = reference_table}}
    val _ = validate_model_with_checkpoint checkpoint result
  in result end

fun restore_nb_from_integer_counts_with_checkpoint checkpoint
      constants metadata views counts =
  hhReadinessMetrics.measure hhReadinessMetrics.Sparse (fn () =>
    restore_nb_from_integer_counts_unprofiled
      (fn () => (hhReadinessMetrics.checkpoint (); checkpoint ()))
      constants metadata views counts)

fun restore_nb_from_integer_counts constants metadata views counts =
  restore_nb_from_integer_counts_with_checkpoint (fn () => ())
    constants metadata views counts

fun nb_allowed_thmids ({allowed, ...} : nb_model) = allowed
fun nb_training_views ({views, ...} : nb_model) = views
fun nb_document_count ({idf, ...} : nb_model) = idf_nfacts idf
fun nb_document_frequency ({idf, ...} : nb_model) =
  document_frequency idf
fun nb_idf ({idf, ...} : nb_model) = idf_of idf

fun nb_thmids ({names, ...} : nb_model) = Vector.foldr op:: [] names

fun model_index ({indices, ...} : nb_model) thmid =
  Redblackmap.peek (indices, thmid)

fun nb_tfreq (model as {tfreq, ...} : nb_model) thmid =
  case model_index model thmid of
      SOME index => SOME (Vector.sub (tfreq, index))
    | NONE => NONE

fun nb_sfreq (model as {sfreq, ...} : nb_model) thmid feature =
  case model_index model thmid of
      SOME index => Redblackmap.peek (Vector.sub (sfreq, index), feature)
    | NONE => NONE

fun nb_knows_feature ({idf, ...} : nb_model) feature =
  Option.isSome (idf_of idf feature)

fun known_goal_features ({idf, ...} : nb_model) goal_features =
  let
    fun add ((feature, weight), table) =
      if Option.isSome (idf_of idf feature) then
        case Redblackmap.peek (table, feature) of
            SOME old => dadd feature (old + weight) table
          | NONE => dadd feature weight table
      else table
  in
    dlist (foldl add (dempty Int.compare) goal_features)
  end

fun model_idf ({idf, ...} : nb_model) feature =
  case idf_of idf feature of
      SOME weight => weight
    | NONE => raise ERR "nb_score_parts" "model feature has no IDF weight"

fun nb_score_parts_prepared (model as
      {constants, tfreq, sfreq, ...} : nb_model)
      prepared_goal_features thmid =
  case model_index model thmid of
      NONE => NONE
    | SOME index =>
        let
          val total_frequency = Real.fromInt (Vector.sub (tfreq, index))
          val fact_features = Vector.sub (sfreq, index)
          fun add_goal ((feature, weight),
                (positive, absent, remaining)) =
            let val feature_idf = model_idf model feature in
              case Redblackmap.peek (remaining, feature) of
                  SOME frequency =>
                    (positive + weight * feature_idf *
                       Math.ln (#pos_weight constants *
                         Real.fromInt frequency / total_frequency),
                     absent, drem feature remaining)
                | NONE =>
                    (positive,
                     absent + weight * feature_idf *
                       #def_val constants,
                     remaining)
            end
          val prior = #init_val constants * Math.ln total_frequency
          val (positive, absent, remaining) = foldl add_goal
            (0.0, 0.0, fact_features)
            prepared_goal_features
          fun add_negative (feature, frequency, sum) =
            let
              val feature_idf = model_idf model feature
            in
              sum + feature_idf * Math.ln
                (1.0 - Real.fromInt (frequency - 1) / total_frequency)
            end
          val negative = #tau constants *
            dfoldl add_negative 0.0 remaining
          val total = prior + positive + absent + negative
        in
          SOME {prior = prior, positive = positive, absent = absent,
                negative = negative, total = total}
        end

fun nb_score_parts model goal_features thmid =
  nb_score_parts_prepared model
    (known_goal_features model goal_features) thmid

fun nb_scores model {pool, goal_features} =
  let
    (* Normalization is query-wide.  Keeping it outside the candidate loop is
       load-bearing for the large pools used by the live hammer. *)
    val prepared_goal_features = known_goal_features model goal_features
  in
    List.mapPartial
      (fn thmid =>
        case nb_score_parts_prepared model prepared_goal_features thmid of
            SOME parts => SOME (thmid, #total parts)
          | NONE => NONE)
      pool
  end

fun take count items =
  #1 (part_n count items)

fun nb_rank model {pool, goal_features, n} =
  nb_scores model {pool = pool, goal_features = goal_features}
  |> Listsort.sort
       (fn ((_, left), (_, right)) => Real.compare (right, left))
  |> take n
  |> map #1

fun nb_rank_mapped model {pool, goal_features, n} =
  let
    val prepared_goal_features = known_goal_features model goal_features
    val scores = List.mapPartial (fn (learned, visible) =>
      case nb_score_parts_prepared model prepared_goal_features learned of
          SOME parts => SOME (visible, #total parts)
        | NONE => NONE) pool
  in
    scores
    |> Listsort.sort
         (fn ((_, left), (_, right)) => Real.compare (right, left))
    |> take n
    |> map #1
  end

fun nb_rank_allowed (model as {allowed_known, ...} : nb_model)
      {goal_features, n} =
  nb_rank_mapped model
    {pool = allowed_known, goal_features = goal_features, n = n}

type scored_facts = (mlThmData.thmid * real) list
type mesh_channel = real * (scored_facts * mlThmData.thmid list)

fun steep_weight rank =
  Math.pow (#steep_base default_constants,
    Math.ln (Real.fromInt (rank + 1)) /
      Math.ln (#log_base default_constants))

fun smooth_weight rank =
  Math.pow (#smooth_base default_constants,
    #smooth_exponent default_constants -
    #smooth_rank_factor default_constants * Real.fromInt rank) +
  #smooth_offset default_constants

fun weight_facts weight facts =
  Portable.mapi (fn index => fn fact => (fact, weight index)) facts

val weight_facts_steeply = weight_facts steep_weight
val weight_facts_smoothly = weight_facts smooth_weight

fun average [] = 0.0
  | average values =
      foldl op+ 0.0 values / Real.fromInt (length values)

fun normalize_scores _ [] = []
  | normalize_scores max_facts scores =
      let
        val mean = average (map #2 (take max_facts scores))
      in
        map (fn (fact, score) => (fact, score / mean)) scores
      end

fun member_by eq facts fact =
  List.exists (fn other => eq (fact, other)) facts

fun distinct_by eq facts =
  foldl (fn (fact, result) =>
    if member_by eq result fact then result else result @ [fact]) [] facts

fun distinct facts = distinct_by (op =) facts

fun name_set names =
  foldl (fn (name, set) => dadd name () set)
    (dempty String.compare) names

fun member_set set item = dmem item set

fun scaled_average [] = 0
  | scaled_average values =
      Real.ceil (#scaled_avg_factor default_constants *
        foldl op+ 0.0 values) div length values

fun mesh_facts_by _ max_facts [] = []
  | mesh_facts_by fact_eq max_facts [(_, (selected, unknown))] =
      distinct_by fact_eq
        (map #1 (take max_facts selected) @
         take (max_facts - Int.min (max_facts, length selected)) unknown)
  | mesh_facts_by fact_eq max_facts channels =
      if max_facts <= 0 then []
      else
        let
          fun prepare (weight, (selected, unknown)) =
            (weight,
             normalize_scores max_facts selected,
             unknown)
          val prepared = map prepare channels
          fun insert_candidate fact candidates =
            if member_by fact_eq candidates fact then candidates
            else fact :: candidates
          fun add_channel ((_, (selected, _)), candidates) =
            foldl (fn ((fact, _), result) =>
              insert_candidate fact result) candidates
              (take max_facts selected)
          val candidates = foldl add_channel [] channels
          fun contribution fact (weight, selected, unknown) =
            case List.find (fn (other, _) => fact_eq (fact, other))
                selected of
                SOME (_, score) => SOME (weight * score)
              | NONE =>
                  if member_by fact_eq unknown fact then NONE else SOME 0.0
          fun score index fact =
            (scaled_average (List.mapPartial (contribution fact) prepared),
             index, fact)
          fun compare ((left, left_index, _),
                       (right, right_index, _)) =
            case Int.compare (right, left) of
                EQUAL => Int.compare (left_index, right_index)
              | order => order
        in
          Portable.mapi score candidates
          |> Listsort.sort compare
          |> take max_facts
          |> map #3
        end

fun mesh_facts max_facts channels =
  mesh_facts_by (op =) max_facts channels

fun intersection_in_order_by eq right left =
  filter (member_by eq right) left

fun subtract_by eq removed items =
  filter (not o member_by eq removed) items

fun merge_mash_channels_by fact_eq
      {max_facts, suggestions, facts, chained, unknown} =
  let
    val proximate = take (#max_proximity_facts default_constants) facts
    val unknown_chained = intersection_in_order_by fact_eq unknown chained
    val unknown_proximate = intersection_in_order_by fact_eq unknown proximate
    val used_unknown = unknown_chained @ unknown_proximate
    val channels =
      [(#chained_weight default_constants,
        (map (fn fact => (fact, #unit_weight default_constants))
          unknown_chained, [])),
       (#proximity_weight default_constants,
        (weight_facts_smoothly unknown_proximate, [])),
       (#learner_weight default_constants,
        (weight_facts_steeply suggestions, unknown))]
  in
    (mesh_facts_by fact_eq max_facts channels,
     subtract_by fact_eq used_unknown unknown)
  end

fun merge_mash_channels parameters =
  merge_mash_channels_by (op =) parameters

fun over_request n =
  n * #over_request_numerator default_constants div
    #over_request_denominator default_constants

fun exclude_and_take excluded n facts =
  take n (filter (not o excluded) facts)

type context_metadata =
  {model_generation : IntInf.int,
   source_view : string,
   feature_schema : string,
   policy : string,
   selection : string}

type context =
  {thmdata : mlThmData.thmdata,
   idf : idf_table,
   model : nb_model,
   statures : hhStature.statures,
   mepo : hhMePo.context option ref,
   mepo_builder : unit -> hhMePo.context,
   dependencies : dep_table,
   fact_eq : mlThmData.thmid * mlThmData.thmid -> bool,
   pool_order : mlThmData.thmid list,
   metadata : context_metadata}

val default_context_metadata : context_metadata =
  {model_generation = 0, source_view = "live",
   feature_schema = "mlFeature.v1",
   policy = training_policy_schema, selection = "default"}

val mepo_build_count = ref 0
fun mepo_context_builds () = !mepo_build_count

type cache_key = string * (mlThmData.thmid * mlFeature.fea) list *
  context_metadata
val context_cache = ref (NONE : (cache_key * context) option)

fun clean_context_cache () =
  (context_cache := NONE; mepo_build_count := 0;
   clean_target_thmdata_cache ())

fun context_key_for current thmdata metadata =
  (current, #2 thmdata, metadata)

fun same_metadata (left : context_metadata, right : context_metadata) =
  #model_generation left = #model_generation right andalso
  #source_view left = #source_view right andalso
  #feature_schema left = #feature_schema right andalso
  #policy left = #policy right andalso
  #selection left = #selection right

fun same_key ((left_current, left_facts, left_metadata),
              (right_current, right_facts, right_metadata)) =
  left_current = right_current andalso left_facts = right_facts
  andalso same_metadata (left_metadata, right_metadata)

fun conclusion_table facts =
  foldl
    (fn ((thmid, _), table) =>
      case conclusion_of thmid of
          SOME conclusion => dadd thmid conclusion table
        | NONE => table)
    (dempty String.compare) facts

fun same_proposition conclusions (left, right) =
  left = right orelse
  case (Redblackmap.peek (conclusions, left),
        Redblackmap.peek (conclusions, right)) of
      (SOME left_conclusion, SOME right_conclusion) =>
        Term.aconv left_conclusion right_conclusion
    | _ => false

fun make_context_internal current
      {thmdata = thmdata as (_, facts),
       model_thmdata = model_thmdata as (_, model_facts),
       dependencies, statures, mepo_builder, metadata,
       fact_conclusions, model_override} =
  let
    val idf = create_idf_table model_facts
    val model = case model_override of
        SOME value => value
      | NONE => train_nb_from_thmdata default_constants idf dependencies
          statures model_thmdata
    val fact_eq = same_proposition fact_conclusions
  in
    {thmdata = thmdata, idf = idf, model = model,
     statures = statures,
     mepo = ref NONE, mepo_builder = mepo_builder,
     dependencies = dependencies, fact_eq = fact_eq,
     pool_order = map #1 facts, metadata = metadata}
  end

fun make_context_for_with_metadata current metadata
      {thmdata = thmdata as (_, facts),
       model_thmdata = model_thmdata as (_, model_facts),
       dependencies} =
  let
    val statures = hhStature.create_statures_for current
  in
    make_context_internal current
      {thmdata = thmdata, model_thmdata = model_thmdata,
       dependencies = dependencies, statures = statures,
       mepo_builder = fn () => hhMePo.create_context_for current thmdata
         statures,
       metadata = metadata,
       fact_conclusions = conclusion_table facts, model_override = NONE}
  end

fun make_context_for current parameters =
  make_context_for_with_metadata current default_context_metadata parameters

fun make_context_from_captured
      {current_theory, thmdata, model_thmdata, dependencies, statures,
       captured_facts, mepo_facts, metadata} =
  let
    val fact_conclusions = foldl (fn (fact, table) =>
      dadd (#thmid fact) (#concl fact) table)
      (dempty String.compare) captured_facts
  in
    make_context_internal current_theory
      {thmdata = thmdata, model_thmdata = model_thmdata,
       dependencies = dependencies, statures = statures,
       mepo_builder = fn () =>
         hhMePo.make_context_from_captured
           {current_theory = current_theory, facts = mepo_facts},
       metadata = metadata, fact_conclusions = fact_conclusions,
       model_override = NONE}
  end

fun make_context_from_captured_model
      {current_theory, thmdata, model, dependencies, statures,
       captured_facts, mepo_facts, metadata} =
  let
    val fact_conclusions = foldl (fn (fact, table) =>
      dadd (#thmid fact) (#concl fact) table)
      (dempty String.compare) captured_facts
    val model_thmdata = training_candidate_thmdata
      (case nb_training_views model of
           SOME views => views
         | NONE =>
             raise ERR "make_context_from_captured_model"
               "persistent model has no captured training view")
  in
    make_context_internal current_theory
      {thmdata = thmdata, model_thmdata = model_thmdata,
       dependencies = dependencies, statures = statures,
       mepo_builder = fn () =>
         hhMePo.make_context_from_captured
           {current_theory = current_theory, facts = mepo_facts},
       metadata = metadata, fact_conclusions = fact_conclusions,
       model_override = SOME model}
  end

fun make_context_with_metadata
      {current_theory, thmdata, model_thmdata, dependencies, statures,
       captured_facts, mepo_facts, metadata} =
  make_context_from_captured
    {current_theory = current_theory, thmdata = thmdata,
     model_thmdata = model_thmdata, dependencies = dependencies,
     statures = statures, captured_facts = captured_facts,
     mepo_facts = mepo_facts, metadata = metadata}

val create_context_from_captured = make_context_from_captured

fun make_context parameters =
  make_context_for (Theory.current_theory ()) parameters

fun build_context_for current metadata thmdata = make_context_for_with_metadata
  current metadata
  {thmdata = thmdata, model_thmdata = thmdata,
   dependencies = create_dep_table thmdata}

fun create_context_for_with_metadata current thmdata metadata =
  let
    val key = context_key_for current thmdata metadata
    fun rebuild () =
      let val context = build_context_for current metadata thmdata in
        context_cache := SOME (key, context);
        context
      end
  in
    case !context_cache of
        SOME (cached_key, context) =>
          if same_key (key, cached_key) then context else rebuild ()
      | NONE => rebuild ()
  end

fun create_context_for current thmdata =
  create_context_for_with_metadata current thmdata default_context_metadata

fun create_context thmdata =
  create_context_for (Theory.current_theory ()) thmdata

fun context_thmids ({pool_order, ...} : context) = pool_order

fun context_metadata ({metadata, ...} : context) = metadata

fun context_mepo ({mepo, mepo_builder, ...} : context) =
  case !mepo of
      SOME value => value
    | NONE =>
        let
          val value = (mepo_build_count := !mepo_build_count + 1;
                       hhReadinessMetrics.measure
                         hhReadinessMetrics.MePo mepo_builder)
        in mepo := SOME value; value end

fun restrict_thmdata ({thmdata = (weights, facts), ...} : context) NONE =
      (weights, facts)
  | restrict_thmdata ({thmdata = (weights, facts), ...} : context)
      (SOME requested) =
      let val wanted = name_set requested in
        (weights, filter (member_set wanted o #1) facts)
      end

fun unknown_facts model facts =
  List.mapPartial
    (fn (thmid, _) =>
      if Option.isSome (model_index model thmid) then NONE else SOME thmid)
    facts

fun add_thmdep dependencies allowed max_facts predictions =
  let
    val allowed_set = name_set allowed
    fun admitted name = member_set allowed_set name
    fun with_dependencies prediction =
      if not (admitted prediction) then []
      else prediction ::
        (case dependencies_of dependencies prediction of
             SOME names => filter admitted names
           | NONE => [])
  in
    take max_facts
      (distinct (List.concat (map with_dependencies predictions)))
  end

type mash_result =
  {ranking : mlThmData.thmid list,
   unknown : mlThmData.thmid list,
   learner : mlThmData.thmid list,
   max_suggestions : int}

fun mash_leg_with_features
      ({model, dependencies, fact_eq, ...} : context)
      restricted goal_features max_facts =
  if max_facts <= 0 then
    {ranking = [], unknown = [], learner = [], max_suggestions = 0}
  else
    let
      val (weights, facts) = restricted
      val pool = map #1 facts
      val weighted_goal_features = map
        (fn feature => (feature, #unit_weight default_constants))
        goal_features
      val max_suggestions =
        #max_suggestions_factor default_constants * max_facts +
        #max_suggestions_extra default_constants
      val nb = nb_rank model
        {pool = pool, goal_features = weighted_goal_features,
         n = max_suggestions}
      val knn = mlNearestNeighbor.thmknn (weights, facts) max_suggestions
        goal_features
      val learner = mesh_facts max_suggestions
        [(#nb_mesh_weight default_constants,
          (weight_facts_steeply nb, [])),
         (#knn_mesh_weight default_constants,
          (weight_facts_steeply knn, []))]
      val (merged, remaining_unknown) = merge_mash_channels_by fact_eq
        {max_facts = max_suggestions, suggestions = learner,
         facts = pool, chained = [], unknown = unknown_facts model facts}
    in
      {ranking = add_thmdep dependencies pool max_facts merged,
       unknown = remaining_unknown, learner = learner,
       max_suggestions = max_suggestions}
    end

fun mash_leg context restricted goal max_facts =
  mash_leg_with_features context restricted
    (mlFeature.fea_of_goal true goal) max_facts

fun mash_details context {pool, goal, max_facts} =
  mash_leg context (restrict_thmdata context pool) goal max_facts

fun is_induction statures thmid =
  #induction (hhStature.stature_of statures thmid)

fun rank_with_goal_features
      (context as {model, statures, fact_eq, ...} : context)
      {filter, pool, goal, goal_features, n} =
  let
    val restricted as (_, facts) = restrict_thmdata context pool
    val pool_names = map #1 facts
    val generous = over_request n
    fun in_pool ranking =
      List.filter (fn name => List.exists (fn allowed => allowed = name)
        pool_names) ranking
    fun mepo_leg () =
      let
        val mepo = context_mepo context
        val mepo_context =
          case pool of
              NONE => mepo
            | SOME _ => hhMePo.restrict_context mepo pool_names
      in hhMePo.mepo_rank mepo_context goal generous end
    fun mash () = mash_leg_with_features context restricted goal_features
      generous
    fun finish ranking =
      exclude_and_take (is_induction statures) n ranking
  in
    case filter of
        "none" => pool_names
      | "knn" => in_pool (mlNearestNeighbor.thmknn_wdep restricted n
          goal_features)
      | "mepo" => finish (mepo_leg ())
      | "mash" => finish (#ranking (mash ()))
      | "mesh" =>
          let
            (* Each component is a complete standalone leg before MeSh sees
               it: over-request, exclude induction facts, and refill to the
               caller's bound.  Meshing the raw over-requested lists and
               excluding only afterwards changes both normalization and the
               candidate cutoff. *)
            val mepo_ranking = finish (mepo_leg ())
            val mash_result = mash ()
            val mash_ranking = finish (#ranking mash_result)
            val unknown = #unknown mash_result
          in
            mesh_facts_by fact_eq n
              [(#final_mepo_weight default_constants,
                (weight_facts_steeply mepo_ranking, [])),
               (#final_mash_weight default_constants,
                (weight_facts_steeply mash_ranking, unknown))]
          end
      | _ => raise ERR "rank" ("unknown premise filter " ^ filter)
  end

fun rank context {filter, pool, goal, n} =
  let
    val strings = hhReadinessMetrics.measure hhReadinessMetrics.Extraction
      (fn () => (hhReadinessMetrics.count "goal_feature_rows" 1;
                 mlFeature.sfea_of_goal true goal))
    val features = hhReadinessMetrics.measure hhReadinessMetrics.Conversion
      (fn () =>
        let
          val result = mk_fast_set Int.compare (map (fn value =>
            (hhReadinessMetrics.checkpoint (); hash_string value)) strings)
          val _ = hhReadinessMetrics.count "goal_conversions"
            (IntInf.fromInt (length strings))
        in result end)
  in rank_with_goal_features context
    {filter = filter, pool = pool, goal = goal,
     goal_features = features, n = n}
  end

type training_ranker = context
type training_binding = {name : mlThmData.thmid, theorem : Thm.thm}
type captured_training_row =
  {name : mlThmData.thmid, theorem : Thm.thm,
   fact : hhLearnData.fact_record, owner : string, number : int}

fun training_ranker {current_theory, views} =
  let
    val thmdata = training_candidate_thmdata views
    val base : context = build_context_for current_theory
      default_context_metadata thmdata
  in
    {thmdata = #thmdata base, idf = #idf base,
     model = train_nb_from_views default_constants views,
     statures = #statures base, mepo = ref NONE,
     mepo_builder = #mepo_builder base,
     dependencies = #dependencies base, fact_eq = #fact_eq base,
     pool_order = #pool_order base, metadata = #metadata base} : context
  end

type checked_training_binding =
  {name : mlThmData.thmid, id : hhLearnData.fact_id,
   theorem : Thm.thm, owner : string, number : int}
datatype captured_training_bindings = CapturedTrainingBindings of
  {context : Context.t,
   rows : (string, checked_training_binding) Redblackmap.dict}

fun capture_training_bindings {context, bindings} =
  let
    fun check ({name, id, theorem}, table) =
      let
        val _ = if dmem name table then
            raise ERR "capture_training_bindings"
              ("duplicate captured theorem " ^ name)
          else ()
        val saved = hhLearnData.fact_id_name id
        val resolved = case saved of
            NONE => hhLearnData.local_fact_id_in context
              (Thm.dest_thm theorem)
          | SOME saved =>
              let val (owner, local_name) = split_string "Theory." saved in
                hhLearnData.saved_fact_id_in context
                  {owner = owner, name = local_name,
                   statement = Thm.dest_thm theorem}
              end
        val depid = Dep.depid_of (Tag.dep_of (Thm.tag theorem))
        val owner = Dep.depthy_of depid
        val number = Dep.depnumber_of depid
        val owner_matches = case saved of NONE => true
          | SOME saved => #1 (split_string "Theory." saved) = owner
        val _ = if hhLearnData.fact_id_equal (id, resolved) andalso
          hhLearnData.fact_id_statement id =
            hhLearnData.fact_id_statement resolved andalso
          owner_matches then () else
          raise ERR "capture_training_bindings"
            ("captured theorem is rebound for candidate " ^ name)
        val row : checked_training_binding =
          {name = name, id = resolved, theorem = theorem,
           owner = owner, number = number}
      in dadd name row table end
    val rows = foldl check (dempty String.compare) bindings
  in CapturedTrainingBindings {context = context, rows = rows} end

fun training_ranker_from_captured_bindings
    {current_theory, views,
     bindings = CapturedTrainingBindings {context, rows = bindings}} =
  let
    val thmdata = training_candidate_thmdata views
    val candidates = case views of
        TrainingViews {candidates, ...} => map #1 candidates
    val names = map candidate_name candidates
    val _ = if length names = length (distinct names) then () else
      raise ERR "training_ranker_from_captured_bindings"
        "duplicate projected candidate name"
    fun candidate_row candidate : captured_training_row =
      let
        val name = candidate_name candidate
        val binding = case Redblackmap.peek (bindings, name) of
            SOME row => row
          | NONE => raise ERR "training_ranker_from_captured_bindings"
              ("missing captured theorem " ^ name)
        val fact = #fact candidate
        val candidate_id = hhLearnData.fact_record_id fact
        val _ = if hhLearnData.fact_id_equal
          (candidate_id, #id binding) andalso
          hhLearnData.fact_id_statement candidate_id =
            hhLearnData.fact_id_statement (#id binding) then () else
          raise ERR "training_ranker_from_captured_bindings"
            ("captured theorem is rebound for candidate " ^ name)
      in
        {name = name, theorem = #theorem binding, fact = fact,
         owner = #owner binding, number = #number binding}
      end
    (* Preserve the projected candidate order, including tie-breaking. *)
    val rows = map candidate_row candidates
    fun dependency_name (owner, number) =
      case List.find (fn row =>
        #owner row = owner andalso #number row = number) rows of
          NONE => NONE
        | SOME row => SOME (#name row)
    val dependencies = dep_table_of (map (fn row =>
      (#name row, List.mapPartial dependency_name
        (hhLearnData.fact_record_human_dependency_order (#fact row)))) rows)
    val stature_facts = map (fn row =>
      {thmid = #name row, conclusion = Thm.concl (#theorem row),
       definition = hhLearnData.fact_record_definition (#fact row)} :
        hhStature.captured_fact) rows
    val statures = hhStature.create_statures_from_context context
      {current_theory = current_theory, facts = stature_facts}
    val captured_facts = map (fn row =>
      {thmid = #name row, theory = #owner row,
       concl = Thm.concl (#theorem row),
       stature = hhStature.stature_of statures (#name row)} :
        hhMePo.captured_fact) rows
    val model = train_nb_from_views default_constants views
    val base : context = make_context_from_captured_model
      {current_theory = current_theory, thmdata = thmdata,
       model = model, dependencies = dependencies, statures = statures,
       captured_facts = captured_facts,
       mepo_facts = captured_facts, metadata = default_context_metadata}
  in
    base
  end

fun training_ranker_captured
    {context, current_theory, views,
     bindings : training_binding list} =
  let
    val candidates = case views of
        TrainingViews {candidates, ...} => map #1 candidates
    val names = map candidate_name candidates
    val binding_names = map #name bindings
    val _ = if Listsort.sort String.compare names =
      Listsort.sort String.compare binding_names andalso
      length names = length (distinct names) then () else
      raise ERR "training_ranker_captured"
        "captured theorem bindings disagree with the projected candidates"
    val table = foldl (fn (row, table) => dadd (#name row) row table)
      (dempty String.compare) bindings
    val checked = capture_training_bindings
      {context = context, bindings = map (fn candidate =>
        {name = candidate_name candidate,
         id = candidate_id candidate,
         theorem = #theorem (dfind (candidate_name candidate) table)})
        candidates}
  in training_ranker_from_captured_bindings
    {current_theory = current_theory, views = views, bindings = checked} end

fun rank_training ranker {goal, goal_features, filter, n} =
  rank_with_goal_features ranker
    {filter = filter, pool = NONE, goal = goal,
     goal_features = goal_features, n = n}

fun rank_training_views
    {current_theory, views, goal, goal_features, filter, n} =
  rank_training (training_ranker
    {current_theory = current_theory, views = views})
    {goal = goal, goal_features = goal_features, filter = filter, n = n}

end
