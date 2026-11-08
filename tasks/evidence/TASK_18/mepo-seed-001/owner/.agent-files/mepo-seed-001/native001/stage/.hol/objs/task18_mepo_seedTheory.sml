structure task18_mepo_seedTheory :> task18_mepo_seedTheory =
struct
  
  val _ = if !Globals.print_thy_loads
    then TextIO.print "Loading task18_mepo_seedTheory ... "
    else ()
  
  open Type Term Thm
  local open holTheory in end;
  
  structure TDB = struct
    val path =
      OS.Path.base (#(FILE)) ^ ".dat"
    val timestamp = HOLFileSys.modTime path
    val thydata = 
      TheoryReader.load_thydata {
        thyname = "task18_mepo_seed",
        hash = "f78f74a4f86857f77a91ff48b65cf7083ba9fe2b",
        path = path
      }
    fun find s = #1 (valOf (Symtab.lookup thydata s))
  end
  val () = Theory.record_metadata
    "task18_mepo_seed" {timestamp=TDB.timestamp, path=TDB.path}
  
  fun op seed_induct _ = () val op seed_induct = TDB.find "seed_induct"
  fun op seed_definition _ = ()
  val op seed_definition = TDB.find "seed_definition"
  fun op seed_alias_b _ = () val op seed_alias_b = TDB.find "seed_alias_b"
  fun op seed_alias_a _ = () val op seed_alias_a = TDB.find "seed_alias_a"
  
val _ = if !Globals.print_thy_loads then TextIO.print "done\n" else ()
val _ = Theory.load_complete "task18_mepo_seed"

end
