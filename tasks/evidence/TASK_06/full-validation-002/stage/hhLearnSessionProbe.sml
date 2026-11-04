(* Test-only observer for the actual hhLearnSession implementation.  The
   instrumented body is generated under /tmp at harness startup and removed
   immediately after Poly/ML compiles and executes it. *)
structure hhLearnSessionProbe =
struct

val startup_context = Context.snapshot ()

val extraction_calls = Unsynchronized.ref 0
val storage_calls = Unsynchronized.ref 0
val result = Unsynchronized.ref
  (NONE : {extraction_positive : bool, storage_positive : bool,
           callback_ran : bool, hook_was_quiet : bool,
           payload_was_quiet : bool, projection_positive : bool} option)

val boundary_result = Unsynchronized.ref
  (NONE : {conclusion : bool, hypotheses : bool, oracle : bool,
           disk : bool} option)
val replay_override = Unsynchronized.ref (NONE : Thm.thm option)

fun boundary_theorem result = case !replay_override of
    SOME theorem => theorem
  | NONE => hhReconstruct.checked_result_theorem result

fun reset () =
  (extraction_calls := 0;
   storage_calls := 0)

fun counts () =
  {extraction = !extraction_calls, storage = !storage_calls}

fun capture_runtime context theories =
  (extraction_calls := !extraction_calls + 1;
   hhTheoryInventory.capture_runtime context theories)

fun namespace_thms capture () =
  (extraction_calls := !extraction_calls + 1;
   capture ())

fun capture_theory context theory =
  (extraction_calls := !extraction_calls + 1;
   hhLearnBase.capture_theory context theory)

fun captured_goal_features checkpoint context goal =
  (extraction_calls := !extraction_calls + 1;
   mlFeature.sfea_of_goal_in_with_checkpoint checkpoint context true goal)

fun load_with_checkpoint checkpoint request =
  (storage_calls := !storage_calls + 1;
   hhLearnBase.load_with_checkpoint checkpoint request)

fun assemble_store request =
  (storage_calls := !storage_calls + 1;
   hhLearnAssemble.assemble_store request)

fun replace_all needle replacement text =
  let
    val width = size needle
    fun loop rest pieces count =
      let val (prefix, suffix) = Substring.position needle rest in
        if Substring.isEmpty suffix then
          (String.concat (rev (Substring.string prefix :: pieces)), count)
        else loop (Substring.triml width suffix)
          (replacement :: Substring.string prefix :: pieces) (count + 1)
      end
  in loop (Substring.full text) [] 0 end

fun replace_once ((needle, replacement), text) =
  case replace_all needle replacement text of
      (changed, 1) => changed
    | (_, count) => raise Fail
        ("hhLearnSession probe replacement count " ^ Int.toString count ^
         " for " ^ needle)

fun read_file path =
  let
    val input = TextIO.openIn path
    val text = Exn.capture TextIO.inputAll input
    val _ = TextIO.closeIn input
  in Exn.release text end

fun write_file path text =
  let
    val output = TextIO.openOut path
    val result = Exn.capture (fn () => TextIO.output (output, text)) ()
    val _ = TextIO.closeOut output
  in Exn.release result end

val probe_driver = String.concat
  ["\nval _ = let\n",
   "  val service = hhLearnSessionInstrumented.initialize ",
   "{identity = \"task17-hook-observer\"}\n",
   "  val _ = hhLearnSessionProbe.reset ()\n",
   "  val source = hhLearnSessionInstrumented.rescan service\n",
   "  val extraction_positive = #extraction ",
   "(hhLearnSessionProbe.counts ()) > 0\n",
   "  val _ = hhLearnSessionProbe.reset ()\n",
   "  val _ = Exn.capture (fn () => ",
   "hhLearnSessionInstrumented.load_captured source\n",
   "    {theories = [], base_root = OS.FileSys.tmpName (), delta = []}) ()\n",
   "  val storage_positive = #storage ",
   "(hhLearnSessionProbe.counts ()) > 0\n",
   "  val binding = hd (hhLearnSessionInstrumented.source_database source)\n",
   "  val _ = hhLearnSessionProbe.reset ()\n",
   "  val payload = hhLearnSessionInstrumented.CapturedHuman\n",
   "    {bindings = [binding], proofs = []}\n",
   "  val payload_was_quiet = #extraction\n",
   "    (hhLearnSessionProbe.counts ()) = 0\n",
   "  val _ = hhLearnSessionInstrumented.binding_contribution\n",
   "    (fn () => ()) (fn () => ()) source binding\n",
   "  val projection_positive = #extraction\n",
   "    (hhLearnSessionProbe.counts ()) > 0\n",
   "  val _ = hhLearnSessionProbe.reset ()\n",
   "  val notifications = #notifications ",
   "(hhLearnSessionInstrumented.diagnostics service)\n",
   "  val _ = Theory.new_constant ",
   "(\"hhLearnSession_observed_hook\", Type.bool)\n",
   "  val after = hhLearnSessionProbe.counts ()\n",
   "  val callback_ran = #notifications ",
   "(hhLearnSessionInstrumented.diagnostics service) = notifications + 1\n",
   "in hhLearnSessionProbe.result := SOME\n",
   "  {extraction_positive = extraction_positive,\n",
   "   storage_positive = storage_positive, callback_ran = callback_ran,\n",
   "   payload_was_quiet = payload_was_quiet,\n",
   "   projection_positive = projection_positive,\n",
   "   hook_was_quiet = #extraction after = 0 andalso ",
   "#storage after = 0}\n",
   "end\n"]


