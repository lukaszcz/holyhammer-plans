# TASK_17 — Implement atomic learned-delta save/load

Milestone: M4. Depends on: TASK_16.

## Context

The whole plan replaces the persistent selection platform with lightweight
HOL theorem-data selection, useful incremental learning, and minimal durable
state. Every supported method must match the adopted kNN performance budget
while independent prover/evaluation improvements remain intact. All work here
must advance those goals; they are not this task's acceptance criteria.

## Read first

Index/common contract, TASK_16 selected format/API and error-test plan,
TASK_10 pure delta, relevant filesystem helper contracts and selftests.

## Work

1. Implement only the chosen versioned learned-delta boundary with existing
   filesystem helpers. Keep encoding/storage below public lifecycle wiring
   and out of ranking, sparse arithmetic and proof scheduling.
2. Validate framing, integrity, schema/revision/theory compatibility and
   resource limits before publishing loaded state. Preserve the last good
   state on malformed, truncated, incompatible or oversized input.
3. Implement atomic publication and the declared durability acknowledgment;
   a successful memory update must not be confused with successful save.
   Avoid speculative indexes, background writers or whole-library records.
4. Exercise roundtrip and exact oracle counts/rankings, duplicate updates,
   reset, missing/readonly paths, failed writes/sync/replace and interrupted
   saves, exceptions and corruption using deterministic faults or interruption
   of task-owned children. No host crash/power-cut test is required. Test
   concurrent access only if supported; otherwise document the caller's
   single-writer obligation. Add automatic rejection only if promised by
   the chosen API.
5. Measure realistic/maximum declared save/load/reset costs and bytes/RSS.
   Show unchanged baseline data is not serialized or recomputed from a store.

## Acceptance

- Production persistence passes deterministic fault/interruption and
  roundtrip tests with honest save acknowledgment and compatibility outcomes
  under TASK_16's stated OS/filesystem assumptions. These tests do not certify
  host power-loss behavior.
- Loading invalid input does not publish partial state or overwrite a valid
  saved state. Pre-publication save failures preserve the prior saved state.
  Post-publication failures leave a complete valid generation and report
  uncertain durability, never durable success. Acknowledged saves meet the
  declared guarantees under the failure model; unacknowledged updates may be
  lost as documented. External deletion/hardware corruption is out of scope.
- Measured size/save/restore costs support the design/normal startup budget;
  public restart integration remains TASK_18.
- Only one chosen representation ships and ranking remains storage-free.

## Handoff

Document exact file/API version, durability guarantees, failure injection
commands and measured bounds in `handoffs/TASK_17.md`. Shared rules apply.
