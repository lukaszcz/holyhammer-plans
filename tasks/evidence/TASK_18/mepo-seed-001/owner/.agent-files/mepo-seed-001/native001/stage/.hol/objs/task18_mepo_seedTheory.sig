signature task18_mepo_seedTheory =
sig
  type thm = Thm.thm
  
  (*  Definitions  *)
    val seed_definition : thm
  
  (*  Theorems  *)
    val seed_alias_a : thm
    val seed_alias_b : thm
    val seed_induct : thm
end
