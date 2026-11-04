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
 (print ("REMOVE " ^ path ^ "\n"); TextIO.flushOut TextIO.stdOut;
  if is_dir path then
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
  else OS.FileSys.remove path
  handle OS.SysErr _ => ())
  handle error => (print ("REMOVE FAILED " ^ path ^ " : " ^
                         General.exnMessage error ^ "\n");
                   TextIO.flushOut TextIO.stdOut; raise error)

fun test_hhTheoryInventory () =
  case OS.Process.getEnv "HHCONFIG_TEST_ROOT" of
      SOME _ => ()
    | NONE =>
      let
        val _ = (print "TRACE source line 10018\n"; TextIO.flushOut TextIO.stdOut)
        val holdir = case OS.Process.getEnv "HOLDIR" of
            SOME root => root | NONE => Globals.HOLDIR
        val _ = (print "TRACE source line 10020\n"; TextIO.flushOut TextIO.stdOut)
        val root = OS.FileSys.tmpName ()
        val _ = (print "TRACE source line 10021\n"; TextIO.flushOut TextIO.stdOut)
        val _ = (print ("TRACE root " ^ root ^ "\n"); TextIO.flushOut TextIO.stdOut)
        val sigobj = join root "sigobj"
        val _ = (print "TRACE source line 10022\n"; TextIO.flushOut TextIO.stdOut)
        val bool_objects = join (join (join holdir "src") "bool/.hol") "objs"
        val _ = (print "TRACE source line 10023\n"; TextIO.flushOut TextIO.stdOut)
        val child_objects = join (join (join holdir "src") "1/.hol") "objs"
        val _ = (print "TRACE source line 10024\n"; TextIO.flushOut TextIO.stdOut)
        val _ = remove_tree root
        val _ = (print "TRACE source line 10025\n"; TextIO.flushOut TextIO.stdOut)
        val _ = mkdirs sigobj
        (* The certification child loads real modules before HH is uploaded
           to sigobj during broad builds; fixture exports stay parent-owned. *)
        fun shell_quote text = "'" ^
          String.translate (fn #"'" => "'\\''" | c => str c) text ^ "'"
        val _ = (print "TRACE source line 10030\n"; TextIO.flushOut TextIO.stdOut)
        val hol = join root "inventory-hol"
        val _ = (print "TRACE source line 10031\n"; TextIO.flushOut TextIO.stdOut)
        val _ = write_file hol
          ("#!/bin/sh\ncd " ^
           shell_quote hhSelftestDirectory.repository_directory ^
           " || exit 1\nexec " ^ shell_quote (join (join holdir "bin") "hol") ^
           " \"$@\"\n")
        val _ = (print "TRACE source line 10036\n"; TextIO.flushOut TextIO.stdOut)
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
        val _ = (print "TRACE source line 10078\n"; TextIO.flushOut TextIO.stdOut)
        val _ = copy_theory bool_objects "bool" sigobj
        val _ = (print "TRACE source line 10079\n"; TextIO.flushOut TextIO.stdOut)
        val _ = copy_theory child_objects "coreboolSupport" sigobj
        val _ = (print "TRACE source line 10080\n"; TextIO.flushOut TextIO.stdOut)
        val _ = app (sever_descriptor bool_objects "bool") ["ui", "uo"]
        val _ = (print "TRACE source line 10081\n"; TextIO.flushOut TextIO.stdOut)
        val _ = app (sever_descriptor child_objects "coreboolSupport")
          ["ui", "uo"]
        val _ = (print "TRACE source line 10083\n"; TextIO.flushOut TextIO.stdOut)
        val _ = write_file (join sigobj "SRCFILES")
          (join sigobj "boolTheory" ^ "\n" ^
           join sigobj "coreboolSupportTheory" ^ "\n" ^
           join sigobj "unbuiltTheory" ^ "\n")
        val _ = (print "TRACE source line 10087\n"; TextIO.flushOut TextIO.stdOut)
        val alias_hol = join (join (join root "src") "alias") ".hol"
        val _ = (print "TRACE source line 10088\n"; TextIO.flushOut TextIO.stdOut)
        val _ = mkdirs alias_hol
        val _ = (print "TRACE source line 10089\n"; TextIO.flushOut TextIO.stdOut)
        val _ = if OS.Process.isSuccess (Systeml.systeml
          ["ln", "-s", sigobj, join alias_hol "objs"]) then ()
          else raise Fail "could not create inventory symlink fixture"
        val _ = (print "TRACE source line 10092\n"; TextIO.flushOut TextIO.stdOut)
        val raw = hhTheoryInventory.raw_coverage {root = root}
        val _ = (print "TRACE source line 10093\n"; TextIO.flushOut TextIO.stdOut)
        val unresolved = hhTheoryInventory.build_manifest
          {root = root, resolutions = [],
           exclusions = [{name = "unbuilt", reason = "fixture omission"}]}
        val _ = (print "TRACE source line 10096\n"; TextIO.flushOut TextIO.stdOut)
        val certified = hhTheoryInventory.certify_manifest
          {hol = hol, manifest = unresolved,
           names = ["bool", "coreboolSupport"]}
        val _ = (print "TRACE source line 10099\n"; TextIO.flushOut TextIO.stdOut)
        val roundtrip = hhTheoryInventory.decode_manifest
          (hhTheoryInventory.encode_manifest certified)
        val _ = (print "TRACE source line 10101\n"; TextIO.flushOut TextIO.stdOut)
        val copied = hhTheoryInventory.entry_named roundtrip "coreboolSupport"
        val _ = (print "TRACE source line 10102\n"; TextIO.flushOut TextIO.stdOut)
        val copied_child_dat = join sigobj "coreboolSupportTheory.dat"
        val _ = (print "TRACE source line 10103\n"; TextIO.flushOut TextIO.stdOut)
        val child_input = TextIO.openIn copied_child_dat
        val _ = (print "TRACE source line 10104\n"; TextIO.flushOut TextIO.stdOut)
        val child_data = TextIO.inputAll child_input
        val _ = (print "TRACE source line 10105\n"; TextIO.flushOut TextIO.stdOut)
        val _ = TextIO.closeIn child_input
        val _ = (print "TRACE source line 10106\n"; TextIO.flushOut TextIO.stdOut)
        val _ = write_file copied_child_dat (child_data ^ "\n")
        val _ = (print "TRACE source line 10107\n"; TextIO.flushOut TextIO.stdOut)
        val changed = hhTheoryInventory.certify_manifest
          {hol = hol, manifest = roundtrip,
           names = ["coreboolSupport"]}
        val _ = (print "TRACE source line 10110\n"; TextIO.flushOut TextIO.stdOut)
        val changed_rejected =
          (case #loadability
             (hhTheoryInventory.entry_named changed "coreboolSupport") of
               hhTheoryInventory.Rejected reason =>
                 String.isSubstring "artifact changed" reason
             | _ => false)
        val _ = (print "TRACE source line 10116\n"; TextIO.flushOut TextIO.stdOut)
        val disjoint = hhTheoryInventory.certify_manifest
          {hol = hol, manifest = changed,
           names = ["bool"]}
        val _ = (print "TRACE source line 10119\n"; TextIO.flushOut TextIO.stdOut)
        val disjoint_again = hhTheoryInventory.certify_manifest
          {hol = hol, manifest = disjoint,
           names = ["bool"]}
        fun core_rejections manifest = length (List.filter
          (fn {name, ...} => name = "coreboolSupport")
          (#excluded (#coverage manifest)))
        val _ = (print "TRACE source line 10125\n"; TextIO.flushOut TextIO.stdOut)
        val disjoint_clean = core_rejections disjoint = 1 andalso
          core_rejections disjoint_again = 1
        val _ = (print "TRACE source line 10127\n"; TextIO.flushOut TextIO.stdOut)
        val absent_requested = hhTheoryInventory.certify_manifest
          {hol = hol, manifest = unresolved,
           names = ["unbuilt"]}
        val _ = (print "TRACE source line 10130\n"; TextIO.flushOut TextIO.stdOut)
        val absent_reason_retained = List.exists
          (fn {name, reason} => name = "unbuilt" andalso
            reason = "fixture omission")
          (#excluded (#coverage absent_requested))
        val _ = (print "TRACE source line 10134\n"; TextIO.flushOut TextIO.stdOut)
        val _ = copy child_objects "coreboolSupport" "dat" sigobj
        val _ = (print "TRACE source line 10135\n"; TextIO.flushOut TextIO.stdOut)
        val repaired = hhTheoryInventory.certify_manifest
          {hol = hol, manifest = changed,
           names = ["coreboolSupport"]}
        val _ = (print "TRACE source line 10138\n"; TextIO.flushOut TextIO.stdOut)
        val repaired_clean =
          List.all (fn {name, ...} => name <> "coreboolSupport")
            (#excluded (#coverage repaired)) andalso
          (case #loadability
             (hhTheoryInventory.entry_named repaired "coreboolSupport") of
               hhTheoryInventory.Certified => true
             | _ => false)
        val _ = (print "TRACE source line 10145\n"; TextIO.flushOut TextIO.stdOut)
        val copied_bool_sml = join sigobj "boolTheory.sml"
        val _ = (print "TRACE source line 10146\n"; TextIO.flushOut TextIO.stdOut)
        val bool_sml_input = TextIO.openIn copied_bool_sml
        val _ = (print "TRACE source line 10147\n"; TextIO.flushOut TextIO.stdOut)
        val bool_sml = TextIO.inputAll bool_sml_input
        val _ = (print "TRACE source line 10148\n"; TextIO.flushOut TextIO.stdOut)
        val _ = TextIO.closeIn bool_sml_input
        val _ = (print "TRACE source line 10149\n"; TextIO.flushOut TextIO.stdOut)
        val bool_entry = hhTheoryInventory.entry_named roundtrip "bool"
        val _ = (print "TRACE source line 10150\n"; TextIO.flushOut TextIO.stdOut)
        val bool_hash = #hash bool_entry
        val _ = (print "TRACE source line 10151\n"; TextIO.flushOut TextIO.stdOut)
        val zeros = String.implode
          (List.tabulate (String.size bool_hash, fn _ => #"0"))
        val _ = (print "TRACE source line 10153\n"; TextIO.flushOut TextIO.stdOut)
        val _ = write_file copied_bool_sml
          (replace_once bool_sml bool_hash zeros)
        val _ = (print "TRACE source line 10155\n"; TextIO.flushOut TextIO.stdOut)
        val copied_source_rejected =
          (case #loadability (hhTheoryInventory.entry_named
             (hhTheoryInventory.certify_manifest
               {hol = hol, manifest = roundtrip,
                names = ["bool"]}) "bool") of
               hhTheoryInventory.Rejected reason =>
                 String.isSubstring "loaded" reason
             | _ => false)
        val _ = (print "TRACE source line 10163\n"; TextIO.flushOut TextIO.stdOut)
        val copied_parent_rejected =
          (case #loadability (hhTheoryInventory.entry_named
             (hhTheoryInventory.certify_manifest
               {hol = hol, manifest = roundtrip,
                names = ["coreboolSupport"]}) "coreboolSupport") of
               hhTheoryInventory.Rejected reason =>
                 String.isSubstring "loaded" reason
             | _ => false)
        val _ = (print "TRACE source line 10171\n"; TextIO.flushOut TextIO.stdOut)
        val _ = write_file copied_bool_sml bool_sml
        val _ = (print "TRACE source line 10172\n"; TextIO.flushOut TextIO.stdOut)
        val copied_bool_dat = join sigobj "boolTheory.dat"
        val _ = (print "TRACE source line 10173\n"; TextIO.flushOut TextIO.stdOut)
        val bool_dat_input = TextIO.openIn copied_bool_dat
        val _ = (print "TRACE source line 10174\n"; TextIO.flushOut TextIO.stdOut)
        val bool_data = TextIO.inputAll bool_dat_input
        val _ = (print "TRACE source line 10175\n"; TextIO.flushOut TextIO.stdOut)
        val _ = TextIO.closeIn bool_dat_input
        val _ = (print "TRACE source line 10176\n"; TextIO.flushOut TextIO.stdOut)
        val _ = write_file copied_bool_dat (bool_data ^ "\n")
        val _ = (print "TRACE source line 10177\n"; TextIO.flushOut TextIO.stdOut)
        val alternate = hhTheoryInventory.build_manifest
          {root = root, resolutions = [],
           exclusions =
             [{name = "coreboolSupport", reason = "alternate-parent test"},
              {name = "unbuilt", reason = "fixture omission"}]}
        val _ = (print "TRACE source line 10182\n"; TextIO.flushOut TextIO.stdOut)
        val preloaded_mismatch =
          ((hhTheoryInventory.load_selected alternate "bool"; false)
           handle Fail message => String.isSubstring
             "incompatible preloaded theory bool" message | _ => false)
        val _ = (print "TRACE source line 10186\n"; TextIO.flushOut TextIO.stdOut)
        val alternate_bool_hash = #hash
          (hhTheoryInventory.entry_named alternate "bool")
        val _ = (print "TRACE source line 10188\n"; TextIO.flushOut TextIO.stdOut)
        val _ = write_file copied_child_dat
          (replace_once child_data bool_hash alternate_bool_hash)
        val _ = (print "TRACE source line 10190\n"; TextIO.flushOut TextIO.stdOut)
        val alternate_closure = hhTheoryInventory.build_manifest
          {root = root, resolutions = [],
           exclusions = [{name = "unbuilt", reason = "fixture omission"}]}
        val _ = (print "TRACE source line 10193\n"; TextIO.flushOut TextIO.stdOut)
        val alternate_parent_rejected =
          ((hhTheoryInventory.load_selected alternate_closure
              "coreboolSupport"; false)
           handle Fail message => String.isSubstring
             "incompatible preloaded theory bool" message | _ => false)
        val _ = (print "TRACE source line 10198\n"; TextIO.flushOut TextIO.stdOut)
        val _ = copy bool_objects "bool" "dat" sigobj
        val _ = (print "TRACE source line 10199\n"; TextIO.flushOut TextIO.stdOut)
        val _ = copy child_objects "coreboolSupport" "dat" sigobj
        val _ = (print "TRACE source line 10200\n"; TextIO.flushOut TextIO.stdOut)
        val runtime = hhTheoryInventory.capture_runtime
          (Context.snapshot ()) ["list", "bool"]
        val _ = (print "TRACE source line 10202\n"; TextIO.flushOut TextIO.stdOut)
        val runtime_again = hhTheoryInventory.capture_runtime
          (Context.snapshot ()) ["list", "bool"]
        val _ = (print "TRACE source line 10204\n"; TextIO.flushOut TextIO.stdOut)
        val duplicate = join (join root "src") "duplicate"
        val _ = (print "TRACE source line 10205\n"; TextIO.flushOut TextIO.stdOut)
        val duplicate_objects = join (join duplicate ".hol") "objs"
        val _ = (print "TRACE source line 10206\n"; TextIO.flushOut TextIO.stdOut)
        val _ = mkdirs duplicate_objects
        val _ = (print "TRACE source line 10207\n"; TextIO.flushOut TextIO.stdOut)
        val _ = copy_theory bool_objects "bool" duplicate_objects
        val _ = (print "TRACE source line 10208\n"; TextIO.flushOut TextIO.stdOut)
        val duplicate_rejected =
          ((ignore (hhTheoryInventory.build_manifest
              {root = root, resolutions = [], exclusions = []}); false)
           handle Fail message => String.isSubstring "duplicate theory bool"
             message | _ => false)
        val _ = (print "TRACE source line 10213\n"; TextIO.flushOut TextIO.stdOut)
        val resolved = hhTheoryInventory.build_manifest
          {root = root,
           resolutions = [("bool", join sigobj "boolTheory.dat")],
           exclusions = [{name = "unbuilt", reason = "fixture omission"}]}
        val _ = (print "TRACE source line 10217\n"; TextIO.flushOut TextIO.stdOut)
        val resolved_data = #data
          (hhTheoryInventory.entry_named resolved "coreboolSupport")
        val _ = (print "TRACE source line 10219\n"; TextIO.flushOut TextIO.stdOut)
        val mismatch = join (join root "src") "mismatch"
        val _ = (print "TRACE source line 10220\n"; TextIO.flushOut TextIO.stdOut)
        val mismatch_objects = join (join mismatch ".hol") "objs"
        val _ = (print "TRACE source line 10221\n"; TextIO.flushOut TextIO.stdOut)
        val _ = mkdirs mismatch_objects
        val _ = (print "TRACE source line 10222\n"; TextIO.flushOut TextIO.stdOut)
        val _ = copy_theory child_objects "coreboolSupport" mismatch_objects
        val _ = (print "TRACE source line 10223\n"; TextIO.flushOut TextIO.stdOut)
        val mismatch_dat = join mismatch_objects "coreboolSupportTheory.dat"
        val _ = (print "TRACE source line 10224\n"; TextIO.flushOut TextIO.stdOut)
        val mismatch_input = TextIO.openIn mismatch_dat
        val _ = (print "TRACE source line 10225\n"; TextIO.flushOut TextIO.stdOut)
        val mismatch_text = TextIO.inputAll mismatch_input
        val _ = (print "TRACE source line 10226\n"; TextIO.flushOut TextIO.stdOut)
        val _ = TextIO.closeIn mismatch_input
        val _ = (print "TRACE source line 10227\n"; TextIO.flushOut TextIO.stdOut)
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
        val _ = (print "TRACE source line 10239\n"; TextIO.flushOut TextIO.stdOut)
        val _ = write_file mismatch_dat (replace_hash 0)
        val _ = (print "TRACE source line 10240\n"; TextIO.flushOut TextIO.stdOut)
        val parent_mismatch_rejected =
          ((ignore (hhTheoryInventory.build_manifest
              {root = root,
               resolutions =
                 [("bool", join sigobj "boolTheory.dat"),
                  ("coreboolSupport", mismatch_dat)],
               exclusions = []}); false)
           handle Fail message => String.isSubstring
             "stale parent revision" message | _ => false)
        val _ = (print "TRACE source line 10249\n"; TextIO.flushOut TextIO.stdOut)
        val _ = OS.FileSys.remove (join sigobj "coreboolSupportTheory.uo")
        val _ = (print "TRACE source line 10250\n"; TextIO.flushOut TextIO.stdOut)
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
        val _ = (print "TRACE source line 10260\n"; TextIO.flushOut TextIO.stdOut)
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


val _ = test_hhTheoryInventory ();
