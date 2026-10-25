# TASK_18 — Integrate minimal restore, learning controls, and restart

Milestone: M4. Depends on: TASK_17.

Current result: **BLOCKED / NOT COMPLETE**. Namespace portability and warm
allocation fixes are committed; public semantics/lifecycle pass. Refreshed
`benchmark-004` is a valid 511/512 FAILURE; after the source fix,
`benchmark-005` is INVALID due to disk headroom. Verified historical archives
and current inputs are retained. See [current ledger](evidence/TASK_18/reference-refresh/CURRENT.md)
and [handoff](handoffs/TASK_18.md). Additional capacity is required for the
fixed replacement preflight; no acceptance criteria have been waived.

OPEN: bounded fresh-reference preflight and engineering reacceptance under
[REFERENCE_REFRESH.md](REFERENCE_REFRESH.md). The 26 missing historical files
are no longer a prerequisite; do not wait for their recovery. The historical
[repair scope](evidence/TASK_22/REOPEN_TASK18.md) still bounds implementation
work, but its two-original-reference return requirement is superseded by this
amendment. Candidate fc999e037 may be audited/frozen for its first full new
screen without manufacturing another source fix. Original lifecycle evidence
is not a current relative-performance pass. TASK_22/23 remain blocked pending
passing new evidence; this task is not complete.

## Context

The whole plan replaces the persistent selection platform with lightweight
HOL theorem-data selection, useful incremental learning, and minimal durable
state. Every supported method must match the adopted kNN performance budget
while independent prover/evaluation improvements remain intact. All work here
must advance those goals; they are not this task's acceptance criteria.

## Read first

Index/common contract, TASK_02 policy decisions, TASK_14 observation hooks,
TASK_16/17 persistence API; public `holyHammer`/configuration/control seams;
[the new reference protocol and retention requirements](REFERENCE_REFRESH.md).

## Work

1. Connect explicit load/save/reset outside ranking under TASK_02's policies.
   Return distinct accepted-in-memory and successfully-saved results; saving
   is never automatic. Use caller-serialized single-writer ownership, not
   worker/lifecycle orchestration.
2. Choose requested selection work before restoration. kNN/MePo must not load
   learned counts, create NB models or start learning facilities merely
   because a state file exists. Expose restore setup honestly for learned
   methods; count it in normal startup/first-result budgets.
3. Add real process restart tests over the public API: empty/nonempty state,
   observation/save/restart/ranking parity, duplicate after restart, volatile
   unsaved reset versus durable reset+save, incompatible/changed theories and
   context restoration.
4. Cover malformed/corrupt/missing state, read-only operation, relocation if
   promised, task-owned process interruption and exceptions. Reuse TASK_17's
   fault tests; add only missing public-boundary cases, not host crash tests.
   Recovery must be explicit, not a hidden old-store reconstruction or lost
   observations labelled success.
5. Measure startup/restore, bounded update+save and reset/restart costs with
   realistic state. Run a small actual prover/checked-proof workflow without
   modifying the paused old experiment epoch.
6. Audit repaired source/runtime identities and preserve necessary reusable
   predecessor evidence under `.agent-files/`. Prepare NEW reference/driver/
   checker files and a frozen manifest under
   `.agent-files/tasks/evidence/TASK_18/reference-refresh/`; retain large
   inputs, archives and raw receipts under
   `.agent-files/artifacts/task31/reference-refresh/<epoch>/`. `/tmp` is only
   disposable scratch. Test arithmetic, identity/clock/noise failures and
   restart on synthetic receipts, then run the predeclared full-profile public
   E/R/G/M comparison from REFERENCE_REFRESH.md. Retain historical failures;
   do not patch their checkers or change their denominators. Reuse applicable
   tests/builds; a valid new candidate failure requires a bounded source fix
   and new frozen epoch before retry, not repeated baseline sampling.

## Acceptance

- Public restart preserves intended counts/rankings and durability semantics;
  supported controls/errors and theory compatibility are regression-tested.
- kNN/MePo remain learning-independent, and all restoration cost is included
  in the appropriate learned-selector latency boundary.
- Caller-serialized single-writer use is tested; concurrent sharing of one
  path is explicitly unsupported, not inherited from old workers.
- No automatic legacy migration, library database, background platform or
  ranking-time storage access has been introduced.
- Every required fresh-reference engineering latency and reference-validity
  check passes, with exact workload/state/semantic checks and actual public
  file restore charged. Missing historical receipts are documented, not
  reconstructed or required. Feasibility samples alone do not satisfy this.
- Plans, complete raw receipts/audits, fixed inputs, driver/checker and
  consumed source/runtime identities are retained and hash/readback-verified
  under `.agent-files/`; no acceptance/reuse dependency has its only copy in
  `/tmp`. Shared TASK_11 allocation repair and R1-R6 preservation are covered.

## Handoff

Provide public workflow commands, policy/error outcomes, raw timing locations
and dependency identities in `handoffs/TASK_18.md` for removal and final tests.
Distinguish historical failed/lost evidence from the refreshed-reference epoch;
provide the verified `.agent-files/` archive locations and coverage/reuse map
for TASK_11/22. Do not claim final certification from this engineering screen.
