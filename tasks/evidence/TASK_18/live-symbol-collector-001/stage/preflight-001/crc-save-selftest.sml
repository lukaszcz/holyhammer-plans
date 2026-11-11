structure crc_save_selftest = struct
open HolKernel testutils
val _ = load "CRCProviderRestart"
val _ = print ("CRC_RESTART_PROCESS save pid=" ^ Int.toString
  (SysWord.toInt(Posix.Process.pidToWord(Posix.ProcEnv.getpid ()))) ^ "\n")
val _ = List.app (fn name => print ("CRC_RESTART_PARENT " ^ name ^ "\n"))
  (PolyML.SaveState.showHierarchy ())
val allowed = map (fn path => OS.FileSys.realPath
  (OS.Path.concat(Globals.HOLDIR,path)))
  ["bin/hol.state0","src/num/termination/numheap","bin/hol.state"]
val actual = map OS.FileSys.realPath (PolyML.SaveState.showHierarchy ())
val _ = if length actual=length allowed andalso
  List.all (fn path => List.exists (fn found => path=found) actual) allowed
  then () else raise Fail "undeclared CRC provider state hierarchy"
val _ = tprint "CRC provider is cached before the controlled saved reload"
val _ = if CRCProviderRestart.prepare () then OK ()
  else die "provider save setup"
val _ = tprint "Compact checked owner is retained in the same saved child"
val _ = if CRCProviderRestart.Compact.prepare () then OK ()
  else die "compact owner save setup"
val _ = tprint "Flat integer count row save"
val _ = if hhLearnDelta.test_count_frequency_save () then OK () else die "flat count save"
val _ = print "COMPACT_RESTART_SAVE_DONE\n"
val output = valOf (OS.Process.getEnv "HH_CRC_CHILD")
val _ = TextIO.flushOut TextIO.stdOut
val _ = MLHeapLifecycle.save (fn () => PolyML.SaveState.saveChild
  (output,length(PolyML.SaveState.showHierarchy ())))
val _ = print "CRC_RESTART_SAVE_DONE\n"
end
