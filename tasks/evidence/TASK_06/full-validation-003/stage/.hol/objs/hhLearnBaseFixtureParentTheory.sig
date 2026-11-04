signature hhLearnBaseFixtureParentTheory =
sig
  type thm = Thm.thm
  
  (*  Axioms  *)
    val fixture_axiom : thm
  
  (*  Definitions  *)
    val fixture_definition : thm
  
  (*  Theorems  *)
    val alias_source : thm
    val ordered_dependencies : thm
end
