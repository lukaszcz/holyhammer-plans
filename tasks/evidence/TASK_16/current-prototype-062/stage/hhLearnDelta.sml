structure hhLearnDelta :> hhLearnDelta =
struct
open HolKernel aiLib

val ERR = mk_HOL_ERR "hhLearnDelta"
val prototype_compare_bytes_noop = (fn (_ : int) => ())
val prototype_compare_steps_noop = (fn () => ())
val prototype_compare_bytes = ref prototype_compare_bytes_noop
val prototype_compare_steps = ref prototype_compare_steps_noop
val prototype_compare_cache = ref
  (NONE : (string * string * order) list ref option)
val prototype_compare_stats = ref (0,0)
fun prototype_string_compare (a,b) = let
  val _ = (!prototype_compare_steps) ()
  fun reverse LESS = GREATER | reverse GREATER = LESS | reverse EQUAL = EQUAL
  fun find [] = NONE
    | find ((x,y,r)::rest) =
        if PolyML.pointerEq (a,x) andalso PolyML.pointerEq (b,y) then SOME r
        else if PolyML.pointerEq (a,y) andalso PolyML.pointerEq (b,x) then
          SOME (reverse r) else find rest
  fun trim 0 _ = [] | trim _ [] = []
    | trim n (x::xs) = x :: trim (n-1) xs
  fun hit () = case !prototype_compare_cache of NONE => () | SOME _ =>
    let val (h,m) = !prototype_compare_stats
    in prototype_compare_stats := (h+1,m) end
  fun miss () = case !prototype_compare_cache of NONE => () | SOME _ =>
    let val (h,m) = !prototype_compare_stats
    in prototype_compare_stats := (h,m+1) end
  (* Charge each completed chunk before scanning the next or returning.
     At most 4096 bytes may be inspected before the corresponding charge. *)
  fun compare () = let
    val limit = Int.min (size a,size b)
    fun scan i pending =
      if i = limit then
        ((!prototype_compare_bytes) pending; Int.compare (size a,size b))
      else if pending = 4096 then
        ((!prototype_compare_bytes) pending; scan i 0)
      else let val x = String.sub (a,i) and y = String.sub (b,i)
      in if x = y then scan (i+1) (pending+1)
         else ((!prototype_compare_bytes) (pending+1); Char.compare (x,y)) end
  in scan 0 0 end
in if PolyML.pointerEq (a,b) then EQUAL else
  if Int.min (size a,size b) < 4096 then (miss (); compare ()) else
  case !prototype_compare_cache of
    SOME cache => (case find (!cache) of SOME r => (hit (); r) | NONE => let
      val r = compare ()
      val _ = miss ()
      val _ = cache := trim 64 ((a,b,r):: !cache)
    in r end)
  | NONE => (miss (); compare ())
end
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
    val nodes = ref (dempty prototype_string_compare)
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
      (dempty prototype_string_compare, dempty prototype_string_compare) facts
    val background_oracles = unique prototype_string_compare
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
    val (_, added) = foldl addition (dempty prototype_string_compare, []) extra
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
    val (table, _) = foldl insert (dempty prototype_string_compare, 0) features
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
      sequence "features" (unique prototype_string_compare features)] end)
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
           sequence "features" (unique prototype_string_compare features)]) else NONE
    | NONE => NONE

type document = {key : string, compatibility : string, schema : string,
                 subject_fact : string option, features : int list}
