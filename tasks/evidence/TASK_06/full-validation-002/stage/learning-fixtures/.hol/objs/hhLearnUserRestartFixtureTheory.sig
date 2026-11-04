signature hhLearnUserRestartFixtureTheory =
sig
  type thm = Thm.thm
  
  (*  Theorems  *)
    val dependent : thm
    val premise : thm
end
