structure hhLearnBaseUnimportedFixtureTheory :> hhLearnBaseUnimportedFixtureTheory =
struct
  
  val _ = if !Globals.print_thy_loads
    then TextIO.print "Loading hhLearnBaseUnimportedFixtureTheory ... "
    else ()
  
  open Type Term Thm
  local open holTheory in end;
  
  structure TDB = struct
    val path =
      OS.Path.base (#(FILE)) ^ ".dat"
    val timestamp = HOLFileSys.modTime path
    val thydata = 
      TheoryReader.load_thydata {
        thyname = "hhLearnBaseUnimportedFixture",
        hash = "f29189a88ffaff900242152bb5a70d076f7377b0",
        path = path
      }
    fun find s = #1 (valOf (Symtab.lookup thydata s))
  end
  val () = Theory.record_metadata
    "hhLearnBaseUnimportedFixture" {timestamp=TDB.timestamp, path=TDB.path}
  
  fun op stored_only _ = () val op stored_only = TDB.find "stored_only"
  
val _ = if !Globals.print_thy_loads then TextIO.print "done\n" else ()
val _ = Theory.load_complete "hhLearnBaseUnimportedFixture"

end
