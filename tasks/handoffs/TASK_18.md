# TASK18 — current handoff: BLOCKED, NOT COMPLETE

Current implementation: `003065a55e249324f1242a52619dfbb8cf31ee66`, preceded by
namespace portability fix `aa88cdfe87b14ef4dd166fa2e37172c5f9c0a5dd`, on existing
`task18-bounded-integration`. Original paused `holyhammer` epoch is unchanged.
[Current acceptance/resource ledger](../evidence/TASK_18/reference-refresh/CURRENT.md).

## Current commands, evidence and outcome

All following paths are relative to `.agent-files/`.

- Public commands/policies: retained source
  `artifacts/task31/reference-refresh/engineering-003/work/candidate/`
  `src/holyhammer/{README-persistence.md,runtime/README.md}`. Actual final
  documented six-process normal-heap workflow passed 60 assertions. Explicit
  load precedes ranking; only explicit successful save claims durability;
  caller-serialized single writer; concurrent path sharing unsupported.
- Current runtime/independent fixture/commands:
  `tasks/evidence/TASK_18/reference-refresh-003/READY.md`; source 003065,
  runtime `engineering-003`, semantics `semantics-native-011`. All 16 public
  arms/128 exact rankings, 143 runtime/lifecycle, 22 current R4 and 24 operation
  assertions pass. No final-certification credit is claimed.
- Shared TASK11/R1–R6 preservation map and exact archive identities:
  `tasks/evidence/TASK_18/reference-refresh/retention-report.md` and
  `artifacts/task31/reference-refresh/predecessor-001/manifest-v2.json`.
  Historical generated-object losses are documented; current R4 was renewed.
- Raw timing epochs: `artifacts/task31/reference-refresh/benchmark-00{3,4,5}`.
  003 INVALID (driver compile); 004 valid FAILURE, 511/512 latency and 66/66
  reference-validity checks; 005 current-source INVALID (disk floor at slot34).
  The original 503/560 historical failure and missing26 loss record remain.
- Large historical bytes are verified lossless gzip objects under
  `artifacts/task31/reference-refresh/storage-archive-001/`. Its `WORKFLOW.md`
  gives exact original-path extraction/readback/cleanup commands; unchanged
  old checkers must not be run against absent raw paths or patched to bypass
  their hashes. `REPORT.md` records original/archived hashes and inventories.
  Current required runtime/oracle inputs remain live. No sole `/tmp` dependency
  and no off-host backup are claimed.

**Blocker:** the latest [requested-continuation recheck](../evidence/TASK_18/reference-refresh/storage-recheck-001.md)
verifies current inputs but fails the unchanged gate: 8.896 GiB free versus
fixed 22.303 GiB replacement preflight (13.407 GiB short). No suitable extra
persistent volume is exposed. The earlier archival closure had 9.727 GiB free. Additional retained-filesystem capacity/headroom is required; no
other user's/predecessor files were cleaned. The sole new-source replacement
has not launched. Its exact future materialize/prepare arrays and input checks
are in `artifacts/task31/reference-refresh/storage-archive-001/WORKFLOW.md` and
`capacity-preflight.py`. Verify archives/current inputs/capacity first; do not
resume failed rows or call feasibility a pass. TASK11/18/22 are not complete;
TASK23–27 stay blocked. No new completion entry was added.

## Historical handoff (superseded policy; preserved context)

The following original account predates REFERENCE_REFRESH.md. Its requirement
for both missing historical groups is superseded, not a current prerequisite.

Current implementation `fc999e037`, evidence `a68889577`, branch
`task18-bounded-integration`, W=/tmp/holyhammer-task18-repair.
Raw E=/tmp/holyhammer-task18-allocation-evidence.
[Current verification/blocker](../evidence/TASK_18/VERIFICATION-repair.md).
Full API/policy/history and reports are committed on that branch:
`.agent-files/tasks/{handoffs/TASK_18.md,evidence/TASK_18/allocation-followup/}`.
Original holyhammer source/paused experiments remain unchanged.

## Interfaces / public workflow

From W:

```
(cd src/holyhammer/runtime && ../../../bin/Holmake)
bin/hol --holstate=src/holyhammer/runtime/holyHammer.state
```

Public SML: `holyHammer.hh_learning_load requests path`,
`hh_learning_capture`, `hh_observe_human`/`hh_observe_checked`,
`hh_learning_info`, `hh_learning_state`, `hh_learning_save path`, `hh_unlearn`.
Load chooses requested methods before restoration: kNN/MePo skip all learned
setup/path handling. Learned methods charge bootstrap/imports/restore/first rank.
Memory acceptance is not successful persistence. Only explicit save can return
`Saved`, `NotPublished` or `PublishedUncertain`; no automatic load/save or old
store recovery. Missing/error preserves memory/epoch. Unsaved reset is volatile;
reset+save is durable. One caller-serialized owning mutating session per path;
concurrent path sharing is unsupported. No background platform is introduced.
See W/src/holyhammer/README-persistence.md and runtime/README.md.

## Evidence / remaining acceptance

Main13661, affected upto-parallel build, runtime tests and117 fresh public
lifecycle/real-checked-proof assertions pass. NEW public E/R/G/M charged startup
is1.332836/1.891429/2.026522/2.280531s with exact retained output parity. One
sample/state is NOT engineering acceptance; earlier failures stay retained.

Read-only audit (no native launch):
`python3 -B W/.agent-files/tasks/evidence/TASK_18/allocation-followup/verify.py`.
It verifies raw receipts, consumed runtime archives and source identities,
explicitly reporting NOT COMPLETE. Keep E, W and all predecessor/failed epochs;
all task-owned children have finished, scratch is retained for reproducibility.

Missing26 exact original natural3 raw reference files prevent validation of
the mandatory560 parent/postload/warm inequalities. Required paths/hashes are
in W/.agent-files/tasks/evidence/TASK_18/repair/reference-recovery.json. Both
reference groups remain mandatory; no fabricated raw or denominator replacement.
TASK11/18/22 remain incomplete; TASK23–27 blocked. No new completion entry.
