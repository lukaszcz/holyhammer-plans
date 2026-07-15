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
