open HolKernel boolLib testutils
val batching_load = use
val _ = batching_load "/tmp/hh-observer-batching-005-dgu4gsil/core/HOLSource.sig"
val _ = print "BATCHING-LOADED /tmp/hh-observer-batching-005-dgu4gsil/core/HOLSource.sig\n"
val _ = batching_load "/tmp/hh-observer-batching-005-dgu4gsil/core/HOLSource.sml"
val _ = print "BATCHING-LOADED /tmp/hh-observer-batching-005-dgu4gsil/core/HOLSource.sml\n"
val _ = batching_load "/tmp/hh-observer-batching-005-dgu4gsil/core/quse.sig"
val _ = print "BATCHING-LOADED /tmp/hh-observer-batching-005-dgu4gsil/core/quse.sig\n"
val _ = batching_load "/tmp/hh-observer-batching-005-dgu4gsil/core/quse.sml"
val _ = print "BATCHING-LOADED /tmp/hh-observer-batching-005-dgu4gsil/core/quse.sml\n"
(* The shared transaction guard also protects an unobserved reader. *)
open HolKernel boolLib testutils
fun check name b = (tprint name; if b then OK () else die name)
exception PassiveStop
val passive_probes = ref [PolyThread.Thread.getAttributes ()]
fun quse_passive_probe () =
  passive_probes:=PolyThread.Thread.getAttributes () :: !passive_probes
fun source text = let
  val path=OS.FileSys.tmpName ()
  val out=TextIO.openOut path
  val _=(TextIO.output (out,text); TextIO.closeOut out)
in path end
fun use_file path = QUse.prim_use {quietOpen=true} path
fun safe (PolyThread.Thread.InterruptState PolyThread.Thread.InterruptAsynch) =
      PolyThread.Thread.InterruptState PolyThread.Thread.InterruptAsynchOnce
  | safe attr = attr
fun same_passive (old : QUse.passive_state) (now : QUse.passive_state) =
  #initialized old = #initialized now andalso #writes old = #writes now andalso
  #command_writes old = #command_writes now andalso
  #commands now = #commands old +
    (if #initialized old andalso not (Option.isSome (#command_writes old))
     then 1 else 0)
fun scenario mode kind = let
  val original = PolyThread.Thread.getAttributes ()
  val _ = PolyThread.Thread.setAttributes
    [PolyThread.Thread.InterruptState mode]
  fun body () = let
    val _ = QUse.observer:=NONE
    val attributes = PolyThread.Thread.getAttributes ()
    val initial = QUse.passiveState ()
    val _ = passive_probes:=[]
    val inner = source "val _ = quse_passive_probe ();\n"
    val text = case kind of
        "normal" => "val _ = quse_passive_probe ();\n"
      | "failure" => "val _ = (quse_passive_probe (); raise PassiveStop);\n"
      | "interrupt" => "val _ = (quse_passive_probe (); raise Interrupt);\n"
      | _ => "val _ = (quse_passive_probe (); " ^
          "QUse.prim_use {quietOpen=true} \"" ^ inner ^
          "\"; quse_passive_probe ());\n"
    val path = source text
    val result = Exn.capture use_file path
    val following = QUse.passiveState ()
    val restored = PolyThread.Thread.getAttributes () = attributes
    val count = if kind="nested" then 3 else 1
    val body_attributes = length (!passive_probes)=count andalso
      List.all (fn xs => xs=map safe attributes) (!passive_probes)
    val status = case (kind,result) of
        ("failure",Exn.Exn PassiveStop) => true
      | ("interrupt",Exn.Exn Interrupt) => true
      | ("normal",Exn.Res ()) => true
      | ("nested",Exn.Res ()) => true
      | _ => false
    val balanced = same_passive initial following
    (* A clean successor exercises the same entry/cleanup path after faults. *)
    val successor_before = QUse.passiveState ()
    val successor = Exn.capture use_file inner
    val successor_after = QUse.passiveState ()
    val _ = (OS.FileSys.remove path; OS.FileSys.remove inner)
  in restored andalso body_attributes andalso status andalso balanced andalso
     same_passive successor_before successor_after andalso
     PolyThread.Thread.getAttributes ()=attributes andalso
     (case successor of Exn.Res () => true | _ => false)
  end
  val result = Exn.capture body ()
  val _ = PolyThread.Thread.setAttributes original
in Exn.release result end
val _ = List.app (fn (label,mode) => List.app (fn kind =>
  check ("QUse NONE " ^ label ^ " " ^ kind ^
         " restores attributes and passive accounting") (scenario mode kind))
  ["normal","failure","interrupt","nested"])
  [("sync",PolyThread.Thread.InterruptSynch),
   ("async",PolyThread.Thread.InterruptAsynch),
   ("once",PolyThread.Thread.InterruptAsynchOnce),
   ("defer",PolyThread.Thread.InterruptDefer)]
