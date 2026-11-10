val _ = loadPath := "/tmp/task18-current-M-diagnostic-001" :: !loadPath;
(* Corrected cold accounting. Parent cold ends at receipt of the complete
   flushed first ranking. Post-cold includes setup/restore/method work and
   output; only the audited union of shared ordinary imports is excluded.
   The frozen pre-process reader duration stays charged at both boundaries. *)
structure Task18RefreshCandidate =
struct
open HolKernel
structure H = holyHammer
structure D = hhLearnDelta
fun main () = let
val _ = QUse.benchmark_begin ();
(* The trusted code-only heap must be entered before any namespace or theory
   mutation. Ordinary methods never start the learning observer. *)
val _ = if List.exists (fn m => OS.Process.getEnv "HHREF_METHOD" = SOME m)
  ["nb", "mesh"] then
    if holyHammer.hh_learning_begin () then ()
    else raise Fail ("learning bootstrap: " ^
      valOf (holyHammer.hh_learning_start_error ()))
  else ();
val _ = (TextIO.output (TextIO.stdOut,
  "HHREF {\"event\":\"candidate-entered\"}\n");
  TextIO.flushOut TextIO.stdOut);
val task18RefreshSetup = hhPostColdTimer.startRealTimer ();
(* Preserve the 196 namespace aliases in every arm. Only learned arms run
   these commands through the trusted observer. *)
val _ = if List.exists (fn m => OS.Process.getEnv "HHREF_METHOD" = SOME m)
  ["nb", "mesh"] then hhAuthority.run "open boolTheory;"
  else let val source = "open boolTheory;" val i = ref 0
    fun input () = if !i = size source then NONE else
      let val c = String.sub (source,!i) in i := !i + 1; SOME c end
    in PolyML.compiler (input,[]) () end;
val task18Preloaded = TheoryReader.benchmark_imports ();
val _ = if List.exists (fn m => OS.Process.getEnv "HHREF_METHOD" = SOME m)
  ["nb", "mesh"] then hhAuthority.run
    ("load \"hhStartupBenchBridge\"; " ^
     "load \"hhPostColdOrdinary\";")
  else (load "holyHammer"; load "hhStartupBenchBridge";
        load "hhPostColdOrdinary");


fun require name = case OS.Process.getEnv name of
    SOME s => if s <> "" then s else raise Fail (name ^ " is empty")
  | NONE => raise Fail (name ^ " is required")
fun ensure label b = if b then () else raise Fail label
fun integer s = case Int.fromString s of
    SOME n => if Int.toString n = s then n else raise Fail "integer spelling"
  | NONE => raise Fail "integer required"
fun elapsed timer = Time.toReal (hhPostColdTimer.checkRealTimer timer)
fun timed f = let val timer = hhPostColdTimer.startRealTimer () val value = f ()
  in (value, elapsed timer) end
