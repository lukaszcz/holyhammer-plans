(* Small min-heap bootstrap: the caller pins every stem/source and owns output.
   qquse is invoked by the observer; this code itself does not authenticate
   source bytes. The outer owner must verify the full callback trace. *)
fun task07_env name = case OS.Process.getEnv name of SOME x => x
  | NONE => raise Fail ("missing " ^ name)
fun task07_quote s = "\"" ^ String.translate (fn c => case c of
    #"\"" => "\\\"" | #"\\" => "\\\\" | #"\n" => "\\n"
  | #"\r" => "\\r" | #"\t" => "\\t"
  | _ => if Char.ord c < 32 then raise Fail "control character" else str c) s ^ "\""
fun task07_array xs = "[" ^ String.concatWith "," (map task07_quote xs) ^ "]"
fun task07_physical path = let
  val expanded = holpathdb.subst_pathvars path
  val actual = case HFS_NameMunge.HOLtoFS expanded of
      SOME {fullfile, ...} => fullfile | NONE => expanded
  in OS.FileSys.fullPath actual end
val task07_initial = Meta.loaded ()
val _ = if List.exists (fn name => List.exists (fn x => x = name) task07_initial)
  ["mlFeature", "mlThmData", "mlNearestNeighbor", "RunSelftest"] then
    raise Fail "reference module already in initial heap" else ()
val task07_trace_path = task07_env "TASK07_PRELOAD_TRACE"
val _ = if OS.FileSys.access (task07_trace_path, []) then
  raise Fail "preload trace exists" else ()
val task07_trace = TextIO.openOut task07_trace_path
fun task07_put text = (TextIO.output (task07_trace, text ^ "\n");
                       TextIO.flushOut task07_trace)
val _ = task07_put ("{\"kind\":\"initial\",\"modules\":" ^
                    task07_array task07_initial ^ "}")
fun task07_load (name, stem_key, source_key) = let
  val stem = task07_env stem_key
  val expected = task07_physical (stem ^ ".uo")
  val source = task07_physical (task07_env source_key)
  val _ = if OS.Path.isAbsolute stem then () else raise Fail "stem is not absolute"
  fun selected () = case Meta.findMod stem of NONE => raise Fail "preload descriptor missing"
    | SOME actual => if task07_physical actual = expected then ()
                     else raise Fail "preload descriptor differs"
  val _ = if List.exists (fn loaded => loaded = name) (Meta.loaded ()) then
    raise Fail ("module already loaded: " ^ name) else ()
  val _ = selected ()
  val seen = ref ([] : string list)
  fun observe path = (Meta.qquse path; seen := path :: !seen)
  val _ = Meta.loadPlan observe stem
  val _ = selected ()
  val paths = rev (!seen)
  val canonical = map task07_physical paths
  val _ = if List.exists (fn p => p = source) canonical then ()
          else raise Fail ("preload source missing: " ^ name)
  val _ = task07_put ("{\"kind\":\"module\",\"name\":" ^ task07_quote name ^
    ",\"sources\":" ^ task07_array paths ^
    ",\"canonical_sources\":" ^ task07_array canonical ^ "}")
  in () end
val _ = task07_load ("mlFeature", "TASK07_FEATURE_STEM", "TASK07_FEATURE_SOURCE")
val _ = task07_load ("mlThmData", "TASK07_THMDATA_STEM", "TASK07_THMDATA_SOURCE")
val _ = task07_load ("mlNearestNeighbor", "TASK07_KNN_STEM", "TASK07_KNN_SOURCE")
val _ = task07_put ("{\"kind\":\"before-selftest\",\"modules\":" ^
                    task07_array (Meta.loaded ()) ^ "}")
val _ = task07_load ("RunSelftest", "TASK07_SELFTEST_STEM", "TASK07_SELFTEST_SOURCE")
val _ = TextIO.closeOut task07_trace
