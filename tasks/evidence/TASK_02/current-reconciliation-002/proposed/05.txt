# TASK_02 — specification reconciliation handoff

**Current status:** TASK01 preservation is accepted; TASK02 is unblocked and
in progress. See its acceptance evidence and current work below and
[the current audit](../evidence/TASK_01/CURRENT_REAUDIT.md). The decisions
below remain the historical adopted policies, not proof that current main has
implemented them. TASK04 subsequently froze contract v1; its evidence and
current-runtime applicability require requalification without changing its
<=1.10x median/p95 ceiling. TASK03 is not currently unblocked. All later
present-tense completion and provisional-status statements describe the 2026
handoff, not the current checkout.

**Complete against the revised autonomous TASK_02 acceptance.** L1/D1–D5
are explicit agent-made decisions, not missing owner approvals. A1 is not a
resume gate for local TASK_03–27. TASK_03 is next on accepted predecessor
evidence; old TASK_32 and out-of-scope effectiveness experiments stay paused.
No product implementation or whole-phase closure is claimed.

## Commit and scope

Commit reference: the landing commit containing this handoff on
`docs/task02-autonomous-policies` (`git log -1` on that branch).
The branch starts at pinned `origin/develop`
`cccaa27d7099cbadc886983020cbe745db7793f3` and selectively incorporates the
existing documentation-only predecessors `063ccf099` and `8ab85dea1`
(as `24d9dbc4e` and `a4993acf9`). Earlier blocked attempts remain in Git history;
this commit replaces their approval blockers under the revised task contract.
No product API/source, build dependency, runtime, store, input, outcome or
preserved experimental ref changes. PR target remains `develop`.

## Changed specifications

- `PLAN_31_revised.md` status and §§3–5/7: autonomous local execution, provisional
  numerical proposal until TASK_04, adopted lightweight policies; no format
  choice or relaxation of milestone gates. Retain §2's TASK_01-backed correction
  that stopped mlThmData differs from develop; TASK_03 pins actual reference.
- `PLAN_phase_4.md` active architecture/performance section: direct theorem data,
  all four methods, explicit policy changes, retired artifacts/10-second/80-run
  and worker/lifecycle/host gates. Old numbered sections remain historical.
- `PLAN_sledgehammer_parity.md` opening supersession and active Phase 4 exit:
  same replacement policies/performance/dependencies, old architecture labelled
  historical, no new historical owner approvals invented.
- Historical-task active `TASK_31`, `TASK_33`, `TASK_34`, index/progress: adopted
  replacement obligations, exact old TASK_32 pause/new-epoch boundary, preserved
  TASK_34 product/documentation/evidence audit and whole-phase closure duties.
  Old TASK_32's task/epoch and all historical protocol bodies are unchanged.
- Local index and TASK_01–04/16/18: remove approval/resume gates; TASK_04 measures
  and freezes its protocol autonomously; TASK_16 keeps formats deferred until
  M3 success; TASK_18 tests unsaved reset versus durable reset+save. TASK_01
  handoff gains a supersession note, not a rewrite of preservation receipts.
- [DECISIONS.md](../evidence/TASK_02/DECISIONS.md): historical-section supersession
  map, retained learning intent, rationale, testable policy outcomes, state/
  growth declarations, benchmark boundaries and full retained C7 identities.

## Adopted policies and successor obligations

- **L1:** kNN, MePo, NB/MaSh, MeSh; exact eligible-distinct-proof semantics and
  checked minimized proofs. Explicit human-context acquisition; preserve checked
  consumer delivery, not a new live Phase 5 producer. Sparse affected updates;
  no anonymous kNN neighbors or ordinary dependency changes.
- **D1/D2:** accepted-in-memory is not saved. Explicit save only, no periodic,
  exit or heap-save durability. Pre-publication failure preserves prior state;
  post-publication sync failure may leave complete new state with uncertain
  durability. Errors never acknowledge saved success. State OS/filesystem
  assumptions; no host power-loss proof.
- **D3:** one owning mutating session per path, all shared-path access caller-
  serialized. No concurrent writer/reader support or mandatory misuse detector.
- **D4:** reset clears all user delta, not theorem data; volatile until save.
  Relearn is reset plus explicit scan. No stale resurrection.
- **D5:** retain incompatible-theory evidence inactive with reasons and exact
  compatibility reactivation; count it in size limits. Failed malformed/
  unsupported load preserves file and valid memory. Explicit reset/pruning
  only; legacy stores unsupported, no automatic reconstruction/import.
- **A1:** accepted predecessor evidence unblocks local successors autonomously.
  Actual missing evidence or inconsistent specifications remain blockers.

These explicitly reduce historical automatic acquisition/durability,
multiwriter safety and durably completed reset. Simplicity does not imply
silent evidence loss, weaker compatibility or a performance waiver. Formats
remain TASK_16 after TASK_15/M3 all-method performance success.

## Remaining TASK_04 choices

The following passage records choices at initial TASK02 landing. TASK_04 subsequently froze contract v1; qualify its evidence for current
inputs and runtime without weakening its numerical or coverage requirements.

The <=1.10x matched-kNN median **and** p95 proposal remains provisional until
TASK_04's measured versioned contract adoption. The agent uses that ceiling
without human sign-off and freezes noise/quantile arithmetic, boundaries,
aggregation, per-goal regressions, natural/matched populations, representative
nonempty-state construction, bounded maximum growth, engineering/final counts,
matrix and reuse/invalidation rules before replacement results. Never loosen
it after failure. TASK_23 later freezes final inputs/runtime/protocol and cost.
No selector-kernel replacement or storage-format choice precedes TASK_04.

## Acceptance evidence

1. Active TASK_31, Phase 4/parity architecture/performance and later dependencies
   consistently distinguish replacement obligations from historical records.
   Historical bodies and old epoch identifiers remain unchanged.
2. All minimum learning/durability/concurrency decisions are adopted with
   rationale and testable outcomes mapped to successor tasks. No speculative
   storage architecture or human receipt is required.
3. Scope/evidence gates are explicit. TASK_03 is next; missing L1/D1–D5/A1
   receipts are not blockers. Old TASK_32 is not resumed; local Task 31 closure
   still cannot close Phase 4 or satisfy TASK_33/34 alone.
4. [CHECKS.md](../evidence/TASK_02/CHECKS.md) and
   [acceptance report](../evidence/TASK_02/acceptance-validation.json) record
   link/anchor, whitespace, historical-body and epoch consistency checks. No builds,
   selftests, benchmarks, production, state replay or experiment commands ran.

Reuse TASK_01 source/epoch inventory and historical preservation evidence
within their original coverage. Documentation-only changes invalidate no
product-runtime result and justify no new build/measurement. The earlier raw
validation receipt is retained unchanged; current identity/acceptance evidence
uses a separate report. Old failures and incomplete measurements are unchanged.

## Owned scratch and next step

Owned landing worktree: `/tmp/holyhammer-task02-autonomous-policies` only.
After committing, verify clean status and copy the landed documents back to
the original ignored documentation area, then remove that exact worktree;
retain the branch/commit/evidence. No historical worktree, runtime, store or
worker is cleaned, relocated or joined. Next task is TASK_03 reference harness,
not another policy-approval request. No unresolved TASK_02 acceptance blocker.
