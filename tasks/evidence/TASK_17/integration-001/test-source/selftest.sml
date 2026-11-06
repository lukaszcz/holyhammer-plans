structure selftest = struct
open HolKernel boolLib testutils
structure D = hhLearnDelta
structure IO = hhDeltaIO
structure N = hhNB

fun check label passed = (tprint label; if passed then OK () else die label)
fun sorted_ints xs = Listsort.sort Int.compare (Lib.mk_set xs)
val directory = case OS.Process.getEnv "HHDELTA_INTEGRATION_TMP" of
    SOME s => s | NONE => raise Fail "missing HHDELTA_INTEGRATION_TMP"
val path = OS.Path.concat (directory, "learned.snapshot")
val an = "arithmeticTheory.ADD_CLAUSES"
val bn = "arithmeticTheory.MULT_CLAUSES"
val alias = "fixtureTheory.alias"
val a = arithmeticTheory.ADD_CLAUSES
val b = arithmeticTheory.MULT_CLAUSES
val facts = [(an,a), (bn,b), (alias,a)]
fun context key = D.context {environment=Context.snapshot (),
  compatibility=key, schema="integration-features", facts=facts}
val old = context "old-session"
val current = context "new-session"
fun features th = mlFeature.sfea_of_goal true (dest_thm th)
fun row (name,th) = (name,sorted_ints (map aiLib.hash_string (features th)))
val rows = map row [(an,a),(bn,b)]
val library = hhNBData.make {context=current, rows=rows, facts=facts,
  definitions=[an,bn,alias]}
fun observation c theorem dependencies origin = case D.human c
  {subject=D.Anonymous, theorem=theorem, features=features theorem,
   dependencies=SOME dependencies, original_count=length dependencies,
   definition=false, provenance=origin} of
    D.Verified result => result | _ => raise Fail "rejected fixture"
fun add state item = let
  val result = D.add {epoch=D.epoch state,observation=item} state
in case #outcome result of D.Accepted => #state result
   | D.Duplicate => #state result | _ => raise Fail "add" end
val first = SOME (hhAuthority.fixture "first")
val second = SOME (hhAuthority.fixture "second")
val source = add (D.empty old) (observation old a [an,alias] "first-origin")
val first_wire = D.encode_snapshot first source
val imported = D.decode_snapshot {context=current,authority=second} first_wire
val update = D.stored_add {epoch=0,
  observation=observation current a [an,alias] "second-origin",
  authority=second} imported
