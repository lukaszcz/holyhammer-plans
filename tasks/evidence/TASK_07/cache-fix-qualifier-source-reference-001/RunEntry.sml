val _ = Meta.loadPlan QualificationBootstrap.observe "numLib"
open HolKernel boolLib aiLib testutils
(* Evaluated only after the bootstrap has captured and traced loading. *)
val _ = Qualification.run
  (env "HHQUAL_THEORIES", env "HHQUAL_PROVIDERS", env "HHQUAL_PATHS",
   env "HHQUAL_GOALS", env "HHQUAL_CURRENT", OS.Process.getEnv "HHQUAL_MATCHED",
   env "HHQUAL_NATURAL_AUDIT", env "HHQUAL_MATCHED_AUDIT",
   QualificationBootstrap.preQualificationLoaded, rev (!QualificationBootstrap.used))
