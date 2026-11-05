# TASK_12 — Implement lightweight NB/MaSh scoring over the delta

Current status: accepted in main commit `bd689b7d0f`; see
[handoff](handoffs/TASK_12.md).

Milestone: M3. Depends on: TASK_10.

## Context

The whole plan replaces the persistent selection platform with lightweight
HOL theorem-data selection, useful incremental learning, and minimal durable
state. Every supported method must match the adopted kNN performance budget
while independent prover/evaluation improvements remain intact. All work here
must advance those goals; they are not this task's acceptance criteria.

## Read first

Index/common contract, TASK_04 frozen profile, TASK_10 delta API/limits,
compact candidate API and relevant `hhLearn` scoring/oracle source only.

## Work

1. Provide only NB/MaSh's required baseline data and learned-delta adapter.
   Use the measured M1/M2 scale to select a small representation and algorithm;
   do not recreate the whole persistent platform around the old scorer.
2. Specify exact intended arithmetic, population/IDF/prior handling,
   candidate/observation eligibility, accumulation order, ties and alias rules.
   Preserve supported semantics or explicitly reconcile a necessary change
   with the adopted specification before claiming correctness.
3. Initialize NB work only for requested learned methods. Score empty and
   representative nonempty delta; additional verified observations must alter
   the learned selector usefully, while ordinary kNN is unchanged.
4. Compare independent small scoring/count oracles and actual public-entry
   outputs, including unknown candidates, zero counts, duplicate events,
   reset, incompatible theory, and representative realistic state sizes.
5. Screen the full fixed profile early at both normal states and cold/warm
   boundaries: three fresh observations per relevant arm and real warm calls.
   Report per-goal results, setup, scoring, update costs, RSS and I/O.

## Acceptance

- Exact intended NB/MaSh rankings and incremental effects are oracle-tested;
  unchanged library data is not rebuilt on an observation update.
- Early full-profile engineering measurements support the adopted budget
  with empty and nonempty learning state. A failure blocks MeSh/persistence
  until the algorithm is reconsidered; no selector substitution is allowed.
- kNN/MePo do not gain NB initialization through shared public wiring.
- No product file I/O, persistence formats, learning worker/service or legacy
  automatic restore added. Bounded synchronous construction threads using
  existing parallel primitives are permitted: every started task joins before
  return/failure, with no retained pool, background work or worker lifecycle.
  This explicitly reconciles the original unqualified "worker" wording with
  the revised plan's ban on learning-service orchestration, not parallel
  computation. Such work remains charged inside the public cold boundaries.

## Handoff

Record scoring/data contracts, isolated method costs and immutable evidence
identities in `handoffs/TASK_12.md`, following shared rules.
