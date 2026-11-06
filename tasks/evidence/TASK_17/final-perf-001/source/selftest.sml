(* Fixed TASK10 data, exercised with the final codec and real filesystem API.
   The authority module in this isolated fixture is deliberately synthetic. *)
open HolKernel boolLib aiLib testutils
structure D = hhLearnDelta
structure F = hhDeltaIO
fun check label ok = (tprint label; if ok then OK () else die label)
fun verified (D.Verified value) = value
  | verified (D.Unverified _) = raise Fail "fixture observation rejected"
fun timed f = Reference.timed (fn () => f ()) ()
fun status () = Reference.array Reference.quote
  (filter (fn line => String.isPrefix "VmRSS:" line orelse
    String.isPrefix "VmHWM:" line) (Reference.lines "/proc/self/status"))
fun emit fields = Reference.emit (("task",Reference.quote "TASK17")::fields)
fun integer key n = (key,Reference.integer n)
fun real key n = (key,Reference.realnum n)
fun read_env key = case OS.Process.getEnv key of SOME s => s
  | NONE => raise Fail ("missing " ^ key)
fun run () = let
  val wanted = Reference.int (read_env "HH17_N")
  val _ = if wanted = 1024 orelse wanted = 8192 then ()
    else raise Fail "HH17_N must be 1024 or 8192"
  val root = read_env "HHDELTA_INPUT"
  val _ = loadPath := Reference.lines (read_env "HHDELTA_PATHS") @ !loadPath
  val _ = app (fn thy => load (thy ^ "Theory"))
    (Reference.lines (read_env "HHDELTA_THEORIES"))
  val _ = new_theory "Task17PersistenceBenchmark"
  val (_,rows) = mlThmData.create_thmdata ()
  fun fetch name = #2 (valOf (mlThmData.thm_of_name name))
  val facts = map (fn (name,_) => (name,fetch name)) rows
  val environment = Context.snapshot ()
  fun context compatibility = D.context {environment=environment,
    compatibility=compatibility,schema="mlFeature.sfea_of_goal/true",
    facts=facts}
  val original_key =
    "TASK04 fixed exact captured revision closure; see frozen runtime seal"
  val rebound_key =
    "UASK04 fixed exact captured revision closure; see frozen runtime seal"
  val (original,original_context_seconds) =
    timed (fn () => context original_key)
  val input = TextIO.openIn (root ^ "/observations.tsv")
  fun loop i state = if i = wanted then state else
    case TextIO.inputLine input of NONE => raise Fail "fixture too short"
    | SOME line => let
        val (ns,expected) = case Reference.fields
          (String.substring (line,0,size line-1)) of [a,b] => (a,b)
          | _ => raise Fail "invalid frozen observation"
        val names = String.tokens (fn c => c = #",") ns
        val expected_features = map Reference.int
          (String.tokens (fn c => c = #",") expected)
        val proof = LIST_CONJ (map fetch names)
        val features = mlFeature.sfea_of_goal true (dest_thm proof)
        val actual = mk_fast_set Int.compare (map hash_string features)
        val _ = if actual=expected_features then ()
          else raise Fail "frozen feature mismatch"
        val obs = verified (D.human original {subject=D.Anonymous,
          theorem=proof,features=features,dependencies=SOME names,
          original_count=length names,definition=false,
          provenance="TASK04 checked LIST_CONJ"})
        val tr = D.add {epoch=D.epoch state,observation=obs} state
        val _ = if #outcome tr=D.Accepted andalso #library (#work tr)=0
          then () else raise Fail "fixture update rejected"
      in loop (i+1) (#state tr) end
  val (state,build_seconds) = timed (fn () => loop 0 (D.empty original))
  val _ = TextIO.closeIn input
  val prior_usage = D.usage state
  val _ = check "frozen target dimensions"
    (#observations prior_usage=wanted andalso #active prior_usage=wanted)
  val (rebound,rebound_context_seconds) = timed (fn () => context rebound_key)
  val token = SOME (hhAuthority.fixture "first")
  val target = read_env "HH17_SNAPSHOT"
  val (wire,encode_seconds) = timed (fn () => D.encode_snapshot token state)
  fun validate bytes = ((ignore (D.decode_snapshot
    {context=original,authority=token} bytes); NONE)
    handle Interrupt => raise Interrupt
         | D.CodecFailure _ => SOME (F.Format "codec validation"))
  val (saved,publish_seconds) = timed (fn () => F.save
    {path=target,bytes=wire,validate=validate})
  val _ = check "durable save receipt" (case saved of F.Saved {bytes} =>
      bytes=size wire | _ => false)
  val save_rss = status ()
  val (read,read_seconds) = timed
    (fn () => F.load {path=target,max_bytes=F.wire_limit})
  val contents = case read of F.Loaded bytes => bytes
    | F.Missing => raise Fail "saved snapshot missing"
    | F.LoadError _ => raise Fail "saved snapshot read failed"
  val _ = check "readback equals published wire" (contents=wire)
  val (loaded,decode_seconds) = timed (fn () => D.decode_snapshot
    {context=rebound,authority=token} contents)
  val projection = D.snapshot_projection loaded
  val after = D.usage projection
  val load_rss = status ()
  val _ = check "active rebound and exact retained accounting"
    (#observations after=wanted andalso #active after=wanted andalso
     #observations (D.snapshot_retained_usage loaded)=wanted andalso
     D.snapshot_inactive_count loaded=0 andalso
     #incidences after= #incidences prior_usage andalso
     D.document_counts projection=D.document_counts state)
  fun named_counts ctx source = let
    val by_id = foldl (fn ((key,value),table) => dadd key value table)
      (dempty String.compare) (D.premise_counts source)
    fun find (name,_) = case D.fact_identity ctx name of NONE => NONE
      | SOME key => Option.map (fn counts => (name,counts))
          (Redblackmap.peek (by_id,key))
  in List.mapPartial find facts end
  val _ = check "rebound premise rows are exact"
    (named_counts original state=named_counts rebound projection)
  val _ = check "retained wire preserves all origins and representatives"
    (D.encode_retained loaded=wire)
  val (cleared,reset_seconds) = timed (fn () => D.stored_reset loaded)
  val _ = check "reset clears retained and projected evidence"
    (#observations (D.snapshot_retained_usage cleared)=0 andalso
     #active (D.usage (D.snapshot_projection cleared))=0)
  val reset_rss = status ()
  val _ = emit [("kind",Reference.quote "persistence"),integer "n" wanted,
    integer "facts" (length facts),integer "wire_bytes" (size wire),
    integer "semantic_bytes" (#payload_bytes prior_usage),
    integer "incidences" (#incidences prior_usage),
    real "fixture_build_seconds" build_seconds,
    real "source_context_seconds" original_context_seconds,
    real "rebound_context_seconds" rebound_context_seconds,
    real "encode_seconds" encode_seconds,
    real "publish_seconds" publish_seconds,
    real "save_seconds" (encode_seconds+publish_seconds),
    real "read_seconds" read_seconds,real "decode_seconds" decode_seconds,
    real "load_seconds" (read_seconds+decode_seconds),
    real "reset_seconds" reset_seconds,("save_status",save_rss),
    ("load_status",load_rss),("reset_status",reset_rss)]
in () end
val _ = run ()
