structure hhLearnBaseWorkerRetry :> hhLearnBaseWorkerRetry =
struct

exception InvalidHeap of string
exception WorkerFailure of string

val oos_markers =
  ["Run out of store - interrupting threads",
   "Failed to recover - exiting"]

fun out_of_store diagnostic =
  List.exists (fn marker => String.isSubstring marker diagnostic) oos_markers

fun explicit_heap text =
  case Int.fromString text of
      SOME value =>
        if value > 0 andalso Int.toString value = text then
          ["--maxheap", text]
        else raise InvalidHeap
          "HOL4_HAMMER_LEARN_MAXHEAP must be a positive integer"
    | NONE => raise InvalidHeap
        "HOL4_HAMMER_LEARN_MAXHEAP must be a positive integer"

(* A native heap's implicit limit is tried first.  --maxheap is a ceiling,
   not an eager allocation.  The exponential 16 GiB ceiling keeps unattended
   generation bounded while allowing an explicit limit for an exceptional
   individual theory. *)
fun heap_plan NONE =
      [[], ["--maxheap", "4096"], ["--maxheap", "8192"],
       ["--maxheap", "16384"]]
  | heap_plan (SOME text) = [explicit_heap text]

fun heap_label [] = "the native default"
  | heap_label ["--maxheap", size] = size ^ " MiB"
  | heap_label _ = "an explicit limit"

fun remove path = OS.FileSys.remove path handle OS.SysErr _ => ()

fun present path = OS.FileSys.access (path, [OS.FileSys.A_READ])
  handle OS.SysErr _ => false

fun read_text path =
  let
    val input = TextIO.openIn path
    val result = TextIO.inputAll input
      handle error => (TextIO.closeIn input handle _ => (); raise error)
  in
    result before TextIO.closeIn input
  end

fun diagnostic_text path = read_text path
  handle IO.Io _ => ""
       | OS.SysErr _ => ""

fun with_newline text =
  if text = "" orelse String.isSuffix "\n" text then text else text ^ "\n"

fun run {heap_override, executable, application_arguments, result_path,
         diagnostic_path, label, launch, decode, emit} =
  let
    fun cleanup () = (remove result_path; remove diagnostic_path)
    fun failed text =
      if out_of_store text then
        (emit (with_newline text);
         raise WorkerFailure (case heap_override of
             NONE => "learning-base worker exhausted the bounded heap " ^
               "retry plan for " ^ label ^ "; set " ^
               "HOL4_HAMMER_LEARN_MAXHEAP to override the 16384 MiB cap"
           | SOME size => "learning-base worker exhausted its configured " ^
               size ^ " MiB heap for " ^ label ^ "; increase " ^
               "HOL4_HAMMER_LEARN_MAXHEAP for this theory"))
      else
        (emit (with_newline text);
         raise WorkerFailure ("learning-base worker failed for " ^ label))
    fun attempt [] = raise WorkerFailure
          ("learning-base worker exhausted its heap retry plan for " ^ label)
      | attempt (runtime_arguments :: remaining) =
          let
            val _ = cleanup ()
            val argv = executable ::
              (runtime_arguments @ application_arguments)
            val status = launch {argv = argv, diagnostic = diagnostic_path}
            val text = diagnostic_text diagnostic_path
          in
            if OS.Process.isSuccess status then
              (emit (with_newline text);
               if present result_path then decode result_path
               else raise WorkerFailure
                 ("learning-base worker returned no result for " ^ label))
            else if out_of_store text andalso not (null remaining) then
              let
                val next = hd remaining
                val _ = emit ("hammer-learn-base: " ^ label ^
                  " exhausted Poly/ML store at " ^
                  heap_label runtime_arguments ^ "; retrying at " ^
                  heap_label next ^ "\n")
              in
                attempt remaining
              end
            else failed text
          end
    fun protected () = attempt (heap_plan heap_override)
  in
    (protected () before cleanup ())
    handle error => (cleanup (); raise error)
  end

end
