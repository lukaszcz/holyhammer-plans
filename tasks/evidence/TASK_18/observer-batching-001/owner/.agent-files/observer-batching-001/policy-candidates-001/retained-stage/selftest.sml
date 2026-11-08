open HolKernel boolLib testutils
val candidate_load = use
val _ = candidate_load "/tmp/hh-policy-candidates-001-e7gw676o/core/HOLSource.sig"
val _ = candidate_load "/tmp/hh-policy-candidates-001-e7gw676o/core/HOLSource.sml"
val _ = candidate_load "/tmp/hh-policy-candidates-001-e7gw676o/core/quse.sig"
val _ = candidate_load "/tmp/hh-policy-candidates-001-e7gw676o/core/quse.sml"
fun oracle path = let
  val {read,...} = HOLSource.fileToReader {quietOpen=true,print=print} path
  fun loop acc = case read () of NONE => String.implode (rev acc)
    | SOME c => loop (c::acc)
in loop [] end
fun run policy path = let
  val chunks : string list ref = ref []
  val h : QUse.observer =
    {namespace=PolyML.globalNameSpace,command_open=fn () => false,
     begin_command=fn () => (),end_command=fn _ => (),boundary=fn _ => (),
     read_chunk=fn s => chunks:=s :: !chunks,violation=fn () => ()}
  val _ = QUse.install_observer {hooks=SOME h,policy=policy}
  val result = Exn.capture (QUse.prim_use {quietOpen=true}) path
  val _ = QUse.install_observer {hooks=NONE,policy=QUse.Eager}
  val _ = Exn.release result
in rev (!chunks) end
fun candidate name path = let
  val expected = oracle path
  val eager = run QUse.Eager path
  val deferred = run QUse.DeferPureQueries path
  val exact = String.concat eager=expected andalso
    String.concat deferred=expected
  val _ = print ("CANDIDATE " ^ name ^ " eager=" ^
    Int.toString (length eager) ^ " deferred=" ^
    Int.toString (length deferred) ^ " exact=" ^ Bool.toString exact ^
    " fewer=" ^ Bool.toString (length deferred<length eager) ^ "\n")
in if exact then () else raise Fail "candidate transcript differs" end
val _ = candidate "unit-patterns" "/tmp/hh-policy-candidates-001-e7gw676o/unit-patterns.sml"
val _ = candidate "module-queries" "/tmp/hh-policy-candidates-001-e7gw676o/module-queries.sml"
