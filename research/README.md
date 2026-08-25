# Research reports behind PLAN_sledgehammer_parity.md

Full research artifacts from the 2026-07-14 investigation that
produced the plan.  The plan's §3 is a condensation of these;
the reports keep the detail (file:line evidence, tuned constants,
module-by-module behavior) that didn't fit the plan.

- `holyhammer-source-audit.md` — exhaustive inventory of the
  HOL4 HolyHammer implementation on this branch (HEAD
  `af5d4a63f`): pipeline, provers, translation, premise
  selection, reconstruction, UX, build requirements, bit-rot,
  git history.  Evidence base for plan §3.1.
- `sledgehammer-source-audit.md` — verified feature inventory of
  Sledgehammer from the Isabelle mirror at the commit archived
  in `.agent-files/sources/` (`f7e02b7e1f31`, 2026-07-12):
  architecture, provers, slicing, encodings, MePo/MaSh/MeSh,
  reconstruction, UX, Mirabelle.  Evidence base for plan §3.2.
- `literature-findings.md` — synthesis of the deep literature
  research (103-agent workflow, every claim adversarially
  verified 3-0 by independent checkers): seven consolidated
  findings with confidence levels, verbatim evidence quotes, and
  source URLs.  Evidence base for plan §3.3; the cited PDFs are
  archived in `.agent-files/papers/`.

Added 2026-07-15 for `PLAN_phase_0.md`:

- `prover-versions-and-binaries.md` — verified current stable
  releases of E/Vampire/Zipperposition (+cvc5/Z3 reference),
  prebuilt-binary channels per platform, the Isabelle component
  server inventory and Isabelle's pins, invocation/output drift
  vs HOL4's old pins (every flag empirically run), and license
  constraints.  Evidence base for Phase 0 pins, the registry
  command builders, and `tools/download-provers`.
- `verit-spass-iprover-install.md` — availability, install
  actions, and smoke results for the optional provers veriT,
  SPASS, and iProver on this machine.

Added 2026-08-04 for `PLAN_phase_2.md`:

- `hol4-translation-audit.md` — exhaustive audit of the
  translation/export layer on this branch at HEAD `976e2845c`
  (byte-identical to the pre-project code except one typo fix):
  `hhTranslate` pipeline and the k-14 fix, exporter-by-exporter
  encodings and naming, parse-back contract, live wiring after
  Phases 0–1, monomorphization absence, test coverage gaps, build
  constraints.  Evidence base for Phase 2 plan §2/§3.
- `isabelle-translation-deep-read.md` — full read of the
  translation core at the pinned mirror commit (`atp_problem.ML`,
  `atp_problem_generate.ML`, `monomorph.ML`, `atp_util.ML`, plus
  the prover/slice plumbing): AST, complete type-encoding grammar
  and semantics, monotonicity calculus, lambda modes,
  monomorphization algorithm and constants, helpers/proxies,
  assembly order, per-prover format matrix.  Evidence base for the
  Phase 2 module designs.
- `type-encodings-literature.md` — verified literature survey
  (LMCS 2016 encodings, Meng–Paulson JAR 2008, lambda-translation
  evaluations, CADE 2011 monotonicity, ITP 2012 More SPASS,
  HOL(y)Hammer, Ehoh/λ-superposition) with verbatim quotes and
  archived PDFs; synthesis E1–E7 behind the Phase 2 owner
  decisions.

Added 2026-08-25 for `PLAN_phase_3.md`:

- `mepo-deep-read.md` — complete read of `sledgehammer_mepo.ML`
  and `sledgehammer_fact.ML` at the pinned mirror commit: pconst
  representation and matching directions, every fudge constant,
  the iteration structure, special heuristics (set constants,
  ext, theory constants, index-45 insertion), stature computation
  (which statuses MePo actually uses; Elim is dead), the
  mesh/mepo/mash dispatch, per-slice filter triplication, and
  induction-rule handling.  Evidence base for Phase 3 §4.2.
- `mash-deep-read.md` — complete read of `sledgehammer_mash.ML`:
  the sparse NB and kNN algorithms with all constants, feature
  extraction and query-side weights, `mesh_facts` semantics, the
  chained/proximity/learner channel mix, dispatch and defaults,
  the in-memory model shape, and engine selection (`nb_knn`).
  Includes a full constants index.  Evidence base for Phase 3
  §4.3.
- `mash2-paper-notes.md` — verified notes on the JAR 2016 MaSh
  paper (published formulas and constants, evaluation
  methodology, headline numbers, MePo-vs-learner qualitative
  shape) plus IWIL 2010 addenda; confirms the paper describes the
  archived SML implementation.  Evidence base for the Phase 3
  owner decisions and the §6 shape criteria.
- `phase3-hol4-current-state.md` — audit of the post-Phase-2
  branch state Phase 3 touches: mlFeature/mlNearestNeighbor/
  mlThmData internals, the live and eval selection paths, the
  per-slice-filter plumbing gaps (line-cited), HOL4 stature
  sources (ThmSetData "simp", DefnBase, DB class, TypeBase),
  TacticToe surface, and test conventions.  Evidence base for
  Phase 3 §2/§4.
