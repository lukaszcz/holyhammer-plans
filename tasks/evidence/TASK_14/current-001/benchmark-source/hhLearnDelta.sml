structure hhLearnDelta :> hhLearnDelta =
struct
open HolKernel aiLib

val ERR = mk_HOL_ERR "hhLearnDelta"
fun frame s = Int.toString (size s) ^ ":" ^ s
fun sequence tag fields = frame tag ^ String.concat (map frame fields)
fun unique cmp xs =
  let fun ordered [] = true
        | ordered [_] = true
        | ordered (a :: (rest as b :: _)) =
            cmp (a, b) = LESS andalso ordered rest
  in if ordered xs then xs else mk_fast_set cmp xs end

(* Exact structural text: alpha-invariant bound variables, named free
   variables, qualified constants/types, and a set of hypotheses. No digest
   participates in equality. This is an in-memory identity, not a codec. *)
fun goal_text (hs, c) =
  let
    (* Local structural DAG avoids repeating every type and subexpression in
       a large conjunction. Interning is per goal, never a library catalog.
       Traversal/numbering depend on structure, not pointer sharing. *)
    val nodes = ref (dempty String.compare)
    val definitions = ref []
    val next = ref 0
    fun node tag fields =
      let val text = sequence tag fields in
        case Redblackmap.peek (!nodes, text) of SOME id => id
          | NONE => let val id = Int.toString (!next)
                    in next := !next + 1;
                       nodes := dadd text id (!nodes);
                       definitions := text :: !definitions; id end
      end
    fun ty t = if Type.is_vartype t then node "v" [Type.dest_vartype t]
      else let val {Thy, Tyop, Args} = Type.dest_thy_type t
           in node "t" (Thy :: Tyop :: map ty Args) end
    fun index _ [] = NONE
      | index v (b :: bs) = if Term.term_eq v b then SOME 0
          else Option.map (fn n => n + 1) (index v bs)
    fun walk bound t =
      if is_var t then
        let val (name, typ) = dest_var t in
          case index t bound of
              NONE => node "F" [name, ty typ]
            | SOME n => node "B" [Int.toString n, ty typ]
        end
      else if is_const t then
        let val {Thy, Name, Ty} = dest_thy_const t
        in node "C" [Thy, Name, ty Ty] end
      else if is_comb t then
        node "A" [walk bound (rator t), walk bound (rand t)]
      else let val (v, b) = dest_abs t
           in node "L" [ty (type_of v), walk (v :: bound) b] end
    val hypotheses = map (walk []) (unique Term.compare hs)
    val conclusion = walk [] c
  in sequence "goal-dag" [sequence "nodes" (rev (!definitions)),
       sequence "hyp" hypotheses, conclusion] end
fun pure tm =
  if is_const tm then
    let val {Thy, ...} = dest_thy_const tm
    in Thy = "min" orelse Thy = "bool" end
  else if is_comb tm then pure (rator tm) andalso pure (rand tm)
  else if is_abs tm then pure (body tm)
  else true

type fact = {identity : string, statement : string, theorem : thm, pure : bool}
datatype context = Context of
  {environment : Context.t, compatibility : string, schema : string,
   names : (string, fact) Redblackmap.dict,
   identities : (string, bool) Redblackmap.dict,
   background_oracles : string list}
fun captured_theorem (Context {names, ...}) name =
  Option.map #theorem (Redblackmap.peek (names, name))
