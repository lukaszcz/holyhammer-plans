structure hhEvalChronology :> hhEvalChronology =
struct

datatype learning_condition = StaticProofs | IncrementalHumanProofs

fun condition_name StaticProofs profile = "static-proof/" ^ profile
  | condition_name IncrementalHumanProofs profile =
      "incremental-human/" ^ profile

fun digest text =
  let
    val bytes = Byte.stringToBytes text
    val size = Word8Vector.length bytes
    fun input (offset, wanted) =
      let
        val count = Int.min (wanted, size - offset)
        val chunk = Word8Vector.tabulate
          (count, fn index => Word8Vector.sub (bytes, offset + index))
      in
        (chunk, offset + count)
      end
  in
    SHA1.sha1String input 0
  end

fun frame text = Int.toString (String.size text) ^ ":" ^ text
fun digest_parts label parts = digest
  (String.concat (map frame (label :: parts)))

(* Exact buckets retain duplicate cardinality and original input order. *)
fun bucket_index compare key values = foldr (fn (value, table) =>
  let val identity = key value
      val old = Option.getOpt (Redblackmap.peek (table, identity), [])
  in Redblackmap.insert (table, identity, value :: old) end)
  (Redblackmap.mkDict compare) values
fun bucket table key = Option.getOpt (Redblackmap.peek (table, key), [])
fun named_index label rows =
  let
    val table = bucket_index String.compare #1 rows
    fun find name = case bucket table name of
        [(_, value)] => value
      | [] => raise Fail ("missing chronological " ^ label ^ ": " ^ name)
      | _ => raise Fail ("duplicate chronological " ^ label ^ ": " ^ name)
  in find end

fun unique_strings label values =
  let
    val sorted = Listsort.sort String.compare values
    fun check [] = ()
      | check [_] = ()
      | check (left :: (rest as right :: _)) =
          if left = right then raise Fail ("duplicate " ^ label ^ ": " ^ left)
          else check rest
  in
    check sorted;
    sorted
  end

fun eligible_witness witness =
  let
    val evidence = hhLearnData.source_witness_evidence witness
  in
    hhLearnData.source_witness_provenance witness =
      hhLearnData.HumanProof andalso
    hhLearnData.source_witness_eligible witness andalso
    hhLearnData.source_witness_admitted witness andalso
    not (hhLearnData.source_witness_definition witness) andalso
    hhLearnData.dependency_intact evidence andalso
    hhLearnData.dependency_original_count evidence <=
      #max_dependencies hhLearn.default_constants
  end

fun eligible_observation observation =
  List.exists eligible_witness
    (hhLearnData.observation_witnesses observation)

fun merge_observation_rows observations =
  let
    fun collect [] = []
      | collect (first :: rest) =
          let
            fun loop current [] result = List.rev (current :: result)
              | loop current (next :: tail) result =
                  if hhLearnData.observation_compare (current, next) = EQUAL
                  then loop (hhLearnData.merge_observation current next)
                    tail result
                  else loop next tail (current :: result)
          in
            loop first rest []
          end
  in
    collect (Listsort.sort hhLearnData.observation_compare observations)
  end

datatype goal = Goal of
  {theory : string, journal_id : string, identity : string,
   dep_number : int, qualified_name : string,
   fact : hhLearnData.fact_record, document : hhLearnData.document_id,
   observations : hhLearnData.proof_observation list}

