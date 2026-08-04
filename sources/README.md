# Isabelle ML sources referenced by PLAN_sledgehammer_parity.md

Stable snapshot for the plan's source references (§3.2 and the
follow-up plan's design sections).  All files were downloaded from
the Isabelle repository mirror at one pinned commit:

- Repository: https://github.com/isabelle-prover/mirror-isabelle
- Commit: `f7e02b7e1f311d9c41ee075d22ff788b3e0de6db`
  (master, committed 2026-07-12) — the same HEAD the plan's
  Sledgehammer source audit read.
- Raw URL pattern:
  `https://raw.githubusercontent.com/isabelle-prover/mirror-isabelle/f7e02b7e1f311d9c41ee075d22ff788b3e0de6db/src/HOL/Tools/<dir>/<file>`

Contents:

- All 22 `*.ML` modules of `src/HOL/Tools/Sledgehammer/`
  (the complete directory at that commit), including the files
  the plans name explicitly: `sledgehammer_instantiations.ML`,
  `sledgehammer_isar*.ML` (proof/preplay/compress/minimize/
  annotate), `sledgehammer_mash.ML`, `sledgehammer_mepo.ML`,
  `sledgehammer_prover*.ML`, `sledgehammer_atp_systems.ML`, …
- From `src/HOL/Tools/ATP/`: `atp_proof_reconstruct.ML` and
  `atp_proof_redirect.ML` (referenced by
  `PLAN_structured_proofs_followup.md`).
- Added 2026-08-04 for `PLAN_phase_2.md` (same pinned commit):
  `atp_problem.ML`, `atp_problem_generate.ML`, `atp_util.ML`
  (from `src/HOL/Tools/ATP/`) and `monomorph.ML`
  (from `src/HOL/Tools/`) — the translation core: TPTP problem
  datatypes, type encodings, lambda handling, monomorphization.

Not mirrored here: the rest of `src/HOL/Tools/ATP/` and
`src/HOL/Tools/SMT/` — fetch from the pinned commit above if
needed.