type observation_key = string * string list
fun observation_compare ((d, ps), (e, qs)) =
  case prototype_string_compare (d, e) of EQUAL => list_compare prototype_string_compare (ps, qs)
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
    val ps = unique prototype_string_compare (map resolve deps)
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
  observations = dempty observation_compare, documents = dempty prototype_string_compare,
  premise_ids = dempty prototype_string_compare,
  counts = dempty prototype_string_compare, df = dempty Int.compare,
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
  if prototype_string_compare (#schema document,schema) <> EQUAL then SOME "feature schema changed"
  else if prototype_string_compare (#compatibility document,compatibility) <> EQUAL then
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
val prototype_restore_noop = (fn (_ : int) => ())
val prototype_restore_step = ref prototype_restore_noop
val prototype_probe_noop = (fn () => ())
val prototype_restore_probe = ref prototype_probe_noop
fun adjust amount key table =
  let val _ = (!prototype_restore_step) 50
      val n = (case Redblackmap.peek (table, key) of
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
    val _ = (!prototype_restore_step)
      (1 + 50 * length premises + 50 * length (#features document))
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
          (dempty prototype_string_compare)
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
datatype prototype_error = Malformed of string | Unsupported of string
  | Resource of string | Io of string | Unauthorized of string
  | Internal of string
exception PrototypeFailure of prototype_error
(* Evidence-only: trusted fixed compatibility authority; not production. *)
structure Prototype =
struct
  val limit = 285212672
  fun word n = if n < 0 orelse n > 4294967295 then raise Fail "word"
    else String.implode (map (fn k => Char.chr ((n div k) mod 256))
      [16777216, 65536, 256, 1])
  fun text s = word (size s) ^ s
  fun bounded_concat xs = let
    val _ = foldl (fn (s,n) => if size s <= limit-n then n+size s
                                  else raise PrototypeFailure (Resource "wire")) 0 xs
  in String.concat xs end
  fun seq f xs = let
    val total = ref 4
    fun make x = let val piece = f x in
      if size piece <= limit - !total then
        (total := !total + size piece; piece)
      else raise PrototypeFailure (Resource "wire") end
  in bounded_concat (word (length xs) :: map make xs) end
  fun checksum bytes = let
    val table = Vector.tabulate (256, fn n => let
      fun step 0 w = w
        | step k w = step (k-1) (Word32.xorb (Word32.>> (w,0w1),
            if Word32.andb (w,0w1)=0w0 then 0w0 else 0wxedb88320))
      in step 8 (Word32.fromInt n) end)
    fun loop i w = if i = size bytes then Word32.notb w else
      let val k = Word32.toInt (Word32.andb (Word32.xorb (w,
            Word32.fromInt (Char.ord (String.sub (bytes,i)))),0wxff))
      in loop (i+1) (Word32.xorb (Word32.>> (w,0w8),
           Vector.sub (table,k))) end
  in StringCvt.padLeft #"0" 8
       (String.map Char.toLower (Word32.toString (loop 0 0wxffffffff))) end
  val byte_budget = ref (NONE : int ref option)
  type scan = {used:IntInf.int ref, limit:IntInf.int}
  val scan_budget = ref (NONE : scan option)
  fun ceil_log2 n = let
    fun loop power exponent = if power >= n then exponent
      else loop (power*2) (exponent+1)
  in loop 1 0 end
  val scan_tree_height = 2 * ceil_log2 (#observations limits + 1)
  fun new_scan bytes = if bytes < 0 orelse bytes > limit then
        raise PrototypeFailure (Resource "scan input size")
    else {used=ref 0,limit=IntInf.max (IntInf.fromInt 2147483647,
      IntInf.fromInt (2*scan_tree_height) * IntInf.fromInt bytes)} : scan
  fun charge_scan ({used,limit}:scan) amount = let val n=IntInf.fromInt amount
    in if amount < 0 orelse n > limit - !used then
         raise PrototypeFailure (Resource "comparison scan")
       else used := !used+n end
  fun spend_scan n = case !scan_budget of NONE => ()
    | SOME budget => charge_scan budget n
  fun scan_used () = case !scan_budget of NONE => 0
    | SOME {used,...} => !used
  val comparison_budget = ref (NONE : int ref option)
  fun spend_comparison () = case !comparison_budget of NONE => () | SOME used =>
    if !used >= 200000000 then
      raise PrototypeFailure (Resource "comparison work")
    else used := !used+1
  fun spend_bytes n = case !byte_budget of NONE => () | SOME used =>
    if n < 0 orelse n > 2147483647 - !used then
      raise PrototypeFailure (Resource "expanded bytes")
    else used := !used + n
  (* Canonical frame validation for current fixture identities. *)
  fun frames s = let
    val _ = spend_bytes (size s)
    val pos = ref 0
    fun decimal a b = let
      val digits = String.substring (s,a,b-a)
    in case Int.fromString digits of SOME n =>
      if n >= 0 andalso Int.toString n = digits then n
      else raise Fail "noncanonical frame length"
      | NONE => raise Fail "frame length" end
    fun one () = let
      val a = !pos
      fun colon i = if i >= size s then raise Fail "frame colon"
        else if String.sub (s,i) = #":" then i else colon (i+1)
      val b = colon a
      val n = decimal a b
      val _ = if n <= size s-b-1 then () else raise Fail "frame bounds"
      val _ = pos := b+1+n
    in String.substring (s,b+1,n) end
    fun loop xs = if !pos = size s then rev xs else loop (one ()::xs)
  in loop [] end
  fun same (a,b) = prototype_string_compare (a,b)=EQUAL
  fun same_opt (NONE,NONE) = true
    | same_opt (SOME a,SOME b) = same (a,b)
    | same_opt _ = false
  fun fields tag s = case frames s of t::xs =>
        if same (t,tag) then xs else raise Fail "frame tag"
      | [] => raise Fail "empty frame"
  fun nat s = case Int.fromString s of SOME n =>
      if n >= 0 andalso Int.toString n = s then n else raise Fail "integer"
    | NONE => raise Fail "integer"
  fun ordered _ [] = true | ordered _ [_] = true
    | ordered cmp (a::(rest as b::_)) = cmp(a,b)=LESS andalso ordered cmp rest
  fun input_hol where_ action = action ()
    handle Feedback.HOL_ERR detail => raise PrototypeFailure
      (Malformed (where_ ^ ": " ^ Feedback.message_of detail))
  (* Test counters cover long type-name comparisons, not all parser work. *)
  val long_type_stats = ref (0,0)
  val long_type_cache_hits = ref 0
  val canonical_scan = ref (0 : IntInf.int)
  fun same_type_name (a,b) = let
    val before_bytes = scan_used ()
    val (hits_before,_) = !prototype_compare_stats
    val equal = prototype_string_compare (a,b)=EQUAL
    val (hits_after,_) = !prototype_compare_stats
    val _ = if Int.min (size a,size b) >= 4096 then
      long_type_cache_hits := !long_type_cache_hits + hits_after-hits_before
      else ()
    val after_bytes = scan_used ()
    val _ = if Int.min (size a,size b) < 4096 then () else let
      val (count,bytes) = !long_type_stats
      in long_type_stats := (count+1,bytes+IntInf.toInt (after_bytes-before_bytes)) end
  in equal end
  val binder_source = ref Term.genvar
  (* Fixed bucket arrays: hash narrows lookup; exact keys decide identity. *)
  datatype atom_bucket = SmallAtoms of (Word64.word * string * int) list
    | TreeAtoms of ((Word64.word * string),int) Redblackmap.dict
  datatype 'a key_bucket = SmallKeys of (Word64.word * int list * 'a) list
    | TreeKeys of ((Word64.word * int list),'a) Redblackmap.dict
  fun atom_hash text = let
    val n = size text
    fun chunk i h = if i = n then h else let
      val amount = Int.min (4096,n-i)
      val _ = spend_bytes amount
      val stop = i+amount
      fun scan j acc = if j = stop then acc else
        scan (j+1) (Word64.* (Word64.xorb (acc,
          Word64.fromInt (Char.ord (String.sub (text,j)))),0w16777619))
    in chunk stop (scan i h) end
  in chunk 0 (0w2166136261 : Word64.word) end
  fun slot h = Word64.toInt (Word64.andb (h,0w255))
  fun new_atom_index charge hash max_count max_bytes = let
    fun cmp ((h,a),(k,b)) = (charge (); case Word64.compare (h,k) of
        EQUAL => prototype_string_compare (a,b) | order => order)
    val buckets = Array.array (256,SmallAtoms [])
    val count = ref 0 and bytes = ref 0 and promotions = ref 0
    fun find _ [] = NONE
      | find key ((h,s,id)::rest) =
          if cmp (key,(h,s))=EQUAL then SOME id else find key rest
    fun id text = let
      val h = hash text
      val _ = charge ()
      val pos = slot h
      val bucket = Array.sub (buckets,pos)
      val key = (h,text)
      val found = case bucket of SmallAtoms pairs => find key pairs
        | TreeAtoms tree => Redblackmap.peek (tree,key)
    in case found of SOME i => i | NONE => let
      val next = !count
      val _ = if next < max_count andalso size text <= max_bytes - !bytes
              then () else raise PrototypeFailure (Resource "goal atoms")
      fun add_tree pairs = foldl (fn ((h,s,i),t) => dadd (h,s) i t)
        (dempty cmp) pairs
      val newbucket = case bucket of SmallAtoms pairs =>
            if length pairs < 8 then SmallAtoms ((h,text,next)::pairs)
            else (promotions := !promotions+1;
                  TreeAtoms (dadd key next (add_tree pairs)))
        | TreeAtoms tree => TreeAtoms (dadd key next tree)
      val _ = Array.update (buckets,pos,newbucket)
      val _ = count := next+1
      val _ = bytes := !bytes + size text
    in next end end
  in (id,fn () => (!count,!bytes,!promotions)) end
  fun numeric_key_hash charge key = let
    fun loop [] h = h
      | loop (i::is) h = (charge (); loop is
          (Word64.* (Word64.xorb (h,Word64.fromInt i),0w16777619)))
  in loop key (0w2166136261 : Word64.word) end
  fun new_key_index charge hash max_entries max_units = let
    fun cmp ((h,a),(k,b)) = (charge (); case Word64.compare (h,k) of
      EQUAL => list_compare (fn (x,y) => (charge (); Int.compare (x,y))) (a,b)
      | order => order)
    val buckets = Array.array (256,SmallKeys [])
    val count = ref 0 and units = ref 0 and promotions = ref 0
    fun find _ [] = NONE
      | find key ((h,k,v)::rest) =
          if cmp (key,(h,k))=EQUAL then SOME v else find key rest
    fun intern key make = let
      val h = hash key
      val _ = charge ()
      val pos = slot h
      val bucket = Array.sub (buckets,pos)
      val hkey = (h,key)
      val found = case bucket of SmallKeys pairs => find hkey pairs
        | TreeKeys tree => Redblackmap.peek (tree,hkey)
    in case found of SOME v => (v,false) | NONE => let
      val amount = length key
      val _ = if !count < max_entries andalso amount <= max_units - !units
              then () else raise PrototypeFailure (Resource "goal keys")
      val value = make ()
      fun add_tree pairs = foldl (fn ((h,k,v),t) => dadd (h,k) v t)
        (dempty cmp) pairs
      val newbucket = case bucket of SmallKeys pairs =>
          if length pairs < 8 then SmallKeys ((h,key,value)::pairs)
          else (promotions := !promotions+1;
                TreeKeys (dadd hkey value (add_tree pairs)))
        | TreeKeys tree => TreeKeys (dadd hkey value tree)
      val _ = Array.update (buckets,pos,newbucket)
      val _ = count := !count+1
      val _ = units := !units+amount
    in (value,true) end end
  in (intern,fn () => (!count,!units,!promotions)) end
  (* Resource policy, separate from semantic/wire quotas. Each encoded byte
     buys eight indexed-work units (the inline-bucket width) and four
     expansion-work units (neutral/active by parse/native passes). This is a
     finite proportional policy, not a proof all admissible DAGs fit it. *)
  datatype work = Work of {index:IntInf.int ref, expansion:IntInf.int ref,
    index_limit:IntInf.int, expansion_limit:IntInf.int}
  fun new_work bytes = if bytes < 0 orelse bytes > limit then
        raise PrototypeFailure (Resource "work input size")
    else let val n = IntInf.fromInt bytes in
      Work {index=ref 0,expansion=ref 0,index_limit=8*n,
            expansion_limit=4*n} end
  fun spend_index (Work {index,index_limit,...}) amount = let
    val n = IntInf.fromInt amount
  in if amount < 0 orelse n > index_limit - !index then
       raise PrototypeFailure (Resource "index work")
     else index := !index+n end
  fun spend_expansion (Work {expansion,expansion_limit,...}) amount = let
    val n = IntInf.fromInt amount
  in if amount < 0 orelse n > expansion_limit - !expansion then
       raise PrototypeFailure (Resource "expansion work")
     else expansion := !expansion+n end
  fun spend_reference bytes used =
    if !used < bytes div 4 then used := !used+1
    else raise PrototypeFailure (Resource "reference work")
  val goal_probe_noop = (fn () => ())
  val goal_probe = ref goal_probe_noop
  fun goal arities fuel descriptor active s = let
    val _ = (!goal_probe) ()
    datatype rty = V of string | T of string * string * rty list
    datatype rtm = Free of string * rty | Bound of int * rty
                 | Const of string * string * rty
                 | Apply of rtm * rtm * rty | Abs of rty * rtm * rty
    datatype recipe = Ty of rty * int | Tm of rtm
    fun charge () = spend_expansion fuel 1
    fun index_charge () = spend_index fuel 1
    fun tysame (a,b) = (charge (); case (a,b) of
        (V x,V y) => same_type_name (x,y)
      | (T (a,b,x),T (c,d,y)) => same_type_name (a,c) andalso
          same_type_name (b,d) andalso
          length x=length y andalso ListPair.allEq tysame (x,y)
      | _ => false)
    val (nodes, hyps, result) = case fields "goal-dag" s of [a,b,c] =>
      (fields "nodes" a, fields "hyp" b, c) | _ => raise Fail "goal"
    val count = length nodes
    val _ = if count <= 4194304 then () else raise Fail "recipe limit"
    val recipes = Array.array (count, NONE : recipe option)
    (* Frame decoding is canonical and injective, so a sequence of exact
       atom IDs is an exact identity for its framed recipe. *)
    val (atom,_) = new_atom_index index_charge atom_hash 200000000 limit
    fun atom_key fields = map atom fields
    val (recipe_key,_) = new_key_index index_charge (numeric_key_hash index_charge) count 200000000
    fun get i = let val n = nat i in
      if n < count then case Array.sub(recipes,n) of SOME v => v
        | NONE => raise Fail "forward" else raise Fail "node index" end
    fun ty i = case get i of Ty (t,_) => t | _ => raise Fail "type sort"
    fun tydepth i = case get i of Ty (_,d) => d | _ => raise Fail "type sort"
    fun tm i = case get i of Tm t => t | _ => raise Fail "term sort"
    fun typ (Free (_,t)) = t | typ (Bound (_,t)) = t
      | typ (Const (_,_,t)) = t
      | typ (Apply (_,_,t)) = t | typ (Abs (_,_,t)) = t
    fun holty t = (charge (); case t of
        V n => input_hol "type variable" (fn () => Type.mk_vartype n)
      | T (thy,name,args) => let val args' = map holty args in
          input_hol "type constructor" (fn () => Type.mk_thy_type
            {Thy=thy, Tyop=name, Args=args'}) end)
    fun node (wire, i) = let
      val parts = frames wire
      val key = atom_key parts
      val (_,added) = recipe_key key (fn () => ())
      val _ = if added then () else raise Fail "duplicate recipe"
      val recipe = case parts of
          ["v",name] => Ty (V name,1)
        | "t"::thy::name::args => let
            val ts = map ty args
            val depth = 1 + foldl Int.max 0 (map tydepth args)
            val _ = if depth <= 4096 then ()
                    else raise PrototypeFailure (Resource "type depth")
            val arity_key = sequence "qualified-type" [descriptor,thy,name]
            val _ = case Redblackmap.peek (!arities,arity_key) of
                NONE => arities := dadd arity_key (length ts) (!arities)
              | SOME n => if n=length ts then () else raise Fail "foreign arity"
            val _ = if active then
              (case Type.op_arity {Thy=thy,Tyop=name} of
                 SOME n => if n=length ts then () else raise Fail "type arity"
               | NONE => raise Fail "missing type") else ()
          in Ty (T (thy,name,ts),depth) end
        | ["F",name,t] => Tm (Free (name,ty t))
        | ["B",n,t] => Tm (Bound (nat n,ty t))
        | ["C",thy,name,t] => let val typ = ty t
            val _ = if active then
              let val hty = holty typ in
                ignore (input_hol "constant" (fn () =>
                  Term.mk_thy_const {Thy=thy,Name=name,Ty=hty})) end
              else ()
          in Tm (Const (thy,name,typ)) end
        | ["A",f,x] => let val f' = tm f and x' = tm x
            val result = case typ f' of T ("min","fun",[d,r]) =>
                 if tysame (d,typ x') then r else raise Fail "application domain"
              | _ => raise Fail "application function"
          in Tm (Apply (f',x',result)) end
        | ["L",t,b] => let val arg = ty t and body = tm b
          in Tm (Abs (arg,body,T("min","fun",[arg,typ body]))) end
        | _ => raise Fail "node shape"
      val _ = Array.update(recipes,i,SOME recipe)
    in i+1 end
    val _ = foldl node 0 nodes
    val work = ref 0
    fun scope depth env t = let
      val _ = work := !work + 1
      val _ = charge ()
      val _ = if depth <= 4096 then spend_expansion fuel depth
        else raise PrototypeFailure (Resource "scope depth/work")
      val _ = if !work <= 4194304 andalso depth <= 4096 then ()
              else raise PrototypeFailure (Resource "scope depth/work")
    in case t of
        Bound (i,typ) => if i < length env andalso tysame (List.nth(env,i),typ)
                         then () else raise Fail "unbound or mistyped"
      | Apply (f,x,_) => (scope (depth+1) env f; scope (depth+1) env x)
      | Abs (typ,b,_) => scope (depth+1) (typ::env) b
      | _ => () end
    fun root id = let val t = tm id
      val _ = if tysame (typ t,T("min","bool",[])) then ()
              else raise Fail "non-boolean goal"
    in scope 0 [] t end
    val _ = app root hyps
    val _ = root result
    fun chain EQUAL f = f () | chain x _ = x
    fun namecmp ((a,b),(c,d)) =
      chain (prototype_string_compare (b,d)) (fn () => prototype_string_compare (a,c))
    fun cmp_list cmp ([],[]) = EQUAL
      | cmp_list _ ([],_) = LESS | cmp_list _ (_,[]) = GREATER
      | cmp_list cmp (a::aa,b::bb) =
          chain (cmp (a,b)) (fn () => cmp_list cmp (aa,bb))
    fun tycmp pair = (charge (); case pair of
        (V a,V b) => prototype_string_compare (a,b)
      | (V _,_) => LESS | (_,V _) => GREATER
      | (T (a,b,x),T (c,d,y)) =>
          chain (namecmp ((a,b),(c,d))) (fn () => cmp_list tycmp (x,y)))
    fun rank (Free _) = 0 | rank (Bound _) = 1 | rank (Const _) = 2
      | rank (Apply _) = 3 | rank (Abs _) = 4
    fun termcmp (a,b) = (charge ();
      if rank a <> rank b then Int.compare (rank a,rank b) else
      case (a,b) of
          (Free (x,t),Free (y,u)) =>
            chain (prototype_string_compare (x,y)) (fn () => tycmp (t,u))
        | (Bound (i,_),Bound (j,_)) => Int.compare (i,j)
        | (Const (a,b,t),Const (c,d,u)) =>
            chain (namecmp ((a,b),(c,d))) (fn () => tycmp (t,u))
        | (Apply (f,x,_),Apply (g,y,_)) =>
            chain (termcmp (f,g)) (fn () => termcmp (x,y))
        | (Abs (t,x,_),Abs (u,y,_)) =>
            chain (tycmp (t,u)) (fn () => termcmp (x,y))
        | _ => raise Fail "term comparator")
    val _ = if ordered termcmp (map tm hyps) then ()
            else raise Fail "noncanonical hypothesis order"
    val node_vector = Vector.fromList nodes
    val seen = Array.array (count,false)
    val next = ref 0
    fun visit depth id = let val _ = charge ()
      val _ = if depth <= 4096 then ()
              else raise PrototypeFailure (Resource "recipe depth")
      val n = nat id in
      if n >= count then raise Fail "node index" else
      if Array.sub(seen,n) then () else let
        val parts = frames (Vector.sub(node_vector,n))
        val refs = case parts of
            ["v",_] => [] | "t"::_::_::args => args
          | ["F",_,t] => [t] | ["B",_,t] => [t]
          | ["C",_,_,t] => [t] | ["A",x,y] => [x,y]
          | ["L",t,b] => [t,b] | _ => raise Fail "node shape"
        val _ = app (visit (depth+1)) refs
        val _ = if n = !next then () else raise Fail "noncanonical node order"
        val _ = next := !next + 1
        val _ = Array.update(seen,n,true)
      in () end end
    val _ = app (visit 0) (hyps @ [result])
    val _ = if !next=count then () else raise Fail "unreachable recipes"
    val free_names = if active then Array.foldr (fn (r, acc) => case r of
        SOME (Tm (Free (name,_))) => dadd name () acc | _ => acc)
        (dempty prototype_string_compare) recipes else dempty prototype_string_compare
    fun native env names t = (charge (); case t of
        Free (name,typ) => let val hty = holty typ in
          input_hol "free variable" (fn () => Term.mk_var (name,hty)) end
      | Bound (n,_) => List.nth (env,n)
      | Const (thy,name,typ) =>
          let val hty = holty typ in input_hol "constant" (fn () =>
            Term.mk_thy_const {Thy=thy,Name=name,Ty=hty}) end
      | Apply (f,x,_) => let
          val f' = native env names f
          val x' = native env names x
        in input_hol "application" (fn () => Term.mk_comb (f',x')) end
      | Abs (typ,b,_) => let
          val hty = holty typ
          val proposed = #1 (Term.dest_var ((!binder_source) hty))
          fun fresh name = (charge (); spend_bytes (size name);
            if dmem name names then fresh (name ^ "'") else name)
          val chosen = fresh proposed
          val v = Term.mk_var (chosen,hty)
        val body = native (v::env) (dadd chosen () names) b
        in input_hol "abstraction" (fn () => Term.mk_abs (v,body)) end)
    (* A metered counterpart of goal_text, for already ordered hypotheses. *)
    fun bounded_goal_text (hs,c) = let
      val (node_key,_) = new_key_index index_charge (numeric_key_hash index_charge) count 200000000
      val definitions = ref []
      val next = ref 0
      fun bf s = let val prefix = Int.toString (size s) ^ ":"
        val _ = spend_bytes (size prefix)
        val _ = spend_bytes (size s)
        in prefix ^ s end
      fun bseq tag xs = String.concat (map bf (tag::xs))
      fun node tag fields = let
        val key = atom_key (tag::fields)
        fun make () = let val id = Int.toString (!next)
              val text = bseq tag fields
          in next := !next+1; definitions := text :: !definitions; id end
      in #1 (node_key key make) end
      fun ty t = (charge ();
        if Type.is_vartype t then node "v" [Type.dest_vartype t]
        else let val {Thy,Tyop,Args} = Type.dest_thy_type t
          in node "t" (Thy::Tyop::map ty Args) end)
      fun eq_hol_type (a,b) = (charge ();
        if Type.is_vartype a then
          if Type.is_vartype b then let
            val x = Type.dest_vartype a and y = Type.dest_vartype b
            val _ = spend_bytes (size x)
            val _ = spend_bytes (size y)
          in x=y end else false
        else if Type.is_vartype b then false else let
          val {Tyop=x,Args=xs,...} = Type.dest_thy_typeid a
          val {Tyop=y,Args=ys,...} = Type.dest_thy_typeid b
          val {Thy=xt,Name=xn} = KernelSig.name_of_id x
          val {Thy=yt,Name=yn} = KernelSig.name_of_id y
          val _ = app (spend_bytes o size) [xt,xn,yt,yn]
        in KernelSig.id_compare (x,y)=EQUAL andalso
           length xs=length ys andalso ListPair.allEq eq_hol_type (xs,ys) end)
      fun eqvar (a,b) = let
        val (x,xt) = dest_var a and (y,yt) = dest_var b
        val _ = spend_bytes (size x)
        val _ = spend_bytes (size y)
      in x=y andalso eq_hol_type (xt,yt) end
      fun index _ [] = NONE
        | index v (b::bs) = (charge ();
            if eqvar (v,b) then SOME 0
            else Option.map (fn n => n+1) (index v bs))
      fun walk bound t = (charge ();
        if is_var t then let val (name,typ) = dest_var t in
          case index t bound of
              NONE => node "F" [name,ty typ]
            | SOME n => node "B" [Int.toString n,ty typ] end
        else if is_const t then let val {Thy,Name,Ty=typ} = dest_thy_const t
          in node "C" [Thy,Name,ty typ] end
        else if is_comb t then node "A"
          [walk bound (rator t),walk bound (rand t)]
        else let val (v,b) = dest_abs t
          in node "L" [ty (type_of v),walk (v::bound) b] end)
      (* The neutral comparator already checked order. Active symbols were
         resolved in this one fresh context, so same qualified names have
         the same kernel ID; its order is exactly the live Term.compare. *)
      val hypotheses = map (walk []) hs
      val conclusion = walk [] c
    in bseq "goal-dag" [bseq "nodes" (rev (!definitions)),
         bseq "hyp" hypotheses, conclusion] end
    val _ = if active then let
       val hs = map (native [] free_names o tm) hyps
       val c = native [] free_names (tm result)
       val generated = bounded_goal_text (hs,c)
       val before = scan_used ()
       val equal = prototype_string_compare (generated,s)=EQUAL
       val _ = canonical_scan := !canonical_scan + (scan_used () - before)
       in if equal then () else raise Fail "noncanonical goal" end else ()
  in () end
  fun legacy_goal arities fuel descriptor active s = let
    datatype rty = V of string | T of string * string * rty list
    datatype rtm = Free of string * rty | Bound of int * rty
                 | Const of string * string * rty
                 | Apply of rtm * rtm * rty | Abs of rty * rtm * rty
    datatype recipe = Ty of rty * int | Tm of rtm
    fun charge () = (fuel := !fuel + 1;
      if !fuel <= 200000000 then ()
      else raise PrototypeFailure (Resource "scope work"))
    fun tysame (a,b) = (charge (); case (a,b) of
        (V x,V y) => same_type_name (x,y)
      | (T (a,b,x),T (c,d,y)) => same_type_name (a,c) andalso
          same_type_name (b,d) andalso
          length x=length y andalso ListPair.allEq tysame (x,y)
      | _ => false)
    val (nodes, hyps, result) = case fields "goal-dag" s of [a,b,c] =>
      (fields "nodes" a, fields "hyp" b, c) | _ => raise Fail "goal"
    val count = length nodes
    val _ = if count <= 4194304 then () else raise Fail "recipe limit"
    val recipes = Array.array (count, NONE : recipe option)
    val texts = ref (dempty prototype_string_compare)
    fun get i = let val n = nat i in
      if n < count then case Array.sub(recipes,n) of SOME v => v
        | NONE => raise Fail "forward" else raise Fail "node index" end
    fun ty i = case get i of Ty (t,_) => t | _ => raise Fail "type sort"
    fun tydepth i = case get i of Ty (_,d) => d | _ => raise Fail "type sort"
    fun tm i = case get i of Tm t => t | _ => raise Fail "term sort"
    fun typ (Free (_,t)) = t | typ (Bound (_,t)) = t
      | typ (Const (_,_,t)) = t
      | typ (Apply (_,_,t)) = t | typ (Abs (_,_,t)) = t
    fun holty t = (charge (); case t of
        V n => input_hol "type variable" (fn () => Type.mk_vartype n)
      | T (thy,name,args) => let val args' = map holty args in
          input_hol "type constructor" (fn () => Type.mk_thy_type
            {Thy=thy, Tyop=name, Args=args'}) end)
    fun node (wire, i) = let
      val _ = if dmem wire (!texts) then raise Fail "duplicate recipe"
              else texts := dadd wire () (!texts)
      val parts = frames wire
      val recipe = case parts of
          ["v",name] => Ty (V name,1)
        | "t"::thy::name::args => let
            val ts = map ty args
            val depth = 1 + foldl Int.max 0 (map tydepth args)
            val _ = if depth <= 4096 then ()
                    else raise PrototypeFailure (Resource "type depth")
            val arity_key = sequence "qualified-type" [descriptor,thy,name]
            val _ = case Redblackmap.peek (!arities,arity_key) of
                NONE => arities := dadd arity_key (length ts) (!arities)
              | SOME n => if n=length ts then () else raise Fail "foreign arity"
            val _ = if active then
              (case Type.op_arity {Thy=thy,Tyop=name} of
                 SOME n => if n=length ts then () else raise Fail "type arity"
               | NONE => raise Fail "missing type") else ()
          in Ty (T (thy,name,ts),depth) end
        | ["F",name,t] => Tm (Free (name,ty t))
        | ["B",n,t] => Tm (Bound (nat n,ty t))
        | ["C",thy,name,t] => let val typ = ty t
            val _ = if active then
              let val hty = holty typ in
                ignore (input_hol "constant" (fn () =>
                  Term.mk_thy_const {Thy=thy,Name=name,Ty=hty})) end
              else ()
          in Tm (Const (thy,name,typ)) end
        | ["A",f,x] => let val f' = tm f and x' = tm x
            val result = case typ f' of T ("min","fun",[d,r]) =>
                 if tysame (d,typ x') then r else raise Fail "application domain"
              | _ => raise Fail "application function"
          in Tm (Apply (f',x',result)) end
        | ["L",t,b] => let val arg = ty t and body = tm b
          in Tm (Abs (arg,body,T("min","fun",[arg,typ body]))) end
        | _ => raise Fail "node shape"
      val _ = Array.update(recipes,i,SOME recipe)
    in i+1 end
    val _ = foldl node 0 nodes
    val work = ref 0
    fun scope depth env t = let
      val _ = work := !work + 1
      val _ = charge ()
      val _ = if depth <= 4096 andalso
        depth <= 200000000 - !fuel then fuel := !fuel + depth
        else raise PrototypeFailure (Resource "scope depth/work")
      val _ = if !work <= 4194304 andalso depth <= 4096 then ()
              else raise PrototypeFailure (Resource "scope depth/work")
    in case t of
        Bound (i,typ) => if i < length env andalso tysame (List.nth(env,i),typ)
                         then () else raise Fail "unbound or mistyped"
      | Apply (f,x,_) => (scope (depth+1) env f; scope (depth+1) env x)
      | Abs (typ,b,_) => scope (depth+1) (typ::env) b
      | _ => () end
    fun root id = let val t = tm id
      val _ = if tysame (typ t,T("min","bool",[])) then ()
              else raise Fail "non-boolean goal"
    in scope 0 [] t end
    val _ = app root hyps
    val _ = root result
    fun chain EQUAL f = f () | chain x _ = x
    fun namecmp ((a,b),(c,d)) =
      chain (prototype_string_compare (b,d)) (fn () => prototype_string_compare (a,c))
    fun cmp_list cmp ([],[]) = EQUAL
      | cmp_list _ ([],_) = LESS | cmp_list _ (_,[]) = GREATER
      | cmp_list cmp (a::aa,b::bb) =
          chain (cmp (a,b)) (fn () => cmp_list cmp (aa,bb))
    fun tycmp pair = (charge (); case pair of
        (V a,V b) => prototype_string_compare (a,b)
      | (V _,_) => LESS | (_,V _) => GREATER
      | (T (a,b,x),T (c,d,y)) =>
          chain (namecmp ((a,b),(c,d))) (fn () => cmp_list tycmp (x,y)))
    fun rank (Free _) = 0 | rank (Bound _) = 1 | rank (Const _) = 2
      | rank (Apply _) = 3 | rank (Abs _) = 4
    fun termcmp (a,b) = (charge ();
      if rank a <> rank b then Int.compare (rank a,rank b) else
      case (a,b) of
          (Free (x,t),Free (y,u)) =>
            chain (prototype_string_compare (x,y)) (fn () => tycmp (t,u))
        | (Bound (i,_),Bound (j,_)) => Int.compare (i,j)
        | (Const (a,b,t),Const (c,d,u)) =>
            chain (namecmp ((a,b),(c,d))) (fn () => tycmp (t,u))
        | (Apply (f,x,_),Apply (g,y,_)) =>
            chain (termcmp (f,g)) (fn () => termcmp (x,y))
        | (Abs (t,x,_),Abs (u,y,_)) =>
            chain (tycmp (t,u)) (fn () => termcmp (x,y))
        | _ => raise Fail "term comparator")
    val _ = if ordered termcmp (map tm hyps) then ()
            else raise Fail "noncanonical hypothesis order"
    val node_vector = Vector.fromList nodes
    val seen = Array.array (count,false)
    val next = ref 0
    fun visit depth id = let val _ = charge ()
      val _ = if depth <= 4096 then ()
              else raise PrototypeFailure (Resource "recipe depth")
      val n = nat id in
      if n >= count then raise Fail "node index" else
      if Array.sub(seen,n) then () else let
        val parts = frames (Vector.sub(node_vector,n))
        val refs = case parts of
            ["v",_] => [] | "t"::_::_::args => args
          | ["F",_,t] => [t] | ["B",_,t] => [t]
          | ["C",_,_,t] => [t] | ["A",x,y] => [x,y]
          | ["L",t,b] => [t,b] | _ => raise Fail "node shape"
        val _ = app (visit (depth+1)) refs
        val _ = if n = !next then () else raise Fail "noncanonical node order"
        val _ = next := !next + 1
        val _ = Array.update(seen,n,true)
      in () end end
    val _ = app (visit 0) (hyps @ [result])
    val _ = if !next=count then () else raise Fail "unreachable recipes"
    val free_names = if active then Array.foldr (fn (r, acc) => case r of
        SOME (Tm (Free (name,_))) => dadd name () acc | _ => acc)
        (dempty prototype_string_compare) recipes else dempty prototype_string_compare
    fun native env names t = (charge (); case t of
        Free (name,typ) => let val hty = holty typ in
          input_hol "free variable" (fn () => Term.mk_var (name,hty)) end
      | Bound (n,_) => List.nth (env,n)
      | Const (thy,name,typ) =>
          let val hty = holty typ in input_hol "constant" (fn () =>
            Term.mk_thy_const {Thy=thy,Name=name,Ty=hty}) end
      | Apply (f,x,_) => let
          val f' = native env names f
          val x' = native env names x
        in input_hol "application" (fn () => Term.mk_comb (f',x')) end
      | Abs (typ,b,_) => let
          val hty = holty typ
          val proposed = #1 (Term.dest_var ((!binder_source) hty))
          fun fresh name = (charge (); spend_bytes (size name);
            if dmem name names then fresh (name ^ "'") else name)
          val chosen = fresh proposed
          val v = Term.mk_var (chosen,hty)
        val body = native (v::env) (dadd chosen () names) b
        in input_hol "abstraction" (fn () => Term.mk_abs (v,body)) end)
    (* A metered counterpart of goal_text, for already ordered hypotheses. *)
    fun bounded_goal_text (hs,c) = let
      val nodes = ref (dempty (fn (a,b) =>
        (charge (); prototype_string_compare (a,b))))
      val definitions = ref []
      val next = ref 0
      fun bf s = let val prefix = Int.toString (size s) ^ ":"
        val _ = spend_bytes (size prefix)
        val _ = spend_bytes (size s)
        in prefix ^ s end
      fun bseq tag xs = String.concat (map bf (tag::xs))
      fun node tag fields = let val text = bseq tag fields in
        case Redblackmap.peek (!nodes,text) of SOME id => id
        | NONE => let val id = Int.toString (!next)
          in next := !next+1; nodes := dadd text id (!nodes);
             definitions := text :: !definitions; id end end
      fun ty t = (charge ();
        if Type.is_vartype t then node "v" [Type.dest_vartype t]
        else let val {Thy,Tyop,Args} = Type.dest_thy_type t
          in node "t" (Thy::Tyop::map ty Args) end)
      fun eq_hol_type (a,b) = (charge ();
        if Type.is_vartype a then
          if Type.is_vartype b then let
            val x = Type.dest_vartype a and y = Type.dest_vartype b
            val _ = spend_bytes (size x)
            val _ = spend_bytes (size y)
          in x=y end else false
        else if Type.is_vartype b then false else let
          val {Tyop=x,Args=xs,...} = Type.dest_thy_typeid a
          val {Tyop=y,Args=ys,...} = Type.dest_thy_typeid b
          val {Thy=xt,Name=xn} = KernelSig.name_of_id x
          val {Thy=yt,Name=yn} = KernelSig.name_of_id y
          val _ = app (spend_bytes o size) [xt,xn,yt,yn]
        in KernelSig.id_compare (x,y)=EQUAL andalso
           length xs=length ys andalso ListPair.allEq eq_hol_type (xs,ys) end)
      fun eqvar (a,b) = let
        val (x,xt) = dest_var a and (y,yt) = dest_var b
        val _ = spend_bytes (size x)
        val _ = spend_bytes (size y)
      in x=y andalso eq_hol_type (xt,yt) end
      fun index _ [] = NONE
        | index v (b::bs) = (charge ();
            if eqvar (v,b) then SOME 0
            else Option.map (fn n => n+1) (index v bs))
      fun walk bound t = (charge ();
        if is_var t then let val (name,typ) = dest_var t in
          case index t bound of
              NONE => node "F" [name,ty typ]
            | SOME n => node "B" [Int.toString n,ty typ] end
        else if is_const t then let val {Thy,Name,Ty=typ} = dest_thy_const t
          in node "C" [Thy,Name,ty typ] end
        else if is_comb t then node "A"
          [walk bound (rator t),walk bound (rand t)]
        else let val (v,b) = dest_abs t
          in node "L" [ty (type_of v),walk (v::bound) b] end)
      (* The neutral comparator already checked order. Active symbols were
         resolved in this one fresh context, so same qualified names have
         the same kernel ID; its order is exactly the live Term.compare. *)
      val hypotheses = map (walk []) hs
      val conclusion = walk [] c
    in bseq "goal-dag" [bseq "nodes" (rev (!definitions)),
         bseq "hyp" hypotheses, conclusion] end
    val _ = if active then let
       val hs = map (native [] free_names o tm) hyps
       val c = native [] free_names (tm result)
       in if bounded_goal_text (hs,c) = s then ()
          else raise Fail "noncanonical goal" end else ()
  in () end
  (* Per-decode cache: prior successful validation leaves all arity effects
     in the same monotone map. Saturation falls back to full validation. *)
  val goal_stats = ref (0,0,0)
  fun new_goal_cache arities fuel max_count max_bytes = let
    fun cmp ((a,b,c),(x,y,z)) = case (if a=x then EQUAL else if a then GREATER else LESS) of EQUAL =>
      (case prototype_string_compare (b,y) of EQUAL =>
         prototype_string_compare (c,z) | ord => ord) | ord => ord
    val cache = ref (dempty cmp)
    val count = ref 0 and bytes = ref 0
    fun bump_hit () = let val (h,m,f) = !goal_stats
      in goal_stats := (h+1,m,f) end
    fun bump_miss () = let val (h,m,f) = !goal_stats
      in goal_stats := (h,m+1,f) end
    fun bump_full () = let val (h,m,f) = !goal_stats
      in goal_stats := (h,m,f+1) end
    fun run descriptor active s = let
      val key = (active,descriptor,s)
    in case Redblackmap.peek (!cache,key) of SOME () => bump_hit ()
      | NONE => let
          val _ = bump_miss ()
          val _ = goal arities fuel descriptor active s
          val amount = size descriptor + size s
        in if !count < max_count andalso amount <= max_bytes - !bytes then
             (cache := dadd key () (!cache); count := !count+1;
              bytes := !bytes+amount)
           else bump_full () end end
  in run end
  fun saved goal_for active compatibility s = case fields "saved-premise" s of
      [c,name,statement] =>
        if same (c,compatibility) andalso name<>"" then goal_for compatibility active statement
        else raise Fail "saved compatibility/name"
    | _ => raise Fail "saved shape"
  fun document goal_for active key compatibility schema subject features = let
    val (subj, fs) = case fields "document" key of [c,s,u,f] =>
      if same (c,compatibility) andalso same (s,schema) then (u, fields "features" f)
      else raise Fail "document context" | _ => raise Fail "document shape"
    val _ = if ordered prototype_string_compare fs andalso length fs <= #features limits
            then () else raise Fail "features"
    val actual = unique Int.compare (map hash_string fs)
    val _ = if actual = features then () else raise Fail "feature hashes"
    val _ = case (frames subj,subject) of
        (["anonymous",g],NONE) => goal_for compatibility active g
      | (["saved",s],SOME expected) =>
          if same (s,expected) then saved goal_for active compatibility s
          else raise Fail "saved subject"
      | _ => raise Fail "subject"
  in length fs end
  fun canonical_int s = case Int.fromString s of SOME n =>
        if Int.toString n = s then n else raise Fail "noncanonical integer"
      | NONE => raise Fail "integer"
  fun test_compare_limit () = case !scan_budget of NONE =>
        raise PrototypeFailure (Internal "missing scan budget")
    | SOME {used,limit} => Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
        (fn original => let
          val old = !used
          val _ = used := limit-1
          val result = Exn.capture (fn () =>
            Thread_Attributes.with_attributes original (fn _ =>
              prototype_string_compare ("common-prefix-a","common-prefix-b"))) ()
          val _ = used := old
        in Exn.release result end)
  fun origin s = case frames s of ["human",_] => ()
      | ["checked-minimized",_] => () | _ => raise Fail "provenance format"
  fun descriptor_version n = if n=1 then ()
    else raise PrototypeFailure (Unsupported "descriptor")
  exception UnavailableBinding
  fun control_checker () = let
    val seen = ref (dempty prototype_string_compare)
    val bytes = ref 0
    val count = ref 0
  in fn (compatibility,schema) => let
    val key = sequence "control" [compatibility,schema]
  in if dmem key (!seen) then () else
    let val size' = !bytes + size key and count' = !count + 1
        val _ = if size' <= 16777216 andalso count' <= 8192 then ()
                else raise PrototypeFailure (Resource "control")
    in bytes := size'; count := count'; seen := dadd key () (!seen) end
  end end
  val restore_limit = ref 1000000000
  datatype loaded = Loaded of
    {projection:state, retained:state, inactive:int}
  fun phase name f = f ()
    handle PrototypeFailure (Resource reason) =>
      raise PrototypeFailure (Resource ("encode " ^ name ^ ": " ^ reason))
         | Overflow => raise PrototypeFailure
             (Resource ("encode " ^ name ^ ": arithmetic overflow"))
         | Size => raise PrototypeFailure
             (Resource ("encode " ^ name ^ ": allocation size"))
  fun envelope prefix digest = phase "envelope" (fn () =>
    bounded_concat [prefix,digest])
  fun encode (State {observations, ...}) = let
    (* Assign bounded temporary IDs once, then map them to sorted wire IDs. *)
    val all_strings = ref (dempty prototype_string_compare)
    val all_descriptors = ref (dempty prototype_string_compare)
    val nstrings = ref 0 and ndescriptors = ref 0 and nrefs = ref 0
    val check_control = control_checker ()
    fun intern table count s = case Redblackmap.peek (!table,s) of SOME id => id
      | NONE => let val id = !count
          val _ = if id < 200000000 then count := id+1
                  else raise PrototypeFailure (Resource "intern entries")
          val _ = table := dadd s id (!table)
        in id end
    fun collect s = let
      val _ = if !nrefs < 200000000 then nrefs := !nrefs+1
              else raise PrototypeFailure (Resource "reference work")
    in intern all_strings nstrings s end
    fun descriptor_key (compatibility,schema) =
      sequence "fixture-descriptor-v1" [compatibility,schema]
    fun gather (_, e : entry) = let
      val Observation {document,premises,incidences,...} = #observation e
      val {key,compatibility,schema,subject_fact,features} = document
      val descriptor = descriptor_key (compatibility,schema)
      val _ = check_control (compatibility,schema)
      val did = intern all_descriptors ndescriptors descriptor
      val kid = collect key
      val _ = collect compatibility
      val _ = collect schema
      val sid = Option.map collect subject_fact
      val pids = map collect premises
      val oids = map (collect o #1) (dlist (#provenance e))
    in (kid,did,sid,features,pids,oids,incidences) end
    val entries = phase "entries" (fn () => dlist observations)
    val rows = phase "gather" (fn () => map gather entries)
    val (strings,descriptors) = phase "index" (fn () =>
      (dlist (!all_strings),dlist (!all_descriptors)))
    fun mapping xs count = let
      val a = Array.array (count,0)
      val _ = foldl (fn ((_,old),i) => (Array.update (a,old,i); i+1)) 0 xs
    in a end
    val (string_ids,descriptor_ids) = phase "index" (fn () =>
      (mapping strings (!nstrings),mapping descriptors (!ndescriptors)))
    fun refstr i = word (Array.sub (string_ids,i))
    fun opt NONE = word 0 | opt (SOME i) = word 1 ^ refstr i
    fun descwire (d,_) = case fields "fixture-descriptor-v1" d of [c,s] =>
      (* These strings were interned by gather. *)
      word 1 ^ refstr (dfind c (!all_strings)) ^
      refstr (dfind s (!all_strings)) | _ => raise Fail "descriptor shape"
    fun row (kid,did,sid,features,pids,oids,incidences) =
      refstr kid ^ word (Array.sub (descriptor_ids,did)) ^ opt sid ^
      seq (fn i => text (Int.toString i)) features ^ seq refstr pids ^
      seq refstr oids ^ word (8 * (1 + length pids)) ^ word incidences
    val body = phase "serialize" (fn () => bounded_concat
      [seq (text o #1) strings, seq descwire descriptors, seq row rows])
    val prefix = phase "prefix" (fn () =>
      bounded_concat ["HH16P019", text body])
    val digest = phase "checksum" (fn () => checksum prefix)
    val wire = envelope prefix digest
  in wire end
  fun index_compare ((d,ps),(e,qs)) =
    case Int.compare (d,e) of EQUAL => list_compare Int.compare (ps,qs)
      | order => order
  fun track_collision rebound final_key indexed_key =
    case Redblackmap.peek (!rebound,final_key) of
        NONE => rebound := dadd final_key indexed_key (!rebound)
      | SOME earlier => if index_compare (earlier,indexed_key)=EQUAL then ()
                        else raise Fail "rebind collision"
  fun decode authority ctx wire = let
    val _ = scan_budget := SOME (new_scan (size wire))
    val _ = if size wire >= 16 andalso size wire <= limit then ()
            else raise Fail "wire length"
    val stop = size wire - 8
    val prefix = String.substring (wire,0,stop)
    val _ = if String.substring (wire,stop,8) = checksum prefix then ()
            else raise Fail "CRC"
    val p = ref 0
    fun take n = if n < 0 orelse n > stop - !p then raise Fail "truncated"
      else let val s = String.substring (wire,!p,n) in p := !p+n; s end
    fun u () = foldl (fn (c,n) => n*256+Char.ord c) 0
      (String.explode (take 4))
    fun txt () = take (u ())
    fun list_limit maximum f = let val n = u ()
      fun go 0 acc = rev acc | go k acc = go (k-1) (f ()::acc)
      in if n > maximum orelse n > (stop - !p) div 4 then
           raise PrototypeFailure (Resource "count") else go n [] end
    fun list f = list_limit 4194304 f
    val _ = if take 8 = "HH16P019" then () else raise PrototypeFailure (Unsupported "wire version")
    val len = u ()
    val _ = if len = stop - !p then () else raise Fail "body length"
    val strings = Vector.fromList (list txt)
    val _ = if ordered prototype_string_compare (Vector.foldr op:: [] strings) then ()
            else raise Fail "unordered or duplicate string"
    val used_strings = Array.array (Vector.length strings,false)
    type docinfo = {compatibility:string, schema:string, subject:string option,
                    features:int list, raw_count:int}
    type newdoc = {key:string, subject:string option}
    val documents = Array.array (Vector.length strings,NONE : docinfo option)
    val new_documents = Array.array (Vector.length strings,NONE : newdoc option)
    val checked_premises = Array.array (Vector.length strings,NONE : string option)
    val remapped_premises = Array.array
      (Vector.length strings,NONE : string option option)
    val checked_origins = Array.array (Vector.length strings,false)
    val arities = ref (dempty prototype_string_compare)
    val fuel = new_work (size wire)
    val reference_fuel = ref 0
    val _ = goal_stats := (0,0,0)
    val goal_for = new_goal_cache arities fuel 4096 33554432
    val check_control = control_checker ()
    val previous = ref (NONE : (int * int list) option)
    val rebound = ref (dempty index_compare)
    val rebound_intern = ref (dempty prototype_string_compare)
    val rebound_next = ref 0
    fun rebound_id text = case Redblackmap.peek (!rebound_intern,text) of
        SOME n => n
      | NONE => let val n = !rebound_next
          val _ = if n < #observations limits * 21 then rebound_next := n+1
                  else raise PrototypeFailure (Resource "rebind intern entries")
          val _ = rebound_intern := dadd text n (!rebound_intern)
        in n end
    fun str_ref () = let val i = u ()
      val _ = spend_reference (size wire) reference_fuel
      val s = Vector.sub (strings,i)
      val _ = if Array.sub (used_strings,i) then () else spend_bytes (size s)
      val _ = Array.update (used_strings,i,true)
      in (i,s) end
    fun str () = #2 (str_ref ())
    fun descriptor () = let
      val version = u ()
      val _ = descriptor_version version
      val c = str ()
      val s = str ()
      val _ = check_control (c,s)
    in (c,s) end
    val descriptors = Vector.fromList (list_limit 8192 descriptor)
    val descriptor_keys = Vector.foldr (fn ((c,s),rest) =>
      sequence "fixture-descriptor-v1" [c,s] :: rest) [] descriptors
    val _ = if ordered prototype_string_compare descriptor_keys then ()
            else raise Fail "unordered or duplicate descriptor"
    val used_descriptors = Array.array (Vector.length descriptors,false)
    fun refdesc () = let val i = u ()
      val d = Vector.sub (descriptors,i)
      val _ = Array.update (used_descriptors,i,true)
    in d end
    fun opt_ref () = case u () of 0 => NONE | 1 => SOME (str_ref ())
      | _ => raise Fail "option"
    fun number () = canonical_int (txt ())
    fun record () = let
      val (key_id,key) = str_ref ()
      val (compatibility,schema) = refdesc ()
      val subject_ref = opt_ref ()
      val subject_fact = Option.map #2 subject_ref
      val features = list_limit (#features limits) number
      val premise_refs = list_limit 20 str_ref
      val premises = map #2 premise_refs
      val origin_refs = list str_ref
      val origins = map #2 origin_refs
      val original_key = (key,premises)
      val indexed_key = (key_id,map #1 premise_refs)
      val _ = case !previous of NONE => () | SOME old =>
        if index_compare (old,indexed_key)=LESS then ()
        else raise Fail "duplicate or unordered proof"
      val _ = previous := SOME indexed_key
      val base_bytes = u ()
      val incidences = u ()
      val _ = if base_bytes = 8 * (1 + length premises) then ()
              else raise Fail "base bytes"
      val _ = if null origins orelse not (ordered Int.compare (map #1 origin_refs))
              orelse not (ordered Int.compare (map #1 premise_refs)) then
                raise Fail "noncanonical proof sets" else ()
      val _ = check_control (compatibility,schema)
      val Context {compatibility=now, schema=now_schema, ...} = ctx
      (* A serialized string alone never authorizes active construction. *)
      val active = false
      val _ = app (fn (i,value) => if Array.sub (checked_origins,i) then ()
        else (origin value; Array.update (checked_origins,i,true))) origin_refs
      val raw_count = case Array.sub (documents,key_id) of
          SOME {compatibility=c,schema=sc,subject=sub,features=fs,raw_count=n} =>
            if same (c,compatibility) andalso same (sc,schema) andalso
               same_opt (sub,subject_fact) andalso fs=features then n else raise Fail "inconsistent document fields"
        | NONE => let
            val n = document goal_for active key compatibility schema
              subject_fact features
            val _ = Array.update (documents,key_id,SOME
              {compatibility=compatibility,schema=schema,subject=subject_fact,
               features=features,raw_count=n})
          in n end
      fun check_saved (i,name) = case Array.sub (checked_premises,i) of
          SOME c => if same (c,compatibility) then () else raise Fail "premise context"
        | NONE => (saved goal_for active compatibility name;
                   Array.update (checked_premises,i,SOME compatibility))
      val _ = app check_saved premise_refs
      val _ = if length premises <= 20 andalso
                 incidences <= #incidences limits then ()
              else raise PrototypeFailure (Resource "proof")
      val _ = if incidences = raw_count * length premises then ()
              else raise Fail "incidences"
      fun rebind_saved (i,name) = case Array.sub (remapped_premises,i) of
          SOME (SOME mapped) => mapped
        | SOME NONE => raise UnavailableBinding
        | NONE => (case fields "saved-premise" name of
            [old,n,statement] => let
              val candidate = sequence "saved-premise" [now,n,statement]
              val actual = fact_identity ctx n
            in case actual of SOME canonical =>
                if same (old,compatibility) andalso
                   prototype_string_compare (canonical,candidate)=EQUAL then
                  (saved goal_for true now canonical;
                   Array.update (remapped_premises,i,SOME (SOME canonical));
                   canonical)
                else (Array.update (remapped_premises,i,SOME NONE);
                      raise UnavailableBinding)
              | NONE => (Array.update (remapped_premises,i,SOME NONE);
                         raise UnavailableBinding) end
          | _ => raise Fail "saved identity")
      fun make (key,compatibility,subject_fact,premises) provenance = let
        val doc = {key=key, compatibility=compatibility, schema=schema,
                   subject_fact=subject_fact, features=features}
      in Observation {key=(key,premises), document=doc, premises=premises,
           provenance=provenance, bytes=base_bytes + size (frame provenance),
           incidences=incidences} end
      val original = map (make (key,compatibility,subject_fact,premises)) origins
      val projected = case authority of SOME old =>
        if same (compatibility,old) andalso same (schema,now_schema) then (let
          val {key=key',subject} = case Array.sub (new_documents,key_id) of
              SOME info => info
            | NONE => let
                val (subj,fs) = case fields "document" key of [_,_,u,f] => (u,f)
                  | _ => raise Fail "rebind document"
                val (subject,subj') = case (frames subj,subject_ref) of
                    (["anonymous",g],NONE) => (NONE,sequence "anonymous" [g])
                  | (["saved",_],SOME refvalue) =>
                      let val v' = rebind_saved refvalue
                      in (SOME v',sequence "saved" [v']) end
                  | _ => raise Fail "rebind subject"
                val newkey = sequence "document" [now,schema,subj',fs]
                val _ = ignore
                  (document goal_for true newkey now schema subject features)
                val info = {key=newkey,subject=subject}
                val _ = Array.update (new_documents,key_id,SOME info)
              in info end
          val ps = map rebind_saved premise_refs
          val final_key = (rebound_id key',map rebound_id ps)
          val _ = track_collision rebound final_key indexed_key
        in SOME (map (make (key',now,subject,ps)) origins) end
        handle UnavailableBinding => NONE)
        else NONE
      | NONE => NONE
    in (original,projected) end
    val rows = list_limit (#observations limits) record
    val _ = if !p = stop then () else raise Fail "trailing"
    val _ = if Array.all (fn b => b) used_strings then ()
            else raise Fail "unused string"
    val _ = if Array.all (fn b => b) used_descriptors then ()
            else raise Fail "unused descriptor"
    val restore_fuel = ref 0
    fun restore_charge n = if n >= 0 andalso n <= !restore_limit - !restore_fuel
      then restore_fuel := !restore_fuel+n
      else raise PrototypeFailure (Resource "restore work")
    fun insert (o1,s) = let
      val t = add {epoch=epoch s,observation=o1} s
      in case #outcome t of Rejected _ =>
           raise PrototypeFailure (Resource "semantic state")
         | _ => #state t end
    val Context {environment,compatibility,schema,names,identities,
                 background_oracles} = ctx
    fun fresh n = let val candidate = "fixture-inert-" ^ Int.toString n in
      if Vector.exists (fn (c,_) => c=candidate) descriptors then fresh (n+1)
      else candidate end
    val inert_context = Context {environment=environment,
      compatibility=fresh 0, schema=schema, names=names, identities=identities,
      background_oracles=background_oracles}
    val loaded = Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
      (fn original => let
        val old_hook = !prototype_restore_step
        val _ = prototype_restore_step := restore_charge
        val result = Exn.capture (fn () =>
          Thread_Attributes.with_attributes original (fn _ => let
            val _ = (!prototype_restore_probe) ()
            val retained = foldl insert (empty inert_context)
              (List.concat (map #1 rows))
            val selected = List.concat (List.mapPartial #2 rows)
            val projection = foldl insert (empty ctx) selected
            val _ = if #active (usage projection) = #observations (usage projection)
                    then () else raise PrototypeFailure (Internal "inactive projection")
            val inactive = #observations (usage retained) -
                           #observations (usage projection)
          in Loaded {projection=projection,retained=retained,inactive=inactive} end)) ()
        val _ = prototype_restore_step := old_hook
      in Exn.release result end)
  in loaded end
  fun save path state = let
    val wire = encode state
    val tmp = hhPosixFS.write_validated_temp {target=path,contents=wire,
      validate=fn f => if hhPosixFS.read_text f = wire then ()
                       else raise Fail "readback"}
    val _ = hhPosixFS.atomic_publish {temporary=tmp,target=path}
  in size wire end
  fun bounded_read path = let
    val _ = if Posix.FileSys.ST.isReg (Posix.FileSys.stat path) then ()
            else raise Fail "non-regular file"
    val input = TextIO.openIn path
    fun loop left chunks = let
      val part = TextIO.inputN (input, Int.min (65536,left+1))
      val n = size part
    in if n > left then raise PrototypeFailure (Resource "wire")
       else if n = 0 then String.concat (rev chunks)
       else loop (left-n) (part::chunks) end
    val value = (loop limit [] handle e => (TextIO.closeIn input; raise e))
    val _ = TextIO.closeIn input
  in value end
  fun collision_test () = let
    val ty = Type.bool
    val free = Term.mk_var ("%%genvar%%12345", ty)
    val bound = Term.mk_var ("bound", ty)
    val body = Term.mk_comb (Term.mk_abs (bound,free),boolSyntax.T)
    val wire = goal_text ([],body)
  in Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val old = !binder_source
      val _ = binder_source := (fn t => Term.mk_var ("%%genvar%%12345", t))
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ =>
          goal (ref (dempty prototype_string_compare)) (new_work (size wire)) "fixture" true wire)) ()
      val _ = binder_source := old
    in Exn.release result end) end
  (* Test-only mutations preserve the checksum so parser branches are reached. *)
  fun test_u wire at = foldl (fn (i,n) =>
      n * 256 + Char.ord (String.sub (wire,at+i))) 0 [0,1,2,3]
  fun test_fix prefix = prefix ^ checksum prefix
  fun bad_descriptor wire = let
    val count = test_u wire 12
    fun skip 0 p = p | skip n p = skip (n-1) (p+4+test_u wire p)
    val p = skip count 16
    val _ = if test_u wire p > 0 then () else raise Fail "empty fixture"
    val pos = p+4
    val stop = size wire - 8
    val prefix = String.substring (wire,0,pos) ^ word 2 ^
      String.substring (wire,pos+4,stop-pos-4)
  in test_fix prefix end
  fun bad_string_order wire = let
    val _ = if test_u wire 12 >= 2 then () else raise Fail "small fixture"
    val first = 16
    val middle = first+4+test_u wire first
    val last = middle+4+test_u wire middle
    val stop = size wire - 8
    val prefix = String.substring (wire,0,first) ^
      String.substring (wire,middle,last-middle) ^
      String.substring (wire,first,middle-first) ^
      String.substring (wire,last,stop-last)
  in test_fix prefix end
  (* Test-only: alter the anonymous goal's bool$T constant, retaining all
     framing and computing a valid envelope checksum. *)
  fun bad_constant name wire = let
    val _ = if size name = 1 then () else raise Fail "fixture constant"
    val count = test_u wire 12
    fun find_doc 0 _ = raise Fail "fixture document"
      | find_doc n at = let
          val len = test_u wire at
          val start = at+4
          val value = String.substring (wire,start,len)
        in if String.isPrefix "8:document" value then (start,value)
           else find_doc (n-1) (start+len) end
    val (start,value) = find_doc count 16
    val needle = "1:C4:bool1:T"
    fun find i = if i+size needle > size value then
          raise Fail "fixture constant not found"
        else if String.substring (value,i,size needle)=needle then i
        else find (i+1)
    val pos = start + find 0 + size needle - 1
    val stop = size wire-8
    val prefix = String.substring (wire,0,pos) ^ name ^
      String.substring (wire,pos+1,stop-pos-1)
  in test_fix prefix end
  fun load_groups authority ctx path =
    decode authority ctx (bounded_read path)
  fun load_rebind old ctx path =
    case load_groups (SOME old) ctx path of
      Loaded {projection,inactive=0,...} => projection
    | _ => raise PrototypeFailure (Unauthorized "inactive evidence retained")
  (* Test-only: force the restore fold to exhaust its work allowance. *)
  fun test_restore_limit old ctx path =
    Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
      (fn original => let
        val prior = !restore_limit
        val _ = restore_limit := 0
        val result = Exn.capture (fn () =>
          Thread_Attributes.with_attributes original (fn _ =>
            load_groups (SOME old) ctx path)) ()
        val _ = restore_limit := prior
      in Exn.release result end)
  (* Test-only: queue a real interrupt while the restore hook is installed. *)
  fun test_interrupt old ctx path =
    Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
      (fn original => let
        val prior = !prototype_restore_probe
        val _ = prototype_restore_probe := (fn () =>
          (Thread.interrupt (Thread.self ()); Thread.testInterrupt ()))
        val result = Exn.capture (fn () =>
          Thread_Attributes.with_attributes original (fn _ =>
            load_groups (SOME old) ctx path)) ()
        val _ = prototype_restore_probe := prior
      in Exn.release result end)
  fun projection (Loaded {projection,...}) = projection
  fun retained_usage (Loaded {retained,...}) = usage retained
  fun inactive_count (Loaded {inactive,...}) = inactive
  fun resave path (Loaded {retained,...}) = save path retained
end
fun prototype_guard action argument =
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val old = !(Prototype.byte_budget)
      val old_scan = !(Prototype.scan_budget)
      val _ = prototype_compare_stats := (0,0)
      val _ = Prototype.long_type_stats := (0,0)
      val _ = Prototype.long_type_cache_hits := 0
      val _ = Prototype.canonical_scan := 0
      val old_comparison = !(Prototype.comparison_budget)
      val old_bytes = !prototype_compare_bytes
      val old_steps = !prototype_compare_steps
      val old_cache = !prototype_compare_cache
      val _ = Prototype.byte_budget := SOME (ref 0)
      val _ = Prototype.scan_budget := SOME (Prototype.new_scan Prototype.limit)
      val _ = Prototype.comparison_budget := SOME (ref 0)
      val _ = prototype_compare_bytes := Prototype.spend_scan
      val _ = prototype_compare_steps := Prototype.spend_comparison
      val _ = prototype_compare_cache := SOME (ref [])
      val result = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => action argument)) ()
      val _ = prototype_compare_cache := old_cache
      val _ = prototype_compare_steps := old_steps
      val _ = prototype_compare_bytes := old_bytes
      val _ = Prototype.comparison_budget := old_comparison
      val _ = Prototype.byte_budget := old
      val _ = Prototype.scan_budget := old_scan
    in Exn.release result end)
  handle e as PrototypeFailure _ => raise e
       | Interrupt => raise Interrupt
       | e as IO.Io _ => raise PrototypeFailure (Io (General.exnMessage e))
       | e as OS.SysErr _ => raise PrototypeFailure (Io (General.exnMessage e))
       | Subscript => raise PrototypeFailure (Malformed "invalid reference")
       | Overflow => raise PrototypeFailure (Resource "arithmetic overflow")
       | Size => raise PrototypeFailure (Resource "allocation size")
       | Fail why => raise PrototypeFailure (Malformed why)
       | e => raise PrototypeFailure (Internal (General.exnMessage e))
fun prototype_test_numeric_keys force max_entries max_units keys = prototype_guard (fn () => let
  val charge = fn () => ()
  fun forced key = (app (fn _ => charge ()) key; (0w0 : Word64.word))
  val hash = if force then forced else Prototype.numeric_key_hash charge
  val (intern,stats) = Prototype.new_key_index charge hash max_entries max_units
  fun put (i,key) = intern key (fn () => i)
  val results = map put (ListPair.zip (List.tabulate (length keys,fn i => i),keys))
in (results,stats ()) end) ()
fun prototype_test_canonical_scan () = !(Prototype.canonical_scan)
fun prototype_test_scan_limit bytes = #limit (Prototype.new_scan bytes)
fun prototype_test_scan_policy bytes amount = prototype_guard (fn () => let
  val scan = Prototype.new_scan bytes
in Prototype.charge_scan scan amount end) ()
fun prototype_test_reference_policy bytes reads = prototype_guard (fn () => let
  val _ = Prototype.new_work bytes
  val used = ref 0
  fun loop n = if n <= 0 then () else
    (Prototype.spend_reference bytes used; loop (n-1))
  val _ = if reads < 0 then raise PrototypeFailure (Resource "reference work")
          else loop reads
in !used end) ()
fun prototype_test_work_policy bytes index_units expansion_units =
  prototype_guard (fn () => let val work = Prototype.new_work bytes
    val _ = Prototype.spend_index work index_units
    val _ = Prototype.spend_expansion work expansion_units
  in () end) ()
fun prototype_test_numeric_work force keys = prototype_guard (fn () => let
  val units = ref 0
  fun charge () = units := !units+1
  fun forced key = (app (fn _ => charge ()) key; (0w0 : Word64.word))
  val hash = if force then forced else Prototype.numeric_key_hash charge
  val (intern,_) = Prototype.new_key_index charge hash 10 10000
  val _ = app (fn key => ignore (intern key (fn () => ()))) keys
in !units end) ()
fun prototype_test_numeric_promotion_interrupt () = prototype_guard (fn () => let
  val armed = ref false and calls = ref 0
  fun charge () = if !armed then (calls := !calls+1;
    if !calls=46 then raise Interrupt else ()) else ()
  fun hash key = (app (fn _ => charge ()) key; (0w0 : Word64.word))
  val (intern,_) = Prototype.new_key_index charge hash 30 1000
  val keys = List.tabulate (9,fn n => [7,8,9,n])
  fun indexed i = intern (List.nth (keys,i)) (fn () => i)
  val _ = app (fn i => ignore (indexed i)) (List.tabulate (8,fn i => i))
  val _ = armed := true
  val interrupted = ((indexed 8; false) handle Interrupt => true)
  val _ = armed := false
  val final = map indexed (List.tabulate (9,fn i => i))
in interrupted andalso final = List.tabulate (8,fn i => (i,false)) @ [(8,true)] end) ()
fun prototype_test_numeric_key_interrupt () = prototype_guard (fn () => let
  val fail = ref true
  fun hash key = if !fail then raise Interrupt
    else Prototype.numeric_key_hash (fn () => ()) key
  val (intern,_) = Prototype.new_key_index (fn () => ()) hash 8 100
  val stopped = ((intern [1,2] (fn () => 7); false) handle Interrupt => true)
  val _ = fail := false
  val result = intern [1,2] (fn () => 7)
in stopped andalso result=(7,true) end) ()
fun prototype_test_atom_hash_bytes text = prototype_guard (fn () => let
  val _ = Prototype.atom_hash text
in case !(Prototype.byte_budget) of SOME used => !used | NONE => ~1 end) ()
fun prototype_test_atom_index force max_count max_bytes atoms =
  prototype_guard (fn () => let
    fun forced text = (Prototype.spend_bytes (size text); (0w0 : Word64.word))
    val hash = if force then forced else Prototype.atom_hash
    val (intern,stats) = Prototype.new_atom_index (fn () => ()) hash
      max_count max_bytes
    val ids = map intern atoms
  in (ids,stats ()) end) ()
fun prototype_test_atom_promotion_interrupt () = prototype_guard (fn () =>
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      fun forced text = (Prototype.spend_bytes (size text); (0w0 : Word64.word))
      val (intern,_) = Prototype.new_atom_index (fn () => ()) forced 100 10000
      val strings = List.tabulate (9,fn n => "promote-" ^ Int.toString n)
      val _ = app (fn s => ignore (intern s)) (List.take (strings,8))
      val old_steps = !prototype_compare_steps
      val calls = ref 0
      val _ = prototype_compare_steps := (fn () =>
        (calls := !calls+1; if !calls=9 then raise Interrupt else old_steps ()))
      val attempt = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ => intern (List.nth (strings,8)))) ()
      val _ = prototype_compare_steps := old_steps
      val interrupted = case attempt of Exn.Exn Interrupt => true | _ => false
      val final = Thread_Attributes.with_attributes original (fn _ => map intern strings)
    in interrupted andalso final=List.tabulate (9,fn n => n) end)) ()
fun prototype_test_atom_interrupt () = prototype_guard (fn () => let
  val fail = ref true
  fun test_hash text = if !fail then raise Interrupt else Prototype.atom_hash text
  val (intern,stats) = Prototype.new_atom_index (fn () => ()) test_hash 8 100
  val interrupted = ((intern "a"; false) handle Interrupt => true)
  val _ = fail := false
  val id = intern "a"
  val (count,_,_) = stats ()
in interrupted andalso id=0 andalso count=1 end) ()
fun prototype_test_goal_interrupt wire = prototype_guard (fn () =>
  Thread_Attributes.with_attributes Thread_Attributes.no_interrupts
    (fn original => let
      val saved = !(Prototype.goal_probe)
      val arities = ref (dempty prototype_string_compare)
      val fuel = Prototype.new_work (size wire)
      val _ = Prototype.goal_stats := (0,0,0)
      val cached = Prototype.new_goal_cache arities fuel 8 1000000
      val _ = Prototype.goal_probe := (fn () => raise Interrupt)
      val first = Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ =>
          cached "fixture" false wire)) ()
      val _ = Prototype.goal_probe := saved
      val interrupted = case first of Exn.Exn Interrupt => true | _ => false
      val _ = Exn.release (Exn.capture (fn () =>
        Thread_Attributes.with_attributes original (fn _ =>
          cached "fixture" false wire)) ())
      val (hits,misses,_) = !(Prototype.goal_stats)
    in interrupted andalso hits=0 andalso misses=2 end)) ()
fun prototype_test_goal_equivalence active wire = prototype_guard (fn () => let
  fun outcome action = ((action (); "accepted")
      handle Fail _ => "malformed"
           | PrototypeFailure (Malformed _) => "malformed"
           | PrototypeFailure (Resource _) => "resource"
           | Interrupt => raise Interrupt)
  val old = outcome (fn () => Prototype.legacy_goal
    (ref (dempty prototype_string_compare)) (ref 0) "fixture" active wire)
  val new = outcome (fn () => Prototype.goal
    (ref (dempty prototype_string_compare)) (Prototype.new_work (size wire))
    "fixture" active wire)
in old = new end) ()
fun prototype_test_alpha_goals () = let
  val x = Term.mk_var ("alpha_x",Type.bool)
  val y = Term.mk_var ("alpha_y",Type.bool)
  val truth = Term.mk_thy_const {Thy="bool",Name="T",Ty=Type.bool}
  fun make v = Term.mk_comb (Term.mk_abs (v,v),truth)
  val a = goal_text ([],make x)
  val b = goal_text ([],make y)
in a=b andalso prototype_test_goal_equivalence true a andalso
   prototype_test_goal_equivalence false b end
fun prototype_test_collision () = prototype_guard (fn () => let
  val table = ref (dempty Prototype.index_compare)
  val _ = Prototype.track_collision table (1,[2]) (3,[4])
  val _ = Prototype.track_collision table (1,[2]) (3,[4])
in ((Prototype.track_collision table (1,[2]) (3,[5]); false)
    handle Fail "rebind collision" => true) end) ()
fun prototype_test_goal_stats () = !(Prototype.goal_stats)
fun prototype_test_goal_cache max_count max_bytes descriptors goals =
  prototype_guard (fn () => let
    val arities = ref (dempty prototype_string_compare)
    val fuel = Prototype.new_work
      (foldl (fn (s,n) => n + size s) 0 goals)
    val _ = Prototype.goal_stats := (0,0,0)
    val cached = Prototype.new_goal_cache arities fuel max_count max_bytes
    fun test (descriptor,active,s) =
      ((cached descriptor active s; true) handle Fail _ => false)
    val answers = map (fn ((descriptor,active),s) =>
      test (descriptor,active,s)) (ListPair.zip (descriptors,goals))
  in (answers,!(Prototype.goal_stats)) end) ()
fun prototype_test_envelope prefix = prototype_guard (fn () =>
  Prototype.envelope prefix "12345678") ()
fun prototype_test_scanned_compare (a,b) = prototype_guard (fn () => let
  val order = prototype_string_compare (a,b)
  val bytes = IntInf.toInt (Prototype.scan_used ())
in (order,bytes) end) ()
fun prototype_check_inactive_goal s = prototype_guard
  (Prototype.goal (ref (dempty prototype_string_compare))
    (Prototype.new_work (size s)) "fixture" false) s
val prototype_check_binder_collision = prototype_guard Prototype.collision_test
val prototype_check_descriptor_version = prototype_guard Prototype.descriptor_version
val prototype_test_bad_descriptor = prototype_guard Prototype.bad_descriptor
val prototype_test_bad_string_order = prototype_guard Prototype.bad_string_order
fun prototype_test_bad_constant name wire =
  prototype_guard (Prototype.bad_constant name) wire
val prototype_check_control = prototype_guard (Prototype.control_checker ())
fun prototype_test_compare_limit () =
  ignore (prototype_guard Prototype.test_compare_limit ())
val prototype_check_origin = prototype_guard Prototype.origin
val prototype_check_integer = prototype_guard Prototype.canonical_int
fun prototype_save path state = prototype_guard (Prototype.save path) state
fun prototype_test_save_limit path state = prototype_guard (fn state =>
  (Prototype.spend_bytes 2147483647; Prototype.save path state)) state
type prototype_loaded = Prototype.loaded
fun prototype_load_groups authority ctx path =
  prototype_guard (Prototype.load_groups authority ctx) path
fun prototype_test_restore_limit old ctx path =
  ignore (prototype_guard (Prototype.test_restore_limit old ctx) path)
fun prototype_test_interrupt old ctx path =
  ignore (prototype_guard (Prototype.test_interrupt old ctx) path)
fun prototype_test_hooks_clean () =
  PolyML.pointerEq (!(Prototype.goal_probe),Prototype.goal_probe_noop) andalso
  PolyML.pointerEq (!prototype_restore_step,prototype_restore_noop) andalso
  PolyML.pointerEq (!prototype_restore_probe,prototype_probe_noop) andalso
  not (Option.isSome (!(Prototype.byte_budget))) andalso
  not (Option.isSome (!(Prototype.scan_budget))) andalso
  not (Option.isSome (!(Prototype.comparison_budget))) andalso
  not (Option.isSome (!prototype_compare_cache)) andalso
  PolyML.pointerEq (!prototype_compare_bytes,prototype_compare_bytes_noop) andalso
  PolyML.pointerEq (!prototype_compare_steps,prototype_compare_steps_noop)
fun prototype_test_compare_stats () = !prototype_compare_stats
fun prototype_test_type_name_stats () = !(Prototype.long_type_stats)
fun prototype_test_type_name_cache_hits () = !(Prototype.long_type_cache_hits)
val prototype_projection = Prototype.projection
val prototype_retained_usage = Prototype.retained_usage
val prototype_inactive_count = Prototype.inactive_count
fun prototype_resave path loaded = prototype_guard (Prototype.resave path) loaded
fun prototype_load_rebind old ctx path =
  prototype_guard (Prototype.load_rebind old ctx) path

(* Fixture-only exact observation view, including saved provenance. *)
fun prototype_fixture_entries (State {observations,...}) =
  map (fn (_, e : entry) => let
    val Observation {key,document,premises,provenance,bytes,incidences} =
      #observation e
    val {key=doc,compatibility,schema,subject_fact,features} = document
  in (key,doc,compatibility,schema,subject_fact,features,premises,provenance,
      bytes,incidences,map #1 (dlist (#provenance e)),#reason e,#effective e)
  end) (dlist observations)
end
