# TASK_02 — Reconcile specifications and decide lightweight policies

Milestone: M0. Depends on: TASK_01. Documentation/decision work only.

## Context

The whole plan replaces the persistent selection platform with lightweight
HOL theorem-data selection, useful incremental learning, and minimal durable
state. Every supported method must match the adopted kNN performance budget
while independent prover/evaluation improvements remain intact. All work here
must advance those goals; they are not this task's acceptance criteria.

## Read first

- [Index/common contract](TASK_INDEX.md), revised plan §§3–7, TASK_01 handoff.
- Historical `../tasks_phase_4/TASK_31_readiness_gate.md`, relevant
  architecture/performance sections of `../PLAN_phase_4.md`, and old
  TASK_32/33/34 dependencies. Read parity-plan references if still conflicting.

## Work

1. Reconcile active specifications with the revised lightweight scope and
   sandbox-scoped common contract. A concise supersession note linking old
   sections is sufficient; do not rewrite historical records or chase every
   archived plan. Explicitly retire artifact-specific constraints, the old
   10-second/80-run gate, host ownership/worker-stop gates, worker/lifecycle
   assumptions, and automatic legacy restoration duties.
2. Declare the supported methods (kNN, MePo, NB/MaSh, MeSh), intended learning
   semantics, state-size/growth declaration requirements, and benchmark
   boundaries. TASK_04 subsequently froze contract v1; retain its numerical
   requirements and qualify its evidence for the consumed runtime.
3. Decide and record minimum durability/concurrency behavior: in-memory
   acceptance versus durable save; explicit versus automatic saving;
   single-writer versus supported concurrency; reset and incompatible-theory
   policy. The executing agent makes these decisions autonomously, using the
   simplest policy consistent with the replacement goals, and documents any
   change from historical guarantees. No owner reply or approval receipt is
   required for L1/D1–D5. Formats remain undecided until TASK_16 and M3 success.
4. Reconcile later-task dependencies. Preserve the recorded identity and extant
   evidence of old TASK_32's paused epoch. Its runtime/checkpoint/journal are
   unlocated; same-epoch resume requires the originals. Any replacement
   experiment gets a declared new epoch. Preserve TASK_34's product and
   documentation audit role and distinguish
   local Task 31 completion from whole-phase closure.
5. Record the autonomous execution scope from the common contract. TASK_03
   and later local tasks proceed when predecessor evidence passes; no A1
   resume receipt or further owner intervention is required. Old TASK_32 and
   out-of-scope effectiveness experiments remain paused. Resolve policy
   choices here rather than manufacturing requests for external approval.

## Acceptance

- Active TASK_31, Phase 4 architecture/performance, and later dependencies
  consistently distinguish replacement obligations from historical records.
- Minimum durability/concurrency and learning policy are explicit agent-made
  decisions with rationale and testable outcomes, not unresolved proposals.
  No speculative storage architecture or human sign-off is mandated.
- Successor scope and evidence gates are explicit. Missing owner approvals
  L1/D1–D5/A1 are not blockers; actual missing decisions or inconsistent
  specifications still require correction by the executing agent.
- Documentation cross-references are checked; no builds or measurements run.

## Handoff

Record changed spec sections, policy decisions and remaining TASK_04 contract
choices in `handoffs/TASK_02.md`. Follow shared progress rules.
