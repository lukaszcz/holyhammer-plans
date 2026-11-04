structure Exn = struct datatype 'a result = Exn of exn | Res of 'a end;
fun barrier_failure result = case result of
    SOME (Exn.Exn error) =>
      raise Fail ("fault worker raised before barrier: " ^
                  General.exnMessage error)
  | SOME _ => raise Fail "fault worker returned before barrier"
  | NONE => raise Fail "fault barrier was not reached"
fun message value = ((barrier_failure value; "unexpected") handle Fail s => s);
val _ = if String.isSubstring "HOME is not set" (message (SOME (Exn.Exn (Fail "HOME is not set"))))
 andalso message (SOME (Exn.Res ())) = "fault worker returned before barrier"
 andalso message NONE = "fault barrier was not reached"
 then print "PASS: failure outcomes preserved\n" else raise Fail "outcome";
