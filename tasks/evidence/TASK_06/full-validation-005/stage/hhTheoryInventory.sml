structure hhTheoryInventory :> hhTheoryInventory =
struct

datatype loadability = Certified | Unverified | Rejected of string
type parent = {name : string, hash : string}
type entry =
  {name : string, source : string option, object_stem : string,
   data : string, hash : string, parents : parent list,
   parent_closure : parent list, loadability : loadability}
type exclusion = {name : string, reason : string}
type coverage =
  {srcfiles : string list, dat_theories : string list,
   certified : string list, excluded : exclusion list, partial : bool}
type manifest = {entries : entry list, coverage : coverage}
type base_entry =
  {name : string, source : string option, object_stem : string,
   data : string, hash : string, parents : parent list}

fun join left right = OS.Path.concat (left, right)
fun readable path = OS.FileSys.access (path, [OS.FileSys.A_READ])
  handle OS.SysErr _ => false
fun is_dir path = OS.FileSys.isDir path handle OS.SysErr _ => false

fun sort_unique strings = Binaryset.listItems
  (Binaryset.addList (Binaryset.empty String.compare, strings))

fun trim text =
  let
    fun blank character = Char.isSpace character
    fun left index =
      if index < String.size text andalso blank (String.sub (text, index))
      then left (index + 1) else index
    fun right index =
      if index >= 0 andalso blank (String.sub (text, index))
      then right (index - 1) else index
    val first = left 0
    val last = right (String.size text - 1)
  in
    if last < first then ""
    else String.substring (text, first, last - first + 1)
  end

fun read_lines path =
  let
    val input = TextIO.openIn path
    fun loop result =
      case TextIO.inputLine input of
          NONE => (TextIO.closeIn input; List.rev result)
        | SOME line => loop (line :: result)
  in
    loop []
  end

fun theory_of_srcfile line =
  let
    val path = trim line
    val file = OS.Path.file path
    val size = String.size file
  in
    if String.isSubstring "/src/" path andalso
       String.isSuffix "Theory" file andalso size > 6
    then SOME (String.substring (file, 0, size - 6)) else NONE
  end

fun theory_of_built_line line =
  let
    val file = OS.Path.file (trim line)
    val size = String.size file
  in
    if String.isSuffix "Theory" file andalso size > 6 then
      SOME (String.substring (file, 0, size - 6))
    else NONE
  end

fun theories_from_srcfile_lines lines =
  sort_unique (List.mapPartial theory_of_srcfile lines)

fun directory_names directory =
  let
    val stream = OS.FileSys.openDir directory
    fun loop result =
      case OS.FileSys.readDir stream of
          NONE => (OS.FileSys.closeDir stream; List.rev result)
        | SOME name => loop (name :: result)
  in
    loop []
  end handle OS.SysErr _ => []

fun dat_paths_under root =
  let
    fun walk directory =
      List.concat (map (fn name =>
        let val path = join directory name in
          if is_dir path then
            if name = ".git" then [] else walk path
          else if String.isSuffix "Theory.dat" name then [path]
          else []
        end) (directory_names directory))
  in
    walk root
  end

fun dat_name path =
  let val file = OS.Path.file path in
    String.substring (file, 0, String.size file - 10)
  end

fun srcfile_path root = join (join root "sigobj") "SRCFILES"
fun source_lines root =
  if readable (srcfile_path root) then read_lines (srcfile_path root) else []
fun source_theories root = theories_from_srcfile_lines (source_lines root)
fun dat_for_stem stem =
  let
    val direct = stem ^ ".dat"
    val directory = OS.Path.dir stem
    val object = join (join (join directory ".hol") "objs")
      (OS.Path.file stem ^ ".dat")
  in
    if readable direct then SOME direct
    else if readable object then SOME object
    else NONE
  end
fun built_output_dat root =
  List.mapPartial (dat_for_stem o trim) (source_lines root) @
  dat_paths_under (join root "sigobj")
fun discovered_dat root =
  sort_unique (built_output_dat root @ dat_paths_under (join root "src"))

fun raw_coverage {root} =
  let
    val srcfiles = source_theories root
    val dat_theories = sort_unique (map dat_name (discovered_dat root))
  in
    {srcfiles = srcfiles, dat_theories = dat_theories, certified = [],
     excluded = [],
     partial = not (null srcfiles) orelse not (null dat_theories)}
  end

