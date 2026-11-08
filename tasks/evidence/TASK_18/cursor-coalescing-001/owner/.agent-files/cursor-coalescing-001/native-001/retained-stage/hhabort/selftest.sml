open HolKernel boolLib testutils
val cursor_load = use
val _ = cursor_load "/tmp/hh-cursor-coalescing-001-8i_ft_te/core/HOLSource.sig"
val _ = print "CURSOR-LOADED /tmp/hh-cursor-coalescing-001-8i_ft_te/core/HOLSource.sig\n"
val _ = cursor_load "/tmp/hh-cursor-coalescing-001-8i_ft_te/core/HOLSource.sml"
val _ = print "CURSOR-LOADED /tmp/hh-cursor-coalescing-001-8i_ft_te/core/HOLSource.sml\n"
val _ = cursor_load "/tmp/hh-cursor-coalescing-001-8i_ft_te/core/quse.sig"
val _ = print "CURSOR-LOADED /tmp/hh-cursor-coalescing-001-8i_ft_te/core/quse.sig\n"
val _ = cursor_load "/tmp/hh-cursor-coalescing-001-8i_ft_te/core/quse.sml"
val _ = print "CURSOR-LOADED /tmp/hh-cursor-coalescing-001-8i_ft_te/core/quse.sml\n"
(* Fresh state0: abort never publishes the queued source as a valid context. *)
val _ = load "hhAuthority"
open HolKernel boolLib testutils
fun check name b = (tprint name; if b then OK () else die name)
val boot = valOf (TheoryReader.bootstrap_seal ["bool", "coreboolSupport"])
val _ = hhAuthority.observe boot
val ends = ref 0
val violations = ref 0
val hooks : QUse.observer =
  {namespace=hhGlobalObserver.namespace,
   command_open=hhGlobalObserver.command_open,
   begin_command=hhGlobalObserver.begin_command,
   end_command=fn error =>
     (ends:= !ends+1; hhGlobalObserver.end_command error),
   boundary=hhGlobalObserver.boundary,read_chunk=hhGlobalObserver.read_chunk,
   violation=fn () =>
     (violations:= !violations+1; hhGlobalObserver.note_unobserved ())}
val _ = QUse.install_observer
  {hooks=SOME hooks,policy=QUse.DeferPureQueries}
val path = OS.FileSys.tmpName ()
val out = TextIO.openOut path
val _ = TextIO.output (out,"val _ = raise Fail \"coalesced body\";\n")
val _ = TextIO.closeOut out
val result = Exn.capture (QUse.prim_use {quietOpen=true}) path
val _ = OS.FileSys.remove path
val _ = check "coalesced body failure aborts once without valid publication"
  ((case result of Exn.Exn (Fail "coalesced body") => true | _ => false)
   andalso !ends=1 andalso !violations=1
   andalso not (hhGlobalObserver.current ())
   andalso not (Option.isSome (hhGlobalObserver.context_lineage ())))
val _ = QUse.install_observer {hooks=NONE,policy=QUse.Eager}
