open HolKernel boolLib;
fun expect message truth = if truth then print (message ^ " OK\n") else raise Fail message;
fun join a b = OS.Path.concat (a, b)

fun write_file path contents =
  let
    val output = TextIO.openOut path
    val _ = TextIO.output (output, contents)
  in
    TextIO.closeOut output
  end

fun is_dir path = OS.FileSys.isDir path handle OS.SysErr _ => false

val mkdir = hhConfig.ensure_dir
val mkdirs = hhConfig.ensure_dir

fun remove_tree path =
  (if OS.FileSys.isLink path then OS.FileSys.remove path
  else if OS.FileSys.isDir path then
    let
      val stream = OS.FileSys.openDir path
      fun loop () =
        case OS.FileSys.readDir stream of
            NONE => ()
          | SOME name => (remove_tree (join path name); loop ())
      val result = Exn.capture loop ()
      val closed = Exn.capture OS.FileSys.closeDir stream
      val _ = case (result, closed) of
          (Exn.Res (), Exn.Res ()) => ()
        | (Exn.Exn error, _) => Exn.reraise error
        | (_, Exn.Exn error) => Exn.reraise error
    in
      OS.FileSys.rmDir path
    end
  else OS.FileSys.remove path)
  handle (error as OS.SysErr (_, SOME code)) =>
    if OS.errorName code = "ENOENT" then () else raise error

fun test_remove_tree_symlinks () =
  let
    val root = OS.FileSys.tmpName ()
    val outside = OS.FileSys.tmpName ()
    val _ = OS.FileSys.remove root
    val _ = OS.FileSys.remove outside
    val _ = mkdir root
    val _ = mkdir outside
    val sentinel = join outside "sentinel"
    val _ = write_file sentinel "untouched"
    val _ = Posix.FileSys.symlink {old = outside, new = join root "external"}
    val _ = Posix.FileSys.symlink
      {old = join outside "missing", new = join root "dangling"}
    val _ = remove_tree root
    val repeated = Exn.capture remove_tree root
    val input = TextIO.openIn sentinel
    val content = TextIO.inputAll input
    val _ = TextIO.closeIn input
    val _ = expect "selftest cleanup does not follow symlinks"
      (content = "untouched" andalso not (is_dir root) andalso
       case repeated of Exn.Res () => true | _ => false)
  in remove_tree outside end

