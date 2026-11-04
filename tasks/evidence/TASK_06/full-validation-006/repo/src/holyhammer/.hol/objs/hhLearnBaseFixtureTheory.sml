structure hhLearnBaseFixtureTheory :> hhLearnBaseFixtureTheory =
struct
  
  val _ = if !Globals.print_thy_loads
    then TextIO.print "Loading hhLearnBaseFixtureTheory ... "
    else ()
  
  open Type Term Thm
  local open hhLearnBaseFixtureParentTheory in end;
  
  structure TDB = struct
    val path =
      OS.Path.base (#(FILE)) ^ ".dat"
    val timestamp = HOLFileSys.modTime path
    val thydata = 
      TheoryReader.load_thydata {
        thyname = "hhLearnBaseFixture",
        hash = "ea52eb111193af051b75fcdf2e90d53fa2e9a234",
        path = path
      }
    fun find s = #1 (valOf (Symtab.lookup thydata s))
  end
  val () = Theory.record_metadata
    "hhLearnBaseFixture" {timestamp=TDB.timestamp, path=TDB.path}
  
  fun op binder_clash _ = () val op binder_clash = TDB.find "binder_clash"
  
val _ = if !Globals.print_thy_loads then TextIO.print "done\n" else ()
val _ = Theory.load_complete "hhLearnBaseFixture"

end
