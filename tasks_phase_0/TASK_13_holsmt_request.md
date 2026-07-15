# TASK_13 — File the HolSmt coordination request (C1–C5)

## Context

This task is part of Phase 0 of the HolyHammer–Sledgehammer parity
project (parent plan: `.agent-files/PLAN_sledgehammer_parity.md`).
The project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on a standing
whole-stdlib evaluation harness.  Owner decision D3: HolSmt is an
upstream, parallel project (the `smt` worktree,
`PLAN_full_smtlib.md`); this plan makes no uncoordinated HolSmt
edits and instead files a contract request covering what
holyhammer needs from it.

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

Write and file the HolSmt coordination request covering items
C1–C5 of the parity plan's §6, with the smt project (exit
criterion 6 of `PLAN_phase_0.md` §8).

## Steps

1. Read `PLAN_sledgehammer_parity.md` §6 — the coordination
   contract items C1–C5 (what holyhammer needs HolSmt to provide/
   guarantee; C3 at minimum is the `HOL4_<PROVER>_EXECUTABLE`
   env-var naming already relied on by `hhConfig`).
2. Locate the smt project's intake point: the smt worktree is at
   `$PROJ_DIR/worktrees/smt/` (sibling of this worktree, i.e.
   `~/dev/HOL/worktrees/smt/`); check its `.agent-files/` for
   `PLAN_full_smtlib.md` and any existing requests/decisions
   convention (e.g. a `requests/` or `decisions/` directory or a
   section in the plan).
3. Draft the request document: one section per C-item — precise
   statement of the need, why holyhammer needs it (one paragraph,
   citing the parity-plan section), what holyhammer already
   assumes (e.g. C3 naming baked into `hhConfig`), proposed
   acceptance shape, and requested timeline/phase.
4. File it following the smt project's convention (write the file
   into the smt worktree's agreed location); also keep a copy or
   pointer under this worktree's `.agent-files/` so Phase 0's exit
   report (TASK_11) can cite it.
5. Do NOT edit any HolSmt source (owner decision D3 — no
   uncoordinated edits; this task is documentation only).

## Acceptance criteria

- A request document covering all of C1–C5 exists in the smt
  project's intake location, and a copy/pointer exists in this
  worktree's `.agent-files/`.
- Each item states need, rationale, existing assumptions, and
  proposed acceptance shape.
- Zero source-code changes anywhere.

## Dependencies

None (can run any time; TASK_11 cites it).

## Non-goals

- No HolSmt code changes; no negotiation of the answers — filing
  the request is the deliverable.
