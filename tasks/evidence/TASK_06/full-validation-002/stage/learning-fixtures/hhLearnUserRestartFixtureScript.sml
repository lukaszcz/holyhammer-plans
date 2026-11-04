open HolKernel Parse boolLib

val _ = Theory.new_theory "hhLearnUserRestartFixture"
val x = Term.mk_var ("restart_x", Type.bool)
val premise = Theory.save_thm ("premise", Thm.REFL x)
val _ = Theory.save_thm ("dependent", Thm.SYM premise)
val _ = Theory.export_theory ()
