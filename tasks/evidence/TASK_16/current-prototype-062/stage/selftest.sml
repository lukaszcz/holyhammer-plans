(* Outcome-independent TASK04 workload and adversarial limit fixtures.
   Run through the selftest harness, never by feeding SML to bin/hol. *)
open HolKernel boolLib aiLib testutils
structure D = hhLearnDelta
fun check s b = (tprint s; if b then OK () else die s)
fun verified (D.Verified obs) = obs
  | verified (D.Unverified _) = raise Fail "fixture failed verification"
fun put fields = Reference.emit (("task", Reference.quote "TASK10") :: fields)
fun intfield k n = (k, Reference.integer n)
fun realfield k r = (k, Reference.realnum r)
fun timed f = Reference.timed (fn () => f ()) ()
fun add s obs = D.add {epoch = D.epoch s, observation = obs} s
fun stats xs =
  let val sorted = sort (curry (op <=)) xs
      val n = length xs
      val med = if n mod 2 = 1 then List.nth (sorted, n div 2)
        else (List.nth (sorted, n div 2 - 1) +
              List.nth (sorted, n div 2)) / 2.0
  in Reference.object [realfield "median" med,
       realfield "p95" (List.nth (sorted, (95 * n + 99) div 100 - 1)),
       realfield "max" (List.last sorted),
       realfield "sum" (foldl op+ 0.0 xs)]
  end
