structure HOLSource :> HOLSource =
struct

fun I a = a

type fileline = {file: string, line: int, col: int}

structure ToSML = struct

  type args = {
    read: int -> string,
    filename: string,
    parseError: DString.dstring * HOLSourceAST.events -> int * int -> string -> unit,
    quietOpen: bool
  }
  type printer = {str: string -> unit, startSpan: int * int -> unit, stopSpan: unit -> unit}

  fun mkPushTranslator ({read, filename, parseError, quietOpen}:args) pr = let
    val {parseDec, body, events, parseError, ...} =
      HOLSourceParser.parseSML filename read parseError HOLSourceParser.initialScope
    val fileline = HOLSourceAST.mkFileline body events
    val expandDec = HOLSourceExpand.expandDec
      {parseError = parseError, quietOpen = quietOpen, fileline = fileline}
    val pr' = HOLSourcePrinter.mkPrinter (#line o fileline) pr
    fun push () =
      case parseDec () of
        NONE => (#str pr "\n"; true)
      | SOME dec => case expandDec dec of
          HOLSourceAST.DecExpansion {result = [], ...} => false
        | dec => (
          HOLSourcePrinter.printDecs parseError (rev (HOLSourceExpand.mkSemi [dec])) pr';
          false)
    in {fileline = fileline, push = push} end

  fun mkPullTranslator args = let
    val queue = ref []
    val atEnd = ref false
    val spans = ref []
    val cur = ref 0
    fun topspan () = case !spans of [] => 0 | (s, _) :: _ => s
    val {fileline, push} = mkPushTranslator args {
      str = fn s => queue := (topspan (), s) :: !queue,
      startSpan = fn s => spans := s :: !spans,
      stopSpan = fn () => spans := tl (!spans) }
    fun loop () =
      case !queue of
        (sp, s) :: rest => (queue := rest; cur := sp; s)
      | [] => if !atEnd then "" else (
        atEnd := push ();
        queue := rev (!queue);
        loop ())
    in {fileline = fn _ => fileline (!cur), read = loop} end

end

open HOLFileSys
type reader = {read: unit -> char option, fileline: unit -> fileline, eof: unit -> bool}
type source_reader =
  {reader: reader,
   attach: {deliver: string -> unit, work: (unit -> unit) -> unit} -> unit,
   drain: unit -> unit,
   drain_if_pending: unit -> unit}
type source_args =
  {quietOpen: bool, print: string -> unit, protect: (unit -> unit) -> unit}

fun exhaust_parser {read, close, fileline=_} =
  let
    fun recurse acc =
      case read () of
          "" => (close(); String.concat (List.rev acc))
        | s => recurse (s::acc)
  in
    recurse []
  end

type args = {quietOpen: bool, print: string -> unit}

fun file_to_parser ({quietOpen, print}:args) fname = let
  val instrm = openIn fname
  (* val isscript = String.isSuffix "Script.sml" fname *)
  val {fileline, read} = ToSML.mkPullTranslator
    {read = fn _ => input instrm,
     filename = fname,
     parseError = HOLSourceParser.filelineParseError print,
     quietOpen = quietOpen}
  in {read = read, fileline = fileline, close = fn () => closeIn instrm} end

fun string_to_parser ({quietOpen, print}:args) s = let
  val sr = ref s
  fun str_read _ = !sr before sr := ""
  val {fileline, read} = ToSML.mkPullTranslator
    {read = str_read, filename = "",
     parseError = HOLSourceParser.filelineParseError print,
     quietOpen = quietOpen}
  in {read = read, fileline = fileline, close = I} end

fun input_to_parser ({quietOpen, print}:args) fname inp = let
  val {fileline, read} = ToSML.mkPullTranslator
    {read = inp, filename = fname,
     parseError = HOLSourceParser.filelineParseError print,
     quietOpen = quietOpen}
  in {read = read, fileline = fileline, close = I} end

fun stream_to_parser args fname strm =
  input_to_parser args fname (fn _ => input strm)

fun inputFile args fname = exhaust_parser (file_to_parser args fname)
fun fromString args s = exhaust_parser (string_to_parser args s)

fun mkSourceReaderEOF protect {read, fileline, close} = let
  val i = ref 0
  val s = ref ""
  val eofp = ref false
  val lookahead = ref (read ())
  val prefetch_pending = ref false
  val close_pending = ref false
  val poisoned : exn option ref = ref NONE
  val attached = ref false
  val on_drain = ref (fn () => ())
  val on_pending_drain = ref (fn () => ())
  val on_error = ref (fn (_:exn) => ())
  fun attempt f = f () handle exn =>
    (((!on_error) exn handle _ => ()); raise exn)
  fun commit_span () =
    (s:= !lookahead; i:=0;
     prefetch_pending:= !s<>""; close_pending:= !s="")
  val before_advance = ref (fn () => protect commit_span)
  fun complete_pending () =
    if !close_pending then
      ((close ();
        protect (fn () => (close_pending:=false; eofp:=true)))
       handle exn =>
         (if !close_pending then poisoned:=SOME exn else (); raise exn))
    else if !prefetch_pending then
      ((let val next=read ()
        in protect (fn () => (lookahead:=next; prefetch_pending:=false)) end)
       handle exn =>
         (if !prefetch_pending then poisoned:=SOME exn else (); raise exn))
    else ()
  fun attach {deliver,work} =
    if !attached then raise Fail "source reader already attached"
    else let
      val consumed = ref (!i)
      val busy = ref false
      fun drain_current () =
        if !busy then raise Fail "reentrant source reader drain"
        else ((busy:=true;
          let val limit = !i
              fun loop () =
                if !consumed < 0 orelse !consumed > limit orelse
                   limit > size (!s) then
                  raise Fail "invalid source reader cursor"
                else if !consumed = limit then () else let
                  val count = Int.min (4096,limit - !consumed)
                  val text = String.substring (!s,!consumed,count)
                  (* Consume before delivery, including a callback that fails. *)
                  val _ = consumed := !consumed + count
                in deliver text; loop () end
          in loop (); busy:=false end)
          handle exn => (busy:=false; raise exn))
      fun change_span () = (commit_span (); consumed:=0)
      fun advance () = (drain_current (); protect change_span)
      val drain = fn () => work drain_current
      fun drain_if_pending () =
        if !busy then raise Fail "reentrant source reader drain"
        else let val limit = !i in
          if !consumed < 0 orelse !consumed > limit orelse
             limit > size (!s) then raise Fail "invalid source reader cursor"
          else if !consumed=limit andalso not (Option.isSome (!poisoned))
            then ()
          else drain ()
        end
      val advance = fn () => work advance
      fun report exn = work (fn () => raise exn)
      fun install () =
        if !attached then raise Fail "source reader already attached"
        else (on_drain:=drain; on_pending_drain:=drain_if_pending;
              before_advance:=advance; on_error:=report;
              attached:=true)
    in attempt (fn () => protect install)
    end
  fun pull () = attempt (fn () =>
    (case !poisoned of SOME exn => raise exn | NONE => ();
     complete_pending ();
     if !eofp then () else ((!before_advance) (); complete_pending ())))
  fun doit () =
    if !eofp then NONE
    else if !i < size (!s) then SOME (String.sub(!s,!i)) before i := !i + 1
    else (pull(); doit())
  fun eof () = !eofp
  in {reader = {read = doit, fileline = fileline, eof = eof}, attach = attach,
      drain = fn () => attempt (!on_drain),
      drain_if_pending = fn () => attempt (!on_pending_drain)}
      : source_reader end

fun mkReaderEOF parser = #reader (mkSourceReaderEOF (fn f => f ()) parser)

fun fileToReader args fname = mkReaderEOF (file_to_parser args fname)
fun stringToReader args s = mkReaderEOF (string_to_parser args s)
fun inputToReader args fnm inp = mkReaderEOF (input_to_parser args fnm inp)
fun streamToReader args fnm strm = mkReaderEOF (stream_to_parser args fnm strm)

fun fileToSourceReader ({quietOpen,print,protect}:source_args) fname =
  mkSourceReaderEOF protect (file_to_parser {quietOpen=quietOpen,print=print} fname)
fun stringToSourceReader ({quietOpen,print,protect}:source_args) s =
  mkSourceReaderEOF protect (string_to_parser {quietOpen=quietOpen,print=print} s)
fun inputToSourceReader ({quietOpen,print,protect}:source_args) fnm inp =
  mkSourceReaderEOF protect
    (input_to_parser {quietOpen=quietOpen,print=print} fnm inp)
fun streamToSourceReader ({quietOpen,print,protect}:source_args) fnm strm =
  mkSourceReaderEOF protect
    (stream_to_parser {quietOpen=quietOpen,print=print} fnm strm)

end
