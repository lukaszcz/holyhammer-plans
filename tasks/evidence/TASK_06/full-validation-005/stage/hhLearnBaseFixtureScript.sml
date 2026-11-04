open HolKernel Parse boolLib hhLearnBaseFixtureParentTheory

val _ = Theory.new_theory "hhLearnBaseFixture"
val xa = Term.mk_var ("capture_x", Type.alpha)
val xb = Term.mk_var ("capture_x", Type.beta)
val f = Term.mk_var
  ("capture_f", Type.alpha --> Type.beta --> Type.alpha)
val clash = Term.mk_abs (xa, list_mk_comb (f, [xa, xb]))
val proposition = boolSyntax.mk_eq (clash, clash)
val binder_proof = Thm.CONJ (Thm.CONJ ordered_dependencies alias_source)
  (Thm.ASSUME proposition)
val _ = Theory.save_thm ("binder_clash", binder_proof)
val _ = Theory.export_theory ()
