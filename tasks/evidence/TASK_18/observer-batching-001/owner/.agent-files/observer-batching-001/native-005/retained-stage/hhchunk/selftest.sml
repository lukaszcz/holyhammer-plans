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
(* Independent old character-source oracle. Run in fresh trusted state0. *)
val _ = load "hhAuthority"
open HolKernel boolLib testutils
fun check name b = (tprint name; if b then OK () else die name)
val boot = valOf (TheoryReader.bootstrap_seal ["bool", "coreboolSupport"])
val _ = hhAuthority.observe boot
fun frame s = Int.toString (size s) ^ ":" ^ s
fun hash xs = valOf (TheorySHA256.digest (String.concat (map frame xs)))
datatype input = Character of char | Chunk of string | Boundary of string
fun oracle inputs = let
  val source = ref []
  val segments = ref []
  fun flush () =
    (segments := ("source",String.implode (rev (!source))) :: !segments;
     source := [])
  fun feed (Character c) = source := c :: !source
    | feed (Chunk s) = List.app (fn c => feed (Character c)) (String.explode s)
    | feed (Boundary s) = (flush (); segments := ("boundary",s) :: !segments)
  val _ = List.app feed inputs
  val _ = flush ()
in String.concat (map (fn (tag,text) => frame tag ^ frame text)
                     (rev (!segments))) end
fun deliver (Character c) = hhGlobalObserver.read_char c
  | deliver (Chunk s) = hhGlobalObserver.read_chunk s
  | deliver (Boundary s) = hhGlobalObserver.boundary s
fun run name inputs = let
  val previous = valOf (hhGlobalObserver.context_lineage ())
  val expected = hash ["command-v1",previous,oracle inputs,""]
  val _ = hhGlobalObserver.begin_command ()
  val _ = List.app deliver inputs
  val _ = hhGlobalObserver.end_command NONE
in check name (hhGlobalObserver.context_lineage () = SOME expected) end
fun chunks width text = let
  fun split n = if n=size text then [] else let
    val count = Int.min (width,size text-n)
  in Chunk (String.substring (text,n,count)) :: split (n+count) end
in split 0 end
val text = String.implode (List.tabulate (8195,fn i =>
  Char.chr (32 + i mod 90)))
val _ = run "observer empty chunks preserve old empty source framing"
  [Chunk "",Boundary "",Chunk ""]
val _ = run "observer partition1 matches the old character oracle"
  (chunks 1 text)
val _ = run "observer partition4096 matches the old character oracle"
  (chunks 4096 text)
val _ = run "observer mixed REPL and nested file chunks preserve source order"
  [Character #"a",Chunk "bc",Boundary "QUse.begin:outer",
   Chunk "d",Character #"e",Boundary "QUse.begin:inner",Chunk "fgh",
   Boundary "QUse.end:inner",Character #"i",Chunk "j",
   Boundary "QUse.end:outer",Character #"k"]
(* Both policies retain the independent old framed-character lineage. *)
val query_hooks : QUse.observer =
  {namespace=hhGlobalObserver.namespace,
   command_open=hhGlobalObserver.command_open,
   begin_command=hhGlobalObserver.begin_command,
   end_command=hhGlobalObserver.end_command,
   boundary=hhGlobalObserver.boundary,
   read_chunk=hhGlobalObserver.read_chunk,
   violation=hhGlobalObserver.note_unobserved}
fun query_lineage name policy = let
  val path = OS.FileSys.tmpName ()
  val out = TextIO.openOut path
  val _ = TextIO.output (out,
    "val _ = List.app (fn s => ignore (String.size s)) [\"a\",\"b\"];\n")
  val _ = TextIO.closeOut out
  val reader = HOLSource.fileToReader {quietOpen=true,print=print} path
  fun take acc = case #read reader () of NONE => rev acc
    | SOME c => take (Character c :: acc)
  val inputs = Boundary ("QUse.begin:" ^ path) ::
    take [] @ [Boundary ("QUse.end:" ^ path)]
  val previous = valOf (hhGlobalObserver.context_lineage ())
  val expected = hash ["command-v1",previous,oracle inputs,""]
  val _ = QUse.install_observer {hooks=SOME query_hooks,policy=policy}
  val result = Exn.capture (QUse.prim_use {quietOpen=true}) path
  val _ = QUse.install_observer {hooks=NONE,policy=QUse.Eager}
  val _ = OS.FileSys.remove path
in check name ((case result of Exn.Res () => true | _ => false) andalso
     hhGlobalObserver.context_lineage () = SOME expected) end
val _ = query_lineage "eager QUse matches exact framed character lineage"
  QUse.Eager
val _ = query_lineage "deferred QUse matches exact framed character lineage"
  QUse.DeferPureQueries
val _ = run "observer source quota includes boundary label bytes exactly"
  [Chunk (String.implode (List.tabulate (4*1024*1024-1,fn _ => #"x"))),
   Boundary "X",Chunk ""]
val _ = hhGlobalObserver.begin_command ()
val _ = hhGlobalObserver.read_chunk
  (String.implode (List.tabulate (4*1024*1024,fn _ => #"x")))
val _ = hhGlobalObserver.boundary "X"
val _ = hhGlobalObserver.end_command NONE
val _ = check "observer one byte beyond source quota revokes authority"
  (not (hhGlobalObserver.current ()))
val _ = load "holyHammer"
val _ = batching_load "/tmp/hh-observer-batching-005-dgu4gsil/hhchunk/holyHammer-under-test.sml"
val _ = print "BATCHING-CALLER-LOADED holyHammer\n"
