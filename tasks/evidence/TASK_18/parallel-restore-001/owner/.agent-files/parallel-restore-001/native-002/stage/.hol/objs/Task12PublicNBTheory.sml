structure Task12PublicNBTheory :> Task12PublicNBTheory =
struct
  
  val _ = if !Globals.print_thy_loads
    then TextIO.print "Loading Task12PublicNBTheory ... "
    else ()
  
  open Type Term Thm
  local open holTheory in end;
  
  structure TDB = struct
    val path =
      OS.Path.base (#(FILE)) ^ ".dat"
    val timestamp = HOLFileSys.modTime path
    val thydata = 
      TheoryReader.load_thydata {
        thyname = "Task12PublicNB",
        hash = "1f32a5d0f88054a527c49d0b134488de5afe37d4",
        path = path
      }
    fun find s = #1 (valOf (Symtab.lookup thydata s))
  end
  val () = Theory.record_metadata
    "Task12PublicNB" {timestamp=TDB.timestamp, path=TDB.path}
  
  fun op truth_alias _ = () val op truth_alias = TDB.find "truth_alias"
  
val _ = if !Globals.print_thy_loads then TextIO.print "done\n" else ()
val _ = Theory.load_complete "Task12PublicNB"

end
