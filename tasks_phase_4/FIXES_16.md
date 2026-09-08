# TASK_16 review fixes

Both findings are resolved and Astra-approved. Landed in main `e2db3d77f`;
the later parent full gate passed with 2,106 OK lines.

## Earlier REVIEW_16 finding 1

The two children that assert built-in learning defaults share one
`/usr/bin/env -u` prefix which removes exactly `HOL4_HAMMER_DIR` and the six
`HOL4_HAMMER_LEARNING_*` option variables.  The explicit-override child,
production `state_dir`, default assertions, and harness dispatch remain
unchanged.  Astra approved that correction before the parent's broad gate.

## Parent-found full-harness integration fix

The parent's preserved 2026-09-08 broad attempt exited 1 because the third,
no-HOLDIR child inherited the real repository `HOLDIR`; hhEval consequently
read the real `sigobj/SRCFILES` instead of the synthetic fixture.  The narrow
fix gives `no_holdir_command` the same `HOLDIR=<synthetic holdir>` assignment
as its siblings.  `HHCONFIG_TEST_NO_HOLDIR=1` remains set and still exercises
the learning configuration fallback.

The fresh bounded probe
`/tmp/holyhammer-task16-integration.03iu3ZZe` uses the exact corrected
configuration parent/child section and the repository's small SRCFILES
fixture plus coverage assertions.  Its Holmake build and clean and
inherited-all actual runs exited 0; each run exercised all three children and
reported 85 `OK` results.  The inherited run supplied the real ambient
`HOLDIR`, a state override, and all six learning overrides.  Repository loader
refresh, h4pedant, and `git diff --check` exited 0; whitespace search had the
expected no-match exit 1.  The parent broad log is a pre-fix failure; no broad
harness was rerun here.  Exact evidence and final hashes are in
`HANDOFF_16.md`.