fun normalize path = OS.Path.mkCanonical (OS.FileSys.fullPath path)
  handle OS.SysErr _ => OS.Path.mkCanonical path

fun source_map root =
  List.mapPartial (fn line =>
    let
      val path = trim line
      val file = OS.Path.file path
      val size = String.size file
    in
      if String.isSuffix "Theory" file andalso size > 6 then
        SOME (String.substring (file, 0, size - 6), path)
      else NONE
    end) (source_lines root)

fun source_for sources name data =
  case List.find (fn (candidate, stem) =>
    candidate = name andalso
    (case dat_for_stem stem of
         SOME path => normalize path = data
       | NONE => false))
    sources of
      NONE => NONE
    | SOME (_, path) => SOME path

fun output_directory dat =
  let
    val directory = OS.Path.dir dat
  in
    if OS.Path.file directory = "objs" andalso
       OS.Path.file (OS.Path.dir directory) = ".hol"
    then OS.Path.dir (OS.Path.dir directory)
    else directory
  end

fun duplicate_groups paths =
  let
    fun add (path, groups) =
      let val name = dat_name path in
        case List.find (fn (key, _) => key = name) groups of
            NONE => (name, [path]) :: groups
          | SOME (_, old) =>
              (name, path :: old) :: List.filter (fn (key, _) => key <> name)
                groups
      end
  in
    List.foldl add [] paths
  end

fun resolution_for resolutions name =
  case List.find (fn (key, _) => key = name) resolutions of
      NONE => NONE
    | SOME (_, path) => SOME (normalize path)

fun selected_path resolutions (name, paths) =
  let
    val physical = sort_unique (map normalize paths)
  in
    case physical of
        [path] => path
      | _ =>
          (case resolution_for resolutions name of
               SOME selected =>
                 if List.exists (fn path => path = selected) physical then
                   selected
                 else raise Fail ("theory inventory resolution for " ^ name ^
                   " does not select a discovered .dat path")
             | NONE => raise Fail ("duplicate theory " ^ name ^
                 " has incompatible built outputs; provide an explicit " ^
                 "resolution: " ^ String.concatWith ", " physical))
  end

