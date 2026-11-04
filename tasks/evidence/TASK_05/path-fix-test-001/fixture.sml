fun join a b = OS.Path.concat (a, b)

fun is_dir path = OS.FileSys.isDir path handle OS.SysErr _ => false

fun readable path =
  OS.FileSys.access (path, [OS.FileSys.A_READ])
  handle OS.SysErr _ => false

fun executable path =
  OS.FileSys.access (path, [OS.FileSys.A_READ, OS.FileSys.A_EXEC]) andalso
  not (is_dir path)
  handle OS.SysErr _ => false

fun first_some f [] = NONE
  | first_some f (x :: xs) =
      case f x of NONE => first_some f xs | result => result

fun path_exec names =
  let
    fun direct name =
      if String.isSubstring "/" name then
        if executable name then SOME name else NONE
      else NONE
    fun in_dir dir name =
      let val path = join dir name
      in if executable path then SOME path else NONE end
    fun on_path name =
      if String.isSubstring "/" name then direct name
      else (case OS.Process.getEnv "PATH" of
               NONE => NONE
             | SOME path =>
               first_some (fn dir => in_dir
                 (if dir = "" then "." else dir) name)
                 (String.fields (fn c => c = #":") path))
  in
    first_some on_path names
  end

fun path_exec_in dir names =
  if is_dir dir then
    first_some (fn name =>
      if String.isSubstring "/" name then NONE
      else let val path = join dir name
           in if executable path then SOME path else NONE end) names
  else NONE

val root = valOf (OS.Process.getEnv "TASK05_PATH_ROOT");
val absent = root ^ "/absent";
val bare = root ^ "/bin/tool";
fun check b = if b then () else raise Fail "discovery";
val _ = check (path_exec [absent] = NONE);
val _ = check (path_exec [absent, "tool"] = SOME bare);
val _ = check (path_exec_in (root ^ "/bin") [absent, "tool"] = SOME bare);
val _ = check (path_exec_in (root ^ "/bin") [absent] = NONE);
val _ = check (path_exec ["relative/missing", "tool"] = SOME bare);
val _ = check (path_exec [root ^ "/present"] = SOME (root ^ "/present"));
val _ = print "PASS: direct, missing and mixed paths\n";
