(* Fixed TASK10 M input under the actual reader, authority and codec.
   The writer and reader replay identical observed commands. *)
structure startupSelftest = struct
open HolKernel boolLib aiLib
structure D = hhLearnDelta
structure IO = hhDeltaIO
structure B = hhStartupBenchBridge
fun env name = case OS.Process.getEnv name of
    SOME s => s | NONE => raise Fail ("missing " ^ name)
fun lines path = let
  val f = TextIO.openIn path
  fun loop acc = case TextIO.inputLine f of NONE => rev acc
    | SOME s => if size s > 0 andalso String.sub (s,size s-1)= #"\n"
      then loop (String.substring (s,0,size s-1)::acc)
      else raise Fail "input lacks newline"
  val result = loop []
  val _ = TextIO.closeIn f
in result end
fun seconds t = Time.toString t
fun timed f = let val clock = Timer.startRealTimer ()
  val x = f () in (x,Timer.checkRealTimer clock) end
fun print_time name value =
  print ("TIME\t" ^ name ^ "\t" ^ seconds value ^ "\n")
val mode = env "HH17_STARTUP_MODE"
val theories = lines (env "HHDELTA_THEORIES")
val _ = if length theories = 279 then () else raise Fail "theory count"
val _ = loadPath := lines (env "HHDELTA_PATHS") @ !loadPath
val start = Timer.startRealTimer ()
val _ = List.app (fn name => load (name ^ "Theory")) theories
val theory_time = Timer.checkRealTimer start
val _ = print_time "loaded_theories" theory_time
val bootclock = Timer.startRealTimer ()
val expected_imports = lines (env "HH17_IMPORT_PLAN")
fun mismatch ([],[]) = "none"
  | mismatch (x::xs,y::ys) = if x=y then mismatch (xs,ys) else x ^ " / " ^ y
  | mismatch _ = "different lengths"
val boot = case TheoryReader.bootstrap_seal expected_imports of
    SOME value => value
  | NONE => raise Fail ("unavailable trusted bootstrap; first difference: " ^
      mismatch (expected_imports,TheoryReader.bootstrap_names ()))
val _ = hhAuthority.observe boot
val _ = hhAuthority.run "new_theory \"Task07Profile\";"
val recorder = case hhAuthority.start boot of SOME r => r
  | NONE => raise Fail "unavailable observed recorder"
