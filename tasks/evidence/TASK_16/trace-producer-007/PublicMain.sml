(* Fixed maximum public startup. No result marker precedes check/resolve. *)
val _ = load "PublicConsumer";
structure PublicMain =
struct
open HolKernel
fun env name = valOf (OS.Process.getEnv name)
fun lines path = let
  val f = TextIO.openIn path
  fun loop acc = case TextIO.inputLine f of NONE => rev acc
    | SOME s => let val n=size s
        val _ = if n>0 andalso String.sub(s,n-1) = #"\n" then ()
                else raise Fail "input line lacks newline"
      in loop (String.substring(s,0,n-1)::acc) end
  val result = loop []
  val _ = TextIO.closeIn f
in result end
fun emit_resources () = let
  fun resource path = app (fn line =>
    if List.exists (fn prefix => String.isPrefix prefix line)
      ["VmHWM:","VmRSS:","rchar:","wchar:","read_bytes:","write_bytes:"]
    then print ("PUBLIC_RESOURCE\t" ^ line ^ "\n") else ()) (lines path)
  val _ = resource "/proc/self/status"
  val _ = resource "/proc/self/io"
  val stat = case lines "/proc/self/stat" of [s] => s
    | _ => raise Fail "unexpected proc stat"
  fun close i = if i < 0 then raise Fail "bad proc stat"
    else if String.sub(stat,i) = #")" then i else close (i-1)
  val fields = String.tokens (fn c => c = #" ")
    (String.extract(stat,close (size stat-1)+2,NONE))
  val _ = print ("PUBLIC_CPU\tuser_ticks\t" ^ List.nth(fields,11) ^ "\n")
  val _ = print ("PUBLIC_CPU\tsystem_ticks\t" ^ List.nth(fields,12) ^ "\n")
in TextIO.flushOut TextIO.stdOut end
fun emit_witness () = let
  val reader=TheoryReader.witness_stats ()
  val cert=AllBindingAuthority.witness_stats ()
  fun i n=Int.toString n
  fun z n=IntInf.toString n
  val _ = print ("WITNESS_READER\t" ^ i (#files reader) ^ "\t" ^
    z (#bytes reader) ^ "\t" ^ z (#read_us reader) ^ "\t" ^
    z (#hash_us reader) ^ "\t" ^ z (#decode_us reader) ^ "\t" ^
    z (#seal_us reader) ^ "\t" ^ z (#seal_hash_us reader) ^ "\t" ^
    i (#current_calls reader) ^ "\t" ^ z (#current_us reader) ^ "\n")
  val _ = print ("WITNESS_AUTHORITY\t" ^ i (#unique cert) ^ "\t" ^
    z (#receipt_us cert) ^ "\t" ^ z (#snapshot_us cert) ^ "\t" ^
    z (#decode_us cert) ^ "\t" ^ z (#certification_us cert) ^ "\t" ^
    z (#whole_us cert) ^ "\n")
in TextIO.flushOut TextIO.stdOut end
fun run () = let
val _ = QUse.trace_window "setup" (fn () => load "numLib")
val _ = QUse.trace_window "setup" (fn () =>
  loadPath := lines (env "TASK07_PATHS") @ !loadPath)
val theories = QUse.trace_window "setup" (fn () =>
  lines (env "TASK07_THEORIES"))
val _ = QUse.trace_window "setup" (fn () =>
  if length theories=279 then () else raise Fail "theory count")
val _ = app (fn name => load (name ^ "Theory")) theories
val trace_marker = QUse.trace_stop ()
val _ = print ("TRACE_MARKER\t" ^ Int.toString trace_marker ^ "\n")
val _ = print "PUBLIC_POSTTHEORY\n"
val _ = TextIO.flushOut TextIO.stdOut
val imports = lines (env "HH_ALL_IMPORT_ORDER")
val _ = if length imports=286 then () else raise Fail "import count"
val boot = case TheoryReader.bootstrap_seal imports of SOME b => b
  | NONE => raise Fail "bootstrap seal unavailable"
val _ = if TheoryReader.bootstrap_digest boot = env "HH_ALL_BOOT_DIGEST"
        then () else raise Fail "trusted bootstrap root differs"
val root = AllBindingAuthority.establish boot
val _ = GlobalObserver.start boot
val _ = GlobalObserver.run "new_theory \"Task07Profile\";"
val goal_row = case lines (env "TASK07_GOALS") of row::_ => row
  | [] => raise Fail "missing goal"
val (goal_id,thy,name) = case String.fields (fn c => c = #"\t") goal_row of
    [id,thy,name,"128"] => (id,thy,name) | _ => raise Fail "bad goal row"
val _ = if (goal_id,thy,name)=("integral/gauge'","integral","gauge'")
        then () else raise Fail "wrong first goal"
val goal = dest_thm (DB.fetch thy name)
val expected_row = case lines (env "HH_EXPECTED_FIRST") of [row] => row
  | _ => raise Fail "expected ranking format"
val expected_names = case String.fields (fn c => c = #"\t") expected_row of
    [id,names] => if id=goal_id then String.tokens (fn c => c = #",") names
                  else raise Fail "expected goal differs"
  | _ => raise Fail "expected ranking fields"
val _ = if length expected_names=128 then () else raise Fail "ranking length"
val _ = PublicConsumer.install {boot=boot,root=root,
  snapshot=env "HH_ALL_SNAPSHOT",receipt=env "HH_ALL_RECEIPT",
  oracle=env "HH_ALL_ORACLE",goal=goal}
val _ = PublicConsumer.first {goal=goal,goal_id=goal_id,
  expected_names=expected_names}
val _ = QUse.trace_report ()
val _ = emit_witness ()
val _ = PublicConsumer.verify_after ()
val _ = emit_resources ()

in () end
end
