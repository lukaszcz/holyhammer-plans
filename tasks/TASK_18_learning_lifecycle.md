# TASK_18 — Integrate minimal restore, learning controls, and restart

**Current status:** completion, unblocking and measurements quoted below are
historical for their recorded source/runtime, not current-task acceptance.
Unavailable historical artifacts need not be recovered; qualify any new inputs
and evidence under the unchanged task and performance gates.

Current execution: TASK18 remains open. Full57 epoch004 is a valid latency
failure (485/512, reference66/66); epoch005 is invalid (reference61/66).
The current M diagnostic is reviewed in
[evidence](evidence/TASK_18/coarse-ecb-001/ACTUAL-REVIEW.md). Restore and ranking
repairs are reviewed in candidate `aa4ba06229`; the combined normal014
workflow passes ([review](evidence/TASK_18/normal-workflow-014/REVIEW.md)).
Epoch006 is an independently audited valid failure:484/512 latency and66/66
reference checks ([review](evidence/TASK_18/engineering-57-001/RESULT-REVIEW006.md)).
A further source repair is required; these results do not satisfy the full gate.
Current candidate `6161f91da0` passes reviewed normal024 functional closure
([review](evidence/TASK_18/normal-workflow-024/REVIEW.md)). Its MePo repair
separates scheduling from score epochs, with61 focused checks and exact
128-name parity for the failed transfer case
([repair review](evidence/TASK_18/mepo-scheduling-epochs-001/REVIEW.md)).
Epoch007 remains INVALID: transfer ranking mismatches at slot04 stopped the
cohort after5 processes;52 slots never started and no latency gate is accepted
([outcome](evidence/TASK_18/engineering-57-001/RESULT-REVIEW007.md)).
Epoch010 is a valid failure on source `6161f91da0`:479/512 latency and66/66
reference checks pass; all57 native processes and semantic validators pass.
Independent [outcome audit](evidence/TASK_18/engineering-57-001/RESULT-REVIEW010.md)
classifies29 postload and4 warm-p95 failures. Exactly one completed verification
returns1 with unchanged report hashes and zero HOL children. A bounded source
repair is required before a new epoch. All prior failures remain retained.
User scope is finish TASK18, commit, update progress and STOP before TASK19.
Reviewed scalar validation and exact neutral-proof sharing are integrated in
`6da74741ce`; their focused450/456 checks pass, including preserved resource
and freshness contracts. Combined codec461+4 also passes; one M diagnostic
passes semantics165/160/fullM. NB scoring dominates warm p95; restore remains
11.557s in this diagnostic. Further scoring/preparation repairs are in progress.
No performance acceptance is claimed for these repairs.

Milestone: M4. Depends on: TASK_17.

Historical result: **COMPLETE — refreshed-reference engineering accepted**.
Source `003065a55`, namespace fix `aa88cdfe8`; benchmark006 completed57/57
processes with **512/512 latency and66/66 reference-validity PASS**. Frozen
checks, independent arithmetic, actual zero-child completed restart and full
retained-byte readbacks pass. All public lifecycle/semantic/build/control
criteria are covered by applicable exact-identity evidence. See
[acceptance](evidence/TASK_18/reference-refresh-004/ACCEPTANCE.md),
[current ledger](evidence/TASK_18/reference-refresh/CURRENT.md) and
[handoff](handoffs/TASK_18.md).

Acceptance follows [REFERENCE_REFRESH.md](REFERENCE_REFRESH.md), not recovery
of the26 missing historical files or reconstructed historical denominators.
Historical failures/losses and intermediate blocked/invalid epochs remain
preserved. Shared TASK11 is reaccepted through this same screen; TASK22 is
unblocked for its own reconciliation, not silently completed. This is NOT
final certification or authorization to resume the old TASK32 experiment.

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
   E/R/G/M comparison from REFERENCE_REFRESH.md using retained qualified or
   freshly qualified inputs under unchanged coverage. Retain extant historical failures;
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
