structure hhLearnBaseCommand :> hhLearnBaseCommand =
struct

open HolKernel

datatype coverage = Full | Partial

type request =
  {manifest : string option,
   theories : string list,
   output_root : string option,
   resume : bool,
   coverage : coverage option}

type result =
  {generation : hhLearnBase.generation,
   inventory : string,
   output_root : string,
   theories : string list,
   coverage : coverage}

exception Usage of string

fun usage () =
  "usage: hammer-learn-base [options]\n" ^
  "\n" ^
  "  --manifest PATH       read a built theory inventory\n" ^
  "  --theory NAME         generate one selected theory (repeatable)\n" ^
  "  --output-root PATH    write canonical base data below PATH\n" ^
  "  --resume              reuse validated artifacts already at PATH\n" ^
  "  --coverage full|partial  label the resulting inventory\n" ^
  "  --help                print this help\n"

fun take_argument name _ rest =
  case rest of
      value :: remaining =>
        if value = "" orelse String.isPrefix "-" value then
          raise Usage (name ^ " requires a non-option argument")
        else (value, remaining)
    | [] => raise Usage (name ^ " requires an argument")

fun split_equals prefix text =
  if String.isPrefix prefix text then
    SOME (String.extract (text, String.size prefix, NONE))
  else NONE