fun snapshot label state base =
  let
    val u = D.usage state
    val _ = PolyML.fullGC ()
    val words = PolyML.objSize state
    val _ = put [("kind", Reference.quote label),
      intfield "observations" (#observations u),
      intfield "documents" (#documents u), intfield "active" (#active u),
      intfield "incidences" (#incidences u),
      intfield "semantic_bytes" (#payload_bytes u),
      intfield "reachable_words" words, intfield "delta_words" (words - base),
      ("status", Reference.array Reference.quote
        (filter (fn s => String.isPrefix "VmRSS:" s orelse
          String.isPrefix "VmHWM:" s) (Reference.lines "/proc/self/status")))]
  in () end

fun representative () =
  let
    val root = valOf (OS.Process.getEnv "HHDELTA_INPUT")
    val _ = loadPath := Reference.lines
      (valOf (OS.Process.getEnv "HHDELTA_PATHS")) @ !loadPath
    val _ = app (fn thy => load (thy ^ "Theory")) (Reference.lines
      (valOf (OS.Process.getEnv "HHDELTA_THEORIES")))
    val _ = new_theory "ReferenceContext"
    val (_, rows) = mlThmData.create_thmdata ()
    fun fetch name = #2 (valOf (mlThmData.thm_of_name name))
    val facts = map (fn (name, _) => (name, fetch name)) rows
    val environment = Context.snapshot ()
    fun context key = D.context {environment = environment,
      compatibility = key, schema = "mlFeature.sfea_of_goal/true",
      facts = facts}
    val (c, context_time) = timed (fn () => context
      "TASK04 fixed exact captured revision closure; see frozen runtime seal")
    val s = ref (D.empty c)
    val base = PolyML.objSize (!s)
    val _ = snapshot "E" (!s) base
    val first = ref NONE
    val captures = ref [] and updates = ref []
    val np = ref 0 and nc = ref 0 and nf = ref 0
    val input = TextIO.openIn (root ^ "/observations.tsv")
    fun loop i = case TextIO.inputLine input of NONE => i
      | SOME line =>
        let
          val (ns, expected) = case Reference.fields
            (String.substring (line, 0, size line - 1)) of
              [ns, fs] => (ns, fs) | _ => raise Fail "invalid frozen input"
          val names = String.tokens (fn c => c = #",") ns
          val expected_fs = map Reference.int
            (String.tokens (fn c => c = #",") expected)
          val (obs, capture) = timed (fn () =>
            let val proof = LIST_CONJ (map fetch names)
                val features = mlFeature.sfea_of_goal true (dest_thm proof)
                val ints = mk_fast_set Int.compare (map hash_string features)
                val _ = if ints = expected_fs then () else
                  raise Fail "frozen feature mismatch"
            in verified (D.human c {subject = D.Anonymous, theorem = proof,
              features = features,
              dependencies = SOME names, original_count = length names,
              definition = false, provenance = "TASK04 checked LIST_CONJ"})
            end)
          val (tr, update) = timed (fn () => add (!s) obs)
          val _ = if #outcome tr = D.Accepted then () else
            raise Fail ("representative observation rejected at " ^
                        Int.toString (i + 1))
          val w = #work tr
          val _ = if #library w = 0 then () else
            raise Fail "unexpected library work"
          val _ = s := #state tr
          val _ = if i = 0 then first := SOME obs else ()
          val _ = captures := capture :: !captures
          val _ = updates := update :: !updates
          val _ = np := !np + #premises w
          val _ = nc := !nc + #cells w
          val _ = nf := !nf + #features w
          val n = i + 1
          val _ = if mem n [1024, 4096, 8192] then
            (snapshot (Int.toString n) (!s) base;
             (if n = 1024 orelse n = 8192 then let
               val path = valOf (OS.Process.getEnv "HH16_PATH")
               val (bytes, save_s) = timed (fn () => D.prototype_save path (!s))
               val saved = if n=8192 then let
                 val reference = valOf (OS.Process.getEnv "HH16_REFERENCE")
                 val _ = check "fixed maximum snapshot equals reconstructed encoding"
                   (hhPosixFS.read_text path = hhPosixFS.read_text reference)
               in reference end else path
               val original = "TASK04 fixed exact captured revision closure; see frozen runtime seal"
               val rebound = "UASK04 fixed exact captured revision closure; see frozen runtime seal"
               val (c2, context_s) = timed (fn () => context rebound)
               val (moved, load_s) = timed
                 (fn () => D.prototype_load_rebind original c2 saved)
               val back = path ^ ".back"
               val _ = D.prototype_save back moved
               val again = D.prototype_load_rebind rebound c back
               val _ = OS.FileSys.remove back
               val _ = check "prototype exact restored usage"
                 (D.usage again = D.usage (!s))
               val _ = check "prototype exact entries"
                 (D.observation_entries again = D.observation_entries (!s))
               val _ = check "prototype full original entries and provenance"
                 (D.prototype_fixture_entries again =
                  D.prototype_fixture_entries (!s))
               val _ = check "prototype exact counts and document frequency"
                 (D.premise_counts again = D.premise_counts (!s) andalso
                  D.document_counts again = D.document_counts (!s))
               val _ = put [("kind", Reference.quote "persistence"),
                 intfield "n" n, intfield "wire_bytes" bytes,
                 realfield "save_seconds" save_s,
                 realfield "rebind_context_seconds" context_s,
                 realfield "load_seconds" load_s]
             in () end else ());
             put [("kind", Reference.quote "prefix"), intfield "n" n,
               ("capture_seconds", stats (!captures)),
               ("add_seconds", stats (!updates)),
               intfield "premise_updates" (!np), intfield "cell_updates" (!nc),
               intfield "df_updates" (!nf)];
             check "duplicate at prefix is no-work and stable"
               (let val tr = add (!s) (valOf (!first)) in
                  #outcome tr = D.Duplicate andalso #cells (#work tr) = 0
                  andalso D.usage (#state tr) = D.usage (!s) end)) else ()
        in loop n end
    val n = loop 0
    val _ = TextIO.closeIn input
    val _ = check "frozen M-size dimensions and affected work"
      (n = 8192 andalso #observations (D.usage (!s)) = n andalso
       #incidences (D.usage (!s)) >= !nc andalso
       !np > 0 andalso !nc > 0 andalso !nf > 0)
    val (sumtot, sumcells) = foldl (fn ((_, c), (t, f)) =>
      (t + #total c, f + foldl (fn ((_, n), a) => a + n) 0 (#frequencies c)))
      (0, 0) (D.premise_counts (!s))
    val _ = check "full-profile sparse totals conserve observed incidences"
      (sumtot = !np andalso sumcells = !nc)
    val prior_state = !s
    val prior_usage = D.usage prior_state
    val extra_names = [#1 (hd facts)]
    val extra = verified (D.human c {subject = D.Anonymous,
        theorem = CONJ (fetch (hd extra_names)) TRUTH,
        features = [], dependencies = SOME extra_names,
        original_count = 1, definition = false, provenance = "M plus one"})
    val (overflow, failtime) = timed (fn () => add (!s) extra)
    val _ = check "M plus one rejects transactionally"
      ((case #outcome overflow of D.Rejected (D.Limit _) => true | _ => false)
       andalso D.usage (#state overflow) = prior_usage)
    val (cc, cc_time) = timed (fn () => context "different exact closure")
    val (inactive, off_time) = timed (fn () => D.recontext cc (!s))
    val _ = s := #state inactive
    val _ = check "M inactive retention" (#active (D.usage (!s)) = 0 andalso
      #observations (D.usage (!s)) = 8192)
    val (restored, on_time) = timed (fn () => D.recontext c (!s))
    val _ = s := #state restored
    val _ = check "M reactivation restores exact counts and usage"
      (D.usage (!s) = prior_usage andalso
       D.premise_counts (!s) = D.premise_counts prior_state andalso
       D.document_counts (!s) = D.document_counts prior_state)
    val (cleared, reset_time) = timed (fn () => D.reset (!s))
    val _ = check "M reset is complete" (#observations
      (D.usage (#state cleared)) = 0)
    val _ = put [("kind", Reference.quote "lifecycle"),
      realfield "context_seconds" context_time,
      realfield "changed_context_seconds" cc_time,
      realfield "limit_reject_seconds" failtime,
      realfield "deactivate_seconds" off_time,
      realfield "reactivate_seconds" on_time,
      realfield "reset_seconds" reset_time]
  in () end

fun limits () =
  let
    val facts = List.tabulate (16, fn i =>
      (Int.toString i, REFL (numSyntax.term_of_int i)))
    val c = D.context {environment = Context.snapshot (),
      compatibility = "fixed limit fixture exact context", schema = "fixture",
      facts = facts}
    fun observation i features names provenance = verified (D.human c
      {subject = D.Anonymous,
       theorem = ASSUME (mk_var ("limit" ^ Int.toString i, bool)),
       features = features, dependencies = SOME names,
       original_count = length names, definition = false,
       provenance = provenance})
    val names = map #1 facts
    fun features i = List.tabulate (256, fn j =>
      "feature" ^ Int.toString i ^ "/" ^ Int.toString j)
    val base = D.empty c
    val basewords = PolyML.objSize base
    val s = ref base
    val times = ref []
    val _ = app (fn i =>
      let val obs = observation i (features i) names "incidence limit"
          val (tr, seconds) = timed (fn () => add (!s) obs)
          val _ = if #outcome tr = D.Accepted then () else
            raise Fail "incidence boundary construction rejected"
      in s := #state tr; times := seconds :: !times end)
      (List.tabulate (4096, fn i => i))
    val _ = check "exact total incidence boundary accepted"
      (#incidences (D.usage (!s)) = #total_incidences D.limits andalso
       length (#frequencies (D.document_counts (!s))) = 1048576)
    val (fail, seconds) = timed (fn () =>
      add (!s) (observation 4096 (features 4096) names "overflow"))
    val _ = check "incidence overflow preserves usable prior"
      ((case #outcome fail of D.Rejected (D.Limit _) => true | _ => false)
       andalso PolyML.pointerEq (#state fail, !s) andalso
       #outcome (add (#state fail) (observation 4097 [] [] "recovery")) =
         D.Accepted)
    val _ = snapshot "incidence-limit" (!s) basewords
    val _ = put [("kind", Reference.quote "incidence-limit-times"),
      ("add_seconds", stats (!times)), realfield "reject_seconds" seconds]
    val _ = s := base
    val _ = times := []
    val _ = app (fn i =>
      let val obs = observation i ["feature"] ["0"] "cell limit"
          val (tr, seconds) = timed (fn () => add (!s) obs)
          val _ = if #outcome tr = D.Accepted then () else
            raise Fail "observation boundary rejected"
      in s := #state tr; times := seconds :: !times end)
      (List.tabulate (8192, fn i => i))
    val _ = check "exact observation/document/cell-increment boundaries"
      (#observations (D.usage (!s)) = 8192 andalso
       #documents (D.usage (!s)) = 8192 andalso
       map (fn (_, c) => #total c) (D.premise_counts (!s)) = [8192]
       andalso map (fn (_, c) => #frequencies c) (D.premise_counts (!s)) =
         [[(hash_string "feature", 8192)]])
    val (fail, seconds) = timed (fn () =>
      add (!s) (observation 8192 ["feature"] ["0"] "overflow"))
    val _ = check "observation overflow keeps prior; duplicate still usable"
      ((case #outcome fail of D.Rejected (D.Limit _) => true | _ => false)
       andalso PolyML.pointerEq (#state fail, !s) andalso
       #outcome (add (#state fail)
         (observation 0 ["feature"] ["0"] "cell limit")) = D.Duplicate)
    val _ = snapshot "observation-limit" (!s) basewords
    val _ = put [("kind", Reference.quote "observation-limit-times"),
      ("add_seconds", stats (!times)), realfield "reject_seconds" seconds]
    (* Payload accounting is bytes, not character count after display. Find
       the exact permitted provenance length without depending on timing. *)
    val zero = observation 0 [] [] ""
    val used = #payload_bytes (D.usage (#state (add base zero)))
    fun framed_size n = size (Int.toString n) + 1 + n
    fun origin_size n = framed_size 5 + framed_size n
    fun charge n = framed_size (origin_size n)
    val fixed = used - charge 0
    fun fit n = if fixed + charge n = #payload_bytes D.limits then n
      else fit (n + #payload_bytes D.limits - fixed - charge n)
    val n = fit (#payload_bytes D.limits - fixed - 40)
    val (full, payload_time) = timed (fn () =>
      add base (observation 0 [] [] (CharVector.tabulate (n, fn _ => #"x"))))
    val _ = s := #state full
    val _ = check "exact semantic-byte boundary accepted"
      (#outcome full = D.Accepted andalso
       #payload_bytes (D.usage (!s)) = #payload_bytes D.limits)
    val (fail, seconds) = timed (fn () => add (!s) zero)
    val _ = check "provenance overflow preserves exact prior; reset recovers"
      ((case #outcome fail of D.Rejected (D.Limit _) => true | _ => false)
       andalso PolyML.pointerEq (#state fail, !s) andalso
       #outcome (add (#state (D.reset (#state fail))) zero) = D.Accepted)
    val _ = snapshot "payload-limit" (!s) basewords
    val _ = put [("kind", Reference.quote "payload-limit-times"),
      realfield "capture_and_add_seconds" payload_time,
      realfield "reject_seconds" seconds]
  in () end

val _ = case OS.Process.getEnv "HHDELTA_MODE" of
    SOME "representative" => representative ()
  | SOME "limits" => limits ()
  | _ => raise Fail "set HHDELTA_MODE=representative or limits"
val _ = OS.Process.exit OS.Process.success
