# TASK18 — reopened, NOT COMPLETE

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
