(* Narrow reader counter check, starting from the instrumented kernel heap. *)
open HolKernel testutils
fun check s b = (tprint s; if b then OK () else die s)
fun env n = valOf (OS.Process.getEnv n)
fun lines p = let val f=TextIO.openIn p
  fun loop acc = case TextIO.inputLine f of NONE => rev acc | SOME s =>
    if size s>0 andalso String.sub(s,size s-1) = #"\n" then
      loop (String.substring(s,0,size s-1)::acc) else raise Fail "newline"
  val v=loop [] val _=TextIO.closeIn f in v end
fun emit label (r : {files:int,bytes:IntInf.int,read_us:IntInf.int,
  hash_us:IntInf.int,decode_us:IntInf.int,seal_us:IntInf.int,
  seal_hash_us:IntInf.int,current_calls:int,current_us:IntInf.int}) = print (label ^ "\t" ^ Int.toString (#files r) ^ "\t" ^
  IntInf.toString (#bytes r) ^ "\t" ^ IntInf.toString (#read_us r) ^ "\t" ^
  IntInf.toString (#hash_us r) ^ "\t" ^ IntInf.toString (#decode_us r) ^
  "\t" ^ IntInf.toString (#seal_us r) ^ "\t" ^
  IntInf.toString (#seal_hash_us r) ^ "\n")
val base=TheoryReader.witness_stats ()
val _ = emit "COUNTER_BASE" base
val _ = check "kernel heap contains two measured import digests"
  (#files base=2 andalso #bytes base>0 andalso #hash_us base>0)
val expected=lines (env "HH_ALL_IMPORT_ORDER")
val _ = loadPath := lines (env "TASK07_PATHS") @ !loadPath
val _ = app (fn n => load (n ^ "Theory")) (List.take(expected,44))
val after=TheoryReader.witness_stats ()
val _ = check "reader counters follow 44 real imports"
  (#files after=44 andalso #bytes after > #bytes base andalso
   #hash_us after > #hash_us base)
val receipt=valOf (TheoryReader.bootstrap_seal (List.take(expected,44)))
val final=TheoryReader.witness_stats ()
val _ = check "seal preserves current receipt"
  (TheoryReader.bootstrap_fresh receipt andalso #seal_us final>= #seal_hash_us final)
val _ = emit "COUNTER_44" final