val _ = print_time "bootstrap_observe" (Timer.checkRealTimer bootclock)
fun fetch name = #2 (valOf (mlThmData.thm_of_name name))
val filename = env "HH17_SNAPSHOT"
val _ = B.recorder := SOME recorder
val initclock = Timer.startRealTimer ()
val _ = B.action := (fn () => holyHammer.mash_initialize (fn public_context =>
  let
    val (context,context_time) = timed (fn () =>
      case D.persistence_context_of public_context of SOME c => c
        | NONE => raise Fail "cannot promote public context")
    val (token,authority_time) = timed (fn () =>
      case D.capture_authority recorder context of SOME a => SOME a
        | NONE => raise Fail "authority unavailable")
    val _ = B.context := SOME context
    val _ = B.authority := token
    val _ = B.context_time := context_time
    val _ = B.authority_time := authority_time
    val state = if mode="write" then let
      val input = TextIO.openIn (env "HHDELTA_INPUT" ^ "/observations.tsv")
      fun loop i state = if i=8192 then state else
        case TextIO.inputLine input of NONE => raise Fail "short fixture"
        | SOME line => let
            val fields = String.fields (fn c => c= #"\t")
              (String.substring (line,0,size line-1))
            val (ns,expected) = case fields of [a,b] => (a,b)
              | _ => raise Fail "invalid fixture"
            val names = String.tokens (fn c => c= #",") ns
            val proof = LIST_CONJ (map fetch names)
            val features = mlFeature.sfea_of_goal true (dest_thm proof)
            val actual = mk_fast_set Int.compare (map hash_string features)
            val expected_features = map (fn s => valOf (Int.fromString s))
              (String.tokens (fn c => c= #",") expected)
            val _ = if actual=expected_features then ()
                    else raise Fail "fixture feature mismatch"
            val obs = case D.human public_context {subject=D.Anonymous,
              theorem=proof,features=features,dependencies=SOME names,
              original_count=length names,definition=false,
              provenance="TASK04 checked LIST_CONJ"} of
                D.Verified o1 => o1 | _ => raise Fail "observation rejected"
            val tr = D.add {epoch=D.epoch state,observation=obs} state
            val _ = if #outcome tr=D.Accepted then ()
                    else raise Fail "observation not accepted"
          in loop (i+1) (#state tr) end
      val (result,elapsed) = timed (fn () => loop 0 (D.empty public_context))
      val _ = TextIO.closeIn input
      val _ = B.build_time := elapsed
    in result end
    else if mode="read" then let
      val (stored,elapsed) = timed (fn () => let
        val bytes = case IO.load {path=filename,max_bytes=IO.wire_limit} of
            IO.Loaded wire => wire | _ => raise Fail "snapshot load failed"
      in D.decode_snapshot {context=public_context,authority=token} bytes end)
      val _ = B.load_time := elapsed
      val _ = if D.snapshot_inactive_count stored=0 then ()
              else raise Fail "real authority retained inactive evidence"
    in D.snapshot_projection stored end
    else raise Fail "unknown mode"
    val usage = D.usage state
    val _ = if #observations usage=8192 andalso #active usage=8192 then ()
            else raise Fail "fixture not maximum active observation count"
    val _ = B.state := SOME state
  in state end))
val _ = hhAuthority.run "val _ = hhStartupBenchBridge.request ();"
val _ = if !B.accepted then () else raise Fail "authority request rejected"
val state = case !B.state of SOME s => s | NONE => raise Fail "missing state"
val context = case !B.context of SOME c => c
  | NONE => raise Fail "missing context"
val authority = case !B.authority of SOME a => SOME a
  | NONE => raise Fail "missing authority"
val _ = print_time "persistence_context" (!B.context_time)
val _ = print_time "capture_authority" (!B.authority_time)
val _ = print_time "public_initialize" (Timer.checkRealTimer initclock)
val _ = if mode="write" then let
    val usage = D.usage state
    val _ = print ("FIXTURE\t" ^ Int.toString (#payload_bytes usage) ^ "\t" ^
      Int.toString (#incidences usage) ^ "\n")
    val _ = print_time "fixture_build" (!B.build_time)
    val (wire,encode_time) = timed (fn () => D.encode_snapshot authority state)
    fun validate bytes = ((ignore (D.decode_snapshot
      {context=context,authority=authority} bytes); NONE)
      handle Interrupt => raise Interrupt
           | D.CodecFailure _ => SOME (IO.Format "invalid snapshot"))
    val (saved,save_time) = timed
      (fn () => IO.save {path=filename,bytes=wire,validate=validate})
    val _ = case saved of IO.Saved {bytes} => if bytes=size wire then ()
      else raise Fail "save size" | _ => raise Fail "save not durable"
    val _ = print ("WIRE\t" ^ Int.toString (size wire) ^ "\n")
    val _ = print_time "encode" encode_time
    val _ = print_time "save" save_time
  in () end
else if mode="read" then let
    val goal = dest_thm (DB.fetch "integral" "gauge'")
    val selection = holyHammer.select_mash goal [("mash",128)]
    val ranking = case holyHammer.selection_rankings selection of
        [("mash",128,names)] => names | _ => raise Fail "ranking shape"
    val _ = holyHammer.selection_check selection
    val resolved = holyHammer.selection_resolve selection ranking
    val _ = if length ranking=128 andalso length resolved=128 then ()
            else raise Fail "ranking size"
    val _ = print_time "read_decode" (!B.load_time)
    val _ = print_time "public_initialize_and_selection"
      (Timer.checkRealTimer initclock)
    val _ = print_time "post_theory_first_result"
      (Time.- (Timer.checkRealTimer start,theory_time))
    val _ = print_time "in_process_first_result" (Timer.checkRealTimer start)
    val _ = print ("RESULT\t" ^ String.concatWith "," ranking ^ "\n")
    val expected = case lines (env "HH17_EXPECTED_FIRST") of
        [row] => (case String.fields (fn c => c= #"\t") row of
          ["integral/gauge'",names] => String.tokens (fn c => c= #",") names
        | _ => raise Fail "invalid ranking oracle")
      | _ => raise Fail "invalid ranking oracle rows"
    val _ = if ranking=expected then ()
            else raise Fail "ranking oracle mismatch"
  in () end
else raise Fail "mode"
end
