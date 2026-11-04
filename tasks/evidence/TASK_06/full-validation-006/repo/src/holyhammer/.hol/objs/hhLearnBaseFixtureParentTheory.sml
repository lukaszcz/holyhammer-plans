structure hhLearnBaseFixtureParentTheory :> hhLearnBaseFixtureParentTheory =
struct
  
  val _ = if !Globals.print_thy_loads
    then TextIO.print "Loading hhLearnBaseFixtureParentTheory ... "
    else ()
  
  open Type Term Thm
  local open holTheory in end;
  
  structure TDB = struct
    val path =
      OS.Path.base (#(FILE)) ^ ".dat"
    val timestamp = HOLFileSys.modTime path
    val thydata = 
      TheoryReader.load_thydata {
        thyname = "hhLearnBaseFixtureParent",
        hash = "485c5ff1c87f7ec9d7c8a835dcfc4315b7b648a7",
        path = path
      }
    fun find s = #1 (valOf (Symtab.lookup thydata s))
  end
  val () = Theory.record_metadata
    "hhLearnBaseFixtureParent" {timestamp=TDB.timestamp, path=TDB.path}
  
  fun op ordered_dependencies _ = ()
  val op ordered_dependencies = TDB.find "ordered_dependencies"
  fun op fixture_definition _ = ()
  val op fixture_definition = TDB.find "fixture_definition"
  fun op fixture_axiom _ = ()
  val op fixture_axiom = TDB.find "fixture_axiom"
  fun op alias_source _ = () val op alias_source = TDB.find "alias_source"
  
val _ = if !Globals.print_thy_loads then TextIO.print "done\n" else ()
val _ = Theory.load_complete "hhLearnBaseFixtureParent"

end