fun context {environment, compatibility, schema, facts} =
  let
    val _ = if compatibility <> "" andalso schema <> "" then () else
      raise ERR "context" "empty exact compatibility descriptor or schema"
    val _ = if PolyML.pointerEq (environment, Context.snapshot ()) then ()
      else raise ERR "context" "capture environment is not current"
    fun insert ((name, theorem), (names, identities)) =
      let
        val _ = if name <> "" andalso not (dmem name names) andalso
          uptodate_thm theorem then () else
          raise ERR "context" "duplicate/empty name or stale theorem"
        (* A saved binding is not identified by its statement alone.  The
           caller's exact descriptor binds its revision and closure. *)
        val statement = goal_text (dest_thm theorem)
        val identity = sequence "saved-premise"
          [compatibility, name, statement]
        val is_pure = pure (concl theorem)
      in
        (dadd name {identity = identity, statement = statement,
                    theorem = theorem, pure = is_pure}
           names, dadd identity is_pure identities)
      end
    val (names, identities) = foldl insert
      (dempty String.compare, dempty String.compare) facts
    val background_oracles = unique String.compare
      (List.concat (map (fn (_, theorem) =>
        #1 (Tag.dest_tag (tag theorem))) facts))
  in Context {environment = environment, compatibility = compatibility,
       schema = schema, names = names, identities = identities,
       background_oracles = background_oracles} end
fun rebase_context
    (Context {environment = old, compatibility, schema, names, identities,
              background_oracles}) {environment, equivalent} =
  if PolyML.pointerEq (environment, Context.snapshot ()) andalso
     equivalent old environment andalso
     PolyML.pointerEq (environment, Context.snapshot ()) then
    Context {environment = environment, compatibility = compatibility,
             schema = schema, names = names, identities = identities,
             background_oracles = background_oracles}
  else raise ERR "rebase_context" "captured environment changed"

fun extend_context
    (Context {environment, compatibility, schema, names, ...}) extra =
  let
    val _ = if PolyML.pointerEq (environment, Context.snapshot ()) then ()
      else raise ERR "extend_context" "capture environment is not current"
    val existing = map (fn (name, fact : fact) => (name, #theorem fact))
      (dlist names)
    fun addition ((name, theorem), (seen, added)) =
      if dmem name seen then
        raise ERR "extend_context" "duplicate added name"
      else case Redblackmap.peek (names, name) of
          NONE => (dadd name () seen, (name, theorem) :: added)
        | SOME fact =>
            if PolyML.pointerEq (#theorem fact, theorem) andalso
               uptodate_thm theorem then (dadd name () seen, added)
            else raise ERR "extend_context" "changed captured binding"
    val (_, added) = foldl addition (dempty String.compare, []) extra
  in context {environment = environment, compatibility = compatibility,
              schema = schema, facts = existing @ rev added} end

fun fact_identity (Context {names, ...}) name =
  Option.map #identity (Redblackmap.peek (names, name))

val limits = {observations = 8192, documents = 8192, features = 512,
  premises = 128, incidences = 4096, total_incidences = 16777216,
  payload_bytes = 134217728, increment = 8192}
datatype rejection = Invalid of string | Limit of string | StaleEpoch
exception Reject of rejection
fun require b why = if b then () else raise Reject (Invalid why)
fun bound b why = if b then () else raise Reject (Limit why)
fun feature_set features =
  let
    fun insert (s, (table, bytes)) =
      if dmem s table then (table, bytes) else
        (bound (Redblackmap.numItems table < #features limits)
           "distinct features per observation";
         bound (bytes + size s <= #payload_bytes limits)
           "feature payload bytes";
         (dadd s () table, bytes + size s))
    val (table, _) = foldl insert (dempty String.compare, 0) features
  in map #1 (dlist table) end
datatype subject = Anonymous | Saved of string

fun subject_identity (Context {names, ...}) subject goal =
  case subject of
    Anonymous => (sequence "anonymous" [goal_text goal], NONE)
  | Saved name =>
      (case Redblackmap.peek (names, name) of
        NONE => raise Reject (Invalid ("unknown saved subject: " ^ name))
      | SOME fact =>
          if goal_text goal = #statement fact then
            (sequence "saved" [#identity fact], SOME (#identity fact))
          else raise Reject (Invalid "saved subject statement differs"))

fun document_identity (ctx as Context {compatibility, schema, ...})
    {subject, goal, features} =
  (let val (identity, _) = subject_identity ctx subject goal
   in sequence "document"
     [compatibility, schema, identity,
      sequence "features" (unique String.compare features)] end)
  handle Reject (Invalid why) => raise ERR "document_identity" why
       | Reject _ => raise ERR "document_identity" "invalid subject"

fun captured_saved_document
    (Context {environment, compatibility, schema, names, ...})
    {name, theorem, features} =
  if not (PolyML.pointerEq (environment, Context.snapshot ())) then
    raise ERR "captured_saved_document" "capture environment is not current"
  else case Redblackmap.peek (names, name) of
      SOME fact => if PolyML.pointerEq (#theorem fact, theorem) andalso
        uptodate_thm theorem then SOME (sequence "document"
          [compatibility, schema, sequence "saved" [#identity fact],
           sequence "features" (unique String.compare features)]) else NONE
    | NONE => NONE

type document = {key : string, compatibility : string, schema : string,
                 subject_fact : string option, features : int list}
type observation_key = string * string list
fun observation_compare ((d, ps), (e, qs)) =
  case String.compare (d, e) of EQUAL => list_compare String.compare (ps, qs)
    | order => order
datatype observation = Observation of
  {key : observation_key, document : document, premises : string list,
   provenance : string, bytes : int, incidences : int}
datatype verified = Verified of observation | Unverified of rejection

fun make (ctx as Context {environment, compatibility, schema, names, ...})
    {subject, goal, theorem, features, dependencies, original_count,
     definition, provenance} =
  let
    val _ = require (not definition) "definition source"
    val _ = require (original_count >= 0 andalso original_count <= 20)
      "original dependency count outside 0..20"
    val _ = require
      (PolyML.pointerEq (environment, Context.snapshot ()) andalso
       uptodate_thm theorem) "proof capture context changed or stale theorem"
    val (hs, c) = goal
    val _ = require (List.all uptodate_term (c :: hs)) "stale goal term"
    val _ = require (aconv c (concl theorem) andalso
      List.all (fn h => List.exists (aconv h) hs) (hyp theorem))
      "proof does not establish the goal"
    val deps = case dependencies of SOME ds => ds
      | NONE => raise Reject (Invalid "broken dependency evidence")
    val _ = require (length deps <= original_count)
      "dependency evidence exceeds original count"
    val fs = feature_set features
    fun resolve name = case Redblackmap.peek (names, name) of
        SOME fact => #identity fact
      | NONE => raise Reject (Invalid ("unresolved premise: " ^ name))
    val ps = unique String.compare (map resolve deps)
    val ints = unique Int.compare (map hash_string fs)
    (* Charge exact feature occurrences, before hash collisions. *)
    val incidences = length fs * length ps
    val _ = bound (incidences <= #incidences limits)
      "incidences per observation"
    val (subject_key, subject_fact) = subject_identity ctx subject goal
    val doc_key = sequence "document"
      [compatibility, schema, subject_key, sequence "features" fs]
    val key = (doc_key, ps)
    (* Exact keys are structured/shared, not flattened copies of all premise
       statements. Charge each document/premise identity once in add. *)
    val bytes = 8 * (1 + length ps) + size (frame provenance)
    val _ = bound (bytes + size doc_key +
      foldl (fn (p, n) => size p + n) 0 ps <= #payload_bytes limits)
      "semantic payload bytes"
  in Verified (Observation {key = key,
       document = {key = doc_key, compatibility = compatibility,
                   schema = schema, subject_fact = subject_fact,
                   features = ints},
       premises = ps, provenance = provenance, bytes = bytes,
       incidences = incidences}) end
  handle Reject r => Unverified r

fun human (ctx as Context {background_oracles, ...})
    {subject, theorem, features, dependencies, original_count,
               definition, provenance} =
  if size provenance > #payload_bytes limits then
    Unverified (Limit "provenance payload bytes")
  else if not (List.all (fn name => name = "DISK_THM" orelse
      List.exists (equal name) background_oracles)
      (#1 (Tag.dest_tag (tag theorem)))) then
    Unverified (Invalid "human theorem introduced an oracle tag")
  else make ctx
    {subject = subject, goal = dest_thm theorem, theorem = theorem,
     features = features,
     dependencies = dependencies, original_count = original_count,
     definition = definition, provenance = sequence "human" [provenance]}
fun checked (ctx as Context {environment, names, ...})
    {subject, result, features, provenance} =
  let
    val _ = bound (size provenance <= #payload_bytes limits)
      "provenance payload bytes"
    val _ = require (PolyML.pointerEq
      (environment, hhReconstruct.checked_result_context result))
      "checked replay belongs to another capture context"
    val background = hhReconstruct.checked_result_background_oracles result
    val oracles = #1 (Tag.dest_tag
      (tag (hhReconstruct.checked_result_theorem result)))
    val _ = require (List.all (fn name => name = "DISK_THM" orelse
      List.exists (equal name) background) oracles)
      "checked replay introduced an oracle tag"
    val pairs = hhReconstruct.checked_result_premises result
    fun same (name, theorem) = case Redblackmap.peek (names, name) of
        NONE => false
      | SOME fact =>
          goal_text (dest_thm theorem) = #statement fact
          andalso
          Tag.dest_tag (tag theorem) = Tag.dest_tag (tag (#theorem fact))
    val _ = require (List.all same pairs) "checked premise changed"
  in make ctx
    {subject = subject, goal = hhReconstruct.checked_result_goal result,
     theorem = hhReconstruct.checked_result_theorem result,
     features = features, dependencies = SOME (map #1 pairs),
     original_count = length pairs, definition = false,
     provenance = sequence "checked-minimized" [provenance]} end
  handle Reject r => Unverified r

type counts = {total : int, frequencies : (int, int) Redblackmap.dict}
type entry = {observation : observation, provenance : (string, unit)
  Redblackmap.dict, reason : string option, effective : string list}
type doc_state = {document : document, active : int}
type lineage = unit ref
datatype state = State of
  {context : context, lineage : lineage, epoch : IntInf.int,
   observations : (observation_key, entry) Redblackmap.dict,
   documents : (string, doc_state) Redblackmap.dict,
   premise_ids : (string, unit) Redblackmap.dict,
   counts : (string, counts) Redblackmap.dict,
   df : (int, int) Redblackmap.dict, ndocs : int, active : int,
   bytes : int, incidences : int}
type work = {observations : int, premises : int, cells : int,
             features : int, library : int}
datatype outcome = Accepted | Duplicate | Rejected of rejection
  | Incompatible of string | Reset
  | Recontextualized of {activated : int, deactivated : int, inactive : int}
type transition = {state : state, outcome : outcome, work : work}
val no_work : work =
  {observations = 0, premises = 0, cells = 0, features = 0, library = 0}
fun empty ctx = State {context = ctx, lineage = ref (), epoch = 0,
  observations = dempty observation_compare, documents = dempty String.compare,
  premise_ids = dempty String.compare,
  counts = dempty String.compare, df = dempty Int.compare,
  ndocs = 0, active = 0, bytes = 0, incidences = 0}
fun epoch (State {epoch, ...}) = epoch
fun lineage (State {lineage, ...}) = lineage
type weak_lineage = lineage option ref
fun weak_lineage owner = Weak.weak (SOME owner)
fun get_lineage weak = !weak
fun touch_lineage owner = Weak.touch owner
fun usage (State {observations, documents, active, bytes, incidences, ...}) =
  {observations = Redblackmap.numItems observations,
   documents = Redblackmap.numItems documents, active = active,
   payload_bytes = bytes, incidences = incidences}
fun status (Context {compatibility, schema, identities, ...})
    (Observation {document, premises, ...}) =
  if #schema document <> schema then SOME "feature schema changed"
  else if #compatibility document <> compatibility then
    SOME "theory revision/closure or extraction context changed"
  else if (case #subject_fact document of NONE => false
      | SOME identity => not (dmem identity identities)) then
    SOME "saved subject unavailable or changed"
  else if not (List.all (fn p => dmem p identities) premises) then
    SOME "complete premise set unavailable"
  else NONE
fun effective (Context {identities, ...}) ps =
  List.filter (fn p => not (dfind p identities)) ps

(* Persistent maps path-copy only changed keys. Zero cells are removed.
   There are no vectors to copy and no eager IDF-weight rebuild. *)
fun adjust amount key table =
  let val n = (case Redblackmap.peek (table, key) of
                  NONE => 0 | SOME n => n) + amount
  in if n = 0 then #1 (Redblackmap.remove (table, key))
     else dadd key n table end
fun update_counts amount ps fs counts = foldl (fn (p, table) =>
  let
    val old = case Redblackmap.peek (table, p) of
        NONE => {total = 0, frequencies = dempty Int.compare}
      | SOME c => c
    val total = #total old + amount
    val frequencies = foldl (fn (f, t) => adjust amount f t)
      (#frequencies old) fs
  in if total = 0 then #1 (Redblackmap.remove (table, p))
     else dadd p {total = total, frequencies = frequencies} table end)
  counts ps
fun update_document amount (doc : document) (documents, df, ndocs) =
  let
    val old = case Redblackmap.peek (documents, #key doc) of
        NONE => 0 | SOME d => #active d
    val next = old + amount
    val change = if old = 0 andalso next > 0 then 1
      else if old > 0 andalso next = 0 then ~1 else 0
    val df' = if change = 0 then df else foldl
      (fn (f, t) => adjust change f t) df (#features doc)
  in (dadd (#key doc) {document = doc, active = next} documents,
      df', ndocs + change) end

fun add {epoch = token, observation = obs as Observation
      {key, document, premises, provenance, bytes = obsbytes,
       incidences = obsinc}} (prior as State
      {context, lineage, epoch, observations, documents, premise_ids, counts,
       df, ndocs, active, bytes, incidences}) =
  let
    val _ = if token = epoch then () else raise Reject StaleEpoch
    val old = Redblackmap.peek (observations, key)
    val duplicate = Option.isSome old
    val new_provenance = case old of NONE => true
      | SOME e => not (dmem provenance (#provenance e))
    val (premise_ids', premise_bytes) = if duplicate then (premise_ids, 0)
      else foldl (fn (p, (ids, n)) => if dmem p ids then (ids, n)
        else (dadd p () ids, n + size (frame p))) (premise_ids, 0) premises
    val extra = if not new_provenance then 0
      else if duplicate then size (frame provenance)
      else obsbytes + premise_bytes +
        (if dmem (#key document) documents then 0 else size (#key document))
    val _ = bound (bytes + extra <= #payload_bytes limits)
      "semantic payload bytes (including provenance)"
    val _ = if duplicate then () else
      (bound (Redblackmap.numItems observations < #observations limits)
         "observations";
       bound (dmem (#key document) documents orelse
         Redblackmap.numItems documents < #documents limits) "documents";
       bound (incidences + obsinc <= #total_incidences limits)
         "total feature-premise incidences")
    val reason = status context obs
    val ps = if Option.isSome reason then [] else effective context premises
    val provenance' = case old of NONE => dadd provenance ()
          (dempty String.compare)
      | SOME e => dadd provenance () (#provenance e)
    val observations' = if duplicate andalso not new_provenance then
        observations
      else dadd key {observation = obs, provenance = provenance',
        reason = reason, effective = ps} observations
    val amount = if duplicate orelse Option.isSome reason then 0 else 1
    val (documents', df', ndocs') = if duplicate then (documents, df, ndocs)
      else update_document amount document (documents, df, ndocs)
    val counts' = if amount = 0 then counts else
      update_counts 1 ps (#features document) counts
    val result = State {context = context, lineage = lineage, epoch = epoch,
      observations = observations', documents = documents',
      premise_ids = premise_ids', counts = counts',
      df = df', ndocs = ndocs', active = active + amount,
      bytes = bytes + extra,
      incidences = incidences + (if duplicate then 0 else obsinc)}
    val outcome = if duplicate then Duplicate else
      case reason of NONE => Accepted | SOME why => Incompatible why
  in {state = result, outcome = outcome,
      work = {observations = 1, premises = amount * length ps,
        cells = amount * length ps * length (#features document),
        features = if not duplicate andalso amount = 1 andalso
          (case Redblackmap.peek (documents, #key document) of
             NONE => true | SOME d => #active d = 0)
          then length (#features document) else 0, library = 0}} end
  handle Reject why =>
    {state = prior, outcome = Rejected why, work = no_work}

fun reset (State {context, lineage, epoch, ...}) =
  let val State {observations, documents, premise_ids, counts, df, ...} =
        empty context
  in {state = State {context = context, lineage = lineage, epoch = epoch + 1,
       observations = observations, documents = documents,
       premise_ids = premise_ids, counts = counts,
       df = df, ndocs = 0, active = 0, bytes = 0, incidences = 0},
      outcome = Reset, work = no_work} end

fun recontext ctx (state as State {context = old, lineage, epoch, observations,
                         documents, premise_ids, counts, df, ndocs, active,
                         bytes, incidences, ...}) =
  if PolyML.pointerEq (ctx, old) then
    {state = state,
     outcome = Recontextualized {activated = 0, deactivated = 0,
       inactive = Redblackmap.numItems observations - active},
     work = no_work}
  else let
    fun visit (key, e : entry, (os, ds, cs, df, nd, a, on, off, np, nc, nf)) =
      let
        val obs as Observation {document, premises, ...} = #observation e
        val reason = status ctx obs
        val was = not (Option.isSome (#reason e))
        val now = not (Option.isSome reason)
        val ps = if now then effective ctx premises else []
        val amount = if was = now then 0 else if now then 1 else ~1
        val affected = if amount = 1 then ps else #effective e
        val (ds', df', nd') = if amount = 0 then (ds, df, nd) else
          update_document amount document (ds, df, nd)
        val cs' = if amount = 0 then cs else
          update_counts amount affected (#features document) cs
      in (dadd key {observation = obs, provenance = #provenance e,
            reason = reason, effective = ps} os, ds', cs', df', nd',
          a + amount, on + (if amount = 1 then 1 else 0),
          off + (if amount = ~1 then 1 else 0),
          np + (if amount = 0 then 0 else length affected),
          nc + (if amount = 0 then 0
                else length affected * length (#features document)),
          nf + (if nd = nd' then 0 else length (#features document))) end
    val (os, ds, cs, df', nd, a, on, off, np, nc, nf) = Redblackmap.foldl
      visit (dempty observation_compare, documents, counts, df, ndocs,
             active, 0, 0, 0, 0, 0) observations
  in {state = State {context = ctx, lineage = lineage, epoch = epoch,
        observations = os,
        documents = ds, premise_ids = premise_ids,
        counts = cs, df = df', ndocs = nd, active = a,
        bytes = bytes, incidences = incidences},
      outcome = Recontextualized {activated = on, deactivated = off,
        inactive = Redblackmap.numItems os - a},
      work = {observations = Redblackmap.numItems os, premises = np,
              cells = nc, features = nf, library = 0}} end

fun premise_counts (State {counts, ...}) = map (fn (p, c) =>
  (p, {total = #total c, frequencies = dlist (#frequencies c)})) (dlist counts)
fun count_rows (State {counts, ...}) = map (fn (p, c) =>
  (p, {total = #total c, frequencies = fn visit =>
    Redblackmap.foldl (fn (feature, count, ()) => visit (feature, count))
      () (#frequencies c)})) (dlist counts)
fun document_counts (State {ndocs, df, ...}) =
  {total = ndocs, frequencies = dlist df}
fun document_entries (State {documents, ...}) = List.mapPartial
  (fn (key, d) => if #active d = 0 then NONE else
    SOME {identity = key, features = #features (#document d)})
  (dlist documents)
fun observation_entries (State {observations, ...}) = map
  (fn ((doc, ps), e) =>
    {document = doc, premises = ps, effective = #effective e,
     active = not (Option.isSome (#reason e))})
  (dlist observations)
fun inactive_reasons (State {observations, ...}) = List.mapPartial
  (fn ((doc, ps), e) => Option.map
    (fn why => (sequence "observation" (doc :: ps), why)) (#reason e))
  (dlist observations)
end
