# TASK18 direct capture identity repair

Cherry-pick only `142d999993d2d32cf455e0c6bed330d8acbf4c29` into A.
Its parent `622f7aa0cb` materializes the two reviewed A baseline files on
`origin/develop`; it is not part of the repair to integrate.

The two-file change uses the existing exact `Context.snapshot_key` reference
identity throughout DirectKnn, retains every inventory/theorem/namespace fence
and read order, and appends the first failed condition to stale diagnostics.
The existing `test_hhDirectKnn` covers stable, changed and restored keys,
scored/names-only invalidation and revival, namespace changes and rebinding.

Validation: 13/13 focused checks and the unchanged original 28/28 REPL checks
passed. Five affected modules loaded once from A/bin/hol.state in one newly
built owned heap; HOL_LEARNING_HEAP_BUILD=1 and local module/test routes are
recorded in import-repair-001/{COMMANDS,LOCAL-TYPE-ROUTE,FIXTURE-TYPE-ROUTE}.json.
Independent GPT review by /root/normal008_review completed with no findings.
No native process remains. A source/runtime and failed normal009 are untouched.

The original009 and diagnostic005 failures remain explicit:005 located the
fresh-build check_built raise at hhDirectKnn.sml:161, without identifying its
individual failed predicate or machine cause. Diagnostic003/004 did not
reproduce. Initial launch/static/setup failures are retained as such; the
focused setup correction reused the same frozen candidate and single heap.

Retained evidence is this directory. SOURCE-PINS.json pins the two source
files and repair.patch. import-repair-001/VALIDATION.json pins source/runtime
and raw successful results; harness-fix-002 contains the final test logs.
RELOCATION.json maps historical receipt paths after a same-filesystem move;
the single import-repair-001/learning.state kept its inode and bytes.

Root owns the reviewed A integration, final documented workflow retry, and
cleanup of this worktree and these still-owned runtime stages:
- /tmp/task18-import-repair-001
- /tmp/task18-import-diagnostic-002
- /tmp/task18-import-diagnostic-003
- /tmp/task18-import-diagnostic-004
- A/.agent-files/task18-normal-workflow-location-005
Do not remove original009 or any retained failure/unreproduced evidence.
