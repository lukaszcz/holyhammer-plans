# TASK_18 — Integrate minimal restore, learning controls, and restart

**Current status:** completion, unblocking and measurements quoted below are
historical for their recorded source/runtime, not current-task acceptance.
Unavailable historical artifacts need not be recovered; qualify any new inputs
and evidence under the unchanged task and performance gates.

Current execution: TASK18 is open. Latest full57 epoch011 is an independently
audited valid performance failure on `a1a2cfe939`:470/512 latency and66/66
reference checks pass; all57 semantic validators pass, with no validity errors.
Its 42 latency failures are 32 postload, 6 MeSh/M parent and 4 MeSh E/M warm-p95.
All 33 epoch010 failures remain and 9 more fail; no unchanged retry is authorized.
Current reviewed repairs are integrated at `fe1ffd7251`, including bounded
native Sparse proof storage. M009 passes165 events/160 rankings/fullM and
confirms32768 Sparse slots admitted; queries+reused descendants remain3400515.
Restore10.794s/rank.263s/driver15.542s remain insufficient. Prepare3.810s
includes layout1.615s, length-preflight.493s, logical-size1.211s and canonical
ranks.489s; nested spans and GC are descriptive, with no causal speedup or
formal acceptance claim. M004–006 failures remain retained. The latest full
gate remains epoch011; TASK18 is open and work stops before TASK19.
[Outcome audit](evidence/TASK_18/engineering-57-001/RESULT-REVIEW011.md);
[M009 audit](evidence/TASK_18/restore-cache-use-009/ACTUAL-REVIEW.md).

Reviewed scalar validation and neutral-proof sharing `6da74741ce` pass the
combined codec461+4 checks. Their one M diagnostic passes165 semantic events,
160 rankings and full restored-state parity, but restore remains11.557s;
NB scoring dominates the two warm-p95 cases with GC0 in both p95 calls.
[Diagnostic review](evidence/TASK_18/current-M-001/ACTUAL-REVIEW.md).

Final reviewed repairs are integrated as `a1a2cfe939`: exact NB negative
prefixes with rounding-mode guards pass1553 checks plus5 mode groups; bounded
goal lengths and second-walk streaming pass codec471+4. All review findings
are resolved. Normal025 now has reviewed composed functional PASS: affected
objects and fresh learning heap, corrected original REPL28 including real E,
and restart33. The initial empty-filter4-of28 coverage failure stays retained;
[closure review](evidence/TASK_18/normal-workflow-025/CLOSURE-REVIEW.md)
confirms recovery without a rebuild. Its three owned temporary stages are
removed after source/case-log retention. Engineering011 binds41 reused and3
changed module files and completes all57 rows. Root run and exactly one
completed zero-HOL verification both exit1; independent arithmetic matches.
A bounded source repair and new full gate remain required. Earlier failures
remain retained; unavailable historical material is not required for acceptance.
User scope: finish TASK18, commit/update progress, STOP before TASK19.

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
