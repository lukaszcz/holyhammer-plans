structure hhLearnUserRestartFixtureTheory :> hhLearnUserRestartFixtureTheory =
struct
  
  val _ = if !Globals.print_thy_loads
    then TextIO.print "Loading hhLearnUserRestartFixtureTheory ... "
    else ()
  
  open Type Term Thm
  local open coreboolSupportTheory in end;
  
  structure TDB = struct
    val path =
      OS.Path.base (#(FILE)) ^ ".dat"
    val timestamp = HOLFileSys.modTime path
    val thydata = 
      TheoryReader.load_thydata {
        thyname = "hhLearnUserRestartFixture",
        hash = "1368787a346ad857cd8ee5c67689e253574ca7e2",
        path = path
      }
    fun find s = #1 (valOf (Symtab.lookup thydata s))
  end
  val () = Theory.record_metadata
    "hhLearnUserRestartFixture" {timestamp=TDB.timestamp, path=TDB.path}
  
  fun op premise _ = () val op premise = TDB.find "premise"
  fun op dependent _ = () val op dependent = TDB.find "dependent"
  
val _ = if !Globals.print_thy_loads then TextIO.print "done\n" else ()
val _ = Theory.load_complete "hhLearnUserRestartFixture"

end