val boundary_driver = String.concat
  ["val _ = let\n",
   "  val service = hhLearnSessionInstrumented.initialize\n",
   "    {identity = \"phase4-proof-boundary\"}\n",
   "  val source = valOf (hhLearnSessionInstrumented.current_source service)\n",
   "  val goal = Thm.dest_thm boolTheory.TRUTH\n",
   "  val receipt = hhReconstruct.checked_reconstruct\n",
   "    (hhReconstruct.minimize [] goal)\n",
   "  fun admit () = hhLearnSessionInstrumented.checked_hammer_observation\n",
   "    source (hhLearnSessionInstrumented.capture_checked source receipt)\n",
   "  fun rejects theorem message =\n",
   "    let\n",
   "      val _ = hhLearnSessionProbe.replay_override := SOME theorem\n",
   "      val result = Exn.capture admit ()\n",
   "      val _ = hhLearnSessionProbe.replay_override := NONE\n",
   "    in case result of Exn.Exn (Feedback.HOL_ERR error) =>\n",
   "         Feedback.message_of error = message\n",
   "       | _ => false\n",
   "    end\n",
   "  val conclusion = rejects (Thm.REFL boolSyntax.T)\n",
   "    \"replay conclusion differs from captured goal\"\n",
   "  val hypotheses = rejects\n",
   "    (Drule.ADD_ASSUM boolSyntax.F boolTheory.TRUTH)\n",
   "    \"replay has an extra theorem hypothesis\"\n",
   "  val oracle = rejects\n",
   "    (Thm.mk_oracle_thm \"phase4-new-replay-oracle\" goal)\n",
   "    \"replay introduces an oracle tag\"\n",
   "  val _ = hhLearnSessionProbe.replay_override := SOME boolTheory.TRUTH\n",
   "  val disk_theorem = List.exists (fn tag => tag = \"DISK_THM\")\n",
   "    (#1 (Tag.dest_tag (Thm.tag boolTheory.TRUTH)))\n",
   "  val first = Exn.capture admit ()\n",
   "  val _ = hhLearnSessionProbe.replay_override := NONE\n",
   "  val disk = disk_theorem andalso (case first of Exn.Res _ => true\n",
   "    | _ => false)\n",
   "in hhLearnSessionProbe.boundary_result := SOME\n",
   "  {conclusion = conclusion, hypotheses = hypotheses, oracle = oracle,\n",
   "   disk = disk}\n",
   "end\n"]

fun generate_and_run () =
  let
    val source_path = OS.Path.concat
      (Globals.HOLDIR, "src/holyhammer/hhLearnSession.sml")
    val temporary = OS.FileSys.tmpName () ^ "-hhLearnSessionProbe.sml"
    val source = read_file source_path
    val replacements =
      [("structure hhLearnSession :> hhLearnSession =",
        "structure hhLearnSessionInstrumented ="),
       ("holyhammer.learning.view-token",
        "holyhammer.learning.view-token.probe"),
       ("holyhammer-learning-session",
        "holyhammer-learning-session.probe"),
       ("Theory.register_hook (\"hhLearnSession\", theory_hook)",
        "Theory.register_hook (\"hhLearnSession.probe\", theory_hook)"),
       ("val captured_namespace = namespace_theorems ()",
        "val captured_namespace = " ^
        "hhLearnSessionProbe.namespace_thms namespace_theorems ()"),
       ("hhTheoryInventory.capture_runtime context",
        "hhLearnSessionProbe.capture_runtime context"),
       ("hhLearnBase.capture_theory",
        "hhLearnSessionProbe.capture_theory"),
       ("mlFeature.sfea_of_goal_in_with_checkpoint checkpoint context " ^
          "true goal",
        "hhLearnSessionProbe.captured_goal_features checkpoint context goal"),
       ("hhLearnBase.load_with_checkpoint",
        "hhLearnSessionProbe.load_with_checkpoint"),
       ("hhLearnAssemble.assemble_store",
        "hhLearnSessionProbe.assemble_store"),
       ("val theorem = hhReconstruct.checked_result_theorem result",
        "val theorem = hhLearnSessionProbe.boundary_theorem result")]
    val generated = foldl replace_once source replacements ^
      probe_driver ^ boundary_driver
    val run = Exn.capture (fn () =>
      (write_file temporary generated; PolyML.use temporary)) ()
    val _ = OS.FileSys.remove temporary handle OS.SysErr _ => ()
  in Exn.release run end

fun hook_contract () =
  (case !result of
       SOME value => value
     | NONE =>
         (generate_and_run ();
          valOf (!result)))

fun boundary_contract () =
  (ignore (hook_contract ()); valOf (!boundary_result))

end
