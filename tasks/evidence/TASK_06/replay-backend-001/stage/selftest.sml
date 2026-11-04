open HolKernel boolLib;
val _ = new_theory "task06_replay_backend";
fun expect name yes = if yes then print (name ^ " OK\n") else raise Fail name;
val truth = DB.fetch "bool" "TRUTH";
val goal = ([], boolSyntax.T);
val name = "boolTheory.TRUTH";
fun count tag = List.filter (fn (kind, _) => kind = tag)
  (hhReplayTrace.observed ());
fun all_time value rows = not (null rows) andalso
  List.all (fn (_, actual) => Real.== (actual, value)) rows;
fun check kind minimize pre mini =
  let
    val _ = hhReplayTrace.reset ()
    val limits : hhReconstruct.limits = {preplay = pre, minimize = mini}
    val (text, tactic) = if kind = "named" then
        hhReconstruct.hh_reconstruct_named_with_limits limits minimize
          [(name, truth)] goal
      else hhReconstruct.hh_reconstruct_with_limits limits minimize [name] goal
    val _ = Tactical.TAC_PROOF (goal, tactic)
    val timeout = count "timeout"
    val mincalls = count "minimize"
    val _ = expect (kind ^ " preplay parameter " ^ Bool.toString minimize)
      (List.exists (fn (_, value) => Real.== (value, pre)) timeout)
    val _ = if kind = "named" then
      expect (kind ^ " minimization parameter " ^ Bool.toString minimize)
        (null mincalls andalso
         (if minimize then
            List.exists (fn (_, value) => Real.== (value, mini)) timeout
            andalso not (String.isSubstring name text)
            andalso List.all (fn (_, value) =>
              Real.== (value, mini) orelse Real.== (value, pre)) timeout
          else length timeout = 1))
    else
      expect (kind ^ " minimization parameter " ^ Bool.toString minimize)
        (length timeout = 1 andalso
         (if minimize then length mincalls = 1 andalso all_time mini mincalls
          else null mincalls))
  in () end;
val _ = check "string" false 1.25 2.25;
val _ = check "string" true 1.5 2.5;
val _ = check "named" false 1.75 2.75;
val _ = check "named" true 2.0 3.0;
