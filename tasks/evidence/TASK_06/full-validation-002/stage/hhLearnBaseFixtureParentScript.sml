open HolKernel Parse boolLib

val _ = Theory.new_theory "hhLearnBaseFixtureParent"
val fixture_definition = new_definition
  ("fixture_definition", ``fixture_constant = T``)
val fixture_axiom = Theory.new_axiom
  ("fixture_axiom", ``fixture_constant``)
val ordered_dependencies = Theory.save_thm
  ("ordered_dependencies", Thm.CONJ fixture_axiom fixture_definition)
val alias_source = Theory.save_thm
  ("alias_source", Thm.REFL (Term.mk_var ("fixture_a", Type.alpha)))
val _ = Theory.export_theory ()
