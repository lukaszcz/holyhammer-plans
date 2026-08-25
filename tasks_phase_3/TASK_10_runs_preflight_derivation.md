# TASK_10 — Runs P (preflight) + A (paired anchor derivation)

Plan §6 (rows P and A), §4.5; first part of work-breakdown T6.
Depends on: TASK_09.  Unblocks: TASK_11.

## Context

This task is one step of Phase 3 of the HolyHammer sledgehammer-parity
project.  Plan: `.agent-files/PLAN_phase_3.md` (read it; section
numbers below refer to it).  Parent plan:
`.agent-files/PLAN_sledgehammer_parity.md` §7.  Ultimate goals of the
whole Phase 3 plan:

- Port Isabelle's premise-selection ensemble into `src/holyhammer/`:
  stature flags (`hhStature`), the MePo relevance filter (`hhMePo`),
  and a learner leg — sparse naive Bayes + the existing kNN, meshed —
  plus the MeSh combination and filter dispatch (`hhLearn`), with
  every Isabelle constant ported verbatim (re-tuning is Phase 8).
- Make `filter` a live per-slice parameter
  (`knn`/`mepo`/`mash`/`mesh`/`none`) wired through
  `hhConfig`/`hhSlice`/`hhSchedule`/`holyHammer`/`hhEval`, with a
  24-slice schedule = the 16 frozen Phase 2 anchor slices + 8 new
  ensemble slices (§4.7).
- Pass the measurement gates (§6): F30 — mesh ≥ each single filter on
  proved and reconstructed counts for both Vampire/96 and E/128 — and
  S30-v5 ≥ Phase 2 S30-v3 (13,198 proved / 11,155 reconstructed),
  with the 16-anchor prefix proved premise- and command-equivalent to
  Phase 2 by a prover-free paired derivation.
- Invariants: zero edits under `src/AI/machine_learning/`; the `knn`
  filter and all 16 anchor slices byte-/premise-equivalent to
  Phase 2; TacticToe's `main_hh_lemmas` contract unchanged; hermetic
  selftests (no prover binaries); `bin/build -t
  --seq=tools/sequences/upto-parallel` green; `tools/h4pedant` clean
  (no tabs, no trailing whitespace, < 80 columns).

Any work done in this task must be a step toward these goals — but
the ultimate plan goals are NOT this task's acceptance criteria.
This task is done when its own Acceptance section holds.

## Read first

- `.agent-files/PLAN_phase_3.md` §6 (protocol, envelope, budget)
  and §4.5.
- `.agent-files/reports/PHASE2_EXIT.md` — gate journal location,
  operating envelope precedent, derivation precedent.

## Scope

Operate under the Phase 1/2 envelope: pinned binaries (absolute
path/version/SHA-256 in the run header), isolated initially-empty
caches per experiment, resumable journals, `MemoryHigh=124G`,
10-minute worker recycling, tmpfs scratch with durable copy-back.
NEVER launch unbounded runs — always bound with timeout/systemd
memory limits per the envelope.  Runs may span sessions; journals
are resumable — record resume state in `PHASE3_SCHEDULE.md`.

- **Run P (preflight)**: `--sample 500` of F30 and S30-v5 plus
  timing probes.  Measure and record: schedule order, one-wave
  budget feasibility (24 cores, every slice at full 30 s),
  filter-keyed export volume, per-goal ranking cost for all four
  filters, NB context-build cost, load/cleanup.  If preflight
  exposes a blocker (e.g. context-build cost pathologies), fix or
  escalate BEFORE the expensive runs — do not proceed on red.
- **Run A (derivation)**: full-corpus paired anchor derivation
  (TASK_09 mode), 16 prover-free HOL workers: proves the 16-slice
  prefix command- and premise-equivalent to the Phase 2 gate
  journal on the gate source state; zero prover spawns.
- Start `.agent-files/reports/PHASE3_SCHEDULE.md`: run headers,
  envelope, measurements, A's result.

## Acceptance

1. P complete; every listed measurement recorded with numbers in
   `PHASE3_SCHEDULE.md`; no unexplained red.
2. A complete over the full corpus: zero mismatches, zero prover
   spawns, recorded with the journal digest.
3. Both runs used the envelope (headers prove pinned binaries and
   isolated caches).
4. Working tree still clean of source changes beyond any recorded,
   justified preflight fixes (which must themselves pass the
   TASK_01-09 test obligations).