fun raw_entry source path =
  let
    val input = TextIO.openIn path
    val sexp = HOLsexp.fromStream input
    val _ = TextIO.closeIn input
    val raw =
      case RawTheoryReader.decode sexp of
          SOME value => value
        | NONE => raise Fail ("invalid theory data at " ^ path)
      handle error => raise Fail ("cannot decode " ^ path ^ ": " ^
        General.exnMessage error)
    val name = #name raw
    val expected = dat_name path
    val _ = if name = expected then () else raise Fail
      ("theory name mismatch at " ^ path ^ ": file says " ^ expected ^
       " but data says " ^ name)
    val object_stem = join (OS.Path.dir path) (name ^ "Theory")
    val load_stem = join (output_directory path) (name ^ "Theory")
    val _ = if List.all readable
      [object_stem ^ ".ui", object_stem ^ ".uo",
       object_stem ^ ".sig", object_stem ^ ".sml"]
      then () else raise Fail ("stale built output for " ^ name ^
        ": expected readable .ui, .uo, .sig, and .sml at " ^ object_stem)
  in
    {name = name, source = source, object_stem = load_stem, data = path,
     hash = SHA1.sha1_file {filename = path},
     parents = map (fn {thy, hash} => {name = thy, hash = hash})
       (#parents raw)}
  end

fun find_base (entries : base_entry list) name =
  List.find (fn entry => #name entry = name) entries

fun closure_for (entries : base_entry list) name =
  let
    fun visit seen parent =
      if List.exists (fn item => item = #name parent) seen then (seen, [])
      else
        case find_base entries (#name parent) of
            NONE =>
              if #name parent = "min" andalso #hash parent = "" then
                (#name parent :: seen, [parent])
              else raise Fail ("partial built inventory for " ^ name ^
                ": missing parent " ^ #name parent ^ " at revision " ^
                #hash parent)
          | SOME entry =>
              let
                val _ = if #hash entry = #hash parent then () else raise Fail
                  ("stale parent revision for " ^ name ^ ": " ^ #name parent ^
                   " expects " ^ #hash parent ^ " but selected output is " ^
                   #hash entry)
                val (seen', ancestors) = List.foldl (fn (item, (s, all)) =>
                  let val (s', more) = visit s item
                  in (s', all @ more) end) (seen, []) (#parents entry)
              in
                (#name parent :: seen', ancestors @ [parent])
              end
    val entry = valOf (find_base entries name)
    val (_, closure) = List.foldl (fn (parent, (seen, all)) =>
      let val (seen', more) = visit seen parent
      in (seen', all @ more) end) ([name], []) (#parents entry)
  in
    closure
  end

fun write_text path text =
  let val output = TextIO.openOut path
  in TextIO.output (output, text); TextIO.closeOut output end

fun read_text path =
  let val input = TextIO.openIn path
      val text = TextIO.inputAll input
      val _ = TextIO.closeIn input
  in text end

fun selected_entries entries ({name, parent_closure, ...} : entry) =
  let
    fun selected parent =
      List.find (fn (entry : entry) => #name entry = #name parent) entries
  in
    List.mapPartial selected parent_closure @
    [valOf (List.find (fn (entry : entry) => #name entry = name) entries)]
  end

fun validate_entry (expected : entry) =
  let
    val actual = raw_entry (#source expected) (#data expected)
    val same_parents = #parents actual = #parents expected
  in
    if #name actual = #name expected andalso
       #hash actual = #hash expected andalso
       #object_stem actual = #object_stem expected andalso same_parents then ()
    else raise Fail ("selected theory artifact changed for " ^ #name expected ^
      " at " ^ #data expected)
  end

fun load_selected ({entries, ...} : manifest) name =
  let
    val target =
      case List.find (fn (entry : entry) => #name entry = name) entries of
          SOME entry => entry
        | NONE => raise Fail
            ("theory inventory has no selected entry for " ^ name)
    val ordered = selected_entries entries target
    val _ = app validate_entry ordered
    fun loaded entry = List.exists (fn module =>
      module = #name entry ^ "Theory") (Meta.loaded ())
    fun check_hash entry =
      let val actual = Theory.hash (#name entry) in
        if actual = #hash entry then () else raise Fail
          ("incompatible preloaded theory " ^ #name entry ^ ": expected " ^
           #hash entry ^ " but loaded " ^ actual)
      end
    fun selected_source file =
      let
        val {base, ext} = OS.Path.splitBaseExt (OS.Path.file file)
        val suffix = "Theory"
        val size = String.size base
        val theory = if String.isSuffix suffix base andalso size > 6 then
          SOME (String.substring (base, 0, size - 6)) else NONE
      in
        case (theory, ext) of
            (SOME thy, SOME extension) =>
              (case List.find
                (fn (entry : entry) => #name entry = thy) ordered of
                   SOME entry => Meta.qquse
                     (#object_stem entry ^ "." ^ extension)
                 | NONE => Meta.qquse file)
          | _ => Meta.qquse file
      end
    fun load_one entry =
      if loaded entry then check_hash entry
      else (Meta.loadPlan selected_source (#object_stem entry);
            check_hash entry)
  in
    app load_one ordered
  end

fun build_manifest {root, resolutions, exclusions} =
  let
    val sources = source_map root
    val paths = discovered_dat root
    val excluded_names = map #name exclusions
    val included_groups = List.filter (fn (name, _) =>
      not (List.exists (fn excluded => excluded = name) excluded_names))
      (duplicate_groups paths)
    val candidates = map (fn group as (name, _) =>
      (name, selected_path resolutions group)) included_groups
    val base = map (fn (name, path) =>
      raw_entry (source_for sources name path) path) candidates
    fun complete item =
      {name = #name item, source = #source item,
       object_stem = #object_stem item, data = #data item,
       hash = #hash item, parents = #parents item,
       parent_closure = closure_for base (#name item),
       loadability = Unverified} : entry
    val unresolved_entries = map complete base
    val entries = unresolved_entries
    val rejected = List.mapPartial (fn entry =>
      case #loadability entry of Rejected reason =>
        SOME {name = #name entry, reason = reason} | _ => NONE) entries
    val all_exclusions = exclusions @ rejected
    val certified = List.mapPartial (fn entry =>
      case #loadability entry of Certified => SOME (#name entry) | _ => NONE)
      entries
    val srcfiles = sort_unique
      (List.mapPartial theory_of_built_line (source_lines root))
    val dat_theories = sort_unique (map dat_name paths)
    val coverage =
      {srcfiles = srcfiles, dat_theories = dat_theories,
       certified = sort_unique certified, excluded = all_exclusions,
       partial = length certified <> length (sort_unique
         (srcfiles @ dat_theories))}
  in
    {entries = entries, coverage = coverage}
  end

fun entry_named ({entries, ...} : manifest) name =
  case List.find (fn entry => #name entry = name) entries of
      SOME entry => entry
    | NONE => raise Fail ("theory inventory has no resolved entry for " ^ name)

fun certified_names ({coverage, ...} : manifest) = #certified coverage

fun json_parent {name, hash} = JSON.OBJECT
  [("name", JSON.STRING name), ("hash", JSON.STRING hash)]
fun json_status Certified = JSON.OBJECT [("kind", JSON.STRING "certified")]
  | json_status Unverified = JSON.OBJECT [("kind", JSON.STRING "unverified")]
  | json_status (Rejected reason) = JSON.OBJECT
      [("kind", JSON.STRING "rejected"), ("reason", JSON.STRING reason)]
fun json_option NONE = JSON.NULL | json_option (SOME value) = JSON.STRING value
fun json_entry entry = JSON.OBJECT
  [("name", JSON.STRING (#name entry)),
   ("source", json_option (#source entry)),
   ("object_stem", JSON.STRING (#object_stem entry)),
   ("data", JSON.STRING (#data entry)), ("hash", JSON.STRING (#hash entry)),
   ("parents", JSON.ARRAY (map json_parent (#parents entry))),
   ("parent_closure", JSON.ARRAY
      (map json_parent (#parent_closure entry))),
   ("loadability", json_status (#loadability entry))]
fun json_exclusion {name, reason} = JSON.OBJECT
  [("name", JSON.STRING name), ("reason", JSON.STRING reason)]
fun json_strings values = JSON.ARRAY (map JSON.STRING values)

fun encode_manifest ({entries, coverage} : manifest) =
  JSONPrinter.valueToString (JSON.OBJECT
    [("schema", JSON.STRING "hh-theory-inventory-v1"),
     ("entries", JSON.ARRAY (map json_entry entries)),
     ("coverage", JSON.OBJECT
       [("srcfiles", json_strings (#srcfiles coverage)),
        ("dat_theories", json_strings (#dat_theories coverage)),
        ("certified", json_strings (#certified coverage)),
        ("excluded", JSON.ARRAY (map json_exclusion (#excluded coverage))),
        ("partial", JSON.BOOL (#partial coverage))])])

fun member name fields =
  case List.find (fn (key, _) => key = name) fields of
      SOME (_, value) => value
    | NONE => raise Fail ("theory inventory missing field " ^ name)
fun object (JSON.OBJECT fields) = fields
  | object _ = raise Fail "theory inventory expected object"
fun array (JSON.ARRAY values) = values
  | array _ = raise Fail "theory inventory expected array"
fun string (JSON.STRING value) = value
  | string _ = raise Fail "theory inventory expected string"
fun boolean (JSON.BOOL value) = value
  | boolean _ = raise Fail "theory inventory expected boolean"
fun strings value = map string (array value)
fun parse_parent value =
  let val fields = object value in
    {name = string (member "name" fields),
     hash = string (member "hash" fields)}
  end
fun parse_status value =
  let
    val fields = object value
  in
    case string (member "kind" fields) of
        "certified" => Certified
      | "unverified" => Unverified
      | "rejected" => Rejected (string (member "reason" fields))
      | kind => raise Fail ("unknown theory inventory status " ^ kind)
  end
fun parse_option JSON.NULL = NONE
  | parse_option value = SOME (string value)
fun parse_entry value =
  let val fields = object value in
    {name = string (member "name" fields),
     source = parse_option (member "source" fields),
     object_stem = string (member "object_stem" fields),
     data = string (member "data" fields),
     hash = string (member "hash" fields),
     parents = map parse_parent (array (member "parents" fields)),
     parent_closure = map parse_parent
       (array (member "parent_closure" fields)),
     loadability = parse_status (member "loadability" fields)}
  end
fun parse_exclusion value =
  let val fields = object value in
    {name = string (member "name" fields),
     reason = string (member "reason" fields)}
  end

fun decode_manifest text =
  let
    val source = JSONParser.openString text
    val value = JSONParser.parse source
    val _ = JSONParser.close source
    val fields = object value
    val schema = string (member "schema" fields)
    val _ = if schema = "hh-theory-inventory-v1" then ()
      else raise Fail ("unsupported theory inventory version " ^ schema)
    val coverage_fields = object (member "coverage" fields)
  in
    {entries = map parse_entry (array (member "entries" fields)),
     coverage =
       {srcfiles = strings (member "srcfiles" coverage_fields),
        dat_theories = strings (member "dat_theories" coverage_fields),
        certified = strings (member "certified" coverage_fields),
        excluded = map parse_exclusion
          (array (member "excluded" coverage_fields)),
        partial = boolean (member "partial" coverage_fields)}}
  end

fun write_manifest path manifest = write_text path (encode_manifest manifest)
fun read_manifest path =
  let val input = TextIO.openIn path
      val text = TextIO.inputAll input
      val _ = TextIO.closeIn input
  in decode_manifest text end

fun verify_entry hol entries ({name, object_stem, ...} : entry) =
  let
    val temporary = OS.FileSys.tmpName () ^ ".sml"
    val manifest_path = temporary ^ ".json"
    val output = temporary ^ ".out"
    val manifest : manifest =
      {entries = entries,
       coverage = {srcfiles = [], dat_theories = [], certified = [],
         excluded = [], partial = true}}
    val _ = write_manifest manifest_path manifest
    (* During a directory selftest the freshly compiled inventory module is
       still in this directory's private object store.  Load its source stem
       explicitly so the child uses that compiled object rather than waiting
       for the module to be uploaded to the installed [sigobj] tree. *)
    val holdir = Globals.HOLDIR
    val private_stem = join (join (join holdir "src") "holyhammer")
      "hhTheoryInventory"
    val script =
      "Meta.loadPlan (fn file => Meta.qquse file) " ^
      Portable.mlquote private_stem ^ ";\n" ^
      "val inventory = hhTheoryInventory.read_manifest " ^
      Portable.mlquote manifest_path ^ ";\n" ^
      "val _ = hhTheoryInventory.load_selected inventory " ^
      Portable.mlquote name ^ ";\n" ^
      "val _ = OS.Process.exit OS.Process.success;\n"
    val _ = write_text temporary script
    val status = Systeml.systeml_out {outfile = output}
      [hol, "run", "--poly", "--quiet", temporary]
    val diagnostic = read_text output handle OS.SysErr _ => ""
    val _ = OS.FileSys.remove temporary handle OS.SysErr _ => ()
    val _ = OS.FileSys.remove manifest_path handle OS.SysErr _ => ()
    val _ = OS.FileSys.remove output handle OS.SysErr _ => ()
  in
    if OS.Process.isSuccess status then Certified
    else Rejected ("isolated compiled-artifact load failed for " ^ name ^
      " at " ^ object_stem ^
      (if diagnostic = "" then "" else ": " ^ diagnostic))
  end

fun certify_manifest
    {hol, manifest = {entries, coverage} : manifest, names} =
  let
    fun certify entry =
      if List.exists (fn name => name = #name entry) names then
        let val status = verify_entry hol entries entry in
          {name = #name entry, source = #source entry,
           object_stem = #object_stem entry, data = #data entry,
           hash = #hash entry, parents = #parents entry,
           parent_closure = #parent_closure entry,
           loadability = status} : entry
        end
      else entry
    val entries' = map certify entries
    val certified = List.mapPartial (fn entry =>
      case #loadability entry of Certified => SOME (#name entry) | _ => NONE)
      entries'
    val rejected = List.mapPartial (fn entry =>
      case #loadability entry of Rejected reason =>
        SOME {name = #name entry, reason = reason} | _ => NONE) entries'
    val explicit = List.filter (fn exclusion =>
      not (List.exists (fn (entry : entry) =>
        #name entry = #name exclusion) entries)) (#excluded coverage)
    val excluded = explicit @ rejected
    val expected = sort_unique (#srcfiles coverage @ #dat_theories coverage)
  in
    {entries = entries', coverage =
      {srcfiles = #srcfiles coverage, dat_theories = #dat_theories coverage,
       certified = sort_unique certified, excluded = excluded,
       partial = length (sort_unique certified) <> length expected}}
  end

datatype runtime_revision =
    Sealed of {hash : string, parents : string list}
  | Open of {parents : string list}
type runtime_entry = {name : string, revision : runtime_revision}
type runtime_inventory = {entries : runtime_entry list, order : string list}

fun capture_runtime_with_checkpoint checkpoint context requested =
  let
    fun exists predicate items = List.exists (fn item =>
      (checkpoint (); predicate item)) items
    fun map function items = List.map (fn item =>
      let val _ = checkpoint () in function item end) items
    fun filter predicate items = List.filter (fn item =>
      let val _ = checkpoint () in predicate item end) items
    fun fold function initial items = List.foldl (fn (item, state) =>
      let val _ = checkpoint () in function (item, state) end) initial items
    fun append left right = List.foldr (fn (item, result) =>
      (checkpoint (); item :: result)) right left
    fun reverse values = List.foldl (fn (item, result) =>
      (checkpoint (); item :: result)) [] values
    fun compare_string (left, right) =
      let
        fun loop index =
          if index = Int.min (String.size left, String.size right) then
            Int.compare (String.size left, String.size right)
          else
            (checkpoint ();
             case Char.compare (String.sub (left, index),
                                String.sub (right, index)) of
                 EQUAL => loop (index + 1)
               | result => result)
      in loop 0 before checkpoint () end
    fun sort values =
      let
        fun split ([], left, right) = (reverse left, reverse right)
          | split ([item], left, right) =
              (checkpoint ();
               (reverse (item :: left), reverse right))
          | split (x :: y :: rest, left, right) =
              (checkpoint (); split (rest, x :: left, y :: right))
        fun merge ([], right) = right
          | merge (left, []) = left
          | merge (left as x :: xs, right as y :: ys) =
              (checkpoint ();
               case compare_string (x, y) of
                   GREATER => y :: merge (left, ys)
                 | _ => x :: merge (xs, right))
        fun run [] = []
          | run [item] = [item]
          | run items = let val (left, right) = split (items, [], [])
                        in merge (run left, run right) end
        fun unique [] = []
          | unique [item] = [item]
          | unique (x :: (rest as y :: _)) =
              (checkpoint ();
               if compare_string (x, y) = EQUAL then unique rest
               else x :: unique rest)
      in unique (run values) end
    val _ = checkpoint ()
    val current = Context.current_thy context
    fun gather [] seen = seen
      | gather (name :: rest) seen =
          if exists (fn item => item = name) seen then gather rest seen
          else gather (append (Theory.parents_in context name) rest)
            (name :: seen)
    val names = sort (gather requested [])
    fun revision name =
      let
        val _ = checkpoint ()
        val parents = Theory.parents_in context name
        val hash = SOME (Theory.hash_in context name)
          handle Feedback.HOL_ERR _ =>
            if SOME name = current then NONE else raise Fail
              ("cannot capture sealed theory revision " ^ name)
      in
        case hash of
            SOME value => Sealed {hash = value, parents = parents}
          | NONE => Open {parents = parents}
      end
    val entries = map (fn name => {name = name, revision = revision name})
      names
    fun parents_of name =
      case List.find (fn entry =>
        (checkpoint (); #name entry = name)) entries of
          SOME {revision = Sealed {parents, ...}, ...} => parents
        | SOME {revision = Open {parents}, ...} => parents
        | NONE => []
    fun visit name (temporary, permanent, order) =
      if exists (fn item => item = name) permanent then
        (temporary, permanent, order)
      else if exists (fn item => item = name) temporary then
        raise Fail ("cyclic runtime theory inventory at " ^ name)
      else
        let
          val temporary' = name :: temporary
          val relevant = filter (fn parent =>
            exists (fn entry => #name entry = parent) entries)
            (parents_of name)
          val (_, permanent', order') = fold
            (fn (parent, state) => visit parent state)
            (temporary', permanent, order) (sort relevant)
        in
          (filter (fn item => item <> name) temporary',
           name :: permanent', append order' [name])
        end
    val (_, _, order) = fold (fn (name, state) => visit name state)
      ([], [], []) names
    val result = {entries = entries, order = order}
    val _ = checkpoint ()
  in result end

fun capture_runtime context requested =
  capture_runtime_with_checkpoint (fn () => ()) context requested

end
