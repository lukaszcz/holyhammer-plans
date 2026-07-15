# Follow-up plan: TSTP → structured HOL4 proofs for HolyHammer

Status: follow-up design, created 2026-07-14 per owner decision D7
of `.agent-files/PLAN_sledgehammer_parity.md` (main plan).  This
plan is deliberately *not* a parity gate for the main plan; it
starts after main-plan Phases 2 and 5 exist (it consumes their
translation name-maps and preplay machinery).

## 1. Goal

The Isabelle analog: when no one-line method replays an ATP proof,
Sledgehammer generates a structured **Isar proof** from the TSTP
derivation — refutation-graph redirection, skolemization repair,
per-step preplay, compression — recovering a further slice of
ATP-successful goals and yielding readable proof text
(`sledgehammer_isar*.ML`, `atp_proof_redirect.ML`; stable copies
of these sources are archived in `.agent-files/sources/`, see its
`README.md` for the pinned commit).

HOL4 target: from a TSTP refutation, generate a **structured HOL4
tactic script** — nested `‘…’ by (…)` / `‘…’ suffices_by (…)` steps
(plus `qexists`/case splits where the redirected proof demands
them) — every step closed by a preplay-verified method from the
main plan's Phase 5 bunches, the whole script re-run and
kernel-checked before being suggested.

Definition of done: on the main plan's harness, the structured
generator recovers a measurable share of goals where the ATP
succeeded but every one-line method failed (Isabelle experience:
one-shot Metis loses ~10 % of ATP proofs; this is the pool);
generated scripts re-check deterministically; feature row
"Isar proof generation" in main-plan Appendix A flips from
excluded to done.

## 2. Design

Pipeline (new module `hhStructured.sml`, plus `hhTstp.sml`):

1. **TSTP parsing** (`hhTstp`): parse the derivations of the
   provers the registry pins (E, Vampire, Zipperposition; SMT
   proofs are out of scope — HolSmt replays those natively).
   Reuse the registry's per-prover output handling; recorded-proof
   corpus under `src/holyhammer/test-data/` keeps parsers hermetic
   per pinned version (same discipline as main-plan §8.1).
2. **Term reconstruction** — the hardest component.  TPTP formulas
   must map back to HOL terms.  Principled approach: make the
   export side (main-plan Phase 2 exporters) emit a *name map*
   (TPTP symbol → HOL constant/type/var, including lifted-lambda
   `F<i>` symbols and `app`/arity symbols) alongside each problem;
   reconstruction inverts the translation using that map rather
   than re-parsing printed names heuristically.  Type inference
   fills residual gaps; formulas that fail to reconstruct degrade
   the step to a fact-only step (never abort the whole proof).
3. **Skolemization repair**: recognize each prover's
   skolemization/definition inferences (as
   `atp_proof_reconstruct.ML` does per prover) and render them as
   explicit choice steps; HOL4 rendering: `qabbrev`-free
   `‘∃x. …’ by …` followed by the appropriate case/choose step
   (`goalStack`-level `Cases_on`/`qx_choose_then` forms).
4. **Redirection**: port the refutation-graph → direct-proof
   algorithm (`atp_proof_redirect.ML` is small and
   self-contained): contraposition of the refutation into a
   forward proof tree with case splits.
5. **Script emission**: direct proof tree → structured script.
   Each internal node = one `by`/`suffices_by` step whose method
   is chosen by per-step preplay over the Phase 5 bunches (metis
   with the step's facts first, simp/decision procedures as
   alternatives); `moura`-style choice steps get the dedicated
   skolem handling of (3).
6. **Compression**: merge adjacent steps while preplay still
   succeeds within the step budget (port of the compression
   factor idea, default ∞ for one-liner replacement / 10 when the
   user asks for a structured proof explicitly).
7. **Minimization + annotation**: per-step fact minimization
   (drop facts while preplay holds); emit minimal type
   annotations only where HOL4 parsing is ambiguous (analog of
   `sledgehammer_isar_annotate.ML`, driven by re-parsing the
   printed script and diffing).
8. **Verification**: the assembled script is compiled
   (`tactic_of_sml`-style, as `hhReconstruct` already does) and
   re-run against the goal under a timeout; only a passing script
   is suggested.

User surface: `hh` gains `structured := smart | always | never`
(smart = only when no one-liner replays, Sledgehammer's
`isar_proofs = smart` semantics); editor insert-at-point works
unchanged (the suggestion block is just longer).

## 3. Phases

- **S1 (M)** — `hhTstp` parsers + name-map emission in the
  exporters + term reconstruction for E; golden tests on recorded
  proofs.
- **S2 (M)** — redirection port + script emission + per-step
  preplay; end-to-end for E on the harness pool (ATP-success ∧
  one-liner-failure).
- **S3 (M)** — skolemization repair per prover; Vampire and
  Zipperposition parsers; compression, per-step minimization,
  annotations.
- **S4 (S)** — `structured` option, UX polish, docs
  (Manual/Description subsection), harness numbers, checklist
  flip in the main plan.

## 4. Risks

1. **Term reconstruction fidelity**: TPTP→HOL inversion is the
   known-hard part (HOL Light's HH_RECON was never enabled by
   default, arXiv:1309.4962 — archived in `.agent-files/papers/`).  Mitigation: the name-map design
   removes the guessing that sank earlier attempts (the exporter
   and inverter share one table); graceful per-step degradation;
   E-first scoping.
2. **Prover proof-format drift**: same mitigation as main plan
   §9.6 — version-pinned recorded corpora, registry-gated bumps.
3. **Step-preplay cost**: structured generation multiplies preplay
   calls.  Mitigation: lazy per-step preplay with caching (as
   `sledgehammer_isar_preplay.ML` does), budget capped by the
   remaining slice time.
4. **Readability vs. HOL4 idiom**: generated scripts must parse
   under standard `Q`-quotation conventions and pass h4pedant.
   Mitigation: emit through the pretty-printer with golden-file
   tests, not string concatenation.

## 5. Dependencies

- Main plan Phase 2 (exporters + name maps) and Phase 5 (preplay
  bunches, script compilation/verification path) — hard.
- Main plan Phase 0 harness — hard (the success pool defines the
  metric).
- No HolSmt dependency (SMT replay is HolSmt-native, D3).