fun goal (fields :
    {theory : string, journal_id : string, dep_number : int,
     qualified_name : string, fact : hhLearnData.fact_record,
     document : hhLearnData.document_id,
     observations : hhLearnData.proof_observation list}) =
  let
    val theory = #theory fields
    val journal_id = #journal_id fields
    val dep_number = #dep_number fields
    val qualified_name = #qualified_name fields
    val fact = #fact fields
    val document = #document fields
    val observations = Listsort.sort hhLearnData.observation_compare
      (List.filter eligible_observation (#observations fields))
    val fact_id = hhLearnData.fact_record_id fact
    val variant = hhLearnData.document_variant document
    val _ = if theory <> "" andalso journal_id <> "" andalso
      qualified_name <> "" andalso dep_number >= 0 then ()
      else raise Fail "invalid chronological goal identity"
    val _ = if hhLearnData.subject_equal
      (hhLearnData.fact_subject fact_id,
       hhLearnData.feature_variant_subject variant) then ()
      else raise Fail "chronological goal fact/document mismatch"
    val document_id = hhLearnData.document_canonical document
    val _ = if List.all (fn observation =>
      hhLearnData.document_canonical
        (hhLearnData.observation_document observation) = document_id)
      observations then ()
      else raise Fail "chronological goal observation/document mismatch"
    val _ = unique_strings "chronological observation"
      (map (hhLearnData.observation_id_canonical o
        hhLearnData.observation_id) observations)
  in
    Goal {theory = theory, journal_id = journal_id,
      identity = hhLearnData.fact_id_canonical fact_id,
      dep_number = dep_number, qualified_name = qualified_name,
      fact = fact, document = document, observations = observations}
  end

fun goal_theory (Goal {theory, ...}) = theory
fun goal_journal_id (Goal {journal_id, ...}) = journal_id
fun goal_identity (Goal {identity, ...}) = identity
fun goal_dep_number (Goal {dep_number, ...}) = dep_number
fun goal_qualified_name (Goal {qualified_name, ...}) = qualified_name
fun goal_fact (Goal {fact, ...}) = fact
fun goal_document (Goal {document, ...}) = document
fun goal_observations (Goal {observations, ...}) = observations
fun goal_eligible goal = not (null (goal_observations goal))

fun db_class_name hhLearnData.AxiomClass = "axiom"
  | db_class_name hhLearnData.DefinitionClass = "definition"
  | db_class_name hhLearnData.TheoremClass = "theorem"

fun bool_name value = if value then "true" else "false"

fun goal_parts item =
  let
    val fact = goal_fact item
    fun dependency (name, ordinal) =
      frame name ^ frame (Int.toString ordinal)
    fun observation_parts observation =
      ["observation",
       hhLearnData.document_canonical
         (hhLearnData.observation_document observation),
       String.concat (map (frame o hhLearnData.fact_id_canonical)
         (hhLearnData.observation_premises observation)),
       String.concat (map frame (Listsort.sort String.compare
         (map hhLearnData.source_witness_canonical
           (hhLearnData.observation_witnesses observation))))]
  in
    ["goal", goal_identity item, Int.toString (goal_dep_number item),
     goal_qualified_name item, "fact",
     String.concat (map frame (hhLearnData.fact_record_aliases fact)),
     hhLearnData.feature_variant_canonical
       (hhLearnData.fact_record_variant fact),
     db_class_name (hhLearnData.fact_record_db_class fact),
     bool_name (hhLearnData.fact_record_definition fact),
     bool_name (hhLearnData.fact_record_pure_logic fact),
     Int.toString (hhLearnData.fact_record_inventory_ordinal fact),
     String.concat (map (frame o dependency)
       (hhLearnData.fact_record_human_dependency_order fact)),
     "document", hhLearnData.document_canonical (goal_document item)] @
    List.concat (map observation_parts (goal_observations item))
  end

fun compare_goal (left, right) =
  case Int.compare (goal_dep_number left, goal_dep_number right) of
      EQUAL => String.compare
        (goal_qualified_name left, goal_qualified_name right)
    | order => order

datatype theory = Theory of
  {name : string, identity : string, parents : string list,
   goals : goal list}

fun theory {name, identity, parents, goals} =
  let
    val _ = if name <> "" andalso identity <> "" then ()
      else raise Fail "invalid chronological theory identity"
    val parents' = unique_strings "chronological theory parent" parents
    val _ = if List.exists (fn parent => parent = name) parents' then
      raise Fail ("chronological theory is its own parent: " ^ name)
      else ()
    val goals' = Listsort.sort compare_goal goals
    val _ = if List.all (fn item => goal_theory item = name) goals' then ()
      else raise Fail ("chronological goal belongs to another theory: " ^ name)
    val _ = unique_strings "chronological qualified goal"
      (map goal_qualified_name goals')
    val _ = unique_strings "chronological goal identity"
      (map goal_identity goals')
  in
    Theory {name = name, identity = identity, parents = parents',
      goals = goals'}
  end

fun theory_name (Theory {name, ...}) = name
fun theory_identity (Theory {identity, ...}) = identity
fun theory_parents (Theory {parents, ...}) = parents
fun theory_goals (Theory {goals, ...}) = goals

fun chronology_parent ({name, hash} : hhTheoryInventory.parent) =
  if name = "min" andalso hash = "" then NONE else SOME name

fun theory_from_inventory (entry : hhTheoryInventory.entry)
    {evidence, resolver} =
  let
    val _ = case #loadability entry of
        hhTheoryInventory.Certified => ()
      | hhTheoryInventory.Unverified => raise Fail
          "chronological theory inventory is not certified"
      | hhTheoryInventory.Rejected reason => raise Fail
          ("chronological theory inventory was rejected: " ^ reason)
    val facts = hhLearnData.evidence_facts evidence
    val documents = map hhLearnData.document_record_id
      (hhLearnData.evidence_documents evidence)
    val direct = hhLearnData.evidence_observations evidence
    val projected = List.mapPartial hhLearnData.source_proof_projection
      (hhLearnData.evidence_source_proofs evidence)
    val observations = merge_observation_rows (direct @ projected)
    val resolver_index = bucket_index hhLearnData.fact_id_compare
      (fn (row : hhLearnBase.resolver_binding) => #id row) resolver
    val document_index = bucket_index hhLearnData.feature_variant_compare
      hhLearnData.document_variant documents
    val observation_index = bucket_index String.compare
      (hhLearnData.document_canonical o hhLearnData.observation_document)
      observations
    fun binding fact =
      let val id = hhLearnData.fact_record_id fact in
        case bucket resolver_index id of
            [row] => row
          | [] => raise Fail ("chronological resolver is missing " ^
              hhLearnData.fact_id_canonical id)
          | _ => raise Fail "duplicate chronological resolver binding"
      end
    fun document fact =
      let
        val variant = hhLearnData.fact_record_variant fact
        val matches = bucket document_index variant
      in
        case matches of
            [item] => item
          | [] => raise Fail "chronological fact has no feature document"
          | _ => raise Fail "chronological fact has ambiguous documents"
      end
    fun make_goal fact =
      let
        val row = binding fact
        val theorem = #theorem row
        val depid = Dep.depid_of (Tag.dep_of (Thm.tag theorem))
        val _ = if Dep.depthy_of depid = #name entry then ()
          else raise Fail "chronological theorem dependency owner mismatch"
        val document = document fact
        val document_id = hhLearnData.document_canonical document
        val applicable = bucket observation_index document_id
        val id = hhLearnData.fact_record_id fact
        val prefix = #name entry ^ "Theory."
        val local_name = case hhLearnData.fact_id_name id of
            SOME name => if String.isPrefix prefix name then
                String.extract (name, String.size prefix, NONE)
              else raise Fail
                "chronological saved fact has the wrong theory prefix"
          | NONE => raise Fail "chronological inventory contains a local fact"
      in
        goal {theory = #name entry,
          journal_id = #name entry ^ "." ^ local_name,
          dep_number = Dep.depnumber_of depid,
          qualified_name = #name row, fact = fact, document = document,
          observations = applicable}
      end
  in
    theory {name = #name entry, identity = #hash entry,
      parents = List.mapPartial chronology_parent (#parents entry),
      goals = map make_goal facts}
  end

datatype manifest = Manifest of
  {theories : theory list, order : string list, digest : string}

fun theory_named theories name =
  case List.find (fn item => theory_name item = name) theories of
      SOME item => item
    | NONE => raise Fail ("unknown chronological theory: " ^ name)

fun seal_manifest theories =
  let
    val _ = unique_strings "chronological theory"
      (map theory_name theories)
    val _ = unique_strings "chronological goal identity"
      (List.concat (map (map goal_identity o theory_goals) theories))
    fun known parent = List.exists
      (fn item => theory_name item = parent) theories
    val _ = List.app (fn item => List.app (fn parent =>
      if known parent then () else raise Fail
        ("missing chronological parent " ^ parent ^ " for " ^
         theory_name item)) (theory_parents item)) theories
    fun loop placed remaining =
      if null remaining then List.rev placed
      else
        let
          fun ready item = List.all (fn parent =>
            List.exists (fn name => name = parent) placed)
            (theory_parents item)
          val available = Listsort.sort (fn (left, right) => String.compare
            (theory_name left, theory_name right))
            (List.filter ready remaining)
        in
          case available of
              [] => raise Fail "cyclic chronological theory manifest"
            | item :: _ => loop (theory_name item :: placed)
                (List.filter (fn other =>
                  theory_name other <> theory_name item) remaining)
        end
    val order = loop [] theories
    val ordered = map (theory_named theories) order
    fun theory_parts item =
      [theory_name item, theory_identity item,
       String.concat (map frame (theory_parents item))] @
      List.concat (map goal_parts (theory_goals item))
    val manifest_digest = digest_parts "phase4-heldout-manifest-v1"
      (List.concat (map theory_parts ordered))
  in
    Manifest {theories = ordered, order = order, digest = manifest_digest}
  end

fun seal_inventory
    ({inventory, sources} :
      {inventory : hhTheoryInventory.manifest,
       sources :
         (string *
          {evidence : hhLearnData.evidence_set,
           resolver : hhLearnBase.resolver_binding list}) list}) =
  let
    val coverage = #coverage inventory
    val _ = if #partial coverage then raise Fail
      "cannot seal a partial chronological theory inventory" else ()
    val certified = Listsort.sort String.compare
      (hhTheoryInventory.certified_names inventory)
    val supplied = unique_strings "chronological inventory source"
      (map #1 sources)
    val _ = if certified = supplied then () else raise Fail
      "chronological evidence does not cover the certified inventory"
    fun make (name, source) = theory_from_inventory
      (hhTheoryInventory.entry_named inventory name) source
  in
    seal_manifest (map make sources)
  end

fun manifest_theories (Manifest {theories, ...}) = theories
fun manifest_order (Manifest {order, ...}) = order
fun manifest_digest (Manifest {digest, ...}) = digest

type suite_report =
  {qualifying_theories : int, selected_theories : int, reduced : bool,
   theory_limit : int, minimum_goals : int, measured_goal_limit : int}

datatype episode = Episode of
  {theory : theory, ancestors : string list, source_order : string list,
   stream_digest : string, measured_digest : string,
   measured : goal list, initial : goal list}
datatype suite = Suite of
  {manifest_digest : string, theories : theory list,
   report : suite_report, episodes : episode list}

val theory_limit = 8
val minimum_goals = 32
val measured_goal_limit = 128

fun take count items =
  if count <= 0 then []
  else case items of [] => [] | item :: rest => item :: take (count - 1) rest

fun select_suite (manifest as Manifest {theories, order, digest, ...}) =
  let
    fun eligible_count item =
      length (List.filter goal_eligible (theory_goals item))
    val qualifying = List.filter
      (fn item => eligible_count item >= minimum_goals) theories
    fun theory_key item =
      (digest_parts "phase4-heldout-v1" [theory_identity item],
       theory_name item)
    fun key_compare ((left_digest, left_name),
                     (right_digest, right_name)) =
      case String.compare (left_digest, right_digest) of
          EQUAL => String.compare (left_name, right_name)
        | result => result
    val selected = take theory_limit
      (Listsort.sort (fn (left, right) => key_compare
        (theory_key left, theory_key right)) qualifying)
    fun ancestor_names target =
      let
        fun gather [] seen = seen
          | gather (name :: rest) seen =
              if List.exists (fn old => old = name) seen then gather rest seen
              else gather (theory_parents (theory_named theories name) @ rest)
                (name :: seen)
        val names = gather (theory_parents target) []
      in
        List.filter (fn name => List.exists (fn old => old = name) names)
          order
      end
    fun episode target =
      let
        val goals = theory_goals target
        val eligible = List.filter goal_eligible goals
        fun measured_key item =
          (digest_parts "phase4-heldout-goal-v1" [goal_identity item],
           goal_identity item)
        val chosen = take measured_goal_limit
          (Listsort.sort (fn (left, right) => key_compare
            (measured_key left, measured_key right)) eligible)
        val chosen_ids = map goal_identity chosen
        val measured = List.filter (fn item => List.exists
          (fn identity => identity = goal_identity item) chosen_ids) goals
        val ancestors = ancestor_names target
        val initial = List.concat (map (theory_goals o
          theory_named theories) ancestors)
        val source_order = map goal_identity goals
      in
        Episode {theory = target, ancestors = ancestors,
          source_order = source_order,
          stream_digest = digest_parts "phase4-update-stream-v1"
            (List.concat (map goal_parts goals)),
          measured_digest = digest_parts "phase4-measured-subset-v1"
            (map goal_identity measured), measured = measured,
          initial = initial}
      end
    val episodes = map episode selected
    val report : suite_report =
      {qualifying_theories = length qualifying,
       selected_theories = length selected,
       reduced = length qualifying < theory_limit,
       theory_limit = theory_limit, minimum_goals = minimum_goals,
       measured_goal_limit = measured_goal_limit}
  in
    Suite {manifest_digest = digest, theories = theories,
      report = report, episodes = episodes}
  end

fun restrict_suite (Suite {manifest_digest, theories, report, episodes})
    names =
  let
    val requested = unique_strings "chronological selected episode" names
    val _ = if null requested then raise Fail
      "chronological selected episode set is empty" else ()
    fun name (Episode {theory, ...}) = theory_name theory
    val _ = if List.all (fn wanted => List.exists
      (fn episode => name episode = wanted) episodes) requested then ()
      else raise Fail "chronological selected episode is not in the suite"
    val selected = List.filter (fn episode =>
      List.exists (fn wanted => name episode = wanted) requested) episodes
    val selected_report : suite_report =
      {qualifying_theories = #qualifying_theories report,
       selected_theories = length selected,
       reduced = #reduced report orelse length selected < length episodes,
       theory_limit = #theory_limit report,
       minimum_goals = #minimum_goals report,
       measured_goal_limit = #measured_goal_limit report}
  in Suite {manifest_digest = manifest_digest, theories = theories,
    report = selected_report, episodes = selected} end

fun suite_manifest_digest (Suite {manifest_digest, ...}) = manifest_digest
fun suite_selection_digest (Suite {manifest_digest, episodes, ...}) =
  digest_parts "phase4-selected-episodes-v1"
    (manifest_digest :: map (fn Episode {theory, ...} => theory_name theory)
      episodes)
fun suite_report (Suite {report, ...}) = report
fun suite_episodes (Suite {episodes, ...}) = episodes
fun episode_theory (Episode {theory, ...}) = theory
fun episode_ancestors (Episode {ancestors, ...}) = ancestors
fun episode_source_order (Episode {source_order, ...}) = source_order
fun episode_stream_digest (Episode {stream_digest, ...}) = stream_digest
fun episode_measured_digest (Episode {measured_digest, ...}) = measured_digest
fun episode_measured_goals (Episode {measured, ...}) = measured

datatype profile_kind =
    OneShot
  | RankingControl
  | OrdinaryScheduleSample
datatype profile = Profile of
  {id : string, kind : profile_kind, condition : hhEval.condition,
   sample_modulus : int option}

fun profile_id (Profile {id, ...}) = id
fun profile_kind (Profile {kind, ...}) = kind
fun profile_condition (Profile {condition, ...}) = condition

fun profile id kind selector engine sample_modulus =
  let
    val condition : hhEval.condition =
      {cond_id = id, regime = hhEval.Chainy, selector = selector,
       engine = engine, timeout = 30, reconstruct = true}
    val _ = hhEval.validate_condition condition
  in
    Profile {id = id, kind = kind, condition = condition,
      sample_modulus = sample_modulus}
  end

val standard_profiles =
  [profile "mash-e-128" OneShot (hhEval.Mash 128)
     (hhEval.Prover "e") NONE,
   profile "mesh-e-128" OneShot (hhEval.Mesh 128)
     (hhEval.Prover "e") NONE,
   profile "mash-vampire-96" OneShot (hhEval.Mash 96)
     (hhEval.Prover "vampire") NONE,
   profile "mesh-vampire-96" OneShot (hhEval.Mesh 96)
     (hhEval.Prover "vampire") NONE,
   profile "mepo-control-128" RankingControl (hhEval.Mepo 128)
     (hhEval.Prover "e") NONE,
   profile "knn-control-128" RankingControl (hhEval.Knn 128)
     (hhEval.Prover "e") NONE,
   profile "ordinary-schedule-sample" OrdinaryScheduleSample
     hhEval.PerSlice
     (hhEval.Sched {provers = ["e", "vampire"], slices = 4,
       cores = 1, max_proofs = 1}) (SOME 16)]

fun profile_applies (Profile {sample_modulus = NONE, ...}) _ = true
  | profile_applies (Profile {id, sample_modulus = SOME modulus, ...}) item =
      let
        val hash = digest_parts "phase4-bounded-profile-v1"
          [id, goal_identity item]
        fun value index total =
          if index = String.size hash then total
          else
            let
              val character = String.sub (hash, index)
              val digit = if #"0" <= character andalso character <= #"9"
                then Char.ord character - Char.ord #"0"
                else Char.ord character - Char.ord #"a" + 10
            in value (index + 1) ((total * 16 + digit) mod modulus) end
      in
        value 0 0 = 0
      end

datatype view = View of
  {candidates_rev : hhLearn.training_candidate list,
   documents_rev : hhLearnData.document_id list,
   observations_rev : hhLearnData.proof_observation list,
   processed_rev : string list}

fun view_candidates (View {candidates_rev, ...}) = List.rev candidates_rev
fun view_documents (View {documents_rev, ...}) = List.rev documents_rev
fun view_observations (View {observations_rev, ...}) =
  List.rev observations_rev
fun view_processed (View {processed_rev, ...}) = List.rev processed_rev

fun add_goal include_observations item
    (View {candidates_rev, documents_rev, observations_rev,
           processed_rev}) =
  View {candidates_rev =
      {fact = goal_fact item, name = goal_qualified_name item} ::
        candidates_rev,
    documents_rev = goal_document item :: documents_rev,
    observations_rev = if include_observations then
        List.revAppend (goal_observations item, observations_rev)
      else observations_rev,
    processed_rev = goal_identity item :: processed_rev}

fun initial_view goals = foldl (fn (item, state) => add_goal true item state)
  (View {candidates_rev = [], documents_rev = [], observations_rev = [],
    processed_rev = []})
  goals

type query_request =
  {condition : learning_condition, condition_name : string,
   profile : profile, goal : goal, view : view,
   isolation : hhEvalView.isolation,
   target_future_facts : hhLearnData.fact_id list,
   target_future_observations : hhLearnData.observation_id list,
   cutoff : hhEvalView.cutoff, episode : string,
   source_order : string list}
type projected_query =
  {projection : hhEvalView.projection, query : hhEval.training_query}
type query_pair =
  {profile : profile, first : hhEval.training_query,
   second : hhEval.training_query}
type advance_request =
  {goal : goal, measured : bool, static_before : view,
   incremental_before : view, static_after : view,
   incremental_after : view,
   released : hhLearnData.proof_observation list,
   queries : query_pair list}
datatype advance_result =
    Advanced
  | MeasuredTransitions of (string * hhEval.transition_fields) list
datatype trace_event =
    Queried of string
  | AppliedUnmeasured of string
  | AppliedMeasured of string
  | CertifiedMeasured of string
datatype episode_result = EpisodeResult of
  {episode : episode, entries : hhEval.training_journal_entry list,
   trace : trace_event list, static_view : view,
   incremental_view : view}

type completed_unit =
  {episode : episode, index : int, goal : goal, measured : bool,
   entries : hhEval.training_journal_entry list,
   static_view : view, incremental_view : view}

fun result_episode (EpisodeResult {episode, ...}) = episode
fun result_entries (EpisodeResult {entries, ...}) = entries
fun result_trace (EpisodeResult {trace, ...}) = trace
fun result_static_view (EpisodeResult {static_view, ...}) = static_view
fun result_incremental_view
    (EpisodeResult {incremental_view, ...}) = incremental_view

fun same_engine (hhEval.Prover left, hhEval.Prover right) = left = right
  | same_engine
      (hhEval.Sched left, hhEval.Sched right) = left = right
  | same_engine _ = false

fun canonical_candidate_ids view = map (fn
    ({fact, ...} : hhLearn.training_candidate) =>
      hhLearnData.fact_id_canonical (hhLearnData.fact_record_id fact))
  (view_candidates view)

fun canonical_candidate_names view = map (fn
    ({name, ...} : hhLearn.training_candidate) => name)
  (view_candidates view)

fun canonical_document_ids view = Listsort.sort String.compare
  (map hhLearnData.document_canonical (view_documents view))

fun canonical_observation_ids view = Listsort.sort String.compare
  (map (hhLearnData.observation_id_canonical o
    hhLearnData.observation_id) (view_observations view))

fun canonical_fact_ids facts = Listsort.sort String.compare
  (map hhLearnData.fact_id_canonical facts)

fun canonical_observation_id_list observations = Listsort.sort String.compare
  (map hhLearnData.observation_id_canonical observations)

fun visible_observation_ids view excluded withheld =
  let
    fun string_set values = Redblackset.addList
      (Redblackset.empty String.compare, values)
    val excluded = string_set excluded
    val withheld = string_set (canonical_observation_id_list withheld)
    val facts = string_set (List.filter
      (fn id => not (Redblackset.member (excluded, id)))
      (canonical_candidate_ids view))
    val documents = string_set (canonical_document_ids view)
    fun fact_present fact = Redblackset.member
      (facts, hhLearnData.fact_id_canonical fact)
    fun visible observation =
      let val document = hhLearnData.observation_document observation in
        not (Redblackset.member (withheld,
          hhLearnData.observation_id_canonical
            (hhLearnData.observation_id observation))) andalso
        Redblackset.member
          (documents, hhLearnData.document_canonical document) andalso
        (case hhLearnData.subject_fact_id (hhLearnData.feature_variant_subject
            (hhLearnData.document_variant document)) of
             NONE => true
           | SOME fact => fact_present fact) andalso
        List.all fact_present (hhLearnData.observation_premises observation)
      end
  in
    Listsort.sort String.compare (map
      (hhLearnData.observation_id_canonical o hhLearnData.observation_id)
      (List.filter visible (view_observations view)))
  end

fun valid_query expected_name expected_goal expected_view profile cutoff
    episode source_order isolation future_facts withheld
    ({projection, query = {cell, provenance}} : projected_query) =
  let
    val condition = profile_condition profile
    val projected_isolation = hhEvalView.projection_isolation projection
    val expected_excluded = canonical_fact_ids
      (hhLearnData.fact_record_id (goal_fact expected_goal) :: future_facts)
    val view_matches =
      hhEvalView.projection_candidate_ids projection =
        canonical_candidate_ids expected_view andalso
      hhEvalView.projection_candidate_names projection =
        canonical_candidate_names expected_view andalso
      hhEvalView.projection_document_ids projection =
        canonical_document_ids expected_view andalso
      hhEvalView.projection_observation_ids projection =
        visible_observation_ids expected_view expected_excluded withheld
        andalso
      hhEvalView.projection_excluded_fact_ids projection =
        expected_excluded andalso
      hhEvalView.projection_withheld_observation_ids projection =
        canonical_observation_id_list withheld
    val projection_matches =
      hhEvalView.projection_cutoff projection = cutoff andalso
      hhEvalView.projection_episode projection = episode andalso
      hhEvalView.projection_condition projection = expected_name andalso
      hhEvalView.projection_source_order projection = source_order andalso
      hhEvalView.projection_source_order_digest projection =
        digest_parts "hh-eval-source-order-v1" source_order andalso
      hhEvalView.isolation_provenance projected_isolation =
        hhEvalView.isolation_provenance isolation
    val provenance_matches =
      #view provenance = hhEvalView.projection_digests projection andalso
      #cutoff provenance = hhEvalView.projection_cutoff projection andalso
      #episode provenance = hhEvalView.projection_episode projection andalso
      #condition provenance = hhEvalView.projection_condition projection andalso
      #source_order provenance =
        hhEvalView.projection_source_order projection andalso
      #source_order_digest provenance =
        hhEvalView.projection_source_order_digest projection andalso
      #base_manifest provenance =
        hhEvalView.projection_manifest_digest projection andalso
      #environment provenance =
        hhEvalView.projection_environment_digest projection andalso
      #storage provenance = hhEvalView.isolation_provenance
        projected_isolation
  in
    #cond cell = expected_name andalso
    #condition provenance = expected_name andalso
    #goal_id cell = goal_journal_id expected_goal andalso
    #regime cell = #regime condition andalso
    #selector cell = #selector condition andalso
    same_engine (#engine cell, #engine condition) andalso
    #timeout cell = #timeout condition andalso view_matches andalso
    projection_matches andalso provenance_matches
  end

fun isolation_paths isolation =
  let val provenance = hhEvalView.isolation_provenance isolation in
    [#store_root provenance, #cache_root provenance]
  end

fun validate_isolations episodes
    (isolations :
      (string *
       {static : hhEvalView.isolation,
        incremental : hhEvalView.isolation}) list) =
  let
    val names = map #1 isolations
    val _ = unique_strings "chronological episode isolation" names
    val expected = Listsort.sort String.compare
      (map (theory_name o episode_theory) episodes)
    val _ = if Listsort.sort String.compare names = expected then ()
      else raise Fail "chronological episode isolation set mismatch"
    val all_paths = List.concat (map (fn (_, pair) =>
      isolation_paths (#static pair) @ isolation_paths (#incremental pair))
      isolations)
    val _ = unique_strings "chronological isolation root" all_paths
  in
    List.app (fn (_, pair) =>
      if hhEvalView.isolation_store_access (#static pair) =
          hhEvalView.ReadOnly andalso
        hhEvalView.isolation_store_access (#incremental pair) =
          hhEvalView.ReadWrite andalso
        hhEvalView.isolation_cache_access (#static pair) =
          hhEvalView.ReadWrite andalso
        hhEvalView.isolation_cache_access (#incremental pair) =
          hhEvalView.ReadWrite then ()
      else raise Fail "chronological isolation access policy mismatch")
      isolations
  end

fun run_episode_from start query_boundary finish_unit sink profiles query
    advance (episode as Episode fields) {static, incremental} =
  let
    val target = theory_name (#theory fields)
    val measured_ids = Redblackset.addList
      (Redblackset.empty String.compare,
       map goal_identity (#measured fields))
    fun measured item = Redblackset.member
      (measured_ids, goal_identity item)
    fun suffix_payloads goals =
      let
        fun add (item, (future_facts, future_observations, suffixes)) =
          let
            val withheld = map hhLearnData.observation_id
              (goal_observations item) @ future_observations
            val payload = (future_facts, withheld)
          in
            (hhLearnData.fact_record_id (goal_fact item) :: future_facts,
             withheld, payload :: suffixes)
          end
      in
        #3 (foldr add ([], [], []) goals)
      end
    fun cutoff index item : hhEvalView.cutoff =
      {ordinal = IntInf.fromInt index,
       identity = digest_parts "phase4-cutoff-v1"
         [target, Int.toString index, goal_identity item]}
    fun request condition isolation view profile index item
        future_facts withheld =
      let
        val name = condition_name condition (profile_id profile)
        val projected = query
          {condition = condition, condition_name = name, profile = profile,
           goal = item, view = view, isolation = isolation,
           target_future_facts = future_facts,
           target_future_observations = withheld,
           cutoff = cutoff index item, episode = target,
           source_order = #source_order fields}
      in
        if valid_query name item view profile (cutoff index item) target
          (#source_order fields) isolation future_facts withheld projected
        then #query projected
        else raise Fail ("chronological query result mismatch for " ^ name)
      end
    fun profile_queries static_view incremental_view index item
        future_facts withheld =
      map (fn profile =>
        let
          val first = request StaticProofs static static_view profile index
            item future_facts withheld
          val _ = query_boundary StaticProofs
          val second = request IncrementalHumanProofs incremental
            incremental_view profile index item future_facts withheld
          val _ = query_boundary IncrementalHumanProofs
        in
          {profile = profile, first = first, second = second} : query_pair
        end)
        (List.filter (fn profile => profile_applies profile item) profiles)
    fun transition_for profile transitions =
      let val wanted = profile_id profile in
        case List.filter (fn (name, _) => name = wanted) transitions of
            [(_, fields)] => fields
          | [] => raise Fail ("missing measured transition for " ^ wanted)
          | _ => raise Fail ("duplicate measured transition for " ^ wanted)
      end
    fun loop _ [] static_view incremental_view entries_rev trace_rev =
          EpisodeResult {episode = episode, entries = List.rev entries_rev,
            trace = List.rev trace_rev,
            static_view = static_view,
            incremental_view = incremental_view}
      | loop index ((item, (future_facts, withheld)) :: tail)
          static_view incremental_view
          entries_rev trace_rev =
          let
            val is_measured = measured item
            val queries = if is_measured then
                profile_queries static_view incremental_view index item
                  future_facts withheld
              else []
            val static_after = add_goal false item static_view
            val incremental_after = add_goal true item incremental_view
            val outcome = advance
              {goal = item, measured = is_measured,
               static_before = static_view,
               incremental_before = incremental_view,
               static_after = static_after,
               incremental_after = incremental_after,
               released = goal_observations item, queries = queries}
            val (new_entries, new_trace) =
              if is_measured then
                (case outcome of
                     Advanced => raise Fail
                       "measured chronological update lacks a certificate"
                   | MeasuredTransitions transitions =>
                       let
                         val expected = map
                           (fn (query : query_pair) =>
                             profile_id (#profile query)) queries
                         val actual = map #1 transitions
                         val _ = if Listsort.sort String.compare expected =
                           Listsort.sort String.compare actual then ()
                           else raise Fail
                             "measured transition profile set mismatch"
                         fun certify ({profile, first, second} : query_pair) =
                           let
                             val fields = transition_for profile transitions
                             val transition = hhEval.paired_transition
                               {first = first, second = second} fields
                           in
                             {first = first, second = second,
                              transition = transition} :
                               hhEval.training_journal_entry
                           end
                       in
                         (map certify queries,
                          [Queried (goal_identity item),
                           AppliedMeasured (goal_identity item),
                           CertifiedMeasured (goal_identity item)])
                       end)
              else
                (case outcome of
                     Advanced =>
                       ([], [AppliedUnmeasured (goal_identity item)])
                   | MeasuredTransitions _ => raise Fail
                       "unmeasured chronological update was certified")
            val _ = List.app sink new_entries
            val completed : completed_unit =
              {episode = episode, index = index, goal = item,
               measured = is_measured, entries = new_entries,
               static_view = static_after,
               incremental_view = incremental_after}
            val _ = finish_unit completed
          in
            loop (index + 1) tail static_after incremental_after
              (List.revAppend (new_entries, entries_rev))
              (List.revAppend (new_trace, trace_rev))
          end
  in
    let
      val goals = theory_goals (#theory fields)
      val _ = if start >= 0 andalso start <= length goals then () else
        raise Fail "chronological resume ordinal is outside the episode"
      val prefix = List.take (goals, start)
      val static_view = foldl (fn (item, view) => add_goal false item view)
        (initial_view (#initial fields)) prefix
      val incremental_view = foldl
        (fn (item, view) => add_goal true item view)
        (initial_view (#initial fields)) prefix
      val rows = ListPair.zip (goals, suffix_payloads goals)
    in
      loop start (List.drop (rows, start)) static_view incremental_view [] []
    end
  end

fun run_episode sink profiles query advance episode isolation =
  run_episode_from 0 (fn _ => ()) (fn _ => ()) sink profiles query advance
    episode isolation

fun run_suite_with_sink sink profiles
    {suite = Suite {episodes, ...}, isolations, query, advance} =
  let
    val _ = validate_isolations episodes isolations
    fun isolation name =
      case List.filter (fn (other, _) => other = name) isolations of
          [(_, pair)] => pair
        | _ => raise Fail ("missing chronological isolation for " ^ name)
  in
    map (fn episode => run_episode sink profiles query advance episode
      (isolation (theory_name (episode_theory episode)))) episodes
  end

fun run_suite arguments =
  run_suite_with_sink (fn _ => ()) standard_profiles arguments

type production_input =
  {suite : suite, inventory : hhTheoryInventory.manifest,
   evidence : hhLearnData.evidence_set list,
   environment : hhEvalView.environment, context : Context.t,
   compatibility : hhLearnData.compatibility,
   theorems : (string * Thm.thm) list, expdir : string,
   isolations :
     (string *
      {static : hhEvalView.isolation,
       incremental : hhEvalView.isolation}) list,
   journals : (string * string) list, reset_epoch : IntInf.int}

type restart_storage =
  {episode : string, base_root : string, base_theories : string list,
   checkpoint_root : string}

type resume_summary =
  {episode : string, recovered_ordinal : int, next_ordinal : int,
   completed_units : int, retried_units : int,
   model_generation : IntInf.int,
   committed_generation : IntInf.int, committed_digest : string,
   checkpoint_digest : string}

datatype production_mode =
    FreshProduction
  | RestartedProduction of
      {storage : restart_storage list,
       failpoint : hhEvalCheckpoint.boundary -> unit}

type production_state =
  {episode : string, writer : hhLearnStore.writer,
   static_generation : IntInf.int ref, static_digest : string ref,
   incremental_generation : IntInf.int ref,
   incremental_committed_generation : IntInf.int ref,
   incremental_digest : string ref,
   evidence : hhLearnData.evidence_set list ref,
   assembled : hhLearnAssemble.result option ref,
   start_ordinal : int, next_ordinal : int ref,
   recovered_ordinal : int, completed_units : int ref,
   retried_units : int ref, previous_checkpoint : string option ref,
   prepared_checkpoint : hhEvalCheckpoint.prepared option ref,
   checkpoint_root : string option, base_root : string option,
   base_theories : string list, base_digest : string,
   base_loaded : hhLearnBase.loaded_source list option,
   prepared_sources : hhLearnAssemble.prepared_sources option}

fun elapsed_us started = Time.toMicroseconds (Time.- (Time.now (), started))

fun selector_filter selector = case selector of
    hhEval.Deps => "deps"
  | hhEval.Knn _ => "knn"
  | hhEval.Mepo _ => "mepo"
  | hhEval.Mash _ => "mash"
  | hhEval.Mesh _ => "mesh"
  | hhEval.PerSlice => "per-slice"

fun engine_name engine = case engine of
    hhEval.Prover name => name
  | hhEval.Sched {provers, slices, cores, max_proofs} =>
      String.concatWith "+" provers ^ "/" ^ Int.toString slices ^ "/" ^
      Int.toString cores ^ "/" ^ Int.toString max_proofs

fun profile_contract (Profile fields) =
  let
    val kind = case #kind fields of
        OneShot => "one-shot"
      | RankingControl => "ranking-control"
      | OrdinaryScheduleSample => "ordinary-schedule-sample"
    val sample = case #sample_modulus fields of
        NONE => "all"
      | SOME value => Int.toString value
  in
    [#id fields, kind, hhEval.encode_condition (#condition fields), sample]
  end

fun local_cell_name item =
  let
    val full = goal_journal_id item
    val prefix = goal_theory item ^ "."
  in
    if String.isPrefix prefix full then
      String.extract (full, String.size prefix, NONE)
    else raise Fail "chronological journal goal has the wrong theory prefix"
  end

fun selected_digest rows = digest_parts "hh-eval-selected-premises-v1"
  (List.concat (map (fn (filter, premises) => filter :: premises) rows))

fun unique_named label rows =
  let val _ = unique_strings label (map #1 rows) in rows end

type replay_timing =
  {episode : string, ordinal : int, phase : string, elapsed_us : IntInf.int}

fun exact_fact expected actual =
      hhLearnData.fact_id_equal
        (hhLearnData.fact_record_id expected,
         hhLearnData.fact_record_id actual) andalso
      hhLearnData.fact_record_aliases expected =
        hhLearnData.fact_record_aliases actual andalso
      hhLearnData.feature_variant_equal
        (hhLearnData.fact_record_variant expected,
         hhLearnData.fact_record_variant actual) andalso
      hhLearnData.fact_record_db_class expected =
        hhLearnData.fact_record_db_class actual andalso
      hhLearnData.fact_record_definition expected =
        hhLearnData.fact_record_definition actual andalso
      hhLearnData.fact_record_pure_logic expected =
        hhLearnData.fact_record_pure_logic actual andalso
      hhLearnData.fact_record_inventory_ordinal expected =
        hhLearnData.fact_record_inventory_ordinal actual andalso
      hhLearnData.fact_record_human_dependency_order expected =
        hhLearnData.fact_record_human_dependency_order actual
type production_common =
  {suite : suite, inventory : hhTheoryInventory.manifest,
   evidence : hhLearnData.evidence_set list,
   environment : hhEvalView.environment, context : Context.t,
   compatibility : hhLearnData.compatibility,
   theorems : (string * Thm.thm) list}
type production_layout =
  {expdir : string,
   isolations : (string *
     {static : hhEvalView.isolation, incremental : hhEvalView.isolation}) list,
   journals : (string * string) list, reset_epoch : IntInf.int}
type prepared_base =
  {sources : hhLearnBase.loaded_source list,
   prepared : hhLearnAssemble.prepared_sources,
   initial : hhLearnAssemble.initial_canonical option}
datatype prepared_production = PreparedProduction of
  {input : production_common, profiles : profile list,
   profile_digest : string, activation : hhLearnData.activation,
   theorem : goal -> Thm.thm, theorem_with_name : string -> Thm.thm,
   captured_bindings : hhLearn.captured_training_bindings,
   bases : ((string * string list) * prepared_base) list}

fun common_input (input : production_input) : production_common =
  {suite = #suite input, inventory = #inventory input,
   evidence = #evidence input, environment = #environment input,
   context = #context input, compatibility = #compatibility input,
   theorems = #theorems input}
fun input_layout (input : production_input) : production_layout =
  {expdir = #expdir input, isolations = #isolations input,
   journals = #journals input, reset_epoch = #reset_epoch input}
fun prepare_common timing profiles (input : production_common) =
  let
    val input_started = Time.now ()
    fun timed episode ordinal phase started = timing
      {episode = episode, ordinal = ordinal, phase = phase,
       elapsed_us = elapsed_us started}
    val {suite, inventory, evidence, environment, context, compatibility,
         theorems} = input
    val Suite {episodes, theories, ...} = suite
    val _ = if null profiles then
        raise Fail "chronological production profile set is empty"
      else ()
    val inventory_names = Listsort.sort String.compare
      (hhTheoryInventory.certified_names inventory)
    val theory_names = Listsort.sort String.compare (map theory_name theories)
    val _ = if not (#partial (#coverage inventory)) andalso
      inventory_names = theory_names andalso
      List.all (fn item =>
        let
          val entry = hhTheoryInventory.entry_named inventory
            (theory_name item)
          val parents = Listsort.sort String.compare
            (List.mapPartial chronology_parent (#parents entry))
          fun parent_revision
              (parent as {name, hash} : hhTheoryInventory.parent) =
            case chronology_parent parent of
                NONE => true
              | SOME _ =>
                  hash = theory_identity (theory_named theories name)
        in
          #loadability entry = hhTheoryInventory.Certified andalso
          #hash entry = theory_identity item andalso
          Theory.hash_in context (theory_name item) =
            theory_identity item andalso
          parents = theory_parents item andalso
          List.all parent_revision (#parents entry)
        end) theories then ()
      else raise Fail
        "chronological inventory disagrees with the sealed suite manifest"
    val _ = unique_named "chronological theorem binding" theorems
    val _ = if null evidence then
        raise Fail "chronological production evidence is empty"
      else ()
    val _ = unique_strings "chronological profile"
      (map profile_id profiles)
    val profile_digest = digest_parts "hh-eval-profile-contract-v1"
      (List.concat (map profile_contract profiles))
    val _ = if hhEvalView.environment_compatible environment compatibility
      andalso hhEvalView.environment_valid_in context environment then ()
      else raise Fail
        "chronological environment and persisted compatibility disagree"
    (* Evidence may contain historical revision buckets.  Activate it with
       the writable environment, then bind every sealed goal exactly. *)
    val activation = hhEvalView.environment_activation environment
    val _ = timing {episode = "", ordinal = ~1,
      phase = "active-merge-start", elapsed_us = 0}
    val merge_started = Time.now ()
    val active = hhLearnData.merged_active (hhLearnData.merge_evidence
      activation {base = evidence, delta = []})
    val active_observations = merge_observation_rows
      (hhLearnData.evidence_observations active @
       List.mapPartial hhLearnData.source_proof_projection
         (hhLearnData.evidence_source_proofs active))
    val _ = timed "" ~1 "active-merge" merge_started
    val _ = timing {episode = "", ordinal = ~1,
      phase = "evidence-indexes-start", elapsed_us = 0}
    val index_started = Time.now ()
    fun same_observations ([], []) = true
      | same_observations (left :: lefts, right :: rights) =
          hhLearnData.observation_compare (left, right) = EQUAL andalso
          same_observations (lefts, rights)
      | same_observations _ = false
    val fact_index = bucket_index hhLearnData.fact_id_compare
      hhLearnData.fact_record_id (hhLearnData.evidence_facts active)
    val document_index = bucket_index hhLearnData.subject_compare
      (hhLearnData.feature_variant_subject o hhLearnData.document_variant o
       hhLearnData.document_record_id) (hhLearnData.evidence_documents active)
    val observation_index = bucket_index String.compare
      (hhLearnData.document_canonical o hhLearnData.observation_document)
      (List.filter eligible_observation active_observations)
    val _ = timed "" ~1 "evidence-indexes" index_started
    val goal_started = Time.now ()
    val _ = timing {episode = "", ordinal = ~1,
      phase = "goal-evidence-validation-start", elapsed_us = 0}
    fun validate_goal_evidence item =
      let
        val expected_fact = goal_fact item
        val fact_id = hhLearnData.fact_record_id expected_fact
        val fact_matches = bucket fact_index fact_id
        val document_id = hhLearnData.document_canonical
          (goal_document item)
        val document_subject = hhLearnData.fact_subject fact_id
        val document_matches = bucket document_index document_subject
        val observations = bucket observation_index document_id
      in
        if (case fact_matches of
              [actual] => exact_fact expected_fact actual
            | _ => false) andalso
          (case document_matches of
               [actual] => hhLearnData.document_canonical
                 (hhLearnData.document_record_id actual) = document_id
             | _ => false) andalso
          same_observations (goal_observations item, observations) then ()
        else raise Fail
          "chronological evidence disagrees with the sealed goal manifest"
      end
    val _ = List.app validate_goal_evidence
      (List.concat (map theory_goals theories))
    val _ = timed "" ~1 "goal-evidence-validation" goal_started
    val theorem_started = Time.now ()
    val _ = timing {episode = "", ordinal = ~1,
      phase = "theorem-validation-start", elapsed_us = 0}
    val theorem_binding = named_index "theorem" theorems
    fun theorem item =
      let
        val value = theorem_binding (goal_identity item)
        val local_name = local_cell_name item
        val resolved = hhLearnData.saved_fact_id_in context
          {owner = goal_theory item, name = local_name,
           statement = Thm.dest_thm value}
        val depid = Dep.depid_of (Tag.dep_of (Thm.tag value))
        val qualified = goal_theory item ^ "Theory." ^ local_name
        val exact = hhLearnData.fact_id_equal
          (resolved, hhLearnData.fact_record_id (goal_fact item)) andalso
          Dep.depthy_of depid = goal_theory item andalso
          Dep.depnumber_of depid = goal_dep_number item andalso
          goal_qualified_name item = qualified
      in
        if exact then value else raise Fail
          "chronological theorem binding disagrees with the sealed goal"
      end
    fun episode_goals (Episode {theory, initial, ...}) =
      initial @ theory_goals theory
    fun add_unique_goal (item, (seen, rows)) =
      let val identity = goal_identity item in
        if Redblackset.member (seen, identity) then (seen, rows)
        else (Redblackset.add (seen, identity), item :: rows)
      end
    val all_goals = rev (#2 (foldl add_unique_goal
      (Redblackset.empty String.compare, [])
      (List.concat (map episode_goals episodes))))
    val _ = if Listsort.sort String.compare (map #1 theorems) =
      Listsort.sort String.compare (map goal_identity all_goals) then ()
      else raise Fail "chronological theorem binding set mismatch"
    val checked_theorems = foldl (fn (item, table) => Redblackmap.insert
      (table, goal_identity item, theorem item))
      (Redblackmap.mkDict String.compare) all_goals
    fun theorem item = case Redblackmap.peek
        (checked_theorems, goal_identity item) of
          SOME value => value
        | NONE => raise Fail "missing checked chronological theorem"
    val _ = timed "" ~1 "theorem-validation" theorem_started
    val capture_started = Time.now ()
    val _ = timing {episode = "", ordinal = ~1,
      phase = "binding-capture-start", elapsed_us = 0}
    val captured_bindings = hhLearn.capture_training_bindings
      {context = context, bindings = map (fn item =>
        {name = goal_qualified_name item,
         id = hhLearnData.fact_record_id (goal_fact item),
         theorem = theorem item}) all_goals}
    val _ = timed "" ~1 "binding-capture" capture_started
    val goal_name_index = bucket_index String.compare
      goal_qualified_name all_goals
    fun goal_with_name name =
      case bucket goal_name_index name of
          [item] => item
        | _ => raise Fail
            ("missing or duplicate sealed premise binding: " ^ name)
    fun theorem_with_name name = theorem (goal_with_name name)
    val _ = timed "" ~1 "input-validation" input_started
  in PreparedProduction
    {input = input, profiles = profiles, profile_digest = profile_digest,
     activation = activation, theorem = theorem,
     theorem_with_name = theorem_with_name,
     captured_bindings = captured_bindings, bases = []}
  end

(* The constructor validates common evidence once and freezes each exact
   ordered ancestor load. The opaque value cannot accept replacement context,
   evidence, profiles or unchecked sources when a second layout consumes it. *)
fun prepare_restarted_common
    {input, profiles, base_roots, artifact_workers, timing} =
  let
    val _ = validate_isolations (suite_episodes (#suite input))
      (#isolations input)
    val PreparedProduction fields =
      prepare_common timing profiles (common_input input)
    val common = #input fields
    val episodes = suite_episodes (#suite common)
    val names = map (theory_name o episode_theory) episodes
    val _ = unique_named "prepared ancestor base root" base_roots
    val _ = if Listsort.sort String.compare (map #1 base_roots) =
      Listsort.sort String.compare names then () else raise Fail
        "prepared ancestor base roots do not cover the episodes"
    val root_for = named_index "prepared ancestor base root" base_roots
    fun key (root, theories) = String.concat (map frame (root :: theories))
    fun add (episode, (seen, rows)) =
      let
        val identity = (root_for (theory_name (episode_theory episode)),
                        episode_ancestors episode)
        val encoded = key identity
      in
        if Redblackset.member (seen, encoded) then (seen, rows)
        else (Redblackset.add (seen, encoded), identity :: rows)
      end
    val identities = rev (#2 (foldl add
      (Redblackset.empty String.compare, []) episodes))
    fun load (identity as (root, theories)) =
      let
        val name = String.concatWith "," theories
        fun event phase elapsed = timing
          {episode = name, ordinal = ~1, phase = phase, elapsed_us = elapsed}
        val _ = event "ancestor-base-load-start" 0
        val started = Time.now ()
        val loaded = hhLearnBase.load_with_preparation
          {workers = artifact_workers, progress = fn _ => ()}
          {context = #context common, theories = theories,
           base_root = root, delta = []}
        val _ = if null (#misses loaded) andalso #reextractions loaded = 0
          then () else raise Fail
            "chronological restart base is incomplete or stale"
        val _ = event "ancestor-base-load" (elapsed_us started)
        val _ = event "source-preparation-start" 0
        val started = Time.now ()
        val sources = hhLearnAssemble.prepare_sources (#sources loaded)
        val _ = event "source-preparation" (elapsed_us started)
        val _ = event "initial-expected-merge-start" 0
        val started = Time.now ()
        (* Use the independent normal source order under the common activation,
           exactly as each restart previously computed its expected merge. *)
        val expected = hhLearnData.merged_active (hhLearnData.merge_evidence
          (#activation fields)
          {base = List.concat (map hhLearnBase.loaded_source_evidence
             (#sources loaded)), delta = []})
        val _ = event "initial-expected-merge" (elapsed_us started)
        val _ = event "initial-canonical-proof-start" 0
        val started = Time.now ()
        val initial = hhLearnAssemble.prepare_initial_canonical_with_checkpoint
          hhReadinessMetrics.checkpoint
          {prepared = sources, activation = #activation fields,
           expected = expected}
        val _ = event "initial-canonical-proof" (elapsed_us started)
      in (identity, {sources = #sources loaded, prepared = sources,
                     initial = SOME initial}) end
    (* Only one ancestor load holds transient decoder work at a time. *)
    val bases = map load identities
  in PreparedProduction
    {input = common, profiles = #profiles fields,
     profile_digest = #profile_digest fields, activation = #activation fields,
     theorem = #theorem fields, theorem_with_name = #theorem_with_name fields,
     captured_bindings = #captured_bindings fields, bases = bases}
  end

fun run_prepared_core timing validate_only mode
    (PreparedProduction {input, profiles, profile_digest, activation,
      theorem, theorem_with_name, captured_bindings, bases})
    ({expdir, isolations, journals, reset_epoch} : production_layout) =
  let
    fun timed episode ordinal phase started = timing
      {episode = episode, ordinal = ordinal, phase = phase,
       elapsed_us = elapsed_us started}
    val {suite, inventory, evidence, environment, context, compatibility,
         theorems} = input
    val Suite {episodes, theories, ...} = suite
    val _ = validate_isolations episodes isolations
    val _ = if reset_epoch >= 0 then ()
      else raise Fail "chronological reset epoch must be nonnegative"
    val _ = unique_named "chronological journal path" journals
    val _ = unique_strings "chronological journal output" (map #2 journals)
    val journal_names = map #1 journals
    val episode_names = map (theory_name o episode_theory) episodes
    val _ = if Listsort.sort String.compare journal_names =
      Listsort.sort String.compare episode_names then ()
      else raise Fail "chronological journal set mismatch"
    val isolation = named_index "isolation" isolations
    val journal = named_index "journal" journals
    val restart_index = case mode of
        FreshProduction => Redblackmap.mkDict String.compare
      | RestartedProduction {storage, ...} =>
          bucket_index String.compare #episode storage
    fun restart_storage name = case mode of
        FreshProduction => NONE
      | RestartedProduction _ =>
          (case bucket restart_index name of
               [item] => SOME item
             | [] => raise Fail
                 ("missing chronological restart storage: " ^ name)
             | _ => raise Fail
                 ("duplicate chronological restart storage: " ^ name))
    fun fresh_journal (_, path) =
      ((not (OS.FileSys.access (path, []))) orelse
       (not (OS.FileSys.isDir path) andalso
        Position.toInt (OS.FileSys.fileSize path) = 0))
      handle OS.SysErr _ => false
    val _ = case mode of
        FreshProduction =>
          if List.all fresh_journal journals then () else raise Fail
            "chronological production requires fresh output journals"
      | RestartedProduction {storage, ...} =>
          let
            val names = map #episode storage
            val _ = unique_strings "chronological restart storage" names
          in
            if Listsort.sort String.compare names =
              Listsort.sort String.compare episode_names then ()
            else raise Fail "chronological restart storage set mismatch"
          end
    fun preflight_state name =
      let
        val isolated = #incremental (isolation name)
        val state_path = OS.Path.concat
          (hhEvalView.isolation_store_root isolated, "state")
        val occupied =
          (OS.FileSys.access (state_path, []) handle OS.SysErr _ => false)
        val _ = case mode of
            FreshProduction => if occupied then raise Fail
                "chronological production requires a fresh episode store"
              else ()
          | RestartedProduction _ => ()
        val handle' = case hhEvalView.store_write_handle isolated of
            SOME value => value
          | NONE => raise Fail "incremental chronology has no writable store"
      in
        (name, handle')
      end
    val state_handles = map preflight_state episode_names
    val _ = hhPosixFS.ensure_directory expdir
    val opened = ref ([] : hhLearnStore.writer list)
    fun episode_named name = case List.filter (fn item =>
        theory_name (episode_theory item) = name) episodes of
          [item] => item
        | _ => raise Fail ("missing chronological episode: " ^ name)
    fun candidate_allowed view = map
      (fn ({fact, name} : hhLearn.training_candidate) =>
        {id = hhLearnData.fact_record_id fact, name = name} :
          hhLearn.training_allowed)
      (view_candidates view)
    fun views_at (Episode fields) ordinal =
      let
        val prefix = List.take (theory_goals (#theory fields), ordinal)
        val static = foldl (fn (item, view) => add_goal false item view)
          (initial_view (#initial fields)) prefix
        val incremental = foldl
          (fn (item, view) => add_goal true item view)
          (initial_view (#initial fields)) prefix
      in (static, incremental) end
    fun static_state episode ordinal =
      let
        val goals = List.take (theory_goals (episode_theory episode), ordinal)
        fun step (item, (generation : IntInf.int, old)) =
          (generation + 1,
           digest_parts "phase4-static-transition-v1"
             [old, goal_identity item])
      in
        foldl step (0 : IntInf.int, hhLearnStore.initial_digest) goals
      end
    fun model_certificate episode (result : hhLearnAssemble.result) =
      let
        val started = Time.now ()
        val diagnostics = #diagnostics result
        val key = #key diagnostics
        val stable_key : hhLearnCache.compatibility_key =
          {canonical_digest = #canonical_digest key,
           canonical_schema = #canonical_schema key,
           extractor = #extractor key,
           variant_digest = #variant_digest key,
           hash_algorithm = #hash_algorithm key,
           hash_modulus = #hash_modulus key,
           kernel_schema = #kernel_schema key,
           raw_schema = #raw_schema key, policy = #policy key,
           constants = #constants key, revision = #revision key,
           view = NONE, epoch = NONE, generation = NONE}
        val artifact = hhLearnCache.assembled_artifact
          {key = stable_key,
           counts = hhLearn.nb_integer_model_counts (#model result)}
        val encoded = hhLearnCache.encode_assembled artifact
        val counts : hhEvalCheckpoint.counts =
          {candidates = #candidates diagnostics,
           documents = #documents diagnostics,
           observations = #observations diagnostics,
           source_proofs = #source_proofs diagnostics,
           witnesses = #witnesses diagnostics}
        val _ = timed episode (IntInf.toInt (#generation diagnostics))
          "model-certificate" started
      in
        {canonical = #canonical_digest key,
         model = digest (Byte.bytesToString encoded), counts = counts}
      end
    fun checkpoint_identities base_digest =
      [("evidence-schema", "hh-evidence-v" ^
          Int.toString hhLearnData.codec_version),
       ("extractor", hhLearnData.compatibility_extractor compatibility),
       ("hash-regime", "mlFeature-int-v1"),
       ("model-policy", hhLearn.training_policy_schema),
       ("environment", hhEvalView.environment_digest environment),
       ("profiles", profile_digest),
       ("episodes", suite_selection_digest suite),
       ("base", base_digest)]
    val empty_evidence = hhLearnData.evidence_set
      {compatibility = compatibility, facts = [], documents = [],
       source_proofs = [], observations = []}
    fun validate_delta episode
        (committed : hhLearnAssemble.committed_delta) =
      let
        val ordinal = IntInf.toInt (#generation committed)
          handle Overflow => raise Fail
            "chronological store generation is too large"
        val goals = theory_goals (episode_theory episode)
        val _ = if ordinal >= 0 andalso ordinal <= length goals then ()
          else raise Fail "chronological store generation exceeds episode"
        val prefix = List.take (goals, ordinal)
        val wanted = hhLearnData.evidence_set
          {compatibility = compatibility, facts = map goal_fact prefix,
           documents = map (hhLearnData.document_record o goal_document)
             prefix, source_proofs = [],
           observations = List.concat (map goal_observations prefix)}
        val actual = hhLearnData.merged_active (hhLearnData.merge_evidence
          activation {base = [], delta = #evidence committed})
        val expected = hhLearnData.merged_active (hhLearnData.merge_evidence
          activation {base = [], delta = [wanted]})
      in
        if #epoch committed = reset_epoch andalso
           hhCanonicalStream.equal_with_checkpoint hhReadinessMetrics.checkpoint
             {current = fn () => hhLearnData.evidence_cursor_with_checkpoint
                hhReadinessMetrics.checkpoint actual,
              expected = fn () => hhLearnData.evidence_cursor_with_checkpoint
                hhReadinessMetrics.checkpoint expected} then () else raise Fail
          "chronological store delta does not match its prefix"
      end
    (* The runtime base loader validates saved delta against its base
       inventory. Here the current episode is deliberately absent from
       that inventory: adding it would expose future evidence. Its delta
       is instead bound to the sealed prefix before composing the already
       validated ancestor sources under the evaluation environment. *)
    fun assemble_restart episode isolated
        (base : hhLearnBase.loaded_source list) prepared initial
        committed view =
      let
        val _ = timing {episode = theory_name (episode_theory episode),
          ordinal = IntInf.toInt (#generation committed),
          phase = "assembly-start", elapsed_us = 0}
        val assembly_started = Time.now ()
        val delta_started = Time.now ()
        val _ = validate_delta episode committed
        val _ = timed (theory_name (episode_theory episode))
          (IntInf.toInt (#generation committed)) "assembly-delta-validation"
          delta_started
        fun component {phase, elapsed_us} = timing
          {episode = theory_name (episode_theory episode),
           ordinal = IntInf.toInt (#generation committed),
           phase = "assembly-" ^ phase, elapsed_us = elapsed_us}
        val result = case initial of
            SOME proof => hhLearnAssemble.assemble_initial_with_timing
              (fn () => ()) component
              {cache = hhEvalView.cache_handle isolated, initial = proof,
               store = hhEvalView.assemble_store_handle
                 (valOf (hhEvalView.store_read_handle isolated)),
               epoch = reset_epoch,
               view = "evaluation-restart:" ^
                 theory_name (episode_theory episode),
               allowed = candidate_allowed view,
               constants = hhLearn.default_constants}
          | NONE =>
              let
                val expected_started = Time.now ()
                val base_sets = List.concat
                  (map hhLearnBase.loaded_source_evidence base)
                val evidence = hhLearnData.merged_active
                  (hhLearnData.merge_evidence activation
                    {base = base_sets, delta = #evidence committed})
                val _ = timed (theory_name (episode_theory episode))
                  (IntInf.toInt (#generation committed))
                  "assembly-expected-merge" expected_started
              in hhLearnAssemble.assemble_prepared_with_timing
                (fn () => ()) component
                {cache = hhEvalView.cache_handle isolated, prepared = prepared,
                 activation = activation, delta = #evidence committed,
                 expected = evidence,
                 delta_source = #source committed, epoch = #epoch committed,
                 generation = #generation committed,
                 view = "evaluation-restart:" ^
                   theory_name (episode_theory episode),
                 allowed = candidate_allowed view,
                 constants = hhLearn.default_constants} end
        val retention_started = Time.now ()
        val actual = #evidence result
        val fact_index = foldl (fn (fact, index) => Redblackmap.insert
          (index, hhLearnData.fact_id_canonical
            (hhLearnData.fact_record_id fact), fact))
          (Redblackmap.mkDict String.compare)
          (hhLearnData.evidence_facts actual)
        fun fact_present fact = case Redblackmap.peek (fact_index,
          hhLearnData.fact_id_canonical (hhLearnData.fact_record_id fact)) of
              SOME retained => exact_fact fact retained
            | NONE => false
        val document_ids = Redblackset.addList
          (Redblackset.empty String.compare,
           map (hhLearnData.document_canonical o
             hhLearnData.document_record_id)
             (hhLearnData.evidence_documents actual))
        fun document_present document = Redblackset.member
          (document_ids, hhLearnData.document_canonical document)
        val observation_index = Redblackset.addList
          (Redblackset.empty hhLearnData.observation_compare,
           hhLearnData.evidence_observations actual)
        val proof_index = foldl (fn (proof, index) =>
          Redblackmap.insert (index, proof, proof))
          (Redblackmap.mkDict hhLearnData.source_proof_compare)
          (hhLearnData.evidence_source_proofs actual)
        fun proof_present proof = case Redblackmap.peek (proof_index, proof) of
            NONE => false
          | SOME retained => map hhLearnData.source_witness_canonical
              (hhLearnData.source_proof_witnesses proof) =
            map hhLearnData.source_witness_canonical
              (hhLearnData.source_proof_witnesses retained)
        fun retains_goal item =
          fact_present (goal_fact item) andalso
          document_present (goal_document item) andalso
          List.all (fn observation => Redblackset.member
            (observation_index, observation))
            (goal_observations item)
        val prefix = List.take (theory_goals (episode_theory episode),
          IntInf.toInt (#generation committed))
        val _ = if List.all retains_goal prefix then () else raise Fail
          "chronological assembly discarded a committed prefix row"
        val _ = if List.all (fn loaded => List.all (fn source =>
          List.all fact_present (hhLearnData.evidence_facts source) andalso
          List.all (document_present o hhLearnData.document_record_id)
            (hhLearnData.evidence_documents source) andalso
          List.all proof_present (hhLearnData.evidence_source_proofs source))
          (hhLearnBase.loaded_source_evidence loaded)) base then ()
          else raise Fail "chronological assembly discarded ancestor evidence"
        val _ = timed (theory_name (episode_theory episode))
          (IntInf.toInt (#generation committed)) "assembly-retention"
          retention_started
        val _ = timed (theory_name (episode_theory episode))
          (IntInf.toInt (#generation committed)) "assembly" assembly_started
      in result end
    fun sorted_identities rows = Listsort.sort
      (fn ((left, _), (right, _)) => String.compare (left, right)) rows
    fun goal_is_measured episode goal = List.exists
      (fn item => goal_identity item = goal_identity goal)
      (episode_measured_goals episode)
    fun open_state (name, handle') =
      let
        val recovery_started = Time.now ()
        val restart = restart_storage name
        val episode = episode_named name
        val _ = case restart of
            NONE => ()
          | SOME fields =>
              if #base_theories fields = episode_ancestors episode then ()
              else raise Fail
                "chronological restart base does not match episode ancestors"
        val _ = timing {episode = name, ordinal = ~1,
          phase = "episode-setup-start", elapsed_us = 0}
        val base_pair = case restart of
            NONE => NONE
          | SOME fields =>
              (case List.find (fn ((root, theories), _) =>
                   root = #base_root fields andalso
                   theories = #base_theories fields) bases of
                   SOME (_, value) =>
                     (timing {episode = name, ordinal = ~1,
                        phase = "ancestor-base-reuse", elapsed_us = 0};
                      SOME value)
                 | NONE =>
                     let
                       val _ = timing {episode = name, ordinal = ~1,
                         phase = "ancestor-base-load-start", elapsed_us = 0}
                       val started = Time.now ()
                       val loaded = hhLearnBase.load
                         {context = context,
                          theories = #base_theories fields,
                          base_root = #base_root fields, delta = []}
                       val _ = if null (#misses loaded) andalso
                         #reextractions loaded = 0 then () else raise Fail
                           "chronological restart base is incomplete or stale"
                       val _ = timed name ~1 "ancestor-base-load" started
                       val _ = timing {episode = name, ordinal = ~1,
                         phase = "source-preparation-start", elapsed_us = 0}
                       val started = Time.now ()
                       val sources = hhLearnAssemble.prepare_sources
                         (#sources loaded)
                       val _ = timed name ~1 "source-preparation" started
                     in SOME {sources = #sources loaded, prepared = sources,
                              initial = NONE} end)
        val base_loaded = Option.map #sources base_pair
        val prepared_sources = Option.map #prepared base_pair
        val base_digest = case (restart, base_loaded) of
            (SOME fields, SOME loaded) =>
              let
                val rows = map (fn source =>
                  hhLearnBase.loaded_source_theory source ^ ":" ^
                  hhLearnBase.artifact_digest
                    (hhLearnBase.loaded_source_artifact source))
                  loaded
              in
                digest_parts "hh-eval-restart-base-v1"
                  (#base_theories fields @ rows)
              end
          | _ => hhLearnStore.initial_digest
        val recovered0 = case restart of
            NONE => hhEvalCheckpoint.Empty
          | SOME fields => hhEvalCheckpoint.recover
              {root = #checkpoint_root fields, journal = journal name}
        val _ = case recovered0 of
            hhEvalCheckpoint.Empty =>
              let
                val path = journal name
                val contents = if OS.FileSys.access (path, []) then
                    hhPosixFS.read_text path
                  else ""
                  handle OS.SysErr _ => ""
              in
                if contents = "" then () else raise Fail
                  "uncheckpointed evaluation outcome journal"
              end
          | _ => ()
        val pending = case recovered0 of
            hhEvalCheckpoint.Pending {pending, ...} => SOME pending
          | _ => NONE
        val completed = case recovered0 of
            hhEvalCheckpoint.Empty => NONE
          | hhEvalCheckpoint.Complete checkpoint => SOME checkpoint
          | hhEvalCheckpoint.Pending {pending, ...} => SOME pending
        val start = case completed of
            NONE => 0
          | SOME checkpoint =>
              #ordinal (hhEvalCheckpoint.checkpoint_core checkpoint) + 1
        val _ = if start <= length (theory_goals (episode_theory episode))
          then () else raise Fail "chronological checkpoint ordinal overflow"
        val (static_generation, static_digest) = static_state episode start
        val checkpoint_core = Option.map hhEvalCheckpoint.checkpoint_core
          completed
        val _ = case checkpoint_core of
            NONE => ()
          | SOME core =>
              let
                val goals = theory_goals (episode_theory episode)
                val checkpoint_goal = List.nth (goals, #ordinal core)
                val isolated = #incremental (isolation name)
                val expected_lines = if #measured core then
                    length (List.filter (fn profile =>
                      profile_applies profile checkpoint_goal) profiles)
                  else 0
              in
                if #episode core = name andalso
                   #goal core = goal_identity checkpoint_goal andalso
                   #measured core = goal_is_measured episode checkpoint_goal
                   andalso (if #ordinal core = 0 then
                       not (isSome (#previous core))
                     else isSome (#previous core))
                   andalso length (hhEvalCheckpoint.checkpoint_lines
                     (valOf completed)) = expected_lines andalso
                   #model_generation core =
                     IntInf.fromInt (#ordinal core + 1) andalso
                   #committed_generation core =
                     IntInf.fromInt (#ordinal core + 1)
                   andalso #manifest_digest core =
                     suite_manifest_digest suite andalso
                   #stream_digest core = episode_stream_digest episode andalso
                   #measured_digest core = episode_measured_digest episode
                   andalso #source_order_digest core = digest_parts
                     "hh-eval-source-order-v1"
                     (episode_source_order episode) andalso
                   #storage_id core =
                     hhEvalView.isolation_store_id isolated andalso
                   #reset_epoch core = reset_epoch andalso
                   sorted_identities (#identities core) =
                     sorted_identities
                       (checkpoint_identities base_digest)
                then () else raise Fail
                  "chronological checkpoint input certificate mismatch"
              end
        val model_generation = case checkpoint_core of
            NONE => 0
          | SOME core => #model_generation core
        val committed_generation = case checkpoint_core of
            NONE => 0
          | SOME core => #committed_generation core
        val committed_digest = case checkpoint_core of
            NONE => hhLearnStore.initial_digest
          | SOME core => #committed_digest core
        (* Register ownership before a cancelling setup worker can unwind. *)
        val writer = hhPreparation.register (fn () =>
            let
              val value = hhEvalView.open_store_writer handle'
                {reset_epoch = reset_epoch, snapshot_generation = 0}
              val _ = opened := value :: !opened
            in value end)
        val (_, incremental_view) = views_at episode start
        val assembled = case restart of
            NONE => NONE
          | SOME fields =>
              let
                val isolated = #incremental (isolation name)
                val store = hhEvalView.assemble_store_handle
                  (valOf (hhEvalView.store_read_handle isolated))
                val (committed, checkpoint_prefix) = case checkpoint_core of
                    NONE => (hhLearnAssemble.read_committed store, NONE)
                  | SOME core =>
                      let val captured =
                        hhLearnAssemble.read_committed_at_generation
                          {store = store,
                           generation = #committed_generation core}
                      in (#latest captured, SOME (#prefix captured)) end
                val _ = validate_delta episode committed
                val _ = case (pending, checkpoint_core) of
                    (SOME _, SOME core) =>
                      if #generation committed =
                           #committed_generation core then () else raise Fail
                        "pending checkpoint store generation mismatch"
                  | (NONE, SOME core) =>
                      if #generation committed =
                           #committed_generation core orelse
                         #generation committed =
                           #committed_generation core + 1
                      then () else raise Fail
                        "completed checkpoint store generation mismatch"
                  | (NONE, NONE) =>
                      if #generation committed <= 1 then () else raise Fail
                        "uncheckpointed store exceeds one transition"
                  | _ => raise Fail "invalid chronological recovery state"
              in
                if null (#base_theories fields) andalso
                   #generation committed = 0 then NONE
                else
                  let
                    val result = assemble_restart episode isolated
                      (valOf base_loaded) (valOf prepared_sources)
                      (if #generation committed = 0 andalso
                          null (#evidence committed) andalso
                          (case recovered0 of hhEvalCheckpoint.Empty => true
                           | _ => false)
                       then #initial (valOf base_pair) else NONE)
                      committed incremental_view
                    val diagnostics = #diagnostics result
                    val _ = if #epoch diagnostics = reset_epoch then () else
                      raise Fail
                        "chronological checkpoint reset epoch mismatch"
                    val _ = if #generation diagnostics <=
                      committed_generation + 1 then () else raise Fail
                        "chronological store is beyond one pending transition"
                    val _ = case (checkpoint_core, checkpoint_prefix) of
                        (NONE, NONE) => ()
                      | (SOME core, SOME prefix) =>
                          let
                            val _ = if #committed_generation core =
                                #generation prefix andalso
                              #committed_digest core = #digest prefix
                              then () else raise Fail
                                ("chronological checkpoint/store " ^
                                 "certificate mismatch")
                            val prefix_result = if #generation committed =
                                #generation prefix then result else
                              assemble_restart episode isolated
                                (valOf base_loaded) (valOf prepared_sources)
                                NONE prefix incremental_view
                            val certificate = model_certificate name
                              prefix_result
                          in
                            if #canonical certificate =
                                #canonical_digest core andalso
                              #model certificate = #model_digest core andalso
                              #counts certificate = #counts core then () else
                              raise Fail
                                ("chronological checkpoint model " ^
                                 "certificate mismatch")
                          end
                      | _ => raise Fail
                          "chronological checkpoint prefix is missing"
                  in SOME result end
              end
        val _ = case completed of
            NONE => ()
          | SOME checkpoint =>
              let
                val core = hhEvalCheckpoint.checkpoint_core checkpoint
                val goals = theory_goals (episode_theory episode)
                val item = List.nth (goals, #ordinal core)
                val future = List.drop (goals, #ordinal core + 1)
                val future_facts = map
                  (hhLearnData.fact_record_id o goal_fact) future
                val withheld = map hhLearnData.observation_id
                  (goal_observations item) @ List.concat (map (map
                    hhLearnData.observation_id o goal_observations) future)
                val (static_view, incremental_view) =
                  views_at episode (#ordinal core)
                val static_prior_digest = #2
                  (static_state episode (#ordinal core))
                val incremental_prior_digest =
                  if #ordinal core = 0 then hhLearnStore.initial_digest
                  else case restart of
                      SOME fields =>
                        (case hhEvalCheckpoint.predecessor
                            {root = #checkpoint_root fields,
                             checkpoint = checkpoint} of
                             SOME prior => #committed_digest
                               (hhEvalCheckpoint.checkpoint_core prior)
                           | NONE => raise Fail
                               "checkpoint predecessor is missing")
                    | NONE => raise Fail
                        "checkpoint validation has no restart storage"
                val incremental_evidence = case assembled of
                    SOME result => [#evidence result]
                  | NONE => [empty_evidence]
                val cutoff : hhEvalView.cutoff =
                  {ordinal = IntInf.fromInt (#ordinal core),
                   identity = digest_parts "phase4-cutoff-v1"
                     [name, Int.toString (#ordinal core), goal_identity item]}
                val transition_digest = digest_parts
                  "phase4-learning-transition-v1"
                  (goal_identity item :: canonical_observation_ids
                    (View {candidates_rev = [], documents_rev = [],
                      observations_rev =
                        List.rev (goal_observations item),
                      processed_rev = []}))
                fun projection condition view isolated selected_evidence =
                  hhEvalView.project (hhEvalView.input
                    {manifest = inventory, evidence = selected_evidence,
                     candidate_inventory = view_candidates view,
                     available_facts = map (fn
                       ({fact, ...} : hhLearn.training_candidate) =>
                         hhLearnData.fact_record_id fact)
                       (view_candidates view),
                     available_documents = view_documents view,
                     permitted_observations = map
                       hhLearnData.observation_id
                       (view_observations view),
                     target_future_observations = withheld,
                     allowed = candidate_allowed view,
                     environment = environment, cutoff = cutoff,
                     target = SOME (hhLearnData.fact_record_id
                       (goal_fact item)), future = future_facts,
                     source_order = episode_source_order episode,
                     episode = name, condition = condition,
                     isolation = isolated})
                fun fixed_provenance expected condition profile
                    committed_digest
                    (actual : hhEvalView.provenance) =
                  #view actual = hhEvalView.projection_digests expected andalso
                  #cutoff actual = cutoff andalso #episode actual = name andalso
                  #condition actual = condition andalso
                  #source_order actual = episode_source_order episode andalso
                  #source_order_digest actual =
                    hhEvalView.projection_source_order_digest expected andalso
                  #base_manifest actual =
                    hhEvalView.projection_manifest_digest expected andalso
                  #environment actual =
                    hhEvalView.projection_environment_digest expected andalso
                  #storage actual = hhEvalView.isolation_provenance
                    (hhEvalView.projection_isolation expected) andalso
                  #reset_epoch actual = reset_epoch andalso
                  #model_generation actual =
                    IntInf.fromInt (#ordinal core) andalso
                  #committed_generation actual =
                    IntInf.fromInt (#ordinal core) andalso
                  #committed_digest actual = committed_digest andalso
                  #evidence_schema actual = "hh-evidence-v" ^
                    Int.toString hhLearnData.codec_version andalso
                  #extractor actual =
                    hhLearnData.compatibility_extractor compatibility andalso
                  #hash_regime actual = "mlFeature-int-v1" andalso
                  #model_policy actual = hhLearn.training_policy_schema
                    andalso #requested_filter actual = selector_filter
                      (#selector (profile_condition profile)) andalso
                  #prover actual = engine_name
                    (#engine (profile_condition profile)) andalso
                  #reconstruction actual = "metis-checked" andalso
                  #queue_status actual = "dequeued" andalso
                  #ready_status actual = "ready" andalso
                  #commit_status actual = "durable" andalso
                  #replay_scope actual =
                    hhEvalView.environment_replay_scope environment
                fun valid_entry (profile, line) =
                  let
                    val entry = case hhEval.parse_journal_record line of
                        hhEval.TrainingRecord value => value
                      | _ => raise Fail
                          "checkpoint bundle contains a historical record"
                    val transition = hhEval.paired_transition_fields
                      (#transition entry)
                    val id = profile_id profile
                    val static_condition = condition_name StaticProofs id
                    val incremental_condition = condition_name
                      IncrementalHumanProofs id
                    val static_projection = projection static_condition
                      static_view (#static (isolation name)) evidence
                    val incremental_projection = projection
                      incremental_condition incremental_view
                      (#incremental (isolation name)) incremental_evidence
                    val condition = profile_condition profile
                    val first = #first entry
                    val second = #second entry
                    fun cell_matches expected committed_digest
                        ({cell, provenance} : hhEval.training_query) =
                      #goal_id cell = goal_journal_id item andalso
                      #regime cell = #regime condition andalso
                      #selector cell = #selector condition andalso
                      same_engine (#engine cell, #engine condition) andalso
                      #timeout cell = #timeout condition andalso
                      fixed_provenance expected (#cond cell) profile
                        committed_digest provenance
                  in
                    hhEval.training_record_complete
                      (hhEval.TrainingRecord entry) andalso
                    #cond (#cell first) = static_condition andalso
                    #cond (#cell second) = incremental_condition andalso
                    cell_matches static_projection static_prior_digest
                      first andalso
                    cell_matches incremental_projection
                      incremental_prior_digest second andalso
                    #goal_id transition = goal_journal_id item andalso
                    #condition transition = incremental_condition andalso
                    #reset_epoch transition = reset_epoch andalso
                    #previous_model_generation transition =
                      IntInf.fromInt (#ordinal core) andalso
                    #model_generation transition = #model_generation core
                      andalso #committed_generation transition =
                        #committed_generation core andalso
                    #committed_digest transition = #committed_digest core
                      andalso #transition_digest transition =
                        transition_digest
                      andalso #checkpoint_digest transition =
                        hhEvalCheckpoint.prepared_digest
                          (hhEvalCheckpoint.prepare core)
                  end
                val applicable = if #measured core then
                    List.filter (fn profile =>
                      profile_applies profile item) profiles
                  else []
                val lines = hhEvalCheckpoint.checkpoint_lines checkpoint
                val pairs = ListPair.zip (applicable, lines)
                val _ = if List.all valid_entry pairs then () else raise Fail
                  "chronological checkpoint journal certificate mismatch"
                val ranking_digest = digest_parts
                  "phase4-ranking-certificate-v1"
                  (List.concat (map (fn (profile, line) =>
                    let
                      val entry = case hhEval.parse_journal_record line of
                          hhEval.TrainingRecord value => value
                        | _ => raise Fail
                            "checkpoint bundle contains historical data"
                    in
                      [profile_id profile,
                       #selected_premise_digest
                         (#provenance (#first entry)),
                       #selected_premise_digest
                         (#provenance (#second entry))]
                    end) pairs))
                val _ = if ranking_digest = #ranking_digest core then ()
                  else raise Fail
                    "chronological checkpoint ranking certificate mismatch"
              in () end
        val _ = case (restart, pending) of
            (SOME fields, SOME checkpoint) =>
              (hhEvalCheckpoint.publish_journal
                 {root = #checkpoint_root fields, path = journal name,
                  checkpoint = checkpoint};
               hhEvalCheckpoint.publish_complete
                 {root = #checkpoint_root fields, journal = journal name,
                  checkpoint = checkpoint})
          | _ => ()
        val recovered_retry = case recovered0 of
            hhEvalCheckpoint.Pending _ => true
          | _ => (case assembled of
                SOME result =>
                  #generation (#diagnostics result) > committed_generation
              | NONE => false)
        val _ = timed name start "recovery" recovery_started
      in
        {episode = name, writer = writer,
         static_generation = ref static_generation,
         static_digest = ref static_digest,
         incremental_generation = ref model_generation,
         incremental_committed_generation = ref committed_generation,
         incremental_digest = ref committed_digest,
         evidence = ref (case (mode, assembled) of
             (FreshProduction, NONE) => evidence
           | (RestartedProduction _, NONE) => [empty_evidence]
           | (_, SOME result) => [#evidence result]),
         assembled = ref assembled, start_ordinal = start,
         next_ordinal = ref start, recovered_ordinal = start - 1,
         completed_units = ref 0,
         retried_units = ref (if recovered_retry then 1 else 0),
         previous_checkpoint = ref
           (Option.map hhEvalCheckpoint.checkpoint_digest completed),
         prepared_checkpoint = ref NONE,
         checkpoint_root = Option.map #checkpoint_root restart,
         base_root = Option.map #base_root restart,
         base_theories = case restart of
             NONE => [] | SOME fields => #base_theories fields,
         base_digest = base_digest, base_loaded = base_loaded,
         prepared_sources = prepared_sources} :
          production_state
      end
    val states =
      (map (fn item as (name, _) => (name, open_state item)) state_handles
       handle error =>
         (List.app (fn writer =>
            (hhLearnStore.close_writer writer handle _ => ())) (!opened);
          raise error))
    val state = named_index "production state" states
    val ranker_cache =
      ref ([] : (string * hhLearn.training_ranker) list)
    fun ranker_for key current_theory views =
      case List.find (fn (known, _) => known = key) (!ranker_cache) of
          SOME (_, ranker) => ranker
        | NONE =>
            let
              val ranker = hhLearn.training_ranker_from_captured_bindings
                {current_theory = current_theory, views = views,
                 bindings = captured_bindings}
              val retained = case !ranker_cache of
                  [] => []
                | first :: _ => [first]
              val _ = ranker_cache := (key, ranker) :: retained
            in
              ranker
            end
    fun current_state condition (state : production_state) =
      case condition of
          StaticProofs =>
            (!(#static_generation state), !(#static_generation state),
             !(#static_digest state))
        | IncrementalHumanProofs =>
            (!(#incremental_generation state),
             !(#incremental_committed_generation state),
             !(#incremental_digest state))
    fun make_projection (request : query_request) =
      let
        val view = #view request
        val selected_evidence = case mode of
            FreshProduction => evidence
          | RestartedProduction _ =>
              (case #condition request of
                   StaticProofs => evidence
                 | IncrementalHumanProofs =>
                     !(#evidence (state (#episode request))))
      in
        hhEvalView.project (hhEvalView.input
          {manifest = inventory, evidence = selected_evidence,
           candidate_inventory = view_candidates view,
           available_facts = map (fn
             ({fact, ...} : hhLearn.training_candidate) =>
               hhLearnData.fact_record_id fact) (view_candidates view),
           available_documents = view_documents view,
           permitted_observations = map hhLearnData.observation_id
             (view_observations view),
           target_future_observations =
             #target_future_observations request,
           allowed = candidate_allowed view, environment = environment,
           cutoff = #cutoff request,
           target = SOME (hhLearnData.fact_record_id
             (goal_fact (#goal request))),
           future = #target_future_facts request,
           source_order = #source_order request, episode = #episode request,
           condition = #condition_name request,
           isolation = #isolation request})
      end
    fun requested_maximum selector = case selector of
        hhEval.Deps => 0
      | hhEval.Knn maximum => maximum
      | hhEval.Mepo maximum => maximum
      | hhEval.Mash maximum => maximum
      | hhEval.Mesh maximum => maximum
      | hhEval.PerSlice => 0
    fun production_query (request : query_request) : projected_query =
      let
        val extraction_started = Time.now ()
        val projection = make_projection request
        val item = #goal request
        val target_theorem = theorem item
        val target_goal = (Thm.hyp target_theorem, Thm.concl target_theorem)
        val captured = mlFeature.sfea_of_goal_in context true target_goal
        val goal_features = hhEvalView.query_features projection captured
        val views = hhEvalView.projection_views projection
        val candidates = view_candidates (#view request)
        val _ = if hhLearn.training_candidate_count views =
          length candidates andalso
          hhLearn.training_document_count views =
            length (view_documents (#view request)) then () else raise Fail
              "chronological projection discarded an available training row"
        val ranker_key = goal_theory item ^ ":" ^
          #source_view (hhEvalView.projection_digests projection)
        val ranker = ranker_for ranker_key (goal_theory item) views
        val base_extraction_us = elapsed_us extraction_started
        val ranking_us = ref (0 : IntInf.int)
        val selected = profile_condition (#profile request)
        val condition : hhEval.condition =
          {cond_id = #condition_name request, regime = #regime selected,
           selector = #selector selected, engine = #engine selected,
           timeout = #timeout selected, reconstruct = #reconstruct selected}
        val ranking_rows = ref ([] : (string * string list) list)
        fun rank {filter, maximum} =
          let
            val started = Time.now ()
            val premises = hhLearn.rank_training ranker
              {goal = target_goal, goal_features = goal_features,
               filter = filter, n = maximum}
            val _ = ranking_us := (!ranking_us + elapsed_us started)
            val _ = ranking_rows := (filter, premises) :: !ranking_rows
          in
            premises
          end
        val allowed_names = map
          (fn ({name, ...} : hhLearn.training_candidate) => name) candidates
        fun resolve names = map (fn name =>
          if List.exists (fn allowed => allowed = name) allowed_names then
            (name, theorem_with_name name)
          else raise Fail
            ("ranker selected an unsealed premise: " ^ name)) names
        val theorem_pair = (local_cell_name item, target_theorem)
        val cell = case profile_kind (#profile request) of
            RankingControl =>
              let
                val filter = selector_filter (#selector condition)
                val premises = rank
                  {filter = filter,
                   maximum = requested_maximum (#selector condition)}
              in
                hhEval.ranking_control_entry
                  {expdir = expdir, thy = goal_theory item,
                   theorem = theorem_pair, condition = condition,
                   premises = premises}
              end
          | OneShot => hhEval.execute_explicit_cell_resolved
              {expdir = expdir, thy = goal_theory item,
               theorem = theorem_pair, condition = condition, rank = rank,
               resolve = resolve}
          | OrdinaryScheduleSample => hhEval.execute_explicit_cell_resolved
              {expdir = expdir, thy = goal_theory item,
               theorem = theorem_pair, condition = condition, rank = rank,
               resolve = resolve}
        val rankings = Listsort.sort (fn ((left, _), (right, _)) =>
          String.compare (left, right)) (!ranking_rows)
        val (model_generation, committed_generation, committed_digest) =
          current_state (#condition request) (state (#episode request))
        val query_timing : hhEvalView.timing =
          {extraction_us = base_extraction_us + !ranking_us,
           cache_read_us = 0, cache_write_us = 0, queue_us = 0,
           ready_us = 0, commit_us = 0, cache_hits = 0, conversions = 0,
           bytes_read = 0, bytes_written = 0}
        val dynamic : hhEvalView.dynamic_provenance =
          {reset_epoch = reset_epoch, model_generation = model_generation,
           committed_generation = committed_generation,
           committed_digest = committed_digest,
           evidence_schema = "hh-evidence-v" ^
             Int.toString hhLearnData.codec_version,
           extractor = hhLearnData.compatibility_extractor compatibility,
           hash_regime = "mlFeature-int-v1",
           model_policy = hhLearn.training_policy_schema,
           requested_filter = selector_filter (#selector condition),
           selected_premise_digest = selected_digest rankings,
           prover = engine_name (#engine condition),
           reconstruction = "metis-checked", queue_status = "dequeued",
           ready_status = "ready", commit_status = "durable",
           timing = query_timing}
        val query : hhEval.training_query =
          {cell = cell, provenance = hhEvalView.provenance projection dynamic}
        val _ = timed (#episode request)
          (IntInf.toInt (#ordinal (#cutoff request)))
          ("query/" ^ #condition_name request) extraction_started
      in
        {projection = projection, query = query}
      end
    fun reach boundary = case mode of
        FreshProduction => ()
      | RestartedProduction {failpoint, ...} => failpoint boundary
    fun file_text path =
      if OS.FileSys.access (path, []) then hhPosixFS.read_text path else ""
      handle OS.SysErr _ => ""
    fun refreshed (current : production_state) view =
      case (#base_loaded current, #checkpoint_root current) of
          (SOME base, SOME _) =>
            let
              val isolated = #incremental (isolation (#episode current))
              val store = hhEvalView.assemble_store_handle
                (valOf (hhEvalView.store_read_handle isolated))
              val committed = hhLearnAssemble.read_committed store
              val result = assemble_restart
                (episode_named (#episode current)) isolated
                base (valOf (#prepared_sources current)) NONE committed view
              val _ = #assembled current := SOME result
              val _ = #evidence current := [#evidence result]
            in SOME result end
        | _ => NONE
    fun advance (request : advance_request) =
      let
        val item = #goal request
        val episode = goal_theory item
        val current = state episode
        val document = hhLearnData.document_record (goal_document item)
        val operations = hhLearnStore.upsert_fact_variant
          {compatibility = compatibility, fact = goal_fact item,
           document = document, source_proof = NONE} ::
          map (fn observation => hhLearnStore.insert_observation
            {compatibility = compatibility, document = document,
             observation = observation}) (#released request)
        val previous_generation = !(#incremental_generation current)
        val transition_digest = digest_parts "phase4-learning-transition-v1"
          (goal_identity item :: canonical_observation_ids
            (View {candidates_rev = [], documents_rev = [],
              observations_rev = List.rev (#released request),
              processed_rev = []}))
        val commit_started = Time.now ()
        val committed = hhLearnStore.commit (#writer current)
          {epoch = reset_epoch, operations = operations,
           cancelled = fn () => false, attempts = 3,
           backoff = Time.zeroTime}
        val commit_us = elapsed_us commit_started
        val (sequence, committed_digest) = case committed of
            hhLearnStore.Durable {sequence, digest, ...} =>
              (sequence, digest)
          | hhLearnStore.NotDurable _ => raise Fail
              "chronological learning transition was not durable"
        val _ = timed episode (!(#next_ordinal current))
          "store-commit" commit_started
        val _ = reach hhEvalCheckpoint.AfterStoreCommit
        val next = previous_generation + 1
        val _ = if sequence = next then () else raise Fail
          "chronological store generation is not the expected successor"
        val static_next = !(#static_generation current) + 1
        val static_digest = digest_parts "phase4-static-transition-v1"
          [!(#static_digest current), goal_identity item]
        val _ = #static_generation current := static_next
        val _ = #static_digest current := static_digest
        val _ = #incremental_generation current := next
        val _ = #incremental_committed_generation current := sequence
        val _ = #incremental_digest current := committed_digest
        val assembled = refreshed current (#incremental_after request)
        val certificate = case assembled of
            SOME result => model_certificate episode result
          | NONE =>
              {canonical = committed_digest, model = committed_digest,
               counts = {candidates =
                   length (view_candidates (#incremental_after request)),
                 documents =
                   length (view_documents (#incremental_after request)),
                 observations =
                   length (view_observations (#incremental_after request)),
                 source_proofs = 0, witnesses = 0}}
        val current_episode = episode_named episode
        val ranking_digest = digest_parts "phase4-ranking-certificate-v1"
          (List.concat (map (fn (pair : query_pair) =>
            [profile_id (#profile pair),
             #selected_premise_digest (#provenance (#first pair)),
             #selected_premise_digest (#provenance (#second pair))])
            (#queries request)))
        val journal_text = file_text (journal episode)
        val prepared = case #checkpoint_root current of
            NONE => NONE
          | SOME _ => SOME (hhEvalCheckpoint.prepare
              {episode = episode, ordinal = !(#next_ordinal current),
               goal = goal_identity item, measured = #measured request,
               previous = !(#previous_checkpoint current),
               reset_epoch = reset_epoch, model_generation = next,
               committed_generation = sequence,
               committed_digest = committed_digest,
               manifest_digest = suite_manifest_digest suite,
               stream_digest = episode_stream_digest current_episode,
               measured_digest = episode_measured_digest current_episode,
               source_order_digest = digest_parts
                 "hh-eval-source-order-v1"
                 (episode_source_order current_episode),
               canonical_digest = #canonical certificate,
               model_digest = #model certificate,
               ranking_digest = ranking_digest,
               storage_id = hhEvalView.isolation_store_id
                 (#incremental (isolation episode)),
               counts = #counts certificate,
               identities = checkpoint_identities (#base_digest current),
               journal_prefix_bytes = String.size journal_text,
               journal_prefix_digest = digest journal_text})
        val _ = #prepared_checkpoint current := prepared
        val checkpoint_digest = case prepared of
            NONE => committed_digest
          | SOME value => hhEvalCheckpoint.prepared_digest value
        val transition_timing : hhEvalView.timing =
          {extraction_us = 0, cache_read_us = 0, cache_write_us = 0,
           queue_us = 0, ready_us = 0, commit_us = commit_us,
           cache_hits = 0, conversions = 0, bytes_read = 0,
           bytes_written = 0}
        fun fields (pair : query_pair) : string * hhEval.transition_fields =
          let
            val profile = #profile pair
            val name = profile_id profile
            val provenance = #provenance (#second pair)
          in
            (name,
             {goal_id = goal_journal_id item,
              condition = condition_name IncrementalHumanProofs name,
              reset_epoch = reset_epoch,
              previous_model_generation = #model_generation provenance,
              model_generation = next, committed_generation = sequence,
              committed_digest = committed_digest,
              transition_digest = transition_digest,
              checkpoint_digest = checkpoint_digest,
              queue_status = "dequeued", ready_status = "ready",
              commit_status = "durable", timing = transition_timing,
              complete = true})
          end
      in
        if #measured request then
          MeasuredTransitions (map fields (#queries request))
        else Advanced
      end
    fun sink (entry : hhEval.training_journal_entry) =
      let
        val episode = #episode (#provenance (#first entry))
      in
        case mode of
            FreshProduction =>
              hhEval.append_training_journal (journal episode) entry
          | RestartedProduction _ => ()
      end
    fun query_boundary condition = case condition of
        StaticProofs => reach hhEvalCheckpoint.AfterFirstOutcome
      | IncrementalHumanProofs =>
          reach hhEvalCheckpoint.AfterSecondOutcome
    fun finish_unit (fields : completed_unit) =
      case mode of
          FreshProduction => ()
        | RestartedProduction _ =>
            let
              val started = Time.now ()
              val episode = theory_name (episode_theory (#episode fields))
              val current = state episode
              val prepared = case !(#prepared_checkpoint current) of
                  SOME value => value
                | NONE => raise Fail
                    "chronological transition has no prepared checkpoint"
              val checkpoint = hhEvalCheckpoint.seal prepared
                (map hhEval.encode_training_journal_line (#entries fields))
              val root = valOf (#checkpoint_root current)
              val core = hhEvalCheckpoint.checkpoint_core checkpoint
              val _ = if #index fields = #ordinal core andalso
                #goal core = goal_identity (#goal fields) then () else
                raise Fail "chronological checkpoint cursor mismatch"
              val _ = hhEvalCheckpoint.publish_prepared
                {root = root, checkpoint = checkpoint}
              val _ = reach hhEvalCheckpoint.AfterCheckpointSync
              val _ = hhEvalCheckpoint.publish_journal
                {root = root, path = journal episode,
                 checkpoint = checkpoint}
              val _ = reach hhEvalCheckpoint.AfterJournalSync
              val _ = hhEvalCheckpoint.publish_complete
                {root = root, journal = journal episode,
                 checkpoint = checkpoint}
              val _ = reach hhEvalCheckpoint.AfterCompletionPublish
              val _ = timed episode (#index fields) "checkpoint" started
              val _ = #previous_checkpoint current :=
                SOME (hhEvalCheckpoint.checkpoint_digest checkpoint)
              val _ = #prepared_checkpoint current := NONE
              val _ = #next_ordinal current := #index fields + 1
              val _ = #completed_units current :=
                !(#completed_units current) + 1
            in () end
    fun run_one episode =
      let
        val name = theory_name (episode_theory episode)
        val current = state name
      in
        run_episode_from (#start_ordinal current) query_boundary finish_unit
          sink profiles production_query advance episode (isolation name)
      end
    fun close_all () = List.app hhLearnStore.close_writer (!opened)
    val result = Exn.capture (fn () =>
      if validate_only then [] else map run_one episodes) ()
    val closed = Exn.capture close_all ()
    fun make_summary (_, current : production_state) : resume_summary =
      {episode = #episode current,
       recovered_ordinal = #recovered_ordinal current,
       next_ordinal = !(#next_ordinal current),
       completed_units = !(#completed_units current),
       retried_units = !(#retried_units current),
       model_generation = !(#incremental_generation current),
       committed_generation = !(#incremental_committed_generation current),
       committed_digest = !(#incremental_digest current),
       checkpoint_digest = Option.getOpt
         (!(#previous_checkpoint current), hhLearnStore.initial_digest)}
  in
    case (result, closed) of
        (Exn.Res value, Exn.Res ()) => (value, map make_summary states)
      | (Exn.Exn error, _) => Exn.reraise error
      | (_, Exn.Exn error) => Exn.reraise error
  end

fun run_production_core timing validate_only mode profiles input =
  let
    val _ = validate_isolations (suite_episodes (#suite input))
      (#isolations input)
    val prepared = prepare_common timing profiles (common_input input)
  in run_prepared_core timing validate_only mode prepared
    (input_layout input) end

fun run_production input = #1
  (run_production_core (fn _ => ()) false FreshProduction
     standard_profiles input)

fun run_production_profiles {input, profiles} =
  #1 (run_production_core (fn _ => ()) false FreshProduction profiles input)

fun run_restarted_profiles_with_timing
    {input, profiles, storage, failpoint, timing} =
  #2 (run_production_core timing false
    (RestartedProduction {storage = storage, failpoint = failpoint})
    profiles input)

fun run_restarted_profiles {input, profiles, storage, failpoint} =
  run_restarted_profiles_with_timing
    {input = input, profiles = profiles, storage = storage,
     failpoint = failpoint, timing = fn _ => ()}

fun validate_restarted_setup_with_timing {input, profiles, storage, timing} =
  #2 (run_production_core timing true
    (RestartedProduction {storage = storage, failpoint = fn _ => ()})
    profiles input)

fun validate_restarted_setup {input, profiles, storage} =
  validate_restarted_setup_with_timing
    {input = input, profiles = profiles, storage = storage,
     timing = fn _ => ()}

fun validate_prepared_setup {prepared, layout, storage, timing} =
  #2 (run_prepared_core timing true
    (RestartedProduction {storage = storage, failpoint = fn _ => ()})
    prepared layout)

end
