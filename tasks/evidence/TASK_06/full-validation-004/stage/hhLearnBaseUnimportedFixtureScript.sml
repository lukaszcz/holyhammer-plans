open HolKernel Parse boolLib

val _ = new_theory "hhLearnBaseUnimportedFixture"

val _ = save_thm ("stored_only", REFL T)

val _ = export_theory ()
