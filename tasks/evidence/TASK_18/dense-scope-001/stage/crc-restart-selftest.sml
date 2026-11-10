structure crc_restart_selftest = struct
open HolKernel testutils
val _ = print ("CRC_RESTART_PROCESS load pid=" ^ Int.toString
  (SysWord.toInt(Posix.Process.pidToWord(Posix.ProcEnv.getpid ()))) ^ "\n")
val _ = List.app (fn name => print ("CRC_RESTART_LOADED " ^ name ^ "\n"))
  (PolyML.SaveState.showHierarchy ())
val allowed = map (fn path => OS.FileSys.realPath
  (OS.Path.concat(Globals.HOLDIR,path)))
  ["bin/hol.state0","src/num/termination/numheap","bin/hol.state"]
val allowed = allowed @
  [OS.FileSys.realPath(valOf(OS.Process.getEnv "HH_CRC_CHILD"))]
val actual = map OS.FileSys.realPath (PolyML.SaveState.showHierarchy ())
val _ = if length actual=length allowed andalso
  List.all (fn path => List.exists (fn found => path=found) actual) allowed
  then () else raise Fail "undeclared CRC provider state hierarchy"
val _ = tprint "CRC provider reload clears old pointers and retries absence"
val _ = if CRCProviderRestart.resumed () then OK ()
  else die "provider restart"
val _ = tprint "Compact checked bytes stay pure after saved reload and restore"
val _ = if CRCProviderRestart.Compact.resumed () then OK ()
  else die "compact owner restart"
val _ = tprint "Flat integer count row restart"
val _ = if hhLearnDelta.test_count_frequency_resumed () then OK () else die "flat count restart"
val _ = print "COMPACT_RESTART_LOAD_DONE\n"
val _ = print "CRC_RESTART_LOAD_DONE\n"
end
