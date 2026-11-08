(* Exercise the real QUse compiler boundary with a captured mock observer. *)
open HolKernel boolLib testutils
fun check name b = (tprint name; if b then OK () else die name)
exception BulkStop
exception BulkCleanup
val bulk_effect : (unit -> unit) ref = ref (fn () => ())
fun quse_bulk_effect () = (!bulk_effect) ()
val bulk_switch : (unit -> unit) ref = ref (fn () => ())
fun quse_bulk_switch () = (!bulk_switch) ()
val bulk_lookup : (unit -> unit) ref = ref (fn () => ())
val opened = ref false
val chunks : (string * string) list ref = ref []
val trace : string list ref = ref []
val delivered = ref 0
val namespace_calls = ref 0
val begin_calls = ref 0
val end_calls = ref 0
val violations = ref 0
val end_error = ref NONE : exn option ref
val chunk_error = ref NONE : exn option ref
val finish_error = ref NONE : exn option ref
val violation_effect : (unit -> unit) ref = ref (fn () => ())
val command_error = ref NONE : exn option ref
fun event text = trace := text :: !trace
fun seen label = String.concat (map #2 (List.filter
  (fn (owner,_) => owner=label) (rev (!chunks))))
fun consumed_prefix label text required =
  String.isPrefix required (seen label) andalso
  String.isPrefix (seen label) text
fun namespace (ns : PolyML.NameSpace.nameSpace) = let
  fun visit f x = (namespace_calls:= !namespace_calls+1; f x)
in {
  lookupVal=visit (fn name =>
    (if name="quse_bulk_effect" then (!bulk_lookup) () else ();
     #lookupVal ns name)), enterVal=visit (#enterVal ns),
  allVal=visit (#allVal ns), lookupType=visit (#lookupType ns),
  enterType=visit (#enterType ns), allType=visit (#allType ns),
  lookupFix=visit (#lookupFix ns), enterFix=visit (#enterFix ns),
  allFix=visit (#allFix ns), lookupStruct=visit (#lookupStruct ns),
  enterStruct=visit (#enterStruct ns), allStruct=visit (#allStruct ns),
  lookupSig=visit (#lookupSig ns), enterSig=visit (#enterSig ns),
  allSig=visit (#allSig ns), lookupFunct=visit (#lookupFunct ns),
  enterFunct=visit (#enterFunct ns), allFunct=visit (#allFunct ns)
} : PolyML.NameSpace.nameSpace end
fun hooks label : QUse.observer = {
  namespace=namespace PolyML.globalNameSpace,
  command_open=fn () => (case !command_error of NONE => !opened
    | SOME exn => raise exn),
  begin_command=fn () => (opened:=true; begin_calls:= !begin_calls+1),
  end_command=fn error =>
    (opened:=false; end_calls:= !end_calls+1; end_error:=error;
     event (label ^ ":finish");
     case !finish_error of NONE => () | SOME exn => raise exn),
  boundary=fn text => event (label ^ ":" ^ text),
  read_chunk=fn text =>
    (if size text > 0 andalso size text <= 4096 then ()
     else raise Fail "invalid source chunk size";
     delivered:= !delivered+1; chunks:=(label,text) :: !chunks;
     event (label ^ ":chunk");
     case !chunk_error of NONE => () | SOME exn => raise exn),
  violation=fn () =>
    (violations:= !violations+1; event (label ^ ":violation");
     (!violation_effect) ())}
fun reset () =
  (QUse.observer:=NONE; opened:=false; chunks:=[]; trace:=[];
   delivered:=0; namespace_calls:=0; begin_calls:=0; end_calls:=0;
   violations:=0; end_error:=NONE; chunk_error:=NONE; finish_error:=NONE;
   command_error:=NONE;
   violation_effect:=(fn () => ());
   bulk_effect:=(fn () => ()); bulk_switch:=(fn () => ());
   bulk_lookup:=(fn () => ()))
fun source text = let
  val path=OS.FileSys.tmpName ()
  val out=TextIO.openOut path
  val _=TextIO.output (out,text)
  val _=TextIO.closeOut out
in path end
fun use_file path = QUse.prim_use {quietOpen=true} path
fun remove path = OS.FileSys.remove path

fun reader_text path = let
  val {read,...} = HOLSource.fileToReader {quietOpen=true,print=print} path
  fun take acc = case read () of NONE => String.implode (rev acc)
    | SOME c => take (c::acc)
in take [] end
fun report name text = print (name ^ ":bytes=" ^ Int.toString (size text) ^
  ":head=" ^ String.toString (String.substring (text,0,Int.min (100,size text))) ^
  ":tail=" ^ String.toString (String.extract (text,Int.max (0,size text-100),NONE)) ^ "\n")
val _ = reset ()
val empty = source ""
val empty_oracle = reader_text empty
val _ = report "EMPTY_READER" empty_oracle
val _ = QUse.observer:=SOME (hooks "empty")
val _ = use_file empty
val _ = report "EMPTY_DELIVERED" (seen "empty")
val _ = print ("EMPTY_COUNTS:chunks=" ^ Int.toString (!delivered) ^
  ":begin=" ^ Int.toString (!begin_calls) ^ ":end=" ^ Int.toString (!end_calls) ^ "\n")
val _ = remove empty
val _ = reset ()
val raw = String.implode (List.tabulate (8193,fn _ => #" ")) ^
  "val _ = quse_bulk_effect ();\n"
val path = source raw
val expected = reader_text path
val _ = report "FULL_RAW" raw
val _ = report "FULL_READER" expected
val _ = bulk_effect:=(fn () =>
  (report "FULL_AT_THUNK" (seen "full");
   print ("THUNK_READER_PREFIX=" ^ Bool.toString
     (String.isPrefix (seen "full") expected) ^ "\n")))
val _ = QUse.observer:=SOME (hooks "full")
val _ = use_file path
val _ = report "FULL_DELIVERED" (seen "full")
val _ = print ("FULL_COUNTS:chunks=" ^ Int.toString (!delivered) ^
  ":begin=" ^ Int.toString (!begin_calls) ^ ":end=" ^ Int.toString (!end_calls) ^ "\n")
val _ = check "actual QUse deliveries equal independent char-reader oracle"
  (seen "full"=expected andalso seen "empty"="")
val _ = remove path
val _ = reset ()
