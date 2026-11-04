# TASK_04 — Measure baseline scale and freeze the performance contract

Milestone: M1. Depends on: TASK_03. The executing agent measures the baseline
and freezes the contract at exit; no owner adoption or approval is required.

## Context

The whole plan replaces the persistent selection platform with lightweight
HOL theorem-data selection, useful incremental learning, and minimal durable
state. Every supported method must match the adopted kNN performance budget
while independent prover/evaluation improvements remain intact. All work here
must advance those goals; they are not this task's acceptance criteria.

## Read first

Index/common contract, revised plan §§2–3, TASK_02 policy decisions,
TASK_03 commands/identities, the [population amendment](POPULATION_AMENDMENT.md),
and applicable prior reference evidence.

## Work

1. Audit reusable evidence and changed paths before performance trials; first
   pass the population amendment's current fixed-profile, representativeness
   and exact-comparison gates for any fresh workload. Its adopted revision
   removed the historical population-derived count floors; its proposed
   current-context reference provision is subject to independent review.
   Freeze inputs, source/runtime, observation plan, sample count and cost.
   Use a valid natural develop cold/warm kNN baseline in its own qualified
   develop context; measure a fresh baseline when no applicable passing evidence
   exists. Then measure matched-input reference and adapter overhead as
   needed. If a cross-revision binding is unavailable in the
   candidate context, the proposed current-context reference rule in
   POPULATION_AMENDMENT.md applies after independent review. Start with three
   fresh observations per comparison arm and real repeated warm calls on the
   selected goals.
2. Explain candidate populations/order/aliases and natural-versus-matched
   output differences. Do not deduplicate or reorder merely for agreement.
   Retain exact premise results, metric breakdown and raw observations.
3. Establish timer noise from repeated baseline measurements. Report
   process/load/first-result/warm/batch boundaries, median, exploratory p95,
   per-goal behavior and available RSS/I/O. Three samples cannot establish
   tail behavior; final p95 acceptance is also a finite-sample protocol, not
   a population-tail guarantee.
4. Publish and freeze the numerical performance contract autonomously before
   any replacement implementation. Use <=1.10x matched kNN median AND p95 per
   method/state at cold and warm boundaries. No human sign-off is required;
   do not loosen the ceiling or add an arbitrary absolute allowance. Freeze
   noise policy, boundary definitions, aggregation, matched workloads, normal
   states, per-goal regression treatment and comparison arithmetic, including
   empirical quantile calculation. Do not assume privileged cache control or
   host-wide isolation; define usable comparisons under observable conditions.
5. Specify final minimum counts: at least twenty fresh observations per final
   arm and twenty warm observations per selected goal/method (and declared
   normal state). Declare engineering-screen counts and input reuse rules.
   Freeze representative nonempty-state construction and bounded supported
   size/growth cases before inspecting replacement results. Limits must fit
   the declared resource envelope; behavior beyond them is explicit rejection
   or another declared policy, not an unbounded scalability requirement.

## Acceptance

- Reproducible baseline observations and exact output/population comparison
  explain measured setup/integration overhead and actual cold/warm scale.
- An explicit versioned numerical contract and adequate baseline measurements
  are recorded. The agent resolves protocol choices from baseline evidence;
  missing human approval is not a blocker. Inadequate measurements or an
  undefined protocol still block implementation until corrected.
- Full methodology, raw evidence, pinned references and planned final matrix
  are available; old 80-run acceptance is expressly superseded, not passed.
- No replacement kernel or persistence-format design was implemented.

## Handoff

`handoffs/TASK_04.md` must make the immutable contract and reference commands
usable without rereading raw logs. Follow shared progress rules.
