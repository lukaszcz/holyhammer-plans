open HolKernel boolLib aiLib testutils;
val _ = new_theory "task08_explicit_fixture";
val schedule_printer = valOf (OS.Process.getEnv "TASK07_PRINTER");
fun expect message truth =
  (tprint message; if truth then OK () else die ("FAILED: " ^ message))


fun with_hh_options settings action =
  let
    val previous = List.mapPartial (fn (key, value, source) =>
      if source = "set" andalso
         List.exists (fn (name, _) => key = name) settings
      then SOME (key, value) else NONE) (hhConfig.hh_params ())
    fun restore () =
      (List.app (hhConfig.hh_unset o #1) settings;
       List.app hhConfig.hh_set previous)
    val _ = List.app hhConfig.hh_set settings
  in
    (action () before restore ())
    handle exn => (restore (); raise exn)
  end


fun read_lines path =
  let
    val input = TextIO.openIn path
    fun loop lines =
      case TextIO.inputLine input of
          NONE => List.rev lines
        | SOME line => loop (line :: lines)
    val lines = loop []
    val _ = TextIO.closeIn input
  in
    lines
  end


fun printer_config name slices note parser : hhProver.prover_config =
  {name = name, exec_names = [schedule_printer], env_var = "",
   version_args = ["--version"], parse_version = fn _ => SOME "test",
   tested_versions = ["test"], supported_formats = ["fof"],
   mk_command = fn executable => fn request =>
     (note request; (executable, #extra request)),
   parse_output = parser, mono_instances = NONE,
   slices = fn () => slices, legacy = false}


fun test_explicit_callback_rebind () =
  let
    val variable = "task08_explicit_callback"
    val premise = mlThmData.namespace_tag ^ "Theory." ^ variable
    val goal = ([], boolSyntax.T)
    fun sml text = if smlExecute.quse_string text then ()
      else raise Fail "task08 explicit callback fixture failed"
    fun bind_original () = sml
      "val task08_explicit_callback = boolTheory.TRUTH;"
    fun bind_copy () = sml
      ("val task08_explicit_callback = Thm.EQ_MP " ^
       "(Thm.REFL boolSyntax.T) boolTheory.TRUTH;")
    fun run (label, prover, which) =
      let
        val _ = bind_original ()
        val changed = ref false
        val exported = ref false
        val slice : hhProver.slice =
          {prover = prover, format = "fof", type_enc = "", lam_trans = "",
           nfacts = 2, filter = "none",
           extra_opts = ["0", "schedule-truth.out"], slice_size = 1}
        fun note ({problem, ...} : hhProver.run_request) =
          let
            fun matches line =
              if String.isPrefix "fof(thm_2E" line then
                let
                  val token = hd (String.fields (fn c => c = #",") line)
                  val name = aiLib.unescape (String.extract (token, 4, NONE))
                in name = "thm." ^ premise end
              else false
            val _ = exported := List.exists matches (read_lines problem)
            val original = #2 (valOf (mlThmData.thm_of_name premise))
            val _ = bind_copy ()
            val rebound = #2 (valOf (mlThmData.thm_of_name premise))
          in changed := (not (PolyML.pointerEq (original, rebound)) andalso
               Term.aconv (Thm.concl original) (Thm.concl rebound)) end
        val _ = hhProver.register (printer_config prover [slice] note
          (fn _ => (hhProver.SzsTheorem, SOME [premise])))
        fun data name = (aiLib.dempty Int.compare, [(name, []), (name, [])])
        fun call name =
          if which = 0 then
            ignore (holyHammer.hh_pb (hhConfig.state_dir ()) [prover]
              [name, name] goal)
          else if which = 1 then
            ignore (holyHammer.main_hh (hhConfig.state_dir ()) (data name) goal)
          else case holyHammer.main_hh_lemmas (hhConfig.state_dir ())
                      (data name) goal of
              NONE => raise Fail "task08 rejected stale explicit lemmas"
            | SOME _ => ()
        val settings =
          [("provers", prover), ("filter", "none"), ("slices", "1"),
           ("cores", "1"), ("timeout", "5"), ("max_facts", "2"),
           ("cache", "false"), ("minimize", "false")]
        val missing = Exn.capture (fn () => with_hh_options settings
          (fn () => call "boolTheory.task08_missing")) ()
        val _ = expect ("task08 " ^ label ^ " rejects unknown explicit name")
          ((case missing of Exn.Exn Interrupt => raise Interrupt
              | Exn.Exn _ => true | Exn.Res _ => false) andalso not (!changed))
        val outcome = Exn.capture (fn () => with_hh_options
          settings (fn () => call premise)) ()
        val rejected = case outcome of
            Exn.Exn Interrupt => raise Interrupt
          | Exn.Exn (Feedback.HOL_ERR error) =>
              String.isSubstring "stale or rebound premise"
                (Feedback.message_of error)
          | Exn.Exn (Fail message) =>
              which = 2 andalso message = "task08 rejected stale explicit lemmas"
          | _ => false
      in
        expect ("task08 " ^ label ^ " rejects callback rebinding")
          (!changed andalso !exported andalso rejected)
      end
    val result = Exn.capture (fn () =>
      (run ("hh_pb", "task08-explicit-pb", 0);
       run ("main_hh", "task08-explicit-main", 1);
       run ("main_hh_lemmas", "task08-explicit-lemmas", 2))) ()
    val _ = PolyML.Compiler.forgetValue variable
  in Exn.release result end


fun test_main_hh_lemmas_hook parser =
  let
    val hook : string -> mlThmData.thmdata -> Abbrev.goal ->
      string list option =
      holyHammer.main_hh_lemmas
    val name = "hh-main-lemmas-hook"
    val launches = ref 0
    fun slice extra : hhProver.slice =
      {prover = name, format = "fof", type_enc = "", lam_trans = "",
       nfacts = 1, filter = "none", extra_opts = extra, slice_size = 1}
    val slices =
      [slice ["0", "schedule-truth.out"],
       slice ["5", "schedule-t-def.out"],
       slice ["0", "schedule-add1.out"]]
    fun note _ = launches := !launches + 1
    val _ = hhProver.register (printer_config name slices note parser)
    val settings =
      [("provers", name), ("slices", "3"), ("cores", "1"),
       ("timeout", "5"), ("filter", "none"), ("max_facts", "1"),
       ("debug_dir", "")]
    val data = (aiLib.dempty Int.compare, [("boolTheory.TRUTH", [])])
    val lemmas = with_hh_options settings (fn () =>
      hook (hhConfig.state_dir ()) data ([], boolSyntax.T))
    val _ = expect "main_hh_lemmas returns scheduler suggestion lemmas"
      (lemmas = SOME ["boolTheory.TRUTH"])
    val _ = expect "interactive HolyHammer stops after one verified proof"
      (!launches < length slices)
  in
    ()
  end


val _ = test_explicit_callback_rebind ();
val task08_e_parser = #parse_output (valOf (hhProver.lookup "e"));
val _ = test_main_hh_lemmas_hook task08_e_parser;
