# TASK_02 — documentation acceptance checks

## Scope and frozen inputs

Working directory: `/tmp/holyhammer-task02-autonomous-policies`, documentation
branch `docs/task02-autonomous-policies`, based on pinned `origin/develop`
`cccaa27d7099cbadc886983020cbe745db7793f3` with documentation predecessors
`24d9dbc4e` and `a4993acf9`. Inputs were copied from the retained checkout
before editing in this isolated worktree. The current task/common-contract
amendments replace the earlier human-approval requirements, not product gates.

The retained original checkout is
`/home/lukasz/dev/HOL/worktrees/holyhammer`. Historical Markdown references
and source links absent from this sparse documentation worktree are checked
there and identified separately in the raw report; this is not a claim of
standalone archived runtime completeness. No external runtime/data file is
opened by these checks.
TASK_01's inventory/source/epoch evidence is reused, not remeasured.

## Commands and results

From the working directory, after freezing the documents:

```sh
python3 .agent-files/tasks/evidence/TASK_02/check_docs.py \
  --retained-checkout /home/lukasz/dev/HOL/worktrees/holyhammer
git diff --check
git diff --cached --check
```

[check_docs.py](check_docs.py) writes
[acceptance-validation.json](acceptance-validation.json) with
input SHA256 identities and errors. Exit 0 and an empty errors list establish:

- Local Markdown targets/heading anchors exist, including historical links
  resolved in the retained checkout and explicitly listed as such.
- Scanned active specs, local tasks and handoffs have no tabs/trailing spaces.
  Long tables/historical lines are not reformatted merely to fit 80 columns.
- Phase 4's old numbered plan, old TASK_31/33/34 protocol bodies, old index
  breakdown and historical completion log are byte-identical to predecessor
  `a4993acf9`; the parity plan's historical Phase 4 architecture is unchanged.
- Old TASK_32's entire task and reassessment checkpoint are unchanged; all old
  source/epoch/descriptor/consumer/cohort/checkpoint tokens survive in the
  decision record. No runtime traversal/revalidation or replay is implied.
- Exactly one local TASK_02 completion-log line exists.

The first link-check attempt lacked fallback for source links outside the
sparse worktree; the checker now resolves all retained-repository links and
reports that provenance. No document target was missing in the retained tree.
The repeated check passes; no build or measurement was used to fix the checker.
Final result: 42 documents, 170 local links, ten historical-preservation checks
and six old epoch identity tokens; zero errors. Whitespace checks pass with no
output. Staged hashes match the report; staged scope is documentation only.
A final hash comparison verifies the copied-back documentation matches the
validated commit; the exact owned landing worktree is removed only after a
clean committed status is verified. No other worktree or scratch is cleaned.

## Acceptance audit

Manual active-section review covers the revised plan §§3–7, Phase 4 active
architecture/performance, parity supersession/active exit, local index and
TASK_03/04/16/18, old TASK_31–34 active dependencies and both progress files.
They agree on:

- All four methods, retained verified/distinct-proof semantics, sparse updates,
  state/growth declarations and honest process/post-load/warm timing boundaries.
- Explicit acquisition/save, single-writer caller serialization, volatile reset
  until save, retained inactive incompatibility, preserved malformed-state files
  and memory, and unsupported legacy stores. Each has rationale and testable
  successor obligations in [DECISIONS.md](DECISIONS.md).
- Autonomous local execution: no L1/D1–D5 approval or A1 resume receipt required.
  TASK_03 is next on accepted TASK_02 evidence. TASK_04's measured versioned
  protocol remains mandatory; the <=1.10x proposal is provisional until then.
- No format choice before TASK_16 and M3 success, no old platform/10-second/
  80-run/host-owner/worker-stop duties. Old TASK_32 stays paused in its exact
  epoch; new effectiveness experiments are out of scope and need new epochs.
  TASK_34's audit and independent evaluation still block whole-phase closure.

A separate read-only agent context reviewed the current task, common contract,
decisions, handoff, active plans, old TASK_31–34 and TASK_03/04/16/18. It found
no substantive remaining TASK_02 inconsistency. It specifically confirmed
agent-made/testable policies, provisional TASK_04 protocol, historical boundaries,
autonomous successors versus paused effectiveness runs, and whole-phase audit
dependencies. It did not run checks or certify product behavior.

The earlier [validation.json](validation.json) remains byte-identical to the
predecessor's raw receipt; its hashes/blocked conclusion are historical, not
current acceptance evidence. The new acceptance report is a separate file.

All revised TASK_02 acceptance criteria pass. Missing historical owner replies
are superseded scope, not deferred work. Product behavior/tests/latency are
successor obligations, not TASK_02 evidence. No build, selftest, measurement,
artifact production, state replay, paused-experiment or host-management command
ran. Documentation-only work needs no build.
