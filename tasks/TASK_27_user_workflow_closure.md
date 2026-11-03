# TASK_27 — Document and exercise the final user workflow

Milestone: M5 exit. Depends on: TASK_26.

## Context

The whole plan replaces the persistent selection platform with lightweight
HOL theorem-data selection, useful incremental learning, and minimal durable
state. Every supported method must match the adopted kNN performance budget
while independent prover/evaluation improvements remain intact. All work here
must advance those goals; they are not this task's acceptance criteria.

## Read first

Index/common contract, TASK_26 certificate, final API/control/persistence
handoffs, active HolyHammer README/examples and old TASK_31/34 closure specs.

## Work

1. Document the supported selector API, requested-only initialization,
   multi-method use, verified learning updates, reset/load/save/restart,
   schema/theory incompatibility, corruption/read-only outcomes, state limits
   and durability/concurrency guarantees. Remove remaining active directions
   to retired stores, generation commands or worker controls.
2. State measured natural/matched kNN comparisons, per-method overhead and
   limitations with links to the independent report. Do not advertise old
   artifact requirements, historical 0/80 attempts, or paused experiments as
   completed acceptance.
3. Exercise the exact final documented user workflow in fresh processes:
   ordinary public hammer selection/prover/reconstruction and verified
   observation -> accepted update -> durable save -> restart -> equal learned
   result -> reset, as supported. Confirm kNN/MePo still need no learning
   startup. Use the documented working directories/heaps and fixed small
   fixtures, not a new full-corpus production run.
4. Audit acceptance evidence one last time and update active TASK_31 completion
   and later-task handoffs only if justified. Keep old TASK_32 paused at its
   original epoch; any future replacement experiment needs its own declared
   epoch. Identify remaining old TASK_34/phase obligations without claiming
   they were executed by this local task series.
5. Check links/style and preserve durable source/inputs/results. Remove only
   task-created scratch after its task-launched users finish, or document its
   retention. Do not require discovering/joining pre-existing workers or
   cleaning other worktrees. Source changes found during workflow validation
   reopen affected implementation/preflight/evidence; documentation edits
   alone do not require rebuilding the product.

## Acceptance

- Published docs match the actual certified API, limitations and durability;
  exact documented fresh-process user workflow passes with retained evidence.
- TASK_31 closure is backed by valid semantic/performance/restart/retirement
  evidence and honest comparisons. No remaining requirement is hidden by
  marking all local tasks done.
- Extant historical experiments/refs remain preserved, missing material is
  recorded without claims of recovery, and future dependencies and
  outstanding whole-phase obligations are clear, and owned cleanup is safe.

## Handoff

Write final `handoffs/TASK_27.md` with workflow commands/results, certificate
links and subsequent-task boundaries. Mark progress done and append exactly
one completion-log line only when these acceptance criteria pass.