fun number x =
  (ensure "nonfinite/negative clock" (Real.isFinite x andalso x >= 0.0);
   String.translate (fn #"~" => "-" | c => str c) (Real.toString x))
fun quote s = "\"" ^ String.translate (fn c => case c of
    #"\"" => "\\\"" | #"\\" => "\\\\" | #"\n" => "\\n"
  | #"\r" => "\\r" | #"\t" => "\\t"
  | _ => if Char.ord c < 32 then raise Fail "JSON control character"
         else str c) s ^ "\""
fun array f xs = "[" ^ String.concatWith "," (map f xs) ^ "]"
fun emit fields =
  (TextIO.output (TextIO.stdOut, "HHREF {" ^ String.concatWith ","
     (map (fn (k,v) => quote k ^ ":" ^ v) fields) ^ "}\n");
   TextIO.flushOut TextIO.stdOut)
fun lines path = let
  val input = TextIO.openIn path
  fun loop acc = case TextIO.inputLine input of NONE => rev acc
    | SOME row => loop ((if String.isSuffix "\n" row then
        String.substring (row,0,size row-1) else row)::acc)
  val result = Exn.capture loop []
  val _ = TextIO.closeIn input
  in Exn.release result end
fun absolute name = let val path = require name
  in ensure (name ^ " must be absolute") (OS.Path.isAbsolute path); path end

val epoch = require "HHREF_EPOCH"
val row = require "HHREF_ROW"
val method = require "HHREF_METHOD"
val state = require "HHREF_STATE"
val rotation = integer (require "HHREF_ROTATION")
val _ = ensure "method" (List.exists (fn m => m=method)
  ["knn","mepo","nb","mesh"])
val n = case state of "E" => 0 | "R" => 1024 | "G" => 4096
  | "M" => 8192 | _ => raise Fail "state"
val _ = ensure "rotation must be 0/1/2" (rotation >= 0 andalso rotation < 3)
(* Protocol's NB arm is the adopted public MaSh selector. *)
val filter = if method="nb" then "mash" else method
val requests = [(filter,128)]
val learned = method="nb" orelse method="mesh"
val checkpoint = absolute "HHREF_CHECKPOINT"
val pathfile = absolute "HHREF_PATHS"
val theoryfile = absolute "HHREF_THEORIES"
val goalfile = absolute "HHREF_GOALS"
val theories = lines theoryfile
val goalrows = map (fn line => case String.fields (fn c => c = #"\t") line of
    [id,thy,name,"128"] => (id,thy,name)
  | _ => raise Fail "goal row must have four fields and n=128") (lines goalfile)
val _ = ensure "279 theories / eight goals"
  (length theories=279 andalso length goalrows=8)
val _ = loadPath := lines pathfile @ !loadPath
(* The benchmark-only reader counter contains pre-entry reader work in the
   shared minimal heap. It must not capture a learning context. *)
val preloaded_calls = #calls task18Preloaded
val preloaded_seconds = Time.toReal (#elapsed task18Preloaded)
val _ = ensure "unexpected preloaded imports"
  (preloaded_calls = integer (require "HHREF_PRELOADED_CALLS") andalso
   preloaded_calls > 0 andalso Real.isFinite preloaded_seconds andalso
   preloaded_seconds > 0.0)
val captures_preimport = hhNBData.capture_count ()
val _ = ensure "preimport learned capture" (captures_preimport=0)
val setup_seconds = elapsed task18RefreshSetup
val import_clock = hhPostColdTimer.startRealTimer ()
val _ = hhPostColdOrdinary.configure theories
val _ = if learned then app (fn thy =>
  hhAuthority.run ("hhPostColdOrdinary.load " ^ quote (thy ^ "Theory") ^ ";")) theories
  else app (fn thy => hhPostColdOrdinary.load (thy ^ "Theory")) theories
val _ = hhPostColdOrdinary.finish ()
val imports_seconds = elapsed import_clock
val post_clock = hhPostColdTimer.startRealTimer ()
val recorder = if learned then let
    val _ = hhAuthority.run "Theory.new_theory \"ReferenceContext\";"
  in case H.hh_learning_recorder () of SOME r => SOME r
       | NONE => raise Fail "trusted recorder unavailable" end
  else (Theory.new_theory "ReferenceContext"; NONE)
val goals = map (fn (id,thy,name) => (id,dest_thm (DB.fetch thy name))) goalrows
val ordered = List.drop (goals,rotation) @ List.take (goals,rotation)
val captures_before = hhNBData.capture_count ()

(* The ONLY restore/acquisition on the measured path. E is an actual empty
   checkpoint, not absence of a call. Ordinary arms receive the same explicit
   controls and must skip the file AND certificate/library/count setup. *)
val (loaded,restore_seconds) = timed (fn () =>
  hhRestoreCoarse.run "observed-restore-total" (fn () =>
  if learned then let
    val _ = hhStartupBenchBridge.recorder := recorder
    val _ = hhStartupBenchBridge.path := checkpoint
    val _ = hhStartupBenchBridge.methods := [filter]
    val _ = hhStartupBenchBridge.action := (fn () =>
      hhStartupBenchBridge.result := SOME (H.hh_learning_load
        {path = !hhStartupBenchBridge.path,
         recorder = !hhStartupBenchBridge.recorder,
         methods = !hhStartupBenchBridge.methods}))
    val _ = hhAuthority.run "val _ = hhStartupBenchBridge.request ();"
    val _ = ensure "boundary callback rejected" (!hhStartupBenchBridge.accepted)
  in case !hhStartupBenchBridge.result of SOME result => result
       | NONE => raise Fail "boundary callback did not complete" end
  else H.hh_learning_load {path=checkpoint,recorder=NONE,methods=[filter]}))
val _ = ensure "public load outcome/active population"
  (case loaded of H.LearningLoaded {observations,active,inactive} =>
      learned andalso observations=n andalso active=n andalso inactive=0
    | H.LearningSkipped => not learned
    | _ => false)

fun select goal = H.select_current goal requests
fun ranking selection = let
  val names = case H.selection_rankings selection of [(m,_,ns)] =>
      (ensure "returned method" (m=filter); ns)
    | _ => raise Fail "exactly one requested method required"
  val _ = H.selection_check selection
  val _ = H.selection_resolve selection names
in names end
fun common event = [("event",quote event),("epoch",quote epoch),
  ("row",quote row),("method",quote method),("state",quote state),
  ("rotation",Int.toString rotation),("n","128")]
val (first_id,first_goal) = hd ordered
val _ = hhRestoreCoarse.scope := "first"
val (first,rank_seconds) = timed (fn () =>
  hhRestoreCoarse.leg "public-ranking" (fn () => ranking (select first_goal)))
val post_seconds = elapsed post_clock
val imports_first = TheoryReader.benchmark_imports ()
val _ = ensure "theory import accounting" (#calls imports_first > preloaded_calls)
(* Preserve pre-process work and subtract only the masked ordinary union.
   This diagnostic subtotal is independent of the full post-flush clock. *)
val ordinary_snapshot = QUse.benchmark_snapshot ()
val excluded_seconds = Time.toReal (#excluded ordinary_snapshot)
val driver_charged_seconds =
  preloaded_seconds + setup_seconds + imports_seconds -
  excluded_seconds + post_seconds
val _ = emit (common "public-first" @ [
  ("goal",quote first_id),("active_expected",Int.toString n),
  ("load_result",quote (if learned then "loaded" else "skipped")),
  ("setup_seconds",number setup_seconds),
  ("imports_seconds",number imports_seconds),
  ("preloaded_seconds",number preloaded_seconds),
  ("preloaded_calls",Int.toString preloaded_calls),
  ("import_charge_seconds",number (imports_seconds - excluded_seconds)),
  ("import_calls",Int.toString (#calls imports_first)),
  ("preimport_captures",IntInf.toString captures_preimport),
  ("restore_seconds",number restore_seconds),
  ("rank_seconds",number rank_seconds),("post_seconds",number post_seconds),
  ("driver_charged_seconds",number driver_charged_seconds),
  ("ranking",array quote first)])

(* Sample only after the complete first ranking has been flushed. *)
val cold_snapshot = QUse.benchmark_snapshot ()
val _ = ensure "nonquiescent/broken cold accounting" (#valid cold_snapshot)
val clock_fields = [
  ("domain",quote "linux-clock-monotonic-polyml-foreign-v1"),
  ("elapsed_seconds",number (Time.toReal (#elapsed cold_snapshot))),
  ("excluded_seconds",number (Time.toReal (#excluded cold_snapshot))),
  ("ordinary_seconds",number (Time.toReal (#ordinary cold_snapshot))),
  ("ordinary_begins",Int.toString (#begins cold_snapshot)),
  ("ordinary_ends",Int.toString (#ends cold_snapshot)),
  ("charge_begins",Int.toString (#charge_begins cold_snapshot)),
  ("charge_ends",Int.toString (#charge_ends cold_snapshot)),
  ("active",Int.toString (#active cold_snapshot)),
  ("threads_total",Int.toString (#threads cold_snapshot)),
  ("signal_wait_threads",Int.toString (#signals cold_snapshot)),
  ("main_thread",Bool.toString (#main cold_snapshot)),
  ("pools_empty",Bool.toString (#pools cold_snapshot)),
  ("valid",Bool.toString (#valid cold_snapshot))]
val _ = emit (common "cold-clock" @ [("clock","{" ^
  String.concatWith "," (map (fn (key,value) =>
    quote key ^ ":" ^ value) clock_fields) ^ "}")])

(* Exactly 20 complete rounds, in the same cyclic ORIGINAL goal order.
   Each observation is ONE actual public call. No unmeasured rank, preliminary
   batch, per-goal setup, result cache, or division of a batch clock. *)
val warm_ordinal = ref 0
fun warm round (id,goal) = let
  val _ = hhRestoreCoarse.scope := "warm/" ^ Int.toString (!warm_ordinal)
  val _ = warm_ordinal := !warm_ordinal + 1
  val (result,seconds) = timed (fn () => hhRestoreCoarse.leg "public-ranking"
    (fn () => ranking (select goal)))
  in emit (common "warm" @ [("round",Int.toString round),
    ("goal",quote id),("seconds",number seconds),
    ("ranking",array quote result)]) end
val qualifying = OS.Process.getEnv "HHREF_QUALIFY" = SOME "1"
val _ = if qualifying then app (warm 0) (tl ordered)
  else app (fn round => app (warm round) ordered)
       (List.tabulate (20,fn i => i))

val _ = hhRestoreCoarse.emit ()

(* Exact semantic diagnostics ONLY AFTER all timed calls. Ordinary selectors
   must not be made learning-dependent by their audit. The full learned
   snapshot is compared externally to an independent qualified fixture; active
   size or a digest alone is not an exact-state oracle. No save/update/reset
   pollutes this ranking trial; those use the retained lifecycle harness. *)
fun frame s = Int.toString (size s) ^ ":" ^ s
fun sequence f xs = frame (String.concat (map (frame o f) xs))
fun int n = frame (Int.toString n)
fun sparse xs = sequence (fn (k,v) => int k ^ int v) xs
fun snapshot current = let
  val u = D.usage current
  val df = D.document_counts current
  fun premise (name,{total,frequencies}) =
    frame name ^ int total ^ sparse frequencies
  fun observation {document,premises,effective,active} =
    frame document ^ sequence frame premises ^ sequence frame effective ^
    (if active then "1" else "0")
  in sequence int [#observations u,#documents u,#active u,
       #incidences u,#payload_bytes u] ^
     int (#total df) ^ sparse (#frequencies df) ^
     sequence premise (D.premise_counts current) ^
     sequence observation (D.observation_entries current) end
(* Bound escaping allocation for the full M snapshot (over 250 MB).
   Identical JSON bytes, emitted only AFTER all measured public calls. *)
fun emit_snapshot current = let
  val text = snapshot current
  fun chunks offset = if offset = size text then () else let
    val count = Int.min (65536,size text - offset)
    val encoded = quote (String.substring (text,offset,count))
    val _ = TextIO.output (TextIO.stdOut,
      String.substring (encoded,1,size encoded - 2))
    in chunks (offset + count) end
  val fields = common "learned-state"
  val _ = TextIO.output (TextIO.stdOut,"HHREF {" ^
    String.concatWith "," (map (fn (k,v) => quote k ^ ":" ^ v) fields) ^
    ",\"snapshot\":\"")
  val _ = chunks 0
  in TextIO.output (TextIO.stdOut,"\"}\n");
     TextIO.flushOut TextIO.stdOut end
val _ = if learned then let
    val current = H.hh_learning_state ()
    val usage = D.usage current
    val _ = ensure "complete retained state/population"
      (#observations usage=n andalso #active usage=n)
  in emit_snapshot current end
  else ensure "ordinary selector performed learned capture"
    (captures_before=0 andalso hhNBData.capture_count ()=0)
val imports_end = TheoryReader.benchmark_imports ()
val _ = ensure "ranking imported theory data"
  (#calls imports_end = #calls imports_first andalso
   Time.compare (#elapsed imports_end,#elapsed imports_first)=EQUAL)
(* One untimed qualification arm independently exports the complete current
   direct-kNN view for exact reference comparison. Timed trials never do this. *)
fun audit_candidate path = let
  val ((weights,rows),resolve,fresh) = hhDirectKnn.capture ()
  val output = TextIO.openOut path
  fun realnum x = if Real.isFinite x then
      String.translate (fn #"~" => "-" | c => str c) (Real.toString x)
    else raise Fail "nonfinite TFIDF weight"
  fun put fields = TextIO.output (output,"{" ^ String.concatWith ","
    (map (fn (k,v) => quote k ^ ":" ^ v) fields) ^ "}\n")
  val _ = put [("kind",quote "context"),
    ("weights",array (fn (f,w) => array I [Int.toString f,realnum w])
      (Redblackmap.listItems weights))]
  val _ = app (fn (name,features) => put [("kind",quote "candidate"),
    ("name",quote name),("features",array Int.toString features),
    ("dependencies_intact",Bool.toString
      (if String.isPrefix (mlThmData.namespace_tag ^ "Theory.") name
       then false else #1 (mlThmData.intactdep_of_thm
         (#2 (valOf (mlThmData.thm_of_name name)))))),
    ("dependencies",array quote (mlThmData.validdep_of_thmid name))]) rows
  val _ = TextIO.closeOut output
  val _ = fresh ()
  val _ = resolve []
  in () end
val _ = if qualifying andalso method="knn" andalso state="E"
  then audit_candidate (absolute "HHREF_CANDIDATE_AUDIT") else ()
val _ = emit (common "complete" @ [("warm_calls",if qualifying then "7"
    else "160"),
  ("cold_calls","1"),("nb_captures",IntInf.toString (hhNBData.capture_count ())),
  ("final_import_calls",Int.toString (#calls imports_end)),
  ("final_import_seconds",number (Time.toReal (#elapsed imports_end)))])
in () end
end

(* Generate all four fixed TASK10 prefixes using the actual authority and
   codec. Each snapshot is explicitly validated and durably published. *)
structure Task18StateProducer = struct
open HolKernel boolLib aiLib
structure D = hhLearnDelta
structure IO = hhDeltaIO
structure B = hhStartupBenchBridge
fun main () = let
val _ = QUse.benchmark_begin ();
val _ = if holyHammer.hh_learning_begin () then () else
  raise Fail ("learning bootstrap: " ^
    valOf (holyHammer.hh_learning_start_error ()));
val _ = hhAuthority.run "open boolTheory;";
val _ = hhAuthority.run
  ("load \"hhStartupBenchBridge\"; " ^
   "load \"hhPostColdOrdinary\";");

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
val _ = hhPostColdOrdinary.configure theories
val _ = List.app (fn name =>
  hhAuthority.run ("hhPostColdOrdinary.load \"" ^ name ^ "Theory\";"))
  theories
val _ = hhPostColdOrdinary.finish ()
val theory_time = Timer.checkRealTimer start
val _ = print_time "loaded_theories" theory_time
val bootclock = Timer.startRealTimer ()
val _ = hhAuthority.run "Theory.new_theory \"ReferenceContext\";"
val recorder = case holyHammer.hh_learning_recorder () of SOME r => r
  | NONE => raise Fail "unavailable observed recorder"
val _ = print_time "bootstrap_observe" (Timer.checkRealTimer bootclock)
fun fetch name = #2 (valOf (mlThmData.thm_of_name name))
val output_dir = env "HH18_STATE_DIR"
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
      fun save_prefix label state = let
        val path = OS.Path.concat (output_dir,label ^ ".delta")
        fun diagnostic action = (action () handle _ => ())
        fun report_codec phase why = diagnostic (fn () =>
          print ("CODEC_FAILURE\t" ^ label ^ "\t" ^ phase ^ "\t" ^
            General.exnMessage (D.CodecFailure why) ^ "\n"))
        val wire = D.encode_snapshot token state
          handle D.CodecFailure why =>
            (report_codec "encode" why; raise D.CodecFailure why)
        fun cause why = case why of IO.Io s => "Io:" ^ s
          | IO.Format s => "Format:" ^ s
          | IO.Unsupported s => "Unsupported:" ^ s
          | IO.Limit s => "Limit:" ^ s
          | IO.Interrupted => "Interrupted"
        fun optional show NONE = "NONE"
          | optional show (SOME value) = "SOME:" ^ show value
        fun report_save result
            ({stage,cause=why,owned_temporary,cleanup_error}:IO.error) =
          diagnostic (fn () => print
            ("SAVE_FAILURE\t" ^ label ^ "\tresult=" ^ result ^
             "\tstage=" ^ stage ^ "\tcause=" ^ cause why ^
             "\ttemporary=" ^ optional (fn s => s) owned_temporary ^
             "\tcleanup=" ^ optional cause cleanup_error ^ "\n"))
        fun retain_rejected () = if label<>"M" then () else diagnostic
          (fn () => let
            val artifact=OS.Path.concat(output_dir,"M.rejected-wire")
            val owned=ref (NONE : BinIO.outstream option)
            fun close () = case !owned of NONE => () | SOME output =>
              (owned := NONE; BinIO.closeOut output)
            fun write () = let
              val _ = if size wire<=IO.wire_limit then () else
                raise Fail "rejected wire exceeds existing wire limit"
              val output=BinIO.openOut artifact
              val _ = owned := SOME output
              fun loop offset = if offset=size wire then () else let
                val count=Int.min(65536,size wire-offset)
                val bytes=Byte.stringToBytes
                  (String.substring(wire,offset,count))
              in BinIO.output(output,bytes); loop (offset+count) end
              val _ = loop 0
            in close () end
            val first=(write (); NONE) handle error => SOME error
            val cleanup=(close (); NONE) handle error => SOME error
            val failure=case first of SOME error => SOME error
              | NONE => cleanup
          in case failure of NONE => print
               ("REJECTED_WIRE\t" ^ label ^ "\t" ^ artifact ^ "\t" ^
                Int.toString(size wire) ^ "\n")
             | SOME error => print
               ("REJECTED_WIRE_FAILURE\t" ^ label ^ "\t" ^
                General.exnMessage error ^ "\n") end)
        fun validate bytes = ((ignore (D.decode_snapshot
          {context=context,authority=token} bytes); NONE)
          handle Interrupt => raise Interrupt
               | D.CodecFailure why =>
                   (report_codec "decode" why;
                    SOME (IO.Format "invalid snapshot")))
        val saved = IO.save {path=path,bytes=wire,validate=validate}
        val _ = case saved of IO.Saved {bytes} =>
            if bytes = size wire then () else raise Fail "save size"
          | IO.NotPublished detail =>
              (report_save "NotPublished" detail; retain_rejected ();
               raise Fail ("checkpoint save failed: " ^ label))
          | IO.PublishedUncertain detail =>
              (report_save "PublishedUncertain" detail; retain_rejected ();
               raise Fail ("checkpoint save failed: " ^ label))
        val usage = D.usage state
      in print ("CHECKPOINT\t" ^ label ^ "\t" ^
           Int.toString (#observations usage) ^ "\t" ^
           Int.toString (size wire) ^ "\n") end
      fun checkpoint i state = case i of
          0 => save_prefix "E" state
        | 1024 => save_prefix "R" state
        | 4096 => save_prefix "G" state
        | 8192 => save_prefix "M" state
        | _ => ()
      fun loop i state = let val _ = checkpoint i state in
        if i=8192 then state else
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
      end
      val (result,elapsed) = timed (fn () => loop 0 (D.empty public_context))
      val _ = TextIO.closeIn input
      val _ = B.build_time := elapsed
    in result end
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
val _ = if mode = "write" then () else raise Fail "unknown mode"
in () end
end

structure Task18ValidateSave = struct
structure H = holyHammer
structure IO = hhDeltaIO
structure B = hhStartupBenchBridge
fun report action = (action () handle _ => ())
fun cause why = case why of IO.Io s => "Io:" ^ s
  | IO.Format s => "Format:" ^ s
  | IO.Unsupported s => "Unsupported:" ^ s
  | IO.Limit s => "Limit:" ^ s
  | IO.Interrupted => "Interrupted"
fun optional show NONE = "NONE"
  | optional show (SOME value) = "SOME:" ^ show value
fun failed result
    ({stage,cause=why,owned_temporary,cleanup_error}:IO.error) =
  report (fn () => print ("PUBLIC_SAVE\tresult=" ^ result ^
    "\tstage=" ^ stage ^ "\tcause=" ^ cause why ^
    "\ttemporary=" ^ optional (fn s => s) owned_temporary ^
    "\tcleanup=" ^ optional cause cleanup_error ^ "\n"))
fun main () = let
  val candidate=Exn.capture Task18RefreshCandidate.main ()
  val _ = case candidate of Exn.Res () => () | Exn.Exn error =>
    (report (fn () =>
       (case !B.result of SOME (H.LearningLoadError why) =>
          print ("FUNCTIONAL_LOAD_FAILURE\t" ^ why ^ "\n")
        | _ => ();
        print ("FUNCTIONAL_CANDIDATE_FAILURE\t" ^
          General.exnMessage error ^ "\n")));
     Exn.reraise error)
  val recorder=case H.hh_learning_recorder () of SOME value => value
    | NONE => raise Fail "functional save recorder unavailable"
  val path=case OS.Process.getEnv "HHREF_SAVE" of SOME value =>
      if OS.Path.isAbsolute value then value else
        raise Fail "functional save path must be absolute"
    | NONE => raise Fail "HHREF_SAVE required"
  val result=ref (NONE : IO.save_result option)
  val _ = B.action := (fn () => result := SOME
    (H.hh_learning_save {path=path,recorder=SOME recorder}))
  val _ = hhAuthority.run "val _ = hhStartupBenchBridge.request ();"
  val _ = if !B.accepted then () else
    raise Fail "functional save boundary rejected"
in case !result of SOME (IO.Saved {bytes}) =>
      print ("PUBLIC_SAVE\tresult=Saved\tbytes=" ^ Int.toString bytes ^
        "\tpath=" ^ path ^ "\n")
  | SOME (IO.NotPublished detail) =>
      (failed "NotPublished" detail; raise Fail "functional save failed")
  | SOME (IO.PublishedUncertain detail) =>
      (failed "PublishedUncertain" detail;
       raise Fail "functional save publication uncertain")
  | NONE => raise Fail "functional save callback did not complete"
end
end

structure Task18ScreenEntry = struct
  fun ready 0 = raise Fail "runtime readiness timeout"
    | ready remaining =
        if QUse.benchmark_can_export () then ()
        else (OS.Process.sleep (Time.fromMilliseconds 1); ready (remaining-1))
  fun dispatch () = case OS.Process.getEnv "HH18_SCREEN_ROLE" of
      SOME "producer" => Task18StateProducer.main ()
    | SOME "candidate" => Task18RefreshCandidate.main ()
    | SOME "validate-save" => Task18ValidateSave.main ()
    | _ => raise Fail "explicit screen role required"
  fun main () = (ready 1000; dispatch ()) handle error =>
    (TextIO.output (TextIO.stdErr,
       "HH18_SCREEN_EXCEPTION " ^ General.exnMessage error ^ "\n");
     TextIO.flushOut TextIO.stdErr;
     OS.Process.exit OS.Process.failure)
end
(* Match ordinary interactive startup before the trusted build checkpoint.
   BUILDHEAP itself intentionally leaves the current segment uninitialised. *)
val _ = Thm.setCT "scratch"
val screen_preload = TheoryReader.benchmark_imports ()
val _ = print ("HH18_SCREEN_PRELOAD " ^ Int.toString (#calls screen_preload) ^
  " " ^ IntInf.toString (Time.toNanoseconds (#elapsed screen_preload)) ^ "\n")
val _ = if QUse.benchmark_can_export () then ()
        else raise Fail "nonquiescent role image"