val update2 = D.stored_add {epoch=0,
  observation=observation current b [bn] "other-proof",
  authority=second} (#stored update)
val prior = #stored update2
val _ = check "multi-owner duplicate and new proof are retained"
  (#outcome update = D.Duplicate andalso #outcome update2 = D.Accepted andalso
   #observations (D.snapshot_retained_usage prior) = 3 andalso
   #active (D.usage (D.snapshot_projection prior)) = 2)
val wire = D.encode_retained prior
fun decode bytes = D.decode_snapshot {context=current,authority=second} bytes
fun valid bytes = ((ignore (decode bytes); NONE)
  handle D.CodecFailure _ => SOME (IO.Format "invalid snapshot"))
val _ = check "real filesystem saves and validates the grouped snapshot"
  (case IO.save {path=path, bytes=wire, validate=valid} of
     IO.Saved {bytes} => bytes = size wire | _ => false)
val stored = case IO.load {path=path,max_bytes=IO.wire_limit} of
    IO.Loaded bytes => decode bytes | _ => raise Fail "saved file load"
val _ = check "filesystem roundtrip preserves complete owner data"
  (D.encode_retained stored = wire andalso
   D.snapshot_retained_usage stored = D.snapshot_retained_usage prior)

(* A separate ordinary in-memory state is the oracle, not the decoded state.
   Duplicate origins do not increase counts, while the second proof does. *)
val oracle = add (add (add (D.empty current)
  (observation current a [an,alias] "first-origin"))
  (observation current a [an,alias] "second-origin"))
  (observation current b [bn] "other-proof")
val actual = D.snapshot_projection stored
val oracle_model = hhNBData.attach library oracle
val actual_model = hhNBData.attach library actual
val replay_model = N.attach (hhNBData.baseline library)
  {documents=D.document_entries oracle,
   observations=D.observation_entries oracle}
val names = N.names (hhNBData.baseline library)
val query = map (fn n => (n,1.0)) (sorted_ints
  (List.concat (map #2 rows) @
   map #1 (#frequencies (D.document_counts oracle))))
fun counts_equal left right =
  N.population left = N.population right andalso
  List.all (fn n => N.counts left n = N.counts right n) names andalso
  List.all (fn (f,_) => N.document_frequency left f =
    N.document_frequency right f) query
fun rank model goal_features = N.rank model
  {pool=names,goal_features=goal_features,n=length names}
val queries = [[],query, map (fn n => (n,1.0)) (#2 (hd rows)),
  map (fn n => (n,1.0)) (#2 (List.nth (rows,1)))]
val _ = check "exact learned counts match an independent in-memory oracle"
  (D.premise_counts actual = D.premise_counts oracle andalso
   D.document_counts actual = D.document_counts oracle andalso
   counts_equal actual_model oracle_model andalso
   counts_equal actual_model replay_model andalso
   #total (valOf (N.counts actual_model an)) =
     #total (valOf (N.counts (hhNBData.empty library) an)) + 1 andalso
   #total (valOf (N.counts actual_model bn)) =
     #total (valOf (N.counts (hhNBData.empty library) bn)) + 1)
val _ = check "selector ranking equals both in-memory and replay oracles"
  (List.all (fn q => rank actual_model q = rank oracle_model q andalso
    rank actual_model q = rank replay_model q andalso
    length (rank actual_model q) = 2) queries)

val installed = ref stored
fun publish bytes = ((installed := decode bytes; true)
  handle D.CodecFailure _ => false)
val corrupted = String.substring (wire,0,size wire-1) ^
  (if String.sub (wire,size wire-1) = #"0" then "1" else "0")
val _ = check "malformed load preserves the installed and saved state"
  (not (publish corrupted) andalso D.encode_retained (!installed) = wire andalso
   (case IO.load {path=path,max_bytes=IO.wire_limit} of
      IO.Loaded bytes => bytes = wire | _ => false))
val _ = check "invalid save validation preserves the prior generation"
  ((case IO.save {path=path,bytes=corrupted,validate=valid} of
      IO.NotPublished _ => true | _ => false) andalso
   (case IO.load {path=path,max_bytes=IO.wire_limit} of
      IO.Loaded bytes => bytes = wire | _ => false))

exception Injected
val fail_at = ref ""
structure Fault = hhDeltaIOFn
  (struct fun checkpoint name = if name = !fail_at then raise Injected else ()
          val write = Posix.IO.writeVec end)
val empty = D.stored_reset stored
val reset_wire = D.encode_retained empty
val _ = fail_at := "before-rename"
val _ = check "pre-publication failure preserves the old snapshot"
  ((case Fault.save {path=path,bytes=reset_wire,
       validate=fn bytes => if valid bytes = NONE then NONE
         else SOME (Fault.Format "invalid snapshot")} of
       Fault.NotPublished _ => true | _ => false) andalso
   (case IO.load {path=path,max_bytes=IO.wire_limit} of
      IO.Loaded bytes => bytes = wire | _ => false))
val _ = fail_at := "after-rename"
val _ = check "post-publication failure leaves a complete reset snapshot"
  ((case Fault.save {path=path,bytes=reset_wire,
       validate=fn bytes => if valid bytes = NONE then NONE
         else SOME (Fault.Format "invalid snapshot")} of
       Fault.PublishedUncertain _ => true | _ => false) andalso
   (case IO.load {path=path,max_bytes=IO.wire_limit} of
      IO.Loaded bytes => bytes = reset_wire andalso
        #observations (D.snapshot_retained_usage (decode bytes)) = 0
      | _ => false))
val _ = check "reset projection restores baseline and fences stale updates"
  (counts_equal (hhNBData.attach library (D.snapshot_projection empty))
     (hhNBData.empty library) andalso
   (case #outcome (D.stored_add {epoch=0,
      observation=observation current a [an] "stale",authority=second} empty) of
      D.Rejected D.StaleEpoch => true | _ => false))
end