fun test_hhTheoryInventory () =
  case OS.Process.getEnv "HHCONFIG_TEST_ROOT" of
      SOME _ => ()
    | NONE =>
      let
        val holdir = case OS.Process.getEnv "HOLDIR" of
            SOME root => root | NONE => Globals.HOLDIR
        val root = OS.FileSys.tmpName ()
        val sigobj = join root "sigobj"
        val bool_objects = join (join (join holdir "src") "bool/.hol") "objs"
        val child_objects = join (join (join holdir "src") "1/.hol") "objs"
        val _ = remove_tree root
        val _ = mkdirs sigobj
        (* The certification child loads real modules before HH is uploaded
           to sigobj during broad builds; fixture exports stay parent-owned. *)
        fun shell_quote text = "'" ^
          String.translate (fn #"'" => "'\\''" | c => str c) text ^ "'"
        val hol = join root "inventory-hol"
        val _ = write_file hol
          ("#!/bin/sh\ncd " ^
           shell_quote hhSelftestDirectory.repository_directory ^
           " || exit 1\nexec " ^ shell_quote (join (join holdir "bin") "hol") ^
           " \"$@\"\n")
        val _ = if OS.Process.isSuccess
          (Systeml.systeml ["/bin/chmod", "700", hol]) then ()
          else raise Fail "could not make inventory HOL shim executable"
        fun copy source name suffix target =
          let
            val status = Systeml.systeml
              ["cp", join source (name ^ "Theory." ^ suffix),
               join target (name ^ "Theory." ^ suffix)]
          in
            if OS.Process.isSuccess status then ()
            else raise Fail ("could not copy inventory fixture " ^ name)
          end
        fun copy_theory source name target =
          app (fn suffix => copy source name suffix target)
            ["dat", "sig", "sml", "ui", "uo"]
        fun replace_once text old replacement =
          let
            fun seek index =
              if index + String.size old > String.size text then
                raise Fail "inventory fixture replacement not found"
              else if String.substring (text, index, String.size old) = old then
                String.substring (text, 0, index) ^ replacement ^
                String.extract (text, index + String.size old, NONE)
              else seek (index + 1)
          in seek 0 end
        fun sever_descriptor source name extension =
          let
            val path = join sigobj (name ^ "Theory." ^ extension)
            val input = TextIO.openIn path
            val text = TextIO.inputAll input
            val _ = TextIO.closeIn input
            val absolute = join (OS.Path.dir (OS.Path.dir source))
              (name ^ "Theory." ^
               (if extension = "ui" then "sig" else "sml"))
            val old = "$(HOLDIR)" ^
              String.extract (absolute, String.size holdir, NONE)
            val replacement = join (join root "missing-old-installation")
              (name ^ "Theory." ^
               (if extension = "ui" then "sig" else "sml"))
          in
            write_file path (replace_once text old replacement)
          end
        val _ = copy_theory bool_objects "bool" sigobj
        val _ = copy_theory child_objects "coreboolSupport" sigobj
        val _ = app (sever_descriptor bool_objects "bool") ["ui", "uo"]
        val _ = app (sever_descriptor child_objects "coreboolSupport")
          ["ui", "uo"]
        val _ = write_file (join sigobj "SRCFILES")
          (join sigobj "boolTheory" ^ "\n" ^
           join sigobj "coreboolSupportTheory" ^ "\n" ^
           join sigobj "unbuiltTheory" ^ "\n")
        val alias_hol = join (join (join root "src") "alias") ".hol"
        val _ = mkdirs alias_hol
        val _ = if OS.Process.isSuccess (Systeml.systeml
          ["ln", "-s", sigobj, join alias_hol "objs"]) then ()
          else raise Fail "could not create inventory symlink fixture"
        val raw = hhTheoryInventory.raw_coverage {root = root}
        val unresolved = hhTheoryInventory.build_manifest
          {root = root, resolutions = [],
           exclusions = [{name = "unbuilt", reason = "fixture omission"}]}
        val certified = hhTheoryInventory.certify_manifest
          {hol = hol, manifest = unresolved,
           names = ["bool", "coreboolSupport"]}
        val roundtrip = hhTheoryInventory.decode_manifest
          (hhTheoryInventory.encode_manifest certified)
        val copied = hhTheoryInventory.entry_named roundtrip "coreboolSupport"
        val copied_child_dat = join sigobj "coreboolSupportTheory.dat"
        val child_input = TextIO.openIn copied_child_dat
        val child_data = TextIO.inputAll child_input
        val _ = TextIO.closeIn child_input
        val _ = write_file copied_child_dat (child_data ^ "\n")
        val changed = hhTheoryInventory.certify_manifest
          {hol = hol, manifest = roundtrip,
           names = ["coreboolSupport"]}
        val changed_rejected =
          (case #loadability
             (hhTheoryInventory.entry_named changed "coreboolSupport") of
               hhTheoryInventory.Rejected reason =>
                 String.isSubstring "artifact changed" reason
             | _ => false)
        val disjoint = hhTheoryInventory.certify_manifest
          {hol = hol, manifest = changed,
           names = ["bool"]}
        val disjoint_again = hhTheoryInventory.certify_manifest
          {hol = hol, manifest = disjoint,
           names = ["bool"]}
        fun core_rejections manifest = length (List.filter
          (fn {name, ...} => name = "coreboolSupport")
          (#excluded (#coverage manifest)))
        val disjoint_clean = core_rejections disjoint = 1 andalso
          core_rejections disjoint_again = 1
        val absent_requested = hhTheoryInventory.certify_manifest
          {hol = hol, manifest = unresolved,
           names = ["unbuilt"]}
        val absent_reason_retained = List.exists
          (fn {name, reason} => name = "unbuilt" andalso
            reason = "fixture omission")
          (#excluded (#coverage absent_requested))
        val _ = copy child_objects "coreboolSupport" "dat" sigobj
        val repaired = hhTheoryInventory.certify_manifest
          {hol = hol, manifest = changed,
           names = ["coreboolSupport"]}
        val repaired_clean =
          List.all (fn {name, ...} => name <> "coreboolSupport")
            (#excluded (#coverage repaired)) andalso
          (case #loadability
             (hhTheoryInventory.entry_named repaired "coreboolSupport") of
               hhTheoryInventory.Certified => true
             | _ => false)
        val copied_bool_sml = join sigobj "boolTheory.sml"
        val bool_sml_input = TextIO.openIn copied_bool_sml
        val bool_sml = TextIO.inputAll bool_sml_input
        val _ = TextIO.closeIn bool_sml_input
        val bool_entry = hhTheoryInventory.entry_named roundtrip "bool"
        val bool_hash = #hash bool_entry
        val zeros = String.implode
          (List.tabulate (String.size bool_hash, fn _ => #"0"))
        val _ = write_file copied_bool_sml
          (replace_once bool_sml bool_hash zeros)
        val copied_source_rejected =
          (case #loadability (hhTheoryInventory.entry_named
             (hhTheoryInventory.certify_manifest
               {hol = hol, manifest = roundtrip,
                names = ["bool"]}) "bool") of
               hhTheoryInventory.Rejected reason =>
                 String.isSubstring "loaded" reason
             | _ => false)
        val copied_parent_rejected =
          (case #loadability (hhTheoryInventory.entry_named
             (hhTheoryInventory.certify_manifest
               {hol = hol, manifest = roundtrip,
                names = ["coreboolSupport"]}) "coreboolSupport") of
               hhTheoryInventory.Rejected reason =>
                 String.isSubstring "loaded" reason
             | _ => false)
        val _ = write_file copied_bool_sml bool_sml
        val copied_bool_dat = join sigobj "boolTheory.dat"
        val bool_dat_input = TextIO.openIn copied_bool_dat
        val bool_data = TextIO.inputAll bool_dat_input
        val _ = TextIO.closeIn bool_dat_input
        val _ = write_file copied_bool_dat (bool_data ^ "\n")
        val alternate = hhTheoryInventory.build_manifest
          {root = root, resolutions = [],
           exclusions =
             [{name = "coreboolSupport", reason = "alternate-parent test"},
              {name = "unbuilt", reason = "fixture omission"}]}
        val preloaded_mismatch =
          ((hhTheoryInventory.load_selected alternate "bool"; false)
           handle Fail message => String.isSubstring
             "incompatible preloaded theory bool" message | _ => false)
        val alternate_bool_hash = #hash
          (hhTheoryInventory.entry_named alternate "bool")
        val _ = write_file copied_child_dat
          (replace_once child_data bool_hash alternate_bool_hash)
        val alternate_closure = hhTheoryInventory.build_manifest
          {root = root, resolutions = [],
           exclusions = [{name = "unbuilt", reason = "fixture omission"}]}
        val alternate_parent_rejected =
          ((hhTheoryInventory.load_selected alternate_closure
              "coreboolSupport"; false)
           handle Fail message => String.isSubstring
             "incompatible preloaded theory bool" message | _ => false)
        val _ = copy bool_objects "bool" "dat" sigobj
        val _ = copy child_objects "coreboolSupport" "dat" sigobj
        val runtime = hhTheoryInventory.capture_runtime
          (Context.snapshot ()) ["list", "bool"]
        val runtime_again = hhTheoryInventory.capture_runtime
          (Context.snapshot ()) ["list", "bool"]
        val duplicate = join (join root "src") "duplicate"
        val duplicate_objects = join (join duplicate ".hol") "objs"
        val _ = mkdirs duplicate_objects
        val _ = copy_theory bool_objects "bool" duplicate_objects
        val duplicate_rejected =
          ((ignore (hhTheoryInventory.build_manifest
              {root = root, resolutions = [], exclusions = []}); false)
           handle Fail message => String.isSubstring "duplicate theory bool"
             message | _ => false)
        val resolved = hhTheoryInventory.build_manifest
          {root = root,
           resolutions = [("bool", join sigobj "boolTheory.dat")],
           exclusions = [{name = "unbuilt", reason = "fixture omission"}]}
        val resolved_data = #data
          (hhTheoryInventory.entry_named resolved "coreboolSupport")
        val mismatch = join (join root "src") "mismatch"
        val mismatch_objects = join (join mismatch ".hol") "objs"
        val _ = mkdirs mismatch_objects
        val _ = copy_theory child_objects "coreboolSupport" mismatch_objects
        val mismatch_dat = join mismatch_objects "coreboolSupportTheory.dat"
        val mismatch_input = TextIO.openIn mismatch_dat
        val mismatch_text = TextIO.inputAll mismatch_input
        val _ = TextIO.closeIn mismatch_input
        val bool_hash = #hash (hhTheoryInventory.entry_named resolved "bool")
        fun replace_hash index =
          if index + String.size bool_hash > String.size mismatch_text then
            raise Fail "inventory fixture could not find parent hash"
          else if String.substring
            (mismatch_text, index, String.size bool_hash) = bool_hash then
            String.substring (mismatch_text, 0, index) ^
            String.implode (List.tabulate (String.size bool_hash,
              fn _ => #"0")) ^
            String.extract
              (mismatch_text, index + String.size bool_hash, NONE)
          else replace_hash (index + 1)
        val _ = write_file mismatch_dat (replace_hash 0)
        val parent_mismatch_rejected =
          ((ignore (hhTheoryInventory.build_manifest
              {root = root,
               resolutions =
                 [("bool", join sigobj "boolTheory.dat"),
                  ("coreboolSupport", mismatch_dat)],
               exclusions = []}); false)
           handle Fail message => String.isSubstring
             "stale parent revision" message | _ => false)
        val _ = OS.FileSys.remove (join sigobj "coreboolSupportTheory.uo")
        val stale_rejected =
          ((ignore (hhTheoryInventory.build_manifest
              {root = root,
               resolutions =
                 [("bool", join sigobj "boolTheory.dat"),
                  ("coreboolSupport",
                   join sigobj "coreboolSupportTheory.dat")],
               exclusions = []}); false)
           handle Fail message => String.isSubstring "stale built output"
             message | _ => false)
        val _ = remove_tree root
      in
        expect "theory inventory distinguishes raw and certified coverage"
          (#certified raw = [] andalso #partial raw andalso
           hhTheoryInventory.certified_names roundtrip =
             ["bool", "coreboolSupport"] andalso
           #partial (#coverage roundtrip));
        expect "theory inventory JSON round-trips exact copied paths"
          (#data copied = resolved_data andalso
           #hash copied <> "" andalso
           map #name (#parent_closure copied) = ["min", "bool"]);
        expect "theory inventory records exclusions and explicit resolutions"
          (length (#excluded (#coverage resolved)) = 1 andalso
           resolved_data = #data copied);
        expect "certification rechecks data and clears repaired load failures"
          (changed_rejected andalso repaired_clean);
        expect "subset certification recomputes automatic exclusions once"
          disjoint_clean;
        expect "certification retains requested absent explicit exclusions"
          absent_reason_retained;
        expect "certification uses the selected copied generated source"
          (copied_source_rejected andalso copied_parent_rejected);
        expect "selected loading rejects an incompatible preloaded revision"
          (preloaded_mismatch andalso alternate_parent_rejected);
        expect "theory inventory requires explicit duplicate resolution"
          duplicate_rejected;
        expect "theory inventory rejects stale parent revisions actionably"
          parent_mismatch_rejected;
        expect "theory inventory rejects incomplete built outputs actionably"
          stale_rejected;
        expect "captured runtime inventory has stable dependency order"
          (#order runtime = #order runtime_again andalso
           let
             fun position name =
               let fun seek _ [] = ~1
                     | seek index (item :: rest) =
                         if item = name then index else seek (index + 1) rest
               in seek 0 (#order runtime) end
           in position "bool" < position "list" end)
      end


val _ = test_remove_tree_symlinks ();
val _ = test_hhTheoryInventory ();
