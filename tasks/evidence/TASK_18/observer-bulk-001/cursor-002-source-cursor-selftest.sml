open HolKernel boolLib testutils
fun check name b = (tprint name; if b then OK () else die name)
exception CursorStop
val depth = ref 0
val work_calls = ref 0
fun work f = let
  val _ = depth:= !depth+1
  val _ = work_calls:= !work_calls+1
  val result = Exn.capture f ()
  val _ = depth:= !depth-1
in Exn.release result end
fun take ({read,...} : HOLSource.reader) = let
  fun loop acc = case read () of NONE => String.implode (rev acc)
    | SOME c => loop (c::acc)
in loop [] end
val args = {quietOpen=true,print=print}
val text = "val _ = ignore \"" ^
  String.implode (List.tabulate (8193,fn _ => #"x")) ^ "\";\n"
fun exercise name legacy (cursor : HOLSource.source_reader) = let
  val expected = take legacy
  val _ = (depth:=0; work_calls:=0)
  val chunks = ref []
  fun deliver s =
    if !depth<>1 orelse size s=0 orelse size s>4096 then
      raise Fail "cursor delivery outside complete work seam"
    else chunks:=s :: !chunks
  val _ = #attach cursor {deliver=deliver,work=work}
  val _ = #drain cursor ()
  val early = null (!chunks)
  val actual = take (#reader cursor)
  val _ = #drain cursor ()
  val delivered = String.concat (rev (!chunks))
in check name (early andalso actual=expected andalso delivered=expected
     andalso !depth=0 andalso !work_calls<100
     andalso List.exists (fn s => size s=4096) (!chunks)) end
val _ = exercise "source cursor string API preserves the legacy char oracle"
  (HOLSource.stringToReader args text)
  (HOLSource.stringToSourceReader args text)
fun input () = let val pending = ref text in fn _ =>
  if !depth<>0 then raise Fail "ordinary parser entered observer work seam"
  else let val s= !pending in pending:=""; s end end
val _ = exercise "source cursor input parser stays outside observer work"
  (HOLSource.inputToReader args "cursor-input" (input ()))
  (HOLSource.inputToSourceReader args "cursor-input" (input ()))
val path = OS.FileSys.tmpName ()
val out = TextIO.openOut path
val _ = (TextIO.output (out,text); TextIO.closeOut out)
val _ = exercise "source cursor file API preserves consumed bytes exactly"
  (HOLSource.fileToReader args path) (HOLSource.fileToSourceReader args path)
val stream1 = TextIO.openIn path
val stream2 = TextIO.openIn path
val _ = exercise "source cursor stream API preserves consumed bytes exactly"
  (HOLSource.streamToReader args path stream1)
  (HOLSource.streamToSourceReader args path stream2)
val _ = (TextIO.closeIn stream1; TextIO.closeIn stream2)
val _ = OS.FileSys.remove path
val expected = take (HOLSource.stringToReader args text)
val once = HOLSource.stringToSourceReader args text
val original = ref []
val replacement = ref false
val _ = #attach once {deliver=fn s => original:=s :: !original,work=work}
val second = Exn.capture (#attach once)
  {deliver=fn _ => replacement:=true,work=work}
val _ = take (#reader once)
val _ = #drain once ()
val _ = check "source cursor attach is once-only and retains its first sink"
  ((case second of Exn.Exn (Fail _) => true | _ => false) andalso
   not (!replacement) andalso String.concat (rev (!original))=expected)
val late = HOLSource.stringToSourceReader args text
val _ = #read (#reader late) ()
val _ = #read (#reader late) ()
val late_chunks = ref []
val _ = #attach late {deliver=fn s => late_chunks:=s :: !late_chunks,work=work}
val _ = #drain late ()
val before_read = null (!late_chunks)
val _ = take (#reader late)
val _ = #drain late ()
val _ = check "source cursor late attach never publishes earlier consumption"
  (before_read andalso String.concat (rev (!late_chunks))=
    String.extract (expected,2,NONE))
fun failing cause = let
  val cursor = HOLSource.stringToSourceReader args text
  val chunks = ref []
  val raised = ref false
  val read_count = ref 0
  val _ = (depth:=0; work_calls:=0)
  fun deliver s =
    (if !depth=1 then () else raise Fail "missing cursor work scope";
     chunks:=s :: !chunks;
     if size s=4096 andalso not (!raised) then
       (raised:=true; raise cause) else ())
  val _ = #attach cursor {deliver=deliver,work=work}
  fun consume () = case #read (#reader cursor) () of NONE => ()
    | SOME _ => (read_count:= !read_count+1; consume ())
  val result = Exn.capture consume ()
  val stopped_after = !read_count
  val _ = #drain cursor ()
  val prefix = String.concat (rev (!chunks))
  val same = case (cause,result) of
      (CursorStop,Exn.Exn CursorStop) => true
    | (Interrupt,Exn.Exn Interrupt) => true
    | _ => false
  val _ = consume ()
  val _ = #drain cursor ()
in same andalso !raised andalso !depth=0
   andalso prefix=String.substring (expected,0,stopped_after)
   andalso String.concat (rev (!chunks))=expected end
val _ = check "source cursor failing delivery is consumed before retry"
  (failing CursorStop)
val _ = check "source cursor Interrupt retains cause and balanced work scope"
  (failing Interrupt)
