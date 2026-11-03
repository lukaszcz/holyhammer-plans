# TASK_16 — Choose the smallest measured persistence boundary

Milestone: M4 design. Depends on: TASK_15.

## Context

The whole plan replaces the persistent selection platform with lightweight
HOL theorem-data selection, useful incremental learning, and minimal durable
state. Every supported method must match the adopted kNN performance budget
while independent prover/evaluation improvements remain intact. All work here
must advance those goals; they are not this task's acceptance criteria.

## Read first

Index/common contract, revised plan §4 learning core, TASK_02 recorded
minimum durability/concurrency, TASK_10/15 state and size measurements,
existing filesystem helpers such as `hhPosixFS` where actually applicable.

## Work

1. Specify one versioned representation containing only learned information
   not reconstructible from HOL theories. Define schema/revision compatibility,
   integrity checks, state limits, reset and incompatible-theory behavior.
   Do not serialize the theorem library or a second baseline database.
2. Measure representative and declared maximum-growth delta encoding size and
   save/restore cost with a bounded prototype. Inputs and comparison criteria
   must be fixed before measuring. Reuse pure delta update evidence.
3. Start with bounded atomic replacement. Prototype an append alternative
   only if measured replacement costs justify it; no mandatory two-format
   comparison is required. Ship one design, not speculative
   tail indexes, compaction services or workers. If the small boundary cannot
   fit the budgets, report that rather than expanding scope.
4. Specify atomicity, durability point (accepted-in-memory != saved), error and
   interrupted-save behavior, read-only operation, unsupported versions,
   malformed data and caller-serialized single-writer access per TASK_02.
   Saving is explicit; automatic durability and concurrent writers are not
   supported. Distinguish atomic visibility, process-interruption safety and
   power-loss durability. State filesystem/OS
   assumptions and available sync/replace operations; do not promise hardware
   failure guarantees that sandbox tests cannot establish. Specify failures
   before and after publication separately: a post-replace sync failure can
   leave a complete new generation visible but its durability uncertain.
   Do not require restoring the old generation unless explicitly promised.
5. Declare legacy stores unsupported in normal startup; do not discover or
   reconstruct them. An optional offline import is outside this task series
   and is not a prerequisite for completing it.

## Acceptance

- A single small persistence/API design implements the recorded policies and
  has measured size/save/load justification within the normal startup budget.
- Compatibility/integrity and error/interruption semantics are precise enough
  for TASK_17's tests, including what a successful durable save guarantees
  under the stated OS/filesystem assumptions. Any unavailable capability
  required by the declared contract is a concrete capability issue to resolve
  within scope, not a demand for privileged host testing or owner sign-off.
- No speculative dual-format/journal platform, worker service, or baseline
  library serialization is required; ranking has no storage calls.
- The agent resolves and records any remaining in-scope policy choices before
  coding the final boundary; no owner reply or approval receipt is required.

## Handoff

Publish the chosen schema/API, measured prototype identities and failure-test
plan in `handoffs/TASK_16.md`. Prototype evidence is not production acceptance.
