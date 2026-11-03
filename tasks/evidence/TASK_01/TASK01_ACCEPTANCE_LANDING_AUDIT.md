# TASK01 acceptance and landing audit — review draft

**Current landing correction:** independent review found that the earlier
HEAD-relative candidates below drop substantive current task/plan policy and
historical provenance. Do not stage candidates 001–003 or their partial
patches. The user explicitly requested the current task and plan files; the
revised inventory proposes their full current contents for individual review,
including all 27 local task files. Unrelated non-task changes remain excluded.
See [current full-content snapshots](FULL_CURRENT_REVIEW_002/MANIFEST.json)
and [revised candidate inventory](TASK01_LANDING_INVENTORY_005.json). The
TASK07 source candidate is the independently verified 925-member sanitized
subset; it excludes unrelated Git configuration and does not replace the full
original capture. Previously proposed partial-patch instructions below are
historical, not an approved staging procedure.

The candidate includes the TASK04 contract and all seven files listed in its
checksum manifest; their checksums were verified. The TASK02 checks are also
included, together with its checker and reports. These describe historical
inputs and do not establish present TASK02 acceptance. TASK03's semantic
handoff refers to larger, separately retained
local build and selftest receipts, which this proposed commit does not include.
It is therefore not a self-contained archive of TASK03 evidence; TASK03 must
retain and independently qualify its own evidence before acceptance.

TASK01 remains unblocked and in progress. This document proposes a scoped
landing; it stages nothing and is not an acceptance or commit. The user waived
recovery of unavailable historical artifacts as a prerequisite. Current-task
inputs and evidence still need the applicable independent qualification and
the performance/correctness gates are unchanged.

## Criteria and evidence

1. **Refs, locations and loss record.** The current re-audit records 20
   verified durable source refs and the checked retained/missing locations;
   [recovery candidates](RECOVERY_CANDIDATES.md) and
   [bounded TASK32 search](TASK32_BOUNDED_SEARCH_20261103.md) document the
   unlocated originals and the limits of partial matches. Missing historical
   bytes are not claimed recovered. New Task31 input/evidence qualification
   belongs to the consuming tasks and is not waived.
2. **Source preservation.** Seven earlier WIP changes have reviewed local Git
   checkpoints in [CURRENT_REAUDIT.md](CURRENT_REAUDIT.md). Two active TASK03
   worktrees have their seven untracked harness files in the reviewed
   [source-only capture](task03-source-preservation-001/COMPLETED.json).
   TASK07's active merge/index, staged changes and 17 working files have the
   independently verified [source-only subset](../TASK_07/merge-capture-sanitized-002/SANITIZED.json).
   These snapshots preserve source state without asserting the active worktrees
   are clean. TASK07's base commit objects, ignored files, runtimes and off-host
   backup are outside that capture; retain the associated refs/worktree while
   needed. The new captures must be retained in the nested repository before
   this criterion can be closed.
3. **Inventory and handoff.** [CURRENT_REAUDIT.md](CURRENT_REAUDIT.md),
   [INVENTORY.md](INVENTORY.md) and the [handoff](../../handoffs/TASK_01.md)
   identify loss, historical epochs, reusable evidence and independent prover,
   translation, scheduling, reconstruction and evaluation watchlists. The
   handoff labels earlier commands and conclusions as historical. Historical
   byte identities are not equivalent to recovered runtime/state.
4. **Scope.** TASK01's own work is a preservation/documentation audit; it did
   not implement the selector, execute a benchmark or resume TASK32. The local
   source captures are preservation records, not new product artifacts. Work
   in separate TASK03/TASK07 preparations is not attributed to this audit.

Independent final review must confirm this disposition and the current
inventory and staging protocol; do not mark TASK01 complete on this draft.

## Historical retention proposals — superseded

The following earlier proposals, counts and partial-patch directions are
retained as history. The current 1,105-path inventory and its separately
reviewed authority extension govern staging; none of the older candidate
sets or partial patches is authorized for staging.

