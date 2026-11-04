structure hhLearnBaseEmptyFixtureTheory :> hhLearnBaseEmptyFixtureTheory =
struct
  
  val _ = if !Globals.print_thy_loads
    then TextIO.print "Loading hhLearnBaseEmptyFixtureTheory ... "
    else ()
  
  open Type Term Thm
  local open hhLearnBaseFixtureParentTheory in end;
  
  structure TDB = struct
    val path =
      OS.Path.base (#(FILE)) ^ ".dat"
    val timestamp = HOLFileSys.modTime path
    val thydata = 
      TheoryReader.load_thydata {
        thyname = "hhLearnBaseEmptyFixture",
        hash = "a77c014a011e8848a01ce5809e8a1561647feaf8",
        path = path
      }
    fun find s = #1 (valOf (Symtab.lookup thydata s))
  end
  val () = Theory.record_metadata
    "hhLearnBaseEmptyFixture" {timestamp=TDB.timestamp, path=TDB.path}
  
  
val _ = if !Globals.print_thy_loads then TextIO.print "done\n" else ()
val _ = Theory.load_complete "hhLearnBaseEmptyFixture"

end
