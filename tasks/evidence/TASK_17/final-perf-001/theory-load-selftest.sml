open HolKernel
fun lines path = let
  val input = TextIO.openIn path
  fun loop acc = case TextIO.inputLine input of NONE => rev acc
    | SOME s => loop (String.substring (s,0,size s-1)::acc)
  val result = loop []
  val _ = TextIO.closeIn input
in result end
val _ = loadPath := lines (valOf (OS.Process.getEnv "HHDELTA_PATHS")) @ !loadPath
val theories = lines (valOf (OS.Process.getEnv "HHDELTA_THEORIES"))
val _ = app (fn theory => load (theory ^ "Theory")) theories
val _ = print ("TASK17_FIXED_THEORY_LOAD_OK " ^ Int.toString (length theories) ^ "\n")
