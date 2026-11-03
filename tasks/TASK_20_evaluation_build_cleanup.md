# TASK_20 — Adapt evaluation/tooling and close build dependencies

Milestone: M4 exit. Depends on: TASK_19.

## Context

The whole plan replaces the persistent selection platform with lightweight
HOL theorem-data selection, useful incremental learning, and minimal durable
state. Every supported method must match the adopted kNN performance budget
while independent prover/evaluation improvements remain intact. All work here
must advance those goals; they are not this task's acceptance criteria.

## Read first

Index/common contract, revised plan §§4, 6–7, preservation inventory,
TASK_19 disposition; relevant `hhEval*`, preflight/readiness drivers, process
entry points, HolyHammer build/selftest dependencies and runtime docs.

## Work

1. Map independent evaluation improvements to preserved behavior and port or
   adapt them to explicit lightweight selection/delta APIs. Keep useful fixed
   corpus/goals, chronology/checkpoint/results and restart functionality
   without depending on retired catalog/session/source-admission machinery.
2. Retire obsolete generation/readiness commands, public imports, process
   executables/build rules, fixtures and misleading runtime docs. Preserve
   generic helpers only with identified live consumers and prune obsolete
   test dependencies. Do not destroy useful historical raw evidence.
3. Preserve extant old TASK_32 source and evidence and document its recorded
   paused epoch. Its original runtime, checkpoint and journal are unlocated;
   neither their recovery nor same-epoch resume is required for Task31. Do not
   claim they are preserved or resume that epoch without the originals. Define
   new lightweight evaluation epochs explicitly and qualify their own inputs.
4. Verify the final public/build/heap closure and independent evaluation
   smoke/restart fixtures. Run affected selftests and the required kernel/
   libraries sanity sequence if no applicable passing result exists. Reuse
   unaffected prover/platform tests with concrete identity accounting.
5. Publish the coherent M4 implementation surface and evidence map for one
   independent review. Document any supported API removals/replacements.

## Acceptance

- Independent evaluation behavior required by the plan is preserved/tested;
  no normal product or supported tooling command reaches the retired platform.
- Relevant build, public prover workflow, selector/restart and evaluation
  fixtures pass; broader checks have explicit applicability or rerun reasons.
- Legacy commands and docs cannot misdirect users into superseded production;
  extant historical evidence remains preserved, missing material is recorded,
  and historical experiments are not silently reinterpreted.
- One coherent replacement is ready for review with all M0–M4 evidence mapped.

## Handoff

Use `handoffs/TASK_20.md` for final dependency closure, behavior mapping,
commands/results, API migration notes and review entry points. No final
performance certificate or whole-phase closure is claimed here.