The later [per-file scan](landing-inventory-scan-001/RESULT.json) supersedes
the incomplete candidate grouping below. It binds current SHA-256, size and
mode for 1,223 files, including 51 TASK07 capture producer, launch,
verification and test files. The scan rechecked all 926 hashes recorded in
the capture manifest. Its pattern check found no candidate secret pattern,
but cannot prove absence of sensitive content or unrelated user changes.

The [minimal staging plan](staging-plan-001/PLAN.json) holds 185 paths for
separate disposition: 176 whole original/proposed snapshots, eight saved
unrelated-diff/index/status files and the captured Git configuration. It also
removes the two amended tracked files from full-file staging candidates.
The TASK07 capture's source payload and verification are candidate files; its
Git configuration remains local. Consequently the staged subset would not be
the complete original capture, whose full manifest still includes that file.
Do not claim otherwise. None of the 1,036 remaining candidates is approved
merely by the scan; independently review its exact scope and contents.

For each of the 28 amended active files, the staging plan provides a
zero-context diff from the saved pre-amendment bytes to the current bytes.
These patches are review aids, not staged changes or proof they apply cleanly
to nested HEAD. For tracked files with pre-existing edits, validate any
proposed partial patch against an isolated index and compare its resulting
full staged diff with the approved task-only changes. If it cannot be
separated, stop and preserve the user's state. An untracked active file needs
its entire proposed content reviewed before first tracking; a partial patch
cannot by itself add it safely. Never replace the live index to force a fit.
Stage the reviewed in-progress PROGRESS amendment with the other approved
changes only when safe. After final TASK01 acceptance, change its status and
replace its existing one-line completion entry; do not append a duplicate.

The audit, path inventory, scan and staging plan are themselves task records.
After review, freeze their final bytes and bind their separate hashes in a
final receipt before staging them; do not require any file to hash itself.
Keep excluded original snapshots and user-state records untouched locally.

[TASK01_LANDING_INVENTORY.json](TASK01_LANDING_INVENTORY.json) records an exact
path list for review, not a request to stage every file automatically. It
groups 11 core audit/handoff paths, nine TASK03 capture files, 928 TASK07
capture files, 37 prior evidence-checkpoint attempt receipts and 187 amendment
draft/integration history files. The TASK07 set equals its independently
reviewed capture manifest's 926 files plus `manifest.json` and `VERIFIED`;
that comparison lists paths only and does not replace its original readback
verification. The original seven WIP receipt sets and TASK01 handoff are
already in nested commit `3622e117e4eb40e610b066b4f15ea8b047f67815`.

The outer HOL repository's current HEAD is
`5652a314a9aa7990eed191f17f77a75bf9ac7ba3` and ordinary status was clean at
the audit. `.agent-files` is a separate nested repository, whose HEAD is
`3622e117e4eb40e610b066b4f15ea8b047f67815`. An outer commit cannot by itself
retain these ignored nested files. Do not manufacture an empty outer commit or
claim the nested records are retained there. Resolve the user's main-repo
commit requirement explicitly at landing and report the actual repositories
and commits; no commit was made by this planning audit.

The scope amendment updated 28 active files. The inventory records their
saved pre-amendment and current SHA-256, HEAD tracking and pre-existing
differences. Twenty-five differed from nested HEAD before the amendment, so
staging their full current contents without review could include pre-existing
user work. `REFERENCE_REFRESH.md` also has the reviewed supplemental fix;
the two TASK01 disposition files changed after the original draft. Audit each
such difference and isolate only authorized changes without modifying the live
index or unrelated working content. Untracked active task files may need their
complete contents reviewed before first tracking. If safe separation cannot
be established, retain the state and report the concrete obstruction.

Before staging: independently review the capture and task-owned file lists,
verify their source hashes/identity and any staged sensitive metadata, inspect
the complete existing index, recheck current bytes against reviewed identities,
and use literal path-limited or temporary-index operations. Never reset or
stage unrelated files. Preserve failed attempts. If live inputs drift, stop and
refresh the review rather than overwriting them. After a reviewed landing,
update the existing single TASK01 completion-log entry and its status only if
all criteria are accepted; then set TASK02 as the next task. Keep active
TASK03/TASK07 worktrees and runtimes until their owners no longer need them.
