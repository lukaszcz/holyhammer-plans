# TASK05 fresh integration attempt

Use the previously reviewed resource, ownership, source verification and
stage plan in `current-integration-plan-001/PLAN.md`, with these substitutions:

- Worktree `.agent-files/task05-integration-002`, commit
  `bef72de517d6f498d91e5380fcb3add1bcb94fc5`, tree
  `647ec4047280506a334dd726f320e10162e0baa2`; origin/develop is an ancestor.
- Runner `current-build-runner-002/runner.py`, SHA256
  `80ead27b58eaace02c804ac77d0bdf380b8feca106f1fe8faa9cf4bc313ad1d3`;
  only the worktree, receipt path, commit and tree constants differ from 001.
- Candidate authority `current-build-authority-002.json`, SHA256
  `c8d4356a5d20271b65f02cb5873b3b36cad3c96d2470b84888ee677597ff2f3c`.
  Independently review it and the runner before configure.
- New exclusive receipts `current-build-run-002/`. Configure is the only
  authorized stage after review; independently inspect and pin its completion
  before any integration build.

The original configure and failed integration receipts remain in
`current-build-run-001/` and its worktree is preserved. The failure was the
h4pedant line-length gate; `d1b6728b7` fixes style and `bef72de51` updates the
debug fixture pins. Focused source-bound wrapper tests are retained in
`current-build-runner-tests-005/` (12 passing). Fresh configure and subsequent
integration consume the new exact source identity; historical TASK04 evidence
is not claimed to have run against reformatted bytes.
