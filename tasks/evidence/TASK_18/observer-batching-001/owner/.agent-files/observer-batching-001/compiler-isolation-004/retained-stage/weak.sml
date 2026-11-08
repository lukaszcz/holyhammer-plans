(* Bare Poly/ML API shape: the weak target is a ref, never a hook record. *)
type observer =
  {namespace : PolyML.NameSpace.nameSpace, command_open : unit -> bool,
   begin_command : unit -> unit, end_command : exn option -> unit,
   boundary : string -> unit, read_chunk : string -> unit,
   violation : unit -> unit};
val _ = (print "CHECKPOINT after original line 6\n"; TextIO.flushOut TextIO.stdOut);
val observer : observer option ref = ref NONE;
val _ = (print "CHECKPOINT after original line 7\n"; TextIO.flushOut TextIO.stdOut);
val registry = Weak.weak (NONE : observer option ref option);
val _ = (print "CHECKPOINT after original line 8\n"; TextIO.flushOut TextIO.stdOut);
val opens = ref 0;
val _ = (print "CHECKPOINT after original line 9\n"; TextIO.flushOut TextIO.stdOut);
fun original_open () = (opens:= !opens+1; true);
val _ = (print "CHECKPOINT after original line 10\n"; TextIO.flushOut TextIO.stdOut);
val supplied : observer =
  {namespace=PolyML.globalNameSpace,command_open=original_open,
   begin_command=fn () => (),end_command=fn _ => (),
   boundary=fn _ => (),read_chunk=fn _ => (),violation=fn () => ()};
val _ = (print "CHECKPOINT after original line 14\n"; TextIO.flushOut TextIO.stdOut);
fun retained_open (token : observer option ref) (command : unit -> bool)
    () = (Weak.touch token; command ());
val _ = (print "CHECKPOINT helper\n"; TextIO.flushOut TextIO.stdOut);
fun install (h : observer) = let
  val token : observer option ref = ref NONE
  val installed : observer =
    {namespace= #namespace h,
     command_open=retained_open token (#command_open h),
     begin_command= #begin_command h,end_command= #end_command h,
     boundary= #boundary h,read_chunk= #read_chunk h,
     violation= #violation h}
  val _ = token:=SOME installed
  val _ = registry:=SOME token
in observer:=SOME installed end;
val _ = (print "CHECKPOINT after original line 25\n"; TextIO.flushOut TextIO.stdOut);
fun authorized h = case !registry of NONE => false | SOME token => let
  val result = case !token of NONE => false | SOME owner =>
    PolyML.pointerEq (h,owner)
  val _ = Weak.touch token
in result end;
val _ = (print "CHECKPOINT after original line 30\n"; TextIO.flushOut TextIO.stdOut);
fun check name b = if b then print (name ^ " PASS\n")
  else raise Fail name;
val _ = (print "CHECKPOINT after original line 32\n"; TextIO.flushOut TextIO.stdOut);
fun exercise () = let
  val _ = install supplied
  val installed = valOf (!observer)
  val _ = check "installed owner" (authorized installed)
  val _ = check "supplied record unregistered" (not (authorized supplied))
  val _ = check "delegate once"
    (#command_open installed () andalso !opens=1)
  val _ = check "other callbacks copied"
    (PolyML.pointerEq (#read_chunk installed,#read_chunk supplied) andalso
     PolyML.pointerEq (#boundary installed,#boundary supplied) andalso
     PolyML.pointerEq (#violation installed,#violation supplied) andalso
     PolyML.pointerEq (#begin_command installed,#begin_command supplied)
     andalso PolyML.pointerEq (#end_command installed,#end_command supplied))
  val _ = observer:=NONE
  val _ = observer:=SOME installed
  val _ = check "same installed ABA" (authorized installed)
in observer:=NONE end;
val _ = (print "CHECKPOINT after original line 49\n"; TextIO.flushOut TextIO.stdOut);
val _ = exercise ();
val _ = (print "CHECKPOINT after original line 50\n"; TextIO.flushOut TextIO.stdOut);
val _ = PolyML.fullGC ();
val _ = (print "CHECKPOINT after original line 51\n"; TextIO.flushOut TextIO.stdOut);
val _ = PolyML.fullGC ();
val _ = (print "CHECKPOINT after original line 52\n"; TextIO.flushOut TextIO.stdOut);
val _ = check "unrooted cycle collected" (not (Option.isSome (!registry)));
val _ = (print "CHECKPOINT after original line 53\n"; TextIO.flushOut TextIO.stdOut);