fun parse args =
  let
    fun loop [] state = state
      | loop (arg :: rest)
          ({manifest, theories, output_root, resume, coverage} : request) =
          if arg = "--help" orelse arg = "-h" then
            raise Usage "help"
          else if arg = "--resume" then
            loop rest {manifest = manifest, theories = theories,
                       output_root = output_root, resume = true,
                       coverage = coverage}
          else if arg = "--manifest" then
            let val (value, remaining) = take_argument "--manifest" arg rest
            in loop remaining {manifest = SOME value, theories = theories,
                 output_root = output_root, resume = resume,
                 coverage = coverage} end
          else if arg = "--output-root" then
            let val (value, remaining) = take_argument "--output-root" arg rest
            in loop remaining {manifest = manifest, theories = theories,
                 output_root = SOME value, resume = resume,
                 coverage = coverage} end
          else if arg = "--theory" then
            let val (value, remaining) = take_argument "--theory" arg rest
            in if value = "" then raise Usage "--theory cannot be empty"
               else loop remaining {manifest = manifest,
                 theories = theories @ [value], output_root = output_root,
                 resume = resume, coverage = coverage} end
          else if arg = "--coverage" then
            let val (value, remaining) = take_argument "--coverage" arg rest
                val value' = case value of
                    "full" => Full
                  | "partial" => Partial
                  | _ => raise Usage "--coverage expects full or partial"
            in loop remaining {manifest = manifest, theories = theories,
                 output_root = output_root, resume = resume,
                 coverage = SOME value'} end
          else
            case (split_equals "--manifest=" arg,
                  split_equals "--output-root=" arg,
                  split_equals "--theory=" arg,
                  split_equals "--coverage=" arg) of
                (SOME value, _, _, _) =>
                  if value = "" orelse String.isPrefix "-" value then
                    raise Usage "--manifest requires a non-option argument"
                  else loop rest {manifest = SOME value, theories = theories,
                    output_root = output_root, resume = resume,
                    coverage = coverage}
              | (_, SOME value, _, _) =>
                  if value = "" orelse String.isPrefix "-" value then
                    raise Usage "--output-root requires a non-option argument"
                  else loop rest {manifest = manifest, theories = theories,
                    output_root = SOME value, resume = resume,
                    coverage = coverage}
              | (_, _, SOME value, _) =>
                  if value = "" orelse String.isPrefix "-" value then
                    raise Usage "--theory requires a non-option argument"
                  else loop rest {manifest = manifest,
                    theories = theories @ [value], output_root = output_root,
                    resume = resume, coverage = coverage}
              | (_, _, _, SOME value) =>
                  let val value' = case value of
                      "full" => Full
                    | "partial" => Partial
                    | _ => raise Usage "--coverage expects full or partial"
                  in loop rest {manifest = manifest, theories = theories,
                       output_root = output_root, resume = resume,
                       coverage = SOME value'} end
              | _ => raise Usage ("unknown option " ^ arg)
    val initial : request =
      {manifest = NONE, theories = [], output_root = NONE,
       resume = false, coverage = NONE}
  in
    loop args initial
  end

fun absolute path =
  OS.FileSys.fullPath path handle OS.SysErr _ =>
    if OS.Path.isAbsolute path then OS.Path.mkCanonical path
    else OS.Path.mkCanonical (OS.Path.concat (OS.FileSys.getDir (), path))

fun holdir () = Globals.HOLDIR

fun default_output_root () =
  OS.Path.concat (OS.Path.concat (holdir (), "src"),
                  OS.Path.concat ("holyhammer", "basedata"))

fun default_inventory (root : string) =
  hhTheoryInventory.build_manifest
    {root = root, resolutions = [], exclusions = []}

fun names_of ({entries, ...} : hhTheoryInventory.manifest) =
  map #name entries

fun unique_names names =
  Binaryset.listItems
    (Binaryset.addList (Binaryset.empty String.compare, names))

fun status_error name status =
  case status of
      hhTheoryInventory.Certified => NONE
    | hhTheoryInventory.Unverified =>
        SOME (name ^ " is not certified by the built inventory")
    | hhTheoryInventory.Rejected reason =>
        SOME (name ^ " is rejected by the built inventory: " ^ reason)

fun with_coverage
    (manifest as
      ({coverage = {partial, ...}, ...} : hhTheoryInventory.manifest)) NONE =
      (manifest, if partial then Partial else Full)
  | with_coverage
      ({entries, coverage = {srcfiles, dat_theories, certified, excluded,
                             partial}} : hhTheoryInventory.manifest)
      (SOME Full) =
      if partial then raise Usage
        "full coverage requested but the built inventory is partial"
      else
        ({entries = entries,
          coverage = {srcfiles = srcfiles, dat_theories = dat_theories,
                      certified = certified, excluded = excluded,
                      partial = false}}, Full)
  | with_coverage
      ({entries, coverage = {srcfiles, dat_theories, certified, excluded,
                             ...}} : hhTheoryInventory.manifest)
      (SOME Partial) =
      ({entries = entries,
        coverage = {srcfiles = srcfiles, dat_theories = dat_theories,
                    certified = certified, excluded = excluded,
                    partial = true}}, Partial)

fun present path =
  (ignore (OS.FileSys.modTime path); true)
  handle OS.SysErr (_, SOME code) =>
    if OS.errorName code = "ENOENT" then false else raise OS.SysErr
      ("checking " ^ path, SOME code)

fun write_inventory path inventory =
  if present path then
    let
      val input = TextIO.openIn path
      val old = TextIO.inputAll input before TextIO.closeIn input
    in
      if old = hhTheoryInventory.encode_manifest inventory then ()
      else hhTheoryInventory.write_manifest path inventory
    end
  else hhTheoryInventory.write_manifest path inventory

fun combine_generation generations =
  let
    fun add ({statuses, complete, canonical_extractions, integer_metrics},
             (all_statuses, all_complete, all_extractions, all_metrics)) =
      (all_statuses @ statuses, all_complete andalso complete,
       all_extractions + canonical_extractions,
       hhLearnCache.add_metrics all_metrics integer_metrics)
    val (statuses, complete, extractions, metrics) =
      foldl add ([], true, 0, hhLearnCache.empty_metrics) generations
  in
    {statuses = statuses, complete = complete,
     canonical_extractions = extractions, integer_metrics = metrics}
  end

fun json_entry ({theory, revision, schema, extractor, content, file,
                 rows} : hhLearnBase.manifest_entry) = JSON.OBJECT
  [("theory", JSON.STRING theory), ("revision", JSON.STRING revision),
   ("schema", JSON.INT (IntInf.fromInt schema)),
   ("extractor", JSON.STRING extractor),
   ("content", JSON.STRING content), ("file", JSON.STRING file),
   ("rows", JSON.INT (IntInf.fromInt rows))]

fun json_rebuild_reason hhLearnCache.Missing =
      JSON.OBJECT [("kind", JSON.STRING "missing")]
  | json_rebuild_reason (hhLearnCache.Rejected reason) =
      JSON.OBJECT [("kind", JSON.STRING "rejected"),
                   ("reason", JSON.STRING reason)]

fun json_metrics ({conversions, cache_hits, bytes_read, bytes_written,
                   rebuilds} : hhLearnCache.metrics) = JSON.OBJECT
  [("conversions", JSON.INT (IntInf.fromInt conversions)),
   ("cache_hits", JSON.INT (IntInf.fromInt cache_hits)),
   ("bytes_read", JSON.INT bytes_read),
   ("bytes_written", JSON.INT bytes_written),
   ("rebuilds", JSON.ARRAY (map (fn (path, reason) => JSON.OBJECT
      [("path", JSON.STRING path),
       ("reason", json_rebuild_reason reason)]) rebuilds))]

fun json_status (hhLearnBase.Generated entry) = JSON.OBJECT
      [("kind", JSON.STRING "generated"), ("entry", json_entry entry)]
  | json_status (hhLearnBase.Resumed entry) = JSON.OBJECT
      [("kind", JSON.STRING "resumed"), ("entry", json_entry entry)]
  | json_status (hhLearnBase.Failed {theory, reason}) = JSON.OBJECT
      [("kind", JSON.STRING "failed"), ("theory", JSON.STRING theory),
       ("reason", JSON.STRING reason)]

fun encode_generation
    ({statuses, complete, canonical_extractions, integer_metrics} :
       hhLearnBase.generation) =
  JSONPrinter.valueToString (JSON.OBJECT
    [("schema", JSON.STRING "hh-learn-base-worker-v1"),
     ("statuses", JSON.ARRAY (map json_status statuses)),
     ("complete", JSON.BOOL complete),
     ("canonical_extractions",
      JSON.INT (IntInf.fromInt canonical_extractions)),
     ("integer_metrics", json_metrics integer_metrics)])

fun field value name = JSONUtil.lookupField value name
fun string_field value name = JSONUtil.asString (field value name)
fun int_field value name = JSONUtil.asInt (field value name)

fun parse_entry value : hhLearnBase.manifest_entry =
  {theory = string_field value "theory",
   revision = string_field value "revision",
   schema = int_field value "schema",
   extractor = string_field value "extractor",
   content = string_field value "content",
   file = string_field value "file",
   rows = int_field value "rows"}

fun parse_rebuild_reason value =
  case string_field value "kind" of
      "missing" => hhLearnCache.Missing
    | "rejected" => hhLearnCache.Rejected (string_field value "reason")
    | kind => raise Fail ("unknown worker rebuild reason " ^ kind)

fun parse_metrics value : hhLearnCache.metrics =
  {conversions = int_field value "conversions",
   cache_hits = int_field value "cache_hits",
   bytes_read = JSONUtil.asIntInf (field value "bytes_read"),
   bytes_written = JSONUtil.asIntInf (field value "bytes_written"),
   rebuilds = JSONUtil.arrayMap (fn item =>
      (string_field item "path",
       parse_rebuild_reason (field item "reason")))
      (field value "rebuilds")}

fun parse_status value =
  case string_field value "kind" of
      "generated" => hhLearnBase.Generated
        (parse_entry (field value "entry"))
    | "resumed" => hhLearnBase.Resumed (parse_entry (field value "entry"))
    | "failed" => hhLearnBase.Failed
        {theory = string_field value "theory",
         reason = string_field value "reason"}
    | kind => raise Fail ("unknown worker status " ^ kind)

fun decode_generation path : hhLearnBase.generation =
  let
    val value = JSONParser.parseFile path
    val schema = string_field value "schema"
    val _ = if schema = "hh-learn-base-worker-v1" then () else
      raise Fail ("unsupported worker result schema " ^ schema)
  in
    {statuses = JSONUtil.arrayMap parse_status (field value "statuses"),
     complete = JSONUtil.asBool (field value "complete"),
     canonical_extractions = int_field value "canonical_extractions",
     integer_metrics = parse_metrics (field value "integer_metrics")}
  end

fun status_theory (hhLearnBase.Generated entry) = #theory entry
  | status_theory (hhLearnBase.Resumed entry) = #theory entry
  | status_theory (hhLearnBase.Failed {theory, ...}) = theory

fun base_entry_equal
    (left : hhLearnBase.manifest_entry,
     right : hhLearnBase.manifest_entry) =
  #theory left = #theory right andalso
  #revision left = #revision right andalso
  #schema left = #schema right andalso
  #extractor left = #extractor right andalso
  #content left = #content right andalso
  #file left = #file right andalso #rows left = #rows right

fun path_within root path =
  let
    val root_parts = OS.Path.fromString (OS.FileSys.fullPath root)
    val path_parts = OS.Path.fromString (OS.FileSys.fullPath path)
    fun prefix [] _ = true
      | prefix _ [] = false
      | prefix (left :: lefts) (right :: rights) =
          left = right andalso prefix lefts rights
  in
    #isAbs root_parts = #isAbs path_parts andalso
    #vol root_parts = #vol path_parts andalso
    prefix (#arcs root_parts) (#arcs path_parts)
  end

fun validate_success_entry selected output_root entry =
  let
    val theory = #name (selected : hhTheoryInventory.entry)
    val expected_directory = OS.Path.concat (theory, #hash selected)
    val {dir, file} = OS.Path.splitDirFile (#file entry)
    val relative = not (OS.Path.isAbsolute (#file entry)) andalso file <> ""
      andalso OS.Path.mkCanonical (#file entry) = #file entry
      andalso OS.Path.mkCanonical dir = expected_directory
    val _ = if relative then () else raise Fail
      ("learning-base worker returned an invalid artifact path for " ^ theory)
    val _ = if #theory entry = theory andalso
      #revision entry = #hash selected andalso
      #schema entry = hhLearnBase.artifact_schema
      then () else raise Fail
        ("learning-base worker returned incompatible artifact identity for " ^
         theory)
    val manifest_path = OS.Path.concat (output_root, "manifest")
    val manifest = hhLearnBase.read_manifest manifest_path
    val _ = if List.exists (fn item => base_entry_equal (item, entry)) manifest
      then () else raise Fail
        ("learning-base worker artifact is absent from the manifest for " ^
         theory)
    val artifact_path = OS.Path.concat (output_root, #file entry)
    val _ = if path_within output_root artifact_path then () else raise Fail
      ("learning-base worker artifact escapes the output root for " ^ theory)
    val artifact = hhLearnBase.read_artifact artifact_path
    val identity = hhLearnBase.artifact_theory artifact = #theory entry andalso
      hhLearnBase.artifact_revision artifact = #revision entry andalso
      hhLearnBase.artifact_extractor artifact = #extractor entry andalso
      hhLearnBase.artifact_digest artifact = #content entry andalso
      length (hhLearnBase.artifact_evidence artifact) = #rows entry
    val _ = if identity then () else raise Fail
      ("learning-base worker artifact does not match its manifest for " ^
       theory)
  in
    ()
  end

fun validate_worker_generation {selected, output_root}
    (generation as
      {statuses, complete, canonical_extractions,
       integer_metrics = {conversions, cache_hits, bytes_read, bytes_written,
                          ...}} : hhLearnBase.generation) =
  let
    val theory = #name (selected : hhTheoryInventory.entry)
    val counters_valid = canonical_extractions >= 0 andalso
      conversions >= 0 andalso cache_hits >= 0 andalso bytes_read >= 0 andalso
      bytes_written >= 0
    val _ = if counters_valid then () else raise Fail
      ("learning-base worker returned a negative counter for " ^ theory)
    fun validate_status status =
      let
        val _ = if status_theory status = theory then () else raise Fail
          ("learning-base worker returned a result for " ^
           status_theory status ^ " while processing " ^ theory)
        val expected_complete = case status of
            hhLearnBase.Failed _ => false
          | _ => true
        val extraction_valid = case status of
            hhLearnBase.Generated _ => canonical_extractions = 1
          | hhLearnBase.Resumed _ => canonical_extractions = 0
          | hhLearnBase.Failed _ => canonical_extractions <= 1
        val _ = if complete = expected_complete andalso extraction_valid
          then () else raise Fail
            ("learning-base worker returned inconsistent status " ^
             "counters for " ^ theory)
        val _ = case status of
            hhLearnBase.Generated entry =>
              validate_success_entry selected output_root entry
          | hhLearnBase.Resumed entry =>
              validate_success_entry selected output_root entry
          | hhLearnBase.Failed _ => ()
      in
        generation
      end
  in
    case statuses of
        [status] => validate_status status
      | _ => raise Fail
          ("learning-base worker returned an invalid status count for " ^
           theory)
  end

fun write_text path text =
  let
    val output = TextIO.openOut path
    val result = Exn.capture (fn () => TextIO.output (output, text)) ()
    val closed = Exn.capture TextIO.closeOut output
  in
    case (result, closed) of
        (Exn.Res (), Exn.Res ()) => ()
      | (Exn.Exn error, _) => Exn.reraise error
      | (_, Exn.Exn error) => Exn.reraise error
  end

val worker_tag = "--hh-learn-base-worker-v1"

fun worker_arguments args =
  case args of
      ["--inventory", inventory, "--output-root", output_root,
       "--theory", theory, "--result", result] =>
        if List.all OS.Path.isAbsolute [inventory, output_root, result]
           andalso theory <> "" andalso not (String.isPrefix "-" theory)
        then {inventory = inventory, output_root = output_root,
              theory = theory, result = result}
        else raise Usage "invalid internal worker arguments"
    | _ => raise Usage "invalid internal worker arguments"

fun generate_one inventory output_root name =
  let
    val _ = hhTheoryInventory.load_selected inventory name
  in
    hhLearnBase.generate
      {context = Context.snapshot (), theories = [name], output_root =
       output_root}
  end

fun worker_main args =
  let
    val {inventory, output_root, theory, result} = worker_arguments args
    val frozen = hhTheoryInventory.read_manifest inventory
    val entry = hhTheoryInventory.entry_named frozen theory
    val _ = case #loadability entry of
        hhTheoryInventory.Certified => ()
      | _ => raise Fail ("worker theory is not certified: " ^ theory)
    val generation = generate_one frozen output_root theory
  in
    write_text result (encode_generation generation)
  end

fun run_worker executable inventory output_root selected =
  let
    val theory = #name (selected : hhTheoryInventory.entry)
    val result = absolute (OS.FileSys.tmpName ())
    val diagnostic = result ^ ".hhlearn-worker.log"
    val application_arguments =
      [worker_tag, "--inventory", inventory, "--output-root", output_root,
       "--theory", theory, "--result", result]
    fun launch {argv, diagnostic} =
      Systeml.systeml_out {outfile = diagnostic} argv
    fun decode path = validate_worker_generation
      {selected = selected, output_root = output_root}
      (decode_generation path)
    fun emit text = TextIO.output (TextIO.stdErr, text)
    val outcome = Exn.capture (fn () => hhLearnBaseWorkerRetry.run
      {heap_override = OS.Process.getEnv "HOL4_HAMMER_LEARN_MAXHEAP",
       executable = executable,
       application_arguments = application_arguments,
       result_path = result,
       diagnostic_path = diagnostic,
       label = theory,
       launch = launch,
       decode = decode,
       emit = emit}) ()
  in
    case outcome of
        Exn.Res generation => generation
      | Exn.Exn (hhLearnBaseWorkerRetry.InvalidHeap message) =>
          raise Usage message
      | Exn.Exn (hhLearnBaseWorkerRetry.WorkerFailure message) =>
          raise Fail message
      | Exn.Exn error => Exn.reraise error
  end

fun run_workers inventory output_root entries =
  let
    val executable = OS.Path.concat
      (OS.Path.concat (OS.Path.concat (holdir (), "src"), "holyhammer"),
       "learn-base-process.exe")
    val _ = if OS.FileSys.access
      (executable, [OS.FileSys.A_READ, OS.FileSys.A_EXEC]) then () else
      raise Fail ("learning-base worker is not executable: " ^ executable)
  in
    map (run_worker executable inventory output_root) entries
  end

fun with_frozen_inventory inventory action =
  let
    val path = absolute (OS.FileSys.tmpName ())
    fun cleanup () = OS.FileSys.remove path handle OS.SysErr _ => ()
    val outcome = Exn.capture (fn () =>
      (write_text path (hhTheoryInventory.encode_manifest inventory);
       action path)) ()
    val _ = cleanup ()
  in
    Exn.release outcome
  end

fun execute
    ({manifest, theories, output_root, resume, coverage} : request) =
  let
    val root = holdir ()
    val output = absolute (case output_root of
        NONE => default_output_root () | SOME path => path)
    val inventory_path = OS.Path.concat (output, "inventory.json")
    val source_inventory = case manifest of
        NONE => default_inventory root
      | SOME path => hhTheoryInventory.read_manifest (absolute path)
    val requested = unique_names (case theories of
        [] => names_of source_inventory | values => values)
    val _ = if null requested then raise Usage
      "theory inventory contains no selectable theories" else ()
    val certified = hhTheoryInventory.certify_manifest
      {hol = OS.Path.concat (root, "bin/hol"),
       manifest = source_inventory, names = requested}
    val selected_entries = map
      (fn name => hhTheoryInventory.entry_named certified name) requested
    val _ = List.app (fn entry =>
      case status_error (#name entry) (#loadability entry) of
          NONE => () | SOME reason => raise Usage reason) selected_entries
    val (inventory, coverage') = with_coverage certified coverage
    val _ = if coverage' = Full andalso #partial (#coverage inventory) then
      raise Usage "full coverage inventory is marked partial" else ()
    val _ = hhPosixFS.ensure_directory output
    val base_manifest = OS.Path.concat (output, "manifest")
    val _ = if resume orelse not (present base_manifest) then ()
      else raise Usage ("output root already has generated data; " ^
        "pass --resume to continue")
    val _ = write_inventory inventory_path inventory
    val generations = with_frozen_inventory inventory
      (fn frozen => run_workers frozen output selected_entries)
    val generation = combine_generation generations
    val _ = List.app (fn status => case status of
        hhLearnBase.Failed {theory, reason} =>
          TextIO.output (TextIO.stdErr,
            "hammer-learn-base: " ^ theory ^ ": " ^ reason ^ "\n")
      | _ => ()) (#statuses generation)
  in
    {generation = generation, inventory = inventory_path,
     output_root = output, theories = requested, coverage = coverage'}
  end

fun print_help () = TextIO.output (TextIO.stdOut, usage ())

fun public_main args =
  let
    val request = parse args
    val result = execute request
    val {generation, output_root, theories, coverage, ...} = result
    val label = case coverage of Full => "full" | Partial => "partial"
    val _ = TextIO.output (TextIO.stdOut,
      "hammer-learn-base: " ^ label ^ " inventory, " ^
      Int.toString (length theories) ^ " theories, output " ^
      output_root ^ "\n")
    val _ = if #complete generation then () else
      raise Fail "one or more theories failed; output is partial"
  in
    ()
  end
  handle Usage "help" => print_help ()
       | Usage message =>
           (TextIO.output (TextIO.stdErr,
              "hammer-learn-base: " ^ message ^ "\n" ^ usage ());
            OS.Process.exit OS.Process.failure)
       | error =>
           (TextIO.output (TextIO.stdErr,
              "hammer-learn-base: " ^ General.exnMessage error ^ "\n");
            OS.Process.exit OS.Process.failure)

fun main args =
  case args of
      tag :: rest =>
        if tag = worker_tag then
          (worker_main rest
           handle error =>
             (TextIO.output (TextIO.stdErr,
                "hammer-learn-base worker: " ^
                General.exnMessage error ^ "\n");
              OS.Process.exit OS.Process.failure))
        else public_main args
    | [] => public_main []

end
